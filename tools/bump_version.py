#!/usr/bin/env python3
"""One command for every place the version lives.

The version is written in four places that have to agree, and only one of them
is machine-readable:

  pubspec.yaml      `version: 1.1.1+58`   — the source of truth, read by
                                             `tools/preflight.py` and by the
                                             versionCode comparison against the
                                             previous tag.
  CHANGELOG.md      the next `## [X.Y.Z] — date` heading.
  AGENTS.md         the `v1.1.1+58` token in the Project bullet.
  CLAUDE.md         (same token, when present)

`docs/SESSION_NOTES.md` and `store/` also mention versions, but those are prose
about what happened — a script that rewrote them would be editing history. They
are reported, never touched.

Usage:
    python3 tools/bump_version.py                     # dry run: patch + build bump
    python3 tools/bump_version.py --minor --apply
    python3 tools/bump_version.py --version 1.2.0 --apply
    python3 tools/bump_version.py --patch --build 61 --apply

Dry run prints a diff and changes nothing. `--apply` writes the four places in
one pass and then prints every stale mention the user still has to read.

Exit code 0 = success, 1 = a target line could not be found (nothing is written
in that case, so a half-bumped tree is not possible).
"""

from __future__ import annotations

import argparse
import datetime
import difflib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PUBSPEC = ROOT / "pubspec.yaml"
CHANGELOG = ROOT / "CHANGELOG.md"
AGENTS = ROOT / "AGENTS.md"
CLAUDE = ROOT / "CLAUDE.md"

VERSION_LINE = re.compile(r"^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)\s*$", re.MULTILINE)
VERSION_TOKEN = re.compile(r"v\d+\.\d+\.\d+\+\d+")
UNRELEASED = re.compile(r"^## \[Unreleased\]\s*$", re.MULTILINE)

# Prose that mentions versions. Reported, never rewritten.
PROSE_DIRS = ("docs", "store")
PROSE_FILES = ("README.md", "CI_CD_SETUP.md")


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def parse_pubspec(text: str) -> tuple[int, int, int, int]:
    match = VERSION_LINE.search(text)
    if not match:
        sys.exit(
            f"FAIL: no `version: X.Y.Z+N` line in {PUBSPEC.relative_to(ROOT)}"
        )
    major, minor, patch, build = (int(g) for g in match.groups())
    return major, minor, patch, build


def next_version(
    args: argparse.Namespace, current: tuple[int, int, int, int]
) -> tuple[str, int]:
    major, minor, patch, build = current
    if args.version:
        if not re.fullmatch(r"\d+\.\d+\.\d+", args.version):
            sys.exit(f"FAIL: --version must look like 1.2.3, got {args.version!r}")
        name = args.version
    elif args.major:
        name = f"{major + 1}.0.0"
    elif args.minor:
        name = f"{major}.{minor + 1}.0"
    else:
        name = f"{major}.{minor}.{patch + 1}"

    next_build = args.build if args.build is not None else build + 1
    if next_build <= build:
        sys.exit(
            f"FAIL: the build number must rise ({build} → {next_build} would be "
            "rejected by Play and by preflight)"
        )
    return name, next_build


def bump_pubspec(text: str, name: str, build: int) -> str:
    return VERSION_LINE.sub(f"version: {name}+{build}", text, count=1)


def bump_changelog(text: str, name: str, today: str) -> str:
    if re.search(rf"^## \[{re.escape(name)}\]", text, re.MULTILINE):
        sys.exit(f"FAIL: CHANGELOG.md already has a [{name}] section")
    match = UNRELEASED.search(text)
    if not match:
        sys.exit("FAIL: CHANGELOG.md has no `## [Unreleased]` heading to release")
    heading = f"## [{name}] — {today}"
    # Inserted directly under [Unreleased], above the bullets being released, so
    # the released notes land in their own section and [Unreleased] stays empty.
    end = match.end()
    rest = text[end:]
    return text[:end] + f"\n\n{heading}" + rest


def bump_token(text: str, name: str, build: int) -> str:
    if not VERSION_TOKEN.search(text):
        sys.exit("FAIL: no `vX.Y.Z+N` token to update")
    return VERSION_TOKEN.sub(f"v{name}+{build}", text, count=1)


def stale_mentions(old: str, new: str) -> list[str]:
    hits: list[str] = []
    paths = [ROOT / f for f in PROSE_FILES]
    for directory in PROSE_DIRS:
        paths.extend(sorted((ROOT / directory).rglob("*")))
    for path in paths:
        if not path.is_file() or path.suffix not in {".md", ".html", ".txt"}:
            continue
        if path.name in {"pubspec.yaml"}:
            continue
        try:
            text = read(path)
        except (UnicodeDecodeError, OSError):
            continue
        if old in text:
            hits.append(f"{path.relative_to(ROOT)} mentions {old}")
    return hits


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--major", action="store_true", help="bump the major number")
    parser.add_argument("--minor", action="store_true", help="bump the minor number")
    parser.add_argument("--patch", action="store_true", help="bump the patch number (default)")
    parser.add_argument("--version", help="set an explicit MAJOR.MINOR.PATCH")
    parser.add_argument("--build", type=int, help="set the +N build number explicitly")
    parser.add_argument("--apply", action="store_true", help="write the changes")
    parser.add_argument("--date", default=datetime.date.today().isoformat(),
                        help="CHANGELOG date (default: today)")
    args = parser.parse_args()

    if sum(bool(flag) for flag in (args.major, args.minor, args.patch)) > 1:
        sys.exit("FAIL: pick one of --major / --minor / --patch")
    if args.version and (args.major or args.minor or args.patch):
        sys.exit("FAIL: --version already says which number to use")

    pubspec_text = read(PUBSPEC)
    current = parse_pubspec(pubspec_text)
    old_name = ".".join(str(part) for part in current[:3])
    old = f"{old_name}+{current[3]}"
    name, build = next_version(args, current)
    new = f"{name}+{build}"

    planned: list[tuple[Path, str, str]] = [
        (
            PUBSPEC,
            pubspec_text,
            bump_pubspec(pubspec_text, name, build),
        ),
        (
            CHANGELOG,
            read(CHANGELOG),
            bump_changelog(read(CHANGELOG), name, args.date),
        ),
        (
            AGENTS,
            read(AGENTS),
            bump_token(read(AGENTS), name, build),
        ),
    ]
    if CLAUDE.exists():
        planned.append((CLAUDE, read(CLAUDE), bump_token(read(CLAUDE), name, build)))

    print(f"version {old} → {new}")
    for path, before, after in planned:
        if before == after:
            continue
        relative = path.relative_to(ROOT)
        if args.apply:
            path.write_text(after, encoding="utf-8")
            print(f"  updated  {relative}")
        else:
            print(f"  would update  {relative}")
            for line in difflib.unified_diff(
                before.splitlines(), after.splitlines(),
                fromfile=str(relative), tofile=str(relative), lineterm="", n=0,
            ):
                print(f"    {line}")

    if not args.apply:
        print("\nDry run — nothing written. Re-run with --apply.")

    mentions = stale_mentions(old, new)
    if mentions:
        print("\nStill mentions the old version (prose — read, do not blind-replace):")
        for line in mentions:
            print(f"  - {line}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
