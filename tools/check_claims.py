#!/usr/bin/env python3
"""Docs-claims gate — every promise in store copy must have an owner in code.

Store copy drifts behind the code. The 1.1.1 pass found three sentences in
`store/RELEASE_NOTES.md` that described fixes the changelog did not contain, and
the "spaced repetition" line is a live example of a promise that the app only
half keeps. Both are the same failure: a sentence a user reads, with nothing in
the repository responsible for it staying true.

`tools/claims.json` is the registry. Each claim has the words that state it, the
files that state it, and the files that prove it. This check fails when:

  owner     a registered claim has no `proven_by`, or a listed file is missing.
  unknown   `store/` copy (or README) uses a promise word from WATCH that no
            registered claim covers — the sentence nobody is maintaining.
  orphan    a keyword points at a file that no longer states it (a claim that
            outlived its copy) is reported as a warning, not a failure: removing
            copy is not a bug, shipping unowned copy is.

Usage:
    python3 tools/check_claims.py
    python3 tools/check_claims.py --json    # machine-readable report

Exit code 0 = every promise is owned, 1 = at least one failure.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REGISTRY = ROOT / "tools" / "claims.json"

# Copy that a user can read on the store page or in the repository front page.
COPY_FILES = (
    "store/PLAY_STORE_LISTING.md",
    "store/RELEASE_NOTES.md",
    "README.md",
)

# The vocabulary this gate polices. A phrase listed here and found in copy must
# belong to a registered claim; a new promise word means a new registry entry,
# deliberately.
WATCH = (
    "spaced repetition",
    "spaced reminders",
    "spaced practice",
    "active recall",
    "works offline",
    "bisa dipakai offline",
    "unlimited",
    "tanpa batas",
    "no subscription",
    "no in-app purchases",
    "tanpa langganan",
    "supported by ads",
    "didukung iklan",
    "pengingat berjeda",
    "repetisi berjeda",
    "menjawab dari ingatan",
)


def load_registry() -> list[dict]:
    if not REGISTRY.exists():
        sys.exit(f"FAIL: {REGISTRY.relative_to(ROOT)} is missing")
    try:
        data = json.loads(REGISTRY.read_text(encoding="utf-8"))
    except json.JSONDecodeError as error:
        sys.exit(f"FAIL: claims.json is not valid JSON: {error}")
    claims = data.get("claims")
    if not isinstance(claims, list) or not claims:
        sys.exit("FAIL: claims.json has no claims")
    return claims


def copy_text() -> dict[str, str]:
    texts: dict[str, str] = {}
    for relative in COPY_FILES:
        path = ROOT / relative
        if path.exists():
            texts[relative] = path.read_text(encoding="utf-8").lower()
    return texts


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--json", action="store_true", help="print a JSON report")
    args = parser.parse_args()

    claims = load_registry()
    copy = copy_text()
    failures: list[str] = []
    warnings: list[str] = []

    covered: dict[str, str] = {}
    for claim in claims:
        claim_id = claim.get("id") or "<unnamed>"
        keywords = [k.lower() for k in claim.get("keywords", [])]
        proven_by = claim.get("proven_by", [])

        if not keywords:
            failures.append(f"{claim_id}: no keywords — the claim cannot be found or checked")
        if not proven_by:
            failures.append(f"{claim_id}: no proven_by — nobody owns this promise")
        for relative in proven_by + claim.get("stated_in", []):
            if not (ROOT / relative).is_file():
                failures.append(f"{claim_id}: {relative} does not exist")

        stated = False
        for relative in claim.get("stated_in", []):
            text = copy.get(relative)
            if text is None:
                warnings.append(f"{claim_id}: {relative} is missing from the copy set")
                continue
            if any(keyword in text for keyword in keywords):
                stated = True
        if not stated and claim.get("stated_in"):
            warnings.append(
                f"{claim_id}: registered but no copy states it any more — "
                "remove the entry or restore the sentence"
            )

        for keyword in keywords:
            covered.setdefault(keyword, claim_id)

    # Unknown promises: a watched phrase in copy with no claim behind it.
    for relative, text in copy.items():
        for phrase in WATCH:
            if phrase in text and phrase not in covered:
                failures.append(
                    f"{relative}: states \"{phrase}\" but no claim in "
                    "tools/claims.json owns it"
                )

    report = {
        "claims": len(claims),
        "covered_phrases": len(covered),
        "copy_files": sorted(copy),
        "failures": failures,
        "warnings": warnings,
    }

    if args.json:
        print(json.dumps(report, indent=2))
    else:
        print(
            f"claims: {len(claims)} · watched phrases: {len(WATCH)} · "
            f"copy: {', '.join(sorted(copy))}"
        )
        for warning in warnings:
            print(f"WARN  {warning}")
        for failure in failures:
            print(f"FAIL  {failure}")
        if not failures:
            print("OK: every promise in store copy has an owner in code.")

    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
