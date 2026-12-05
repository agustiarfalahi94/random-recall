# AGENTS.md — Instructions for AI Coding Agents (Zed)

> Read `docs/SESSION_NOTES.md` FIRST for the full session knowledge (release history, Google Sign-In v7 gotchas, signing/keystore notes, test-device quirks, open items).

## Project

- Random Recall — Flutter quiz/notification app. v1.2.1+59 · Flutter 3.41.6 · Firebase (Auth, Firestore, Storage, Analytics, Crashlytics, Performance, Remote Config, App Check) · AdMob (**enabled** — `kAdsEnabled = true`; ads are the only revenue) · sqflite · provider · l10n EN/ID · Android-first (`com.inkpebble.randomrecall`).
- **One full version, no subscription.** Every feature is unlocked for every user; there is no paywall, no entitlement, and no IAP SDK.
- **Version scheme `MAJOR.MINOR.PATCH`** — the major number moved to `1` because the app is live on Play for real users; a minor bump marks a major fix (the Google Sign-In repair that made cloud backup work again); a patch bump marks the minor fixes and stability work that keep the next upload from regressing. The `+N` build number still rises by exactly one per store upload.

## Git flow

- **`develop` and `main` are both ruleset-protected** — a direct `git push` to either is rejected. Every change lands through a PR.
- Feature/fix work: branch off `develop` → PR into `develop`.
- Release: branch `release/X.Y.Z` → PR into `main` → merge → annotated tag `vX.Y.Z` → push tag. Then PR the same branch back into `develop` (the merge does not carry over by itself).
- **`main` must already contain every fix before anything is uploaded to Play.** The release PR (`release/X.Y.Z` ← `develop`) is what puts them there: merge it into `main`, tag that commit, and build the upload AAB from it. Never upload an AAB built from `develop` or a feature branch that `main` does not contain — the store build would disagree with the repository, and any hotfix would have to be replayed twice.
- **Every upload lands on the Internal testing track first.** Build the AAB from the tagged `main` commit, upload it to *Internal testing* rather than production, install that exact build from Play on a device, and check it once there — it installs, it opens, sign-in works, one reminder fires. Promote the same release to production only after that. Nothing reaches production having been tried for the first time in production.
- CI runs on `v*` tags and on PRs only — a plain branch push builds nothing. A PR labelled `preflight-dry-run` (or a manual run from the Actions tab, once the workflow is on `main`) also builds the release AAB and runs `tools/preflight.py --dry-run`, so the release gate can be tested without a tag.
- CI is strict: `flutter analyze` (0 issues required), format check, en/id ARB parity (`tools/check_arb_parity.py`), the full test suite, debug APK compile check, and on a `v*` tag `tools/preflight.py` as a release gate plus a release APK **and** release AAB attached to a GitHub Release (the AAB is the Play upload artifact).

## Validation (run before finishing any task)

```bash
flutter analyze                 # must say "No issues found!"
dart format --output=none --set-exit-if-changed lib/ test/
flutter test                    # 165/165
flutter build apk --debug       # when native code or deps changed
python3 tools/preflight.py      # before ANY v* tag — see below
```

`tools/preflight.py` is the release gate: versionCode higher than the last tag, the three live
certificates plus the `serverClientId` client in `google-services.json`, 16 KB alignment of every
64-bit `.so` in the built bundle, and Play's character limits on the `store/` copy. Run it after
`flutter build appbundle --release` and before `git tag`. It exits 1 with the failing line; never
tag past a FAIL by "fixing" the check — bump the version or rebuild the bundle.

## Release evidence

Three habits that keep "it passed locally" from being read as "it shipped correctly":

- **Verify the published artifact, not the local build.** After a `v*` tag publishes, download the
  APK/AAB *from that tag* and check it against what was reviewed: `versionName`/`versionCode`, the
  release certificate, and its SHA-256 against the digest the release claims. A local
  `flutter build` proves the source compiles; it does not prove the file strangers download is that
  build.
- **A scoped fix gets a scoped re-review.** Review the amended diff against the commit that was
  reviewed before, not the whole branch again, and re-run only the gate that could have moved.
  Restarting everything hides what the fix touched; reviewing nothing hides whether it holds.
- **Carry the limits forward, in writing.** Whatever the session could not check — no device, no
  Play upload, no sign-in on a real account — goes in that release's "Not covered" line in
  `docs/SESSION_NOTES.md`, so the next session inherits the gap instead of assuming a test happened.

## Device testing hygiene (required)

A physical device (the 12T, the XTab, the 15) that is left with the app in the foreground keeps the
screen, sensors and ads alive: it heats up and drains overnight. **Always close the app before you
end the turn** — it is the last device command of any task that installed, launched or poked at the
device:

```bash
adb shell am force-stop com.inkpebble.randomrecall
```

If a test genuinely has to leave the app open for the user to look at, say so in the final message
and stop it as soon as they are done.

## Documentation is part of the change (required)

**No change goes unwritten.** Same commit, not "later":

| File | Update when |
|---|---|
| `CHANGELOG.md` | Anything user-visible (or a CI/build behaviour change) changes |
| `docs/SESSION_NOTES.md` | Every working session: what changed, why, the gotcha found |
| `README.md` | Commands, architecture, CI, features or dependencies change |
| `CI_CD_SETUP.md` | The workflow, its secrets, or the release path changes |
| `AGENTS.md` + `pubspec.yaml` | The version moves (both version lines together) |
| `store/` | Every user-visible release (listing copy, release notes, screenshots, feature graphic) |

A PR whose code is ahead of its documentation is not finished.

`store/RELEASE_NOTES.md` (Play's "What's new") is the user-facing sibling of `CHANGELOG.md`: it
carries the plain-language "what this means" of the **most impactful** user-visible fix in each
release, one idea per paragraph, within Play's 500-character limit per language (en + id). Reuse
the non-technical wording from the report template in "How to report to the user" — no build
jargon, no file names, no test counts.

## Constraints

- Do NOT weaken security: Firestore rules, App Check (Play Integrity in release), keystore files.
- Do NOT reintroduce a client-trusted entitlement or gate features behind a paywall — the premium tier was removed deliberately.
- Do NOT change the shared CI debug keystore secret flow.
- `google_sign_in` 7.x: always pass `serverClientId`; never swallow non-cancel `GoogleSignInException`s; handle `account-exists-with-different-credential` via the linking flow.
- Localize new user-facing strings (en + id ARB, then `flutter gen-l10n`).
- Keep CHANGELOG.md + CI_CD_SETUP.md + docs/SESSION_NOTES.md + README.md + store/ in sync with real changes — see "Documentation is part of the change" above.

## Language: ASD-STE100 (Simplified Technical English)

Every reply and every document written into this repo uses ASD-STE100 Simplified Technical English.

- One sentence holds one idea, or one instruction. Maximum 20 words.
- Use the active voice. Use the simple present or the simple past tense.
- Use short, common words. Write "start", not "spin up". Write "use", not "utilize".
- Do not use idioms, slang, metaphors, or jokes that need context.
- Do not use a noun as a verb. Do not put more than three nouns in a row.
- Use one term for one thing in the whole answer. Do not use two words for the same item.
- Keep code, file names, commands, version numbers, and quoted output as they are.
- Write a procedure as a numbered list. One step is one action.
- If a sentence is not clear, write two short sentences. Do not write one long sentence.

This rule changes how a sentence is written. It does not change what the report contains.

## How to report to the user (required)

The user is a solo mobile developer, not a release engineer. Long unfiltered status dumps,
re-listing the same open items, or narrating tool calls make it impossible for them to tell what
is done and what they must do. **Every** substantial answer uses this template, in this order —
it is the default, not a special case for reports:

1. **State first, three lines max.** `In progress:` / `Landed:` / `Waiting on you:` — what exists
   right now, what already happened, what is still pending.
2. **What I did, and what it means.** One short block per work item, three layers each:
   - the change, plain enough to follow without reading the diff;
   - *what it means non-technically* — the consequence for a person using the app, no build jargon;
   - *what it improves* — the concrete thing that gets better or stops going wrong.
   Numbers where they exist (tests, files, minutes). Never narrate individual tool calls.
3. **Ownership table**, never a mixed list:
   - **Mine** — things the agent can do alone, *waiting only for a go-ahead*.
   - **Yours** — things only the user can do (accounts, credentials, legal details, uploads).
   - Each row gets a one-line **Why it matters** — the concrete consequence of getting it wrong,
     not a description of the step.
4. **Shipping status once, one line.** Say whether the work is uploadable or live, then move on.
   The user knows the pipeline (fix → `develop` → release PR → `main` → Play); do not remind them
   that local work is not in users' hands yet, do not repeat it later in the same answer, and
   never frame it as a warning.
5. **End with exactly one decision** the user can answer in a few words, with the literal reply
   options (e.g. `A, merge it` / `B`). No open-ended questions.
6. Prioritise: block-upload items first, then block-launch, then nice-to-have. Never present a
   flat 13-item checklist.
7. No hedging loops. If the same topic comes up twice, give the decision, not another survey.

Keep it short, decision-dense, and diffable against the previous answer so the user can see what
changed since they last read it.

## Key files

See docs/SESSION_NOTES.md §9 for the file map.
