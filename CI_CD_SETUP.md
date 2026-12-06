# CI/CD Pipeline Setup - Random Recall

## Overview

This GitHub Actions workflow automates testing and building for Random Recall. **Currently, it does not push to the Play Store** — a `v*` tag produces a signed APK and AAB attached to a GitHub Release, and either one is uploaded by hand.

---

## What This Pipeline Does (NOW)

### ✅ On Every Push/PR:

1. **Code Analysis** 
   - Runs Dart analyzer (catches bugs & issues)
   - Checks code formatting (consistent style)
   - Checks en/id ARB parity — `tools/check_arb_parity.py` fails the build when
     `app_id.arb` is missing a key, drops a placeholder, or the two files carry
     different ICU arguments (a missing key otherwise degrades silently to
     English at runtime)
   - Status: ✓ ACTIVE

2. **Automated Testing**
   - Runs all unit & widget tests
   - Generates coverage reports
   - Prevents broken code from merging
   - Status: ✓ ACTIVE

3. **Build APK & AAB**
   - Builds debug APK (compile check, never published)
   - Builds release APK (GitHub distribution)
   - Builds App Bundle — the Play Store format — on `v*` tags
   - Status: ✓ ACTIVE (release artifacts are tag-only)

4. **Store Artifacts**
   - Saves the release APK and AAB in GitHub
   - You can download & test manually
   - 90-day retention
   - Status: ✓ ACTIVE

5. **Release Preflight** (tag builds gate; dry runs report)
   - Runs `tools/preflight.py` against the built AAB: versionCode unused, the
     three signing certificates + `serverClientId` present, every 64-bit `.so`
     aligned to 16 KB, store copy inside Play's limits
   - A failing check blocks `Create GitHub Release`, so a bad tag never becomes
     a download
   - Can also be run before a tag: manual dispatch, or the `preflight-dry-run`
     PR label — see "Running preflight without a tag" below
   - Status: ✓ ACTIVE

6. **Play Store Deployment**
   - **Status: DISABLED (not needed yet)**
   - Ready to activate when app launches
   - See "Future Setup" section below

---

## Code Quality Baseline (2026-08-06)

A full release-readiness audit was performed. Before this pass the analyzer reported **69 issues**; after it, **`flutter analyze` reports 0 issues** and the whole `lib/` tree passes `dart format --set-exit-if-changed`.

### What changed

1. **Analyzer is now strict in CI** — the workflow runs plain `flutter analyze` (warnings AND infos are fatal). A lint regression now blocks the merge instead of being silently ignored. This prevents the 69 issues from coming back.
   CI pins **Flutter 3.41.6** in all three jobs — the version this project is built and released with. It used to be `3.x`, which floats to the newest stable; Flutter 3.47 deprecated `package:flutter/material.dart` (replacement: `package:material_ui/material_ui.dart`), so the floating pin turned a green build red without a single line of project change. Bump the pin deliberately, together with a local upgrade.
2. **All deprecated API usage migrated** (Flutter 3.41.x): `withOpacity` → `withValues(alpha:)`, `RadioListTile.groupValue/onChanged` → `RadioGroup`, `TextFormField.value` → `initialValue`, RevenueCat `purchasePackage` → `purchase(PurchaseParams.package(...))`.
3. **Async context safety** — every `use_build_context_synchronously` finding fixed with `mounted` guards or capture-before-await (prevents crashes from using a disposed BuildContext after `await`).
4. **Dead code removed** — unused `_keyLastDate` constant and an unused import.
5. **Stray files deleted** — `android/app/auth_service.dart` and `android/app/login_screen.dart` (0-byte files accidentally placed outside `lib/`; they would be packaged into release builds).
6. **Release build guidance** — CI now builds the Play upload format on every `v*` tag (`flutter build appbundle --release`). It is deliberately **not** obfuscated: R8 minification + `proguard-rules.pro` are already active in `android/app/build.gradle.kts`, and `--obfuscate` without the Crashlytics symbol-upload step would make stack traces unreadable. If you add `--obfuscate --split-debug-info=build/debug-info` later, upload the symbols to Crashlytics in the same job.

### Test suite fixed (was: known test gap)

`test/core/streak/streak_service_test.dart` had 11 failing tests because the test environment never called `Firebase.initializeApp()` — `StreakService.startChallenge` touches the `AnalyticsService` singleton which requires a Firebase app. **Resolved 2026-08-06**: the test now installs minimal in-memory fakes for `FirebasePlatform` and `FirebaseAuthPlatform` (via `firebase_core_platform_interface` + `firebase_auth_platform_interface`, added as dev-only dependencies) so Firebase singletons resolve without native channels. Test suite is now **77/77 passing**.

### No in-app purchase layer

The subscription tier was removed: Random Recall is a single full version, every feature is unlocked for everyone, and ads are the only revenue stream. `purchases_flutter`, `SubscriptionService`, `SubscriptionScreen`, `UpgradeBottomSheet` and `PlanService` are gone, and no `--dart-define` is needed for release builds. Delete the old `REVENUECAT_API_KEY` GitHub secret when convenient — nothing reads it.

### Root/jailbreak detection (informational)

Added 2026-08-06 (plugin replaced 2026-11-25, see `docs/SESSION_NOTES.md` §16): `lib/core/services/root_detection_service.dart` detects rooted/jailbroken devices via `flutter_jailbreak_detection_plus`. The signal is (1) logged to Firebase Analytics (`device_root_status` event) for developer visibility and (2) shown to the user once via a dismissible dialog on first app open. Nothing is blocked. The original plugin (`flutter_jailbreak_detection` 1.10.0) was replaced by the maintained fork because its bundled RootBeer 0.1.0 shipped a `libtoolChecker.so` that Play rejected as not 16 KB aligned; the fork's RootBeer 0.1.1 is aligned. This removed the AGP-8 namespace shim from `android/build.gradle.kts` (the fork declares its own namespace); the per-plugin JVM-target shim stays for other old plugins.

### Security hardening (2026-08-06, v0.13.15)

- **FLAG_SECURE screenshot blocking** on quiz screens (Android only; native method channel in `MainActivity.kt`).
- **Anti-enumeration login** — unknown emails and wrong passwords show one generic error.
- **`allowBackup="false"`** — local data can't be pulled from Google Drive backups (cloud sync covers logged-in users).
- **Dead config/deps removed** — PostHog meta-data (SDK not used) and the unused `http` package.
- **Firestore rules: one rule per user tree** — deploy via `firebase deploy --only firestore:rules`. The `firestore` target in `firebase.json` points at `firestore.rules`. The 100 KB write cap was removed on 2026-12-06: the rules language has no document size property, and the check blocked every write (see `docs/SESSION_NOTES.md` §44b).

### Pre-release checklist
- ⬜ **`main` contains every fix being shipped** — merge the `release/X.Y.Z` PR into `main` first,
  tag that commit, and build the upload AAB from it. Nothing is uploaded from `develop` or a
  feature branch: the store build and the repository must be the same code.
- ✅ **Ads are enabled** (`kAdsEnabled = true`, v0.13.21+52).
- ⬜ **Real AdMob IDs**: fill in `appId`, `bannerAdUnitId` and `interstitialAdUnitId` in `lib/core/ads/ad_config.dart` — that is the only edit. The manifest `APPLICATION_ID` meta-data is now a `${admobAppId}` placeholder injected by `android/app/build.gradle.kts` from that file (debug builds always get Google's sample App ID), so do not hard-code it in `AndroidManifest.xml`. Publish a consent message in AdMob → Privacy & messaging at the same time, otherwise the UMP form (and the Settings → Ad privacy row) never appears.
- ✅ Deploy the updated `firestore.rules` — done 2026-08-06.

### CI test-APK signature (2026-08-06)

Every GitHub Actions runner generates a **random debug keystore**, so APKs from different runs used to have different signatures and could not be installed over each other ("App not installed" / error). Fixed by storing one shared debug keystore as the `DEBUG_KEYSTORE_BASE64` secret; the workflow decodes it to `~/.android/debug.keystore` before building, so all CI APKs are upgradeable. This only affects test builds — Play Store releases are signed with the release keystore (`release-keystore.jks`) and are unaffected.

### Google Sign-In on test builds (SHA-1 fingerprints)

`google_sign_in` 7.x uses Android's Credential Manager, which validates the requesting app by **package name + signing-cert SHA-1 fingerprint** against the Firebase project. If the fingerprint isn't registered, the flow silently returns `canceled` after the user picks an account. Register in Firebase Console → Project settings → Your apps → Android app → **Add fingerprint**:

| Fingerprint | For |
|---|---|
| `D8:3D:DF:7A:0C:69:B8:AC:46:C6:B2:5B:43:F1:E6:6B:56:BF:5C:91` | CI test APKs (shared debug keystore) |
| `A6:47:FF:68:C3:3F:36:3D:EC:6A:ED:76:C0:E9:94:89:DE:E0:64:E4` | Local debug builds (`flutter run`) |
| `D3:A4:D2:EE:B9:94:1B:35:05:61:64:9B:ED:90:53:2E:96:8E:A0:BD` | Release keystore (GitHub distribution APK, and the AAB before Play re-signs it) |
| `C7:4B:73:59:F7:50:65:5A:2E:07:09:9B:47:EC:88:5D:87:D9:65:19` | **Play Store installs** — Google Play App Signing, i.e. the certificate the app actually carries when installed from Play |
| ~~`04:0C:9B:9E:B7:71:0F:70:56:00:DA:02:D3:CA:BD:92:DF:1C:EA:BD`~~ | Superseded — listed on the same Console page but **not** the key the live build is signed with. Kept registered; it does nothing until Play rotates back to it (which it never will) |

Play re-signs every upload with its own app-signing certificate, so the release-keystore row above is
*not* what a Play-installed app presents: without the `C7:4B:…` row, sign-in from Play fails silently
while GitHub APKs keep working. That is exactly what happened in 0.14.4 (57) — the `04:0C:…` row was
added first and the Play build still failed until the `C7:4B:…` one was too (see
`docs/SESSION_NOTES.md` §18; `python3 tools/preflight.py` now checks all three). The matching
**SHA-256** `37:B5:…` belongs in Firebase **App Check → Play Integrity** (not in
`google-services.json` — that file only holds SHA-1 `certificate_hash` entries); without it release
App Check tokens are unverified.

`android/app/google-services.json` is **gitignored** and injected by CI from the
`GOOGLE_SERVICES_JSON` secret, so a new fingerprint needs both steps — otherwise the AAB that CI
attaches to a GitHub Release still ships the old certificate list:

```bash
gh secret set GOOGLE_SERVICES_JSON < <(base64 -w 0 android/app/google-services.json)
```

And because the certificate list is compiled into the APK, a fingerprint change only takes effect in a
build made *after* the new file is in place — bump `versionCode` and rebuild.

### GitHub distribution APK (release-signed) — 2026-08-07

**Why a debug APK breaks Google Sign-In for downloaders:** Credential Manager only
issues an ID token when the requesting app's signing-cert SHA-1 is registered in the
Firebase project for that package. Debug APKs are signed with whichever keystore
built them, so only builds from keystores you register can log in. Everyone else who
publishes APKs on GitHub publishes **release APKs signed with their release keystore**
(one stable fingerprint, registered once) — that's the workaround.

The GitHub Release now attaches a **release APK** (`RandomRecall-vX.Y.Z.apk`) signed
with the release keystore (fingerprint `D3:A4:...` above — already registered), so the
downloaded app passes Google Sign-In exactly like a Play Store build. The debug APK is
built for the compile check only and is **not** attached to releases — debug builds are
made locally for device testing (see `AGENTS.md`).

**Asset naming — fixed 2026-12-03.** The release job used to pass
`"app-release.apk#RandomRecall-$TAG_NAME.apk"`, which is `gh`'s *display label*
syntax, not a rename: the release page showed `RandomRecall-vX.Y.Z.apk` while the
downloaded file was still `app-release.apk` (and the AAB likewise). The job now renames
the files on disk (`mv`) before `gh release create`, so the asset name, the download
name and the name in this document agree. `--verify-tag` was added at the same time so
a release can never be created against a tag that does not exist.

**One-time secret setup** (the workflow fails the build if these are missing — a
debug-signed "release" APK would silently break login for downloaders):

```bash
base64 -i android/app/release-keystore.jks | gh secret set KEYSTORE_BASE64
gh secret set KEYSTORE_PROPERTIES < android/key.properties
```

Verify with `gh secret list`. The workflow decodes them to `android/key.properties` +
`android/app/release-keystore.jks`, then runs
`flutter build apk --release`
(no build-time secrets are required).

**Caveats:**
- The release APK cannot be installed over a debug install (different signature) — uninstall first.
- Release builds use R8 minification — verify once on a device before sharing (the release build was verified locally on 2026-08-07).
- When you later upload to Play Console, Play App Signing re-signs the app: register the **Play-generated** signing key's SHA-1 in Firebase Console for Google Sign-In on Play-installed builds.

Also note: the v7 plugin requires `serverClientId` passed to `GoogleSignIn.initialize()` — it no longer reads it from google-services.json. Handled in `AuthService._ensureGoogleInitialized()` (v0.13.17). Accounts that collide with an existing email/password account are resolved by a password prompt that **links** the Google credential (`AccountExistsException` flow, v0.13.17).

---

## Release Preflight in CI (2026-12-03)

`tools/preflight.py` was a checklist you had to remember before pushing a `v*` tag.
Every item it checks has already cost this project a release cycle: a reused
`versionCode` (Play's duplicate-upload error reads like a permissions problem), a
missing signing certificate in `google-services.json` (Google Sign-In silently does
nothing for downloaders), a native library without 16 KB `LOAD` alignment (Play blocks
the update from February 2027), and store copy past 80 / 4000 / 500 characters.

It now runs as its own `Release Preflight` job on tag builds, after the AAB exists, and
`Create GitHub Release` depends on it. A bad tag fails the workflow instead of shipping.

**The tag-hiding trick.** preflight compares `pubspec.yaml`'s `versionCode` with the
newest `v*` tag and complains if the tag for this version already exists — true by
definition on a tag build. The job therefore runs `git tag -d "$TAG_NAME"` in the
runner's checkout only, which makes it compare against the *previous* release while the
real tag stays untouched on GitHub. No network state is changed; `git fetch --tags
--force` before it keeps the comparison honest.

Local use is unchanged and still recommended before tagging:

```bash
python3 tools/preflight.py            # uses the newest local release bundle it can find
python3 tools/preflight.py --aab build/app/outputs/bundle/release/app-release.aab
```

### Running preflight without a tag (dry run)

The job never ran before its first real tag — it was the one part of the CI change with no
observable result. It now has two ways to run early, both of which build a release AAB and run
the same script:

**1. On a PR, with a label.** Add the label **`preflight-dry-run`** to the pull request
(PR → Labels → `preflight-dry-run`). The `build` job builds the release APK/AAB, `Release
Preflight` runs against the AAB, and the result appears on the PR's checks list. Re-running is a
push (any `synchronize` event) or Actions → the run → *Re-run all jobs*. Remove the label to go
back to the normal debug-only build.

**2. Manually, from the Actions tab.** Actions → **Flutter Build & Test** → *Run workflow* → pick
the branch (`develop` or `main`) → *Run workflow*. Same build, same dry-run preflight.
GitHub only shows that button for workflows that exist on the **default branch (`main`)**, so this
option becomes available once this workflow is on `main`; the label works immediately.

What a dry run changes: `tools/preflight.py --dry-run` reports the two checks that can only be
satisfied by a real release — **versionCode higher than the last tag** and **this version's tag
is not already taken** — as `INFO` instead of `FAIL`, and still fails on the certificates,
16 KB alignment and store-copy checks. The run's exit code is 0 unless a real problem is found.

What a dry run does **not** do: it does not create a tag, a GitHub Release, or any Play upload,
and its AAB is **debug-signed** because `KEYSTORE_PROPERTIES` / `KEYSTORE_BASE64` are injected on
tag builds only. That does not affect the checks — preflight inspects alignment and store copy,
never the signature — but never upload a dry-run AAB to Play.

### First real run of both paths (2026-12-04)

The gate had never executed. It has now run once through the label path, and the tag path was
exercised locally against a temporary tag that was deleted and never pushed.

**Through CI**, PR #66 labelled `preflight-dry-run`, run
[47297616651](https://github.com/agustiarfalahi94/random-recall/actions/runs/47297616651): Code
Analysis, Unit & Widget Tests, Build APK & AAB and Release Preflight all succeeded, `Create GitHub
Release` was skipped (not a tag) — exactly the shape the workflow should have. The preflight step
printed, verbatim:

```text
##[notice]Dry run — tag-only checks are reported as INFO.
Random Recall — release preflight (com.inkpebble.randomrecall · version 1.1.1+58 · dry run)
------------------------------------------------------------------------------

  PASS  versionCode 58 (from 1.1.1+58)
        last release tag v0.14.4 carries versionCode 57

  PASS  4 certificate hashes registered (3 required)
        all three live keys present (extra entries are harmless)
  PASS  serverClientId matches a web OAuth client in google-services.json
        737631418905-koc163grfi8… from lib/core/auth/auth_service.dart

  PASS  12 64-bit libraries in app-release.aab
        every LOAD segment is aligned to 16 KB

  PASS  Play character limits
        app name 29/30; short description 78/80; full description (English) 2232/4000; full description (Bahasa Indonesia) 2382/4000; 1.1.1 en-US 324/500; 1.1.1 id-ID 339/500

------------------------------------------------------------------------------
All 5 checks passed — safe to tag.
```

Two things this proved that the dry run is *for*: the AAB really is built and downloaded before the
job runs (`12 64-bit libraries in app-release.aab` — the release bundle, not the debug APK), and the
tag comparison is computed against `v0.14.4` (57), which is the previous release.

**The tag-only half, locally.** The dry run reports the version checks as INFO, so it never exercises
the `git tag -d` step that a real tag build runs. That was simulated on the same commit with a
throwaway local tag:

```sh
git tag -a v1.1.1 -m "local simulation, never pushed"
python3 tools/preflight.py        # tag present: the two checks FAIL, as designed
#   FAIL  versionCode 58 (from 1.1.1+58)
#         last release tag v1.1.1 carries versionCode 58 — bump the build number
#   FAIL  tag v1.1.1 already exists
#         re-tagging an existing version makes the release page ambiguous; cut a new version instead
git tag -d v1.1.1                 # what the workflow does on a tag build
python3 tools/preflight.py        # PASS: versionCode 58, previous release v0.14.4 (57)
```

So both branches of the comparison are verified: with the tag visible the gate fails the way it would
on a re-tag, and with it hidden it passes against the previous release. What remains unproven until
the first real tag is only the workflow's own `case "$GITHUB_REF"` branch selection and the runner's
`git fetch --tags --force` — neither involves a decision the local run makes differently.

`v1.1.1` was **not** created on GitHub by this exercise; the tag list is unchanged.

## Repo gates: claims and version (2026-12-04)

Two scripts sit beside `preflight.py` and cover the two things that kept costing a release cycle:
a promise in the store listing that the code no longer keeps, and a version that disagrees with
itself across four files.

### `tools/check_claims.py` — runs on every PR

`tools/claims.json` registers each user-facing promise (spaced repetition, active recall, works
offline, unlimited questions, ads-only) with the words that state it, the files that state it and the
files that prove it. The gate fails when:

- a claim has no `proven_by`, or a file it lists no longer exists (nobody owns the promise);
- `store/PLAY_STORE_LISTING.md`, `store/RELEASE_NOTES.md` or `README.md` contains a watched phrase
  from the `WATCH` list in the script that no registered claim covers (a sentence nobody maintains).

It warns — without failing — when a registered claim is no longer stated anywhere, because deleting
copy is not a bug but an orphaned registry entry still needs a decision. The `WATCH` list is
intentional: adding a new promise phrase means adding a registry entry, not editing the gate.

### `tools/bump_version.py` — run before a release PR

```sh
python3 tools/bump_version.py --patch           # dry run, prints a diff
python3 tools/bump_version.py --minor --apply   # writes it
```

The version is written in four places and only `pubspec.yaml` is machine-readable, so the others
drifted: `CLAUDE.md` was still claiming `v0.14.1+54` when this tool was added. `--apply` updates
`pubspec.yaml`, inserts the new `## [X.Y.Z] — date` heading under `[Unreleased]` in `CHANGELOG.md`,
and rewrites the `vX.Y.Z+N` token in `AGENTS.md` and `CLAUDE.md`. It refuses a build number that does
not rise (Play rejects it and preflight fails on it), and it prints every prose mention of the old
version in `docs/` and `store/` without touching them — those sentences are history.

After a bump, `python3 tools/preflight.py --dry-run` still has to pass: the versionCode comparison is
what ties the tool to the tag.

### `tools/device_reset.sh` — device hygiene

`adb shell am force-stop com.inkpebble.randomrecall` on every attached device (or one, by serial),
verified with `pidof`. This is the last command of any task that installed, launched or poked at a
device: a phone left with the app in the foreground keeps screen, sensors and ads alive and heats up
overnight.

## Current Workflow Branches

```
develop branch (development) 
  ↓ Push code
  ↓ GitHub Actions runs
  ↓ Tests pass? → Build APK
  ↓ Tests fail? → Stop, notify you

main branch (future production)
  ↓ Same as above
  ↓ When you go live: automatic Play Store upload
```

---

## How to Use RIGHT NOW

### 1. Commit & Push This File

```bash
git add .github/workflows/flutter-build.yml
git add CI_CD_SETUP.md
git commit -m "ci: Add GitHub Actions CI/CD pipeline

- Automated code analysis on every push
- Automated testing before merge
- Build APK/AAB artifacts
- Ready for Play Store deployment when app launches"
git push origin feature/add-bahasa-indonesia-language
```

### 2. Watch the Pipeline Run

- Go to: `https://github.com/agustiarfalahi94/random-recall/actions`
- You'll see your workflow running
- Check status on your PRs (green checkmark = passed)

### 3. Download Built APKs (For Testing)

After successful build:
- Go to Actions tab
- Click the workflow run
- Scroll down to "Artifacts"
- Download `random-recall-release.apk` to test on your phone

---

## Benefits You Get RIGHT NOW

| Benefit | What It Does |
|---------|------------|
| **Catch bugs early** | Tests run automatically, find issues before merge |
| **Code quality** | Analyzer catches problems you might miss |
| **Consistent builds** | Every build is identical, no "works on my machine" |
| **Testing proof** | Shows tests pass on every commit (for CV!) |
| **Build artifacts** | Download APK to test before manual Play Store upload |

---

## Play Store deployment — the honest version

Google Play has **no "pull from GitHub"** option. Nothing in the Play Console watches a repo,
branch, Release or tag. An upload happens only when something *pushes* an `.aab` at it: a human
in the Console, or the Play Developer API. So the convenient version of the idea — "CI builds it,
Play takes it from there" — needs one extra piece: CI must do the pushing, with a service account.

| Option | What it means | Verdict |
|---|---|---|
| **A. Tag → GitHub Release → manual upload** | CI builds the signed AAB on a `v*` tag and attaches it to the Release; you drag it into the Console | **What is set up now.** No secrets, no moving parts |
| **B. Tag → CI pushes to the internal track** | Same build, uploaded by `r0adkll/upload-google-play`; you promote it in the Console | Recommended once the app exists in Play |
| **C. Merge to main → auto-production** | A merge publishes with no human gate | Not recommended — a review rejection cannot be undone by a revert |

Two hard rules that shape all of it:

1. **Play accepts AAB only.** No APK on any track (APK upload was shut down for new apps).
   The `app-release.apk` on a Release exists for testers, not for Play.
2. **Every upload needs a higher `versionCode`.** Uploading `0.14.2+55` twice is rejected even
   when the bytes are identical. Bump `version` in `pubspec.yaml` for every upload.

### Test track first — the rule (2026-12-05)

The upload order is fixed, for every release:

1. Merge the release PR into `main` and tag that commit (the build must be made *from* `main`, so
   there is no moment where the store file and the branch disagree).
2. Build the AAB from the tag, or take the one CI attached to the GitHub Release.
3. Upload it to the **Internal testing** track, not production.
4. Install that exact build from Play on a device and check it once: it installs, it opens, sign-in
   works, and one reminder fires.
5. Promote the same release to production.

Nothing reaches production having been tried for the first time in production. Internal testing also
keeps a bad build cheap to withdraw — it has its own tester list and never shows in the public
listing.

### Preflight before tagging (2026-12-01)

CI proves the code compiles and the tests pass; it does not prove the *artifact* is uploadable. One
local command covers the rest, and it must run after the release build and before `git tag`:

```bash
flutter build appbundle --release
python3 tools/preflight.py
```

It fails on a `versionCode` that is not higher than the last tag's, a `google-services.json` missing
one of the three live signing certificates (or the `serverClientId` web client), a 64-bit `.so` in the
bundle that is not 16 KB aligned, and store copy over Play's character limits. Exit code 1 with the
failing row; do not tag past it. See `docs/SESSION_NOTES.md` §19.

### Enabling option B (push to the internal track)

1. Play Console → Settings → **API access** → link a Google Cloud project.
2. Create a **service account**, then invite it in Play Console → **Users and permissions**
   with *Release to testing tracks*. A service account without a Play permission uploads
   nothing and fails with a confusing 401.
3. Create a JSON key for it and add it as the repo secret `PLAY_STORE_CREDENTIALS`.
4. The app must already exist in Play from **one manual upload** — the API cannot create the
   first release.
5. Uncomment the upload step at the bottom of the `build` job in
   `.github/workflows/flutter-build.yml`, set `track: internal`, `status: completed`, and keep
   production as a manual promotion in the Console.
6. Add Play App Signing's SHA-1 (Play Console → App integrity) to Firebase, or Google Sign-In
   breaks for everyone who installed from Play.

---

## Workflow Decision Tree

```
You push code to GitHub
    ↓
GitHub Actions starts automatically
    ↓
┌─────────────────────────────────┐
│ Step 1: Code Analysis           │
│ • Run dart analyzer             │
│ • Check code formatting         │
└──────────┬──────────────────────┘
           ↓
    Analysis passes?
    ↙           ↘
  NO           YES
   │             │
   ▼             ▼
STOP      ┌─────────────────┐
NOTIFY    │ Step 2: Testing │
YOU       │ • Run unit tests│
          │ • Run widget    │
          │   tests         │
          └────────┬────────┘
                   ↓
           Tests pass?
           ↙        ↘
         NO        YES
          │          │
          ▼          ▼
       STOP      ┌──────────────────┐
       NOTIFY    │ Step 3: Build    │
       YOU       │ • Build APK      │
                 │ • Build AAB      │
                 │ • Store artifacts│
                 └────────┬─────────┘
                          ↓
                   Build successful?
                   ↙          ↘
                 NO           YES
                  │             │
                  ▼             ▼
              STOP          ✅ SUCCESS
              NOTIFY        Ready for testing
              YOU           (future: auto-upload)
```

---

## For Your CV

You can now say:

```
CI/CD & Automation:
• GitHub Actions for automated Flutter build pipeline
• Continuous code analysis (Dart analyzer, format checker)
• Automated testing on every commit (unit & widget tests)
• Build APK/AAB artifacts for testing & deployment
• Staged rollout workflow (develop → staging → production)
• Ready for Play Store automated deployment
```

This is **legitimate, professional, and real**.

---

## Common Questions

### Q: Will this deploy to Play Store now?
**A:** No. A `v*` tag builds and attaches the signed APK and AAB to a GitHub Release; you upload the
AAB yourself. Pushing to Play needs the service-account step above.

### Q: What if tests fail?
**A:** Pipeline stops, notifies you, blocks the merge. You fix it locally, push again.

### Q: Can I download the APK to test?
**A:** Yes — from the GitHub Release of the tag (release-signed, so Google Sign-In works), or from
Actions → Artifacts on that run.

### Q: What if someone merges broken code?
**A:** They can't. Tests must pass before merge (if you set branch protection).

### Q: How do I set up branch protection?
**A:** Already done: repository rulesets protect both `develop` and `main`, so every change lands
through a PR and the checks must pass. Direct pushes are rejected.

---

## Next Steps

1. ✅ Commit this workflow file
2. ✅ Push to GitHub
3. ✅ Watch it run on your PRs
4. ✅ When ready for Play Store: uncomment deployment section + add credentials
5. ✅ Automatic updates to users!

---

## Resources

- [GitHub Actions Documentation](https://docs.github.com/en/actions)
- [Flutter Actions](https://github.com/subosito/flutter-action)
- [Play Store Upload Action](https://github.com/r0adkll/upload-google-play)
- [Google Play Console](https://play.google.com/console)
