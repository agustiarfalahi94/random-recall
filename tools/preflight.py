#!/usr/bin/env python3
"""Release preflight — the gate to run before creating a `v*` tag.

Every item here has already cost this project a release cycle, and each one is
cheap to check locally but expensive to discover in the Play Console, on a
phone, or from a user report:

  version   the `versionCode` in `pubspec.yaml` must be higher than the one in
            the last release tag. Play rejects a duplicate with an upload error
            that reads like a permissions problem.
  certs     `android/app/google-services.json` must carry the three live
            signing certificates *and* the `serverClientId` web client that
            `google_sign_in` 7.x needs. A missing certificate is silent: the
            user picks an account and nothing happens (SESSION_NOTES §17-18).
  16 KB     every 64-bit `.so` in the built bundle must have 16 KB-aligned
            `LOAD` segments. Play blocks the update from February 2027 and
            crashes on 16 KB-page devices (SESSION_NOTES §16).
  store     `store/` copy must fit Play's 80 / 4000 / 500 character limits, and
            a "What's new" block must exist for the version being tagged. The
            text is read from the files that get pasted into the Console, so
            this checks the exact strings, not a copy of them.

Usage:
    python3 tools/preflight.py
    python3 tools/preflight.py --aab build/app/outputs/bundle/release/app-release.aab
    python3 tools/preflight.py --aab build/app-release.aab --dry-run

`--dry-run` reports the two tag-dependent checks (versionCode higher than the
last release, tag not already taken) as INFO instead of failing, so the same
gate can be exercised on a branch or a manual CI run where no tag exists yet.
Everything else still fails as it would on a release.

Exit code 0 = safe to tag, 1 = at least one FAIL.
"""

from __future__ import annotations

import argparse
import json
import re
import struct
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

APP_NAME = "Random Recall"
PACKAGE = "com.inkpebble.randomrecall"

# Play's limits, from the Console's own counters.
LIMIT_APP_NAME = 30
LIMIT_SHORT_DESC = 80
LIMIT_LONG_DESC = 4000
LIMIT_WHATS_NEW = 500

# The certificates Credential Manager validates an install against, keyed by
# SHA-1 (lowercase, no colons) as they appear in google-services.json.
# Source of truth: Firebase → Project settings → Your apps → Add fingerprint,
# and Play Console → App integrity → App signing key certificate (SESSION_NOTES
# §16-18). Extra entries are harmless — a rotation leaves the old key listed for
# a while — so the check is that these three are present, not that there are
# exactly three.
REQUIRED_CERTIFICATES = {
    "d3a4d2eeb9941b350561649bed90532e968ea0bd": "release upload key (GitHub APK)",
    "a647ff68c33f363dec6aed76c0e99489dee064e4": "local debug builds",
    "c74b7359f750655a2e07099b47ec885d87d96519": (
        "Play app signing — what a store install presents"
    ),
}

SIXTY_FOUR_BIT_ABIS = ("arm64-v8a", "x86_64", "riscv64")
PAGE_16_KB = 16384

DEFAULT_BUNDLES = (
    "build/app/outputs/bundle/release/app-release.aab",
    "build/app/outputs/flutter-apk/app-release.apk",
)


class Report:
    """Collects PASS/FAIL lines so the whole gate runs before it exits."""

    def __init__(self, dry_run: bool = False) -> None:
        self.rows: list[tuple[str, str, str, str]] = []
        self.failures = 0
        self.infos = 0
        self.dry_run = dry_run

    def add(
        self,
        group: str,
        ok: bool,
        title: str,
        detail: str = "",
        tag_dependent: bool = False,
    ) -> None:
        """Record one check.

        [tag_dependent] marks a check that can only pass on a real `v*` tag
        build — the versionCode bump and the "this tag is already taken" test.
        In a dry run they are reported as INFO rather than failing, which is
        what lets the gate run before the version has been cut.
        """
        if self.dry_run and tag_dependent and not ok:
            self.rows.append((group, "INFO", title, detail))
            self.infos += 1
            return
        self.rows.append((group, "PASS" if ok else "FAIL", title, detail))
        if not ok:
            self.failures += 1

    def print(self, header: str) -> None:
        print(header)
        print("-" * 78)
        group = None
        for current, status, title, detail in self.rows:
            if current != group:
                print()
                group = current
            print(f"  {status:<4}  {title}")
            if detail:
                print(f"        {detail}")
        print()
        print("-" * 78)
        total = len(self.rows)
        if self.failures:
            print(f"{self.failures} of {total} checks failed — do not tag yet.")
        elif self.infos:
            print(
                f"Dry run: {total - self.infos} checks passed, {self.infos} "
                "tag-only check(s) reported as INFO — no gate applied."
            )
        else:
            print(f"All {total} checks passed — safe to tag.")


# ── version ──────────────────────────────────────────────────────────────────


def git(*args: str) -> str:
    result = subprocess.run(
        ["git", *args], cwd=ROOT, capture_output=True, text=True, check=False
    )
    return result.stdout.strip() if result.returncode == 0 else ""


def parse_version(text: str) -> tuple[str, int] | None:
    match = re.search(
        r"^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$", text, flags=re.MULTILINE
    )
    if not match:
        return None
    return match.group(1), int(match.group(2))


def version_key(tag: str) -> tuple[int, ...]:
    numbers = re.findall(r"\d+", tag)
    return tuple(int(n) for n in numbers[:3])


def last_release_tag() -> tuple[str, int] | None:
    """Newest `vX.Y.Z` tag that carries a parseable pubspec, with its build."""
    tags = git("tag", "--list", "v[0-9]*").split()
    for tag in sorted(tags, key=version_key, reverse=True):
        parsed = parse_version(git("show", f"{tag}:pubspec.yaml"))
        if parsed:
            return tag, parsed[1]
    return None


def check_version(report: Report) -> tuple[str, int] | None:
    local = parse_version((ROOT / "pubspec.yaml").read_text())
    if not local:
        report.add(
            "version",
            False,
            "pubspec.yaml has no version line",
            "expected `version: X.Y.Z+BUILD` — Flutter reads both from this line",
        )
        return None
    version, build = local
    previous = last_release_tag()

    if previous is None:
        report.add(
            "version",
            False,
            "no previous `v*` tag to compare against",
            "fetch tags first (`git fetch --tags`) — without the last tag there "
            "is no evidence this versionCode is unused",
            tag_dependent=True,
        )
        return version, build

    tag, previous_build = previous
    report.add(
        "version",
        build > previous_build,
        f"versionCode {build} (from {version}+{build})",
        f"last release tag {tag} carries versionCode {previous_build}"
        + ("" if build > previous_build else " — bump the build number"),
        tag_dependent=True,
    )

    if git("tag", "--list", f"v{version}"):
        report.add(
            "version",
            False,
            f"tag v{version} already exists",
            "re-tagging an existing version makes the release page ambiguous; "
            "cut a new version instead",
            tag_dependent=True,
        )
    return version, build


# ── signing certificates ─────────────────────────────────────────────────────


def collect(obj: object, key: str) -> list[str]:
    found: list[str] = []
    if isinstance(obj, dict):
        for name, value in obj.items():
            if name == key and isinstance(value, str):
                found.append(value)
            else:
                found.extend(collect(value, key))
    elif isinstance(obj, list):
        for value in obj:
            found.extend(collect(value, key))
    return found


def server_client_id() -> str | None:
    """The client ID passed to `GoogleSignIn.initialize()` in the app."""
    source = (ROOT / "lib/core/auth/auth_service.dart").read_text()
    match = re.search(r"serverClientId:\s*'([^']+)'", source)
    return match.group(1) if match else None


def check_certificates(report: Report) -> None:
    path = ROOT / "android/app/google-services.json"
    if not path.exists():
        report.add(
            "certificates",
            False,
            "android/app/google-services.json is missing",
            "it is gitignored and injected by CI from the GOOGLE_SERVICES_JSON "
            "secret — download the current file from Firebase and set that "
            "secret; a build without it cannot sign in",
        )
        return

    try:
        config = json.loads(path.read_text())
    except json.JSONDecodeError as error:
        report.add(
            "certificates",
            False,
            "google-services.json is not valid JSON",
            str(error),
        )
        return

    present = {h.lower().replace(":", "") for h in collect(config, "certificate_hash")}
    missing = [
        f"{sha1} — {why}"
        for sha1, why in REQUIRED_CERTIFICATES.items()
        if sha1 not in present
    ]
    report.add(
        "certificates",
        not missing,
        f"{len(present)} certificate hashes registered "
        f"({len(REQUIRED_CERTIFICATES)} required)",
        "missing:\n        ".join([""] + missing).strip()
        if missing
        else "all three live keys present (extra entries are harmless)",
    )

    wanted = server_client_id()
    if wanted is None:
        report.add(
            "certificates",
            False,
            "no serverClientId found in auth_service.dart",
            "google_sign_in 7.x requires it — without it every sign-in throws "
            "missingServerClientId",
        )
        return
    known = wanted in collect(config, "client_id")
    report.add(
        "certificates",
        known,
        "serverClientId matches a web OAuth client in google-services.json",
        f"{wanted[:24]}… from lib/core/auth/auth_service.dart"
        if known
        else "the value in lib/core/auth/auth_service.dart must exist as a "
        "client_type 3 client, or Credential Manager returns no ID token",
    )


# ── 16 KB page alignment ─────────────────────────────────────────────────────


def elf_load_alignments(blob: bytes) -> list[int] | None:
    """`p_align` of every PT_LOAD program header in a 64-bit ELF.

    Returns None when the file is not a 64-bit ELF — 16 KB pages are a 64-bit
    requirement, so `armeabi-v7a` libraries are deliberately not checked.
    """
    if len(blob) < 64 or blob[:4] != b"\x7fELF":
        return None
    if blob[4] != 2:  # ELFCLASS64
        return None
    endian = "<" if blob[5] == 1 else ">"
    e_phoff = struct.unpack_from(endian + "Q", blob, 0x20)[0]
    e_phentsize = struct.unpack_from(endian + "H", blob, 0x36)[0]
    e_phnum = struct.unpack_from(endian + "H", blob, 0x38)[0]
    if not e_phoff or not e_phnum or e_phentsize < 56:
        return None

    aligns: list[int] = []
    for index in range(e_phnum):
        offset = e_phoff + index * e_phentsize
        if offset + 56 > len(blob):
            return None
        p_type = struct.unpack_from(endian + "I", blob, offset)[0]
        if p_type != 1:  # PT_LOAD
            continue
        aligns.append(struct.unpack_from(endian + "Q", blob, offset + 48)[0])
    return aligns or None


def native_libs(bundle: Path) -> list[tuple[str, bytes]]:
    found: list[tuple[str, bytes]] = []
    with zipfile.ZipFile(bundle) as archive:
        for name in archive.namelist():
            normalized = name[len("base/") :] if name.startswith("base/") else name
            match = re.match(r"lib/([^/]+)/[^/]+\.so$", normalized)
            if match and match.group(1) in SIXTY_FOUR_BIT_ABIS:
                found.append((normalized, archive.read(name)))
    return found


def check_alignment(report: Report, bundle: Path | None) -> None:
    if bundle is None:
        candidates = [ROOT / p for p in DEFAULT_BUNDLES if (ROOT / p).exists()]
        if not candidates:
            report.add(
                "16 KB alignment",
                False,
                "no release bundle to inspect",
                "build the artifact you are about to tag: "
                "`flutter build appbundle --release` (or `flutter build apk "
                "--release`)",
            )
            return
        # DEFAULT_BUNDLES is ordered by preference: the AAB is the Play upload
        # artifact. Picking the last candidate instead let a stale app-release.apk
        # from an earlier build be inspected while the fresh bundle was ignored.
        bundle = candidates[0]

    if not bundle.exists():
        report.add("16 KB alignment", False, f"{bundle} does not exist", "")
        return

    libs = native_libs(bundle)
    if not libs:
        report.add(
            "16 KB alignment",
            False,
            f"no 64-bit native libraries found in {bundle.name}",
            "expected lib/arm64-v8a/*.so — an empty list means the bundle was "
            "built without the engine or the file is not an AAB/APK",
        )
        return

    offenders: list[str] = []
    for name, blob in libs:
        aligns = elf_load_alignments(blob)
        if aligns is None:
            offenders.append(f"{name} — not a readable 64-bit ELF")
        elif min(aligns) < PAGE_16_KB:
            offenders.append(f"{name} — LOAD align {min(aligns):#x} (needs 0x4000)")
    report.add(
        "16 KB alignment",
        not offenders,
        f"{len(libs)} 64-bit libraries in {bundle.name}",
        "\n        ".join([""] + offenders).strip()
        if offenders
        else "every LOAD segment is aligned to 16 KB",
    )


# ── store copy ───────────────────────────────────────────────────────────────


def fenced_after(text: str, marker: str, start: int = 0) -> tuple[str | None, int]:
    """The first ``` fenced block after [marker] (a literal or regex match)."""
    match = re.search(marker, text[start:], re.MULTILINE)
    if not match:
        return None, start
    lower = start + match.end()
    fence = text.find("```", lower)
    if fence < 0:
        return None, lower
    body_start = text.find("\n", fence) + 1
    body_end = text.find("```", body_start)
    if body_start <= 0 or body_end < 0:
        return None, lower
    return text[body_start:body_end].rstrip("\n"), body_end


def check_store_copy(report: Report, version: str | None) -> None:
    listing = ROOT / "store/PLAY_STORE_LISTING.md"
    notes = ROOT / "store/RELEASE_NOTES.md"

    for path in (listing, notes):
        if not path.exists():
            report.add("store copy", False, f"{path.relative_to(ROOT)} is missing")
            return

    listing_text = listing.read_text()
    limits = [
        ("app name", r"^## App name \(max \d+\)", LIMIT_APP_NAME),
        ("short description", r"^## Short description \(max \d+\)", LIMIT_SHORT_DESC),
        (
            "full description (English)",
            r"^## Full description \(max \d+\)[^\n]*English",
            LIMIT_LONG_DESC,
        ),
        (
            "full description (Bahasa Indonesia)",
            r"^## Full description \(max \d+\)[^\n]*Indonesia",
            LIMIT_LONG_DESC,
        ),
    ]
    over: list[str] = []
    sizes: list[str] = []
    for label, marker, limit in limits:
        block, _ = fenced_after(listing_text, marker)
        if block is None:
            over.append(f"{label} — no fenced block after its heading")
            continue
        sizes.append(f"{label} {len(block)}/{limit}")
        if len(block) > limit:
            over.append(f"{label} is {len(block)} characters (limit {limit})")

    notes_text = notes.read_text()
    if version is not None:
        section = re.search(rf"^## {re.escape(version)}\b", notes_text, re.MULTILINE)
        if not section:
            over.append(
                f"no 'What's new' section for {version} in RELEASE_NOTES.md"
            )
        else:
            tail = notes_text[section.end() :]
            end = re.search(r"^## ", tail, re.MULTILINE)
            body = tail[: end.start()] if end else tail
            for language in ("en-US", "id-ID"):
                block, _ = fenced_after(body, rf"\*\*{language}\*\*")
                if block is None:
                    over.append(f"{version} {language} — no fenced block")
                    continue
                sizes.append(f"{version} {language} {len(block)}/{LIMIT_WHATS_NEW}")
                if len(block) > LIMIT_WHATS_NEW:
                    over.append(
                        f"{version} {language} 'What's new' is {len(block)} "
                        f"characters (limit {LIMIT_WHATS_NEW})"
                    )

    report.add(
        "store copy",
        not over,
        "Play character limits",
        "\n        ".join([""] + over).strip() if over else "; ".join(sizes),
    )


# ── main ─────────────────────────────────────────────────────────────────────


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Run the release gate before creating a v* tag."
    )
    parser.add_argument(
        "--aab",
        type=Path,
        help="bundle or APK to inspect instead of the default build output",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="report the tag-dependent checks (versionCode bump, re-tag) as "
        "INFO instead of failing — for exercising the gate before a tag exists",
    )
    args = parser.parse_args()

    report = Report(dry_run=args.dry_run)
    version = check_version(report)
    check_certificates(report)
    check_alignment(report, args.aab)
    check_store_copy(report, version[0] if version else None)

    label = f"version {version[0]}+{version[1]}" if version else "version unreadable"
    suffix = " · dry run" if args.dry_run else ""
    report.print(f"{APP_NAME} — release preflight ({PACKAGE} · {label}{suffix})")
    return 1 if report.failures else 0


if __name__ == "__main__":
    sys.exit(main())
