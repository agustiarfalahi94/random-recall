## What

The Play Data safety section was describing a different app: it listed email, study progress, crash
logs and the advertising ID, and omitted the **phone number** that phone sign-in has always collected.
It also predated the usage events (`ad_funnel`, the reminder trio, `sign_in_failed`), the non-fatal
crash record per failed sign-in, and the coarse `oem_family` label.

`store/PLAY_STORE_LISTING.md` now carries nine rows, each naming the file that sends the data, plus
the four Play declarations (encrypted in transit, in-app deletion, nothing sold, nothing else
collected). The last row spells out that the vendor family is a label read from
`Build.MANUFACTURER`, **not** a unique identifier — the form asks about identifiers, and claiming one
would be as wrong as omitting it.

Character counts were re-read after the edit because preflight measures this same file:
`python3 tools/preflight.py --dry-run` → 5/5 PASS (full description 2232 / 2382; 1.1.1 notes 324 / 339).

## What is NOT in this PR

The other half of the planned item — restoring a backup into a fresh install on a real phone — was
**not run**: `adb devices` is empty on this machine, so no device was available. Nothing was
simulated and no result is claimed. `docs/SESSION_NOTES.md` §29 records the procedure (uninstall, not
clear-data; check counts, categories, scores, offline answer then sync, no duplicate rows) so it can
be run the moment a phone is connected.

`docs/SESSION_NOTES.md` §29 also records the declaration mismatch and what to re-check when an event
or SDK is added — `tools/claims.json` covers the store's promises, not the Console form.

Depends on #66 (stacked branch).
