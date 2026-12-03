#!/usr/bin/env python3
"""Localisation parity gate — `app_en.arb` is the source of truth.

A missing key in `app_id.arb` does not break the build: `flutter gen-l10n`
emits the Indonesian class anyway, the app falls back to English at runtime,
and nobody notices until an Indonesian user is looking at an English string.
This check fails the build instead, and it is cheap enough to run on every PR.

It reports three things:

  keys          every message key in one file must exist in the other, both
                ways. `@key` metadata blocks are only required in the template.
  placeholders  the `{names}` in a translated string must match the English
                one, or `gen-l10n` either throws or silently drops a value.
  quality       empty strings, leftover `TODO`, and an `@key` metadata block
                without the message it describes.

Usage:
    python3 tools/check_arb_parity.py
    python3 tools/check_arb_parity.py --base lib/l10n

Exit code 0 = locales agree, 1 = at least one problem.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

# A placeholder is a `{name}` / `{name, plural, ...}` at brace depth 0. ICU
# branch bodies (`{count, plural, one{{count} day} other{# days}}`) are nested
# one level deeper, so scanning depth keeps prose like "{No questions}" from
# being read as an argument — which a flat regex cannot do.
NAME = re.compile(r"\s*([A-Za-z_][A-Za-z0-9_]*)")

TODO_MARKERS = ("TODO", "FIXME", "PLACEHOLDER")


def load(path: Path) -> dict:
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as error:
        print(f"FAIL  {path.name} is not valid JSON: {error}", file=sys.stderr)
        raise SystemExit(1)


def messages(arb: dict) -> dict[str, str]:
    return {k: v for k, v in arb.items() if not k.startswith("@")}


def placeholders(text: str) -> set[str]:
    found: set[str] = set()
    depth = 0
    for index, char in enumerate(text):
        if char == "{":
            if depth == 0:
                match = NAME.match(text, index + 1)
                if match:
                    found.add(match.group(1))
            depth += 1
        elif char == "}":
            depth = max(0, depth - 1)
    return found


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", default="lib/l10n", help="directory holding the .arb files")
    args = parser.parse_args()

    base = Path(args.base)
    template_path = base / "app_en.arb"
    if not template_path.exists():
        print(f"FAIL  {template_path} is missing", file=sys.stderr)
        return 1

    template = load(template_path)
    template_messages = messages(template)
    failures: list[str] = []
    notes: list[str] = []
    locale_files = 0

    for path in sorted(base.glob("app_*.arb")):
        if path == template_path:
            continue
        locale_files += 1
        arb = load(path)
        other = messages(arb)

        if "@@locale" not in arb:
            failures.append(f"{path.name}: no \"@@locale\" entry")

        missing = sorted(set(template_messages) - set(other))
        extra = sorted(set(other) - set(template_messages))
        for key in missing:
            failures.append(f"{path.name}: missing key \"{key}\" (present in app_en.arb)")
        for key in extra:
            failures.append(
                f"{path.name}: key \"{key}\" does not exist in app_en.arb "
                "(add it there first, or remove it)"
            )

        for key in sorted(set(template_messages) & set(other)):
            source = placeholders(template_messages[key])
            translated = placeholders(other[key])
            if source != translated:
                failures.append(
                    f"{path.name}: placeholders differ for \"{key}\" — "
                    f"app_en.arb has {sorted(source) or 'none'}, "
                    f"{path.name} has {sorted(translated) or 'none'}"
                )
            if not other[key].strip():
                failures.append(f"{path.name}: \"{key}\" is empty")

        print(f"  locale    {path.name}: {len(other)} messages")

    # Template hygiene. Metadata is only required where a message takes
    # arguments (this file annotates those and leaves plain strings bare), so a
    # missing `@key` is fine — a *wrong* one is not.
    for key, text in sorted(template_messages.items()):
        meta = template.get(f"@{key}")
        if meta is not None:
            declared = set((meta.get("placeholders") or {}).keys())
            used = placeholders(text)
            if declared != used:
                failures.append(
                    f"app_en.arb: \"{key}\" declares {sorted(declared) or 'no'} placeholders "
                    f"but uses {sorted(used) or 'none'}"
                )
        elif placeholders(text):
            notes.append(f"app_en.arb: \"{key}\" takes placeholders but has no metadata")
        if not text.strip():
            failures.append(f"app_en.arb: \"{key}\" is empty")
        for marker in TODO_MARKERS:
            if marker in text:
                failures.append(f"app_en.arb: \"{key}\" still contains \"{marker}\"")

    orphans = sorted(
        k[1:]
        for k in template
        if k.startswith("@") and not k.startswith("@@") and k[1:] not in template_messages
    )
    for key in orphans:
        failures.append(f"app_en.arb: \"@{key}\" metadata has no \"{key}\" message")

    print("Localisation parity")
    print("-" * 78)
    print(f"  template  {template_path.as_posix()}: {len(template_messages)} messages")
    for note in notes:
        print(f"  note      {note}")
    print("-" * 78)
    if failures:
        for failure in failures:
            print(f"FAIL  {failure}")
        print(f"\n{len(failures)} problem(s) — locales disagree.")
        return 1

    print(
        f"All {len(template_messages)} messages match across "
        f"{locale_files + 1} locale file(s)."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
