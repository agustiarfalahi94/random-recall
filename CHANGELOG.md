# Changelog

All notable changes to Random Recall are documented here.
Format: **Added** · **Fixed** · **Changed** · **Removed** · **Improved**

---

## [Unreleased]

### Fixed
- **Sign-up and sign-in accept a plus address.** Both email fields checked the address with `^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$`, which has no `+`, so `name+tag@host` was refused before it reached Firebase. A plus address is a normal address, and it is the shape many people use to keep one mailbox apart for one app. The pattern now allows `+`, and the runs on 2026-12-06 found it: the account-deletion test could not create its test account with the app at all.
- **Cloud backup writes again: one wrong property in `firestore.rules` blocked every save.** The rule added on 2026-08-06 capped a write with `request.resource.size < 100000`. Firestore has no `size` property in the rules language — Cloud Storage has one — so the check raised an error, and Firestore treats an error as a deny. Every create and update under `users/{uid}` failed from that day, and deletes passed only because `request.resource == null` short-circuits first. The app hid the result, so backup has failed silently for every signed-in user since that build. The condition is removed: Firestore rejects a document above 1 MiB by itself. Deployed to `cloud.firestore` on 2026-12-06, and a full save, read back and account deletion then passed on a test account.

### Added
- **`app-ads.txt` is served, so AdMob can verify the website.** AdMob reads a seller file from the developer website named in the Play listing. `site/app-ads.txt` now answers at the domain root with publisher `pub-5748487724665031`. Without it AdMob keeps the app on "Requires review", and a buyer has less reason to pay for an inventory it cannot verify.
- **Account deletion now works on the website, without the app.** The public delete page told the reader to open the app, or to wait up to 30 days for an email reply. It now signs the reader in with Google or with email and password, deletes every stored question, topic, practice record and profile field, deletes the sign-in account itself, and signs out. It runs on the visitor's own session and the existing Firestore rules, so it needs no server and no paid Firebase plan. The page still works as a plain email request while the form is switched off.
- **`store/DEPLOYMENT_RUNBOOK.md` — one fixed path from a merged release to a live app.** The runbook lists the permissions Tama must grant, the one-time store settings and App content rows, the five files to send for each release, the upload steps to Internal testing, the five device checks, the promotion step, and a table of failures with their fix. Every step that needs a permission the owner does not hold is written as a request to Tama, so no release stalls on a screen the owner cannot open.
- **`store/TAMA-HANDOFF.md` — the same path as one message for the Play Console owner.** The runbook is written for the owner who holds this repository. Tama holds the console permissions, and he needs a message he can read on its own: the two requests open today (three permissions, the App content rows), the five files of a release, and the ten upload and promotion steps. It goes out in Indonesian first, with an English copy for the record.

## [1.2.2] — 2026-12-05

> 1.2.1 was tagged and attached to a GitHub Release but never uploaded to Play, so this build is the
> one that actually carries its changes to users as well.

### Added
- **A full-screen ad after an answer, now that a real AdMob unit exists.** `interstitialAdUnitId` was the placeholder `ca-app-pub-REPLACE/REPLACE`, and `AdService` deliberately skipped the whole path while it stayed that way: it never requested a full-screen ad, so the `ad_funnel` telemetry recorded `blocked / no_ad_unit` on every attempt and only banners could earn. With the production unit in place the existing path runs unchanged — one preload at startup and one after each dismissal, a show attempt after an organic answer on the question screens — and the caps already inside `AdService` (the daily count and the minimum gap between two ads) still decide whether it appears at all. Answers opened from a reminder notification keep skipping it on purpose.
## [1.2.1] — 2026-12-05

### Added
- **`tools/bump_version.py` — one command, every place the version lives.** `version: X.Y.Z+N` in `pubspec.yaml`, the new `## [X.Y.Z] — date` heading in `CHANGELOG.md`, and the `vX.Y.Z+N` token in `AGENTS.md` / `CLAUDE.md` are four separate edits that must agree before a tag; only the first is machine-readable, so preflight can catch a mismatch only after the others have already drifted. The tool computes the next version (`--major` / `--minor` / `--patch` / `--version`, build number +1 unless stated), dry-runs by default, refuses a build number that does not rise, and afterwards lists every *prose* mention of the old version in `docs/` and `store/` — reported, never rewritten, because those sentences describe history. Its first run found `CLAUDE.md` still claiming `v0.14.1+54`.
- **`tools/check_claims.py` — a gate for the promises in store copy.** Store copy drifts behind the code: the 1.1.1 pass had to rewrite three sentences in the release notes that described fixes the changelog did not contain. `tools/claims.json` now registers each user-facing promise (spaced repetition, active recall, works offline, unlimited questions, ads-only) with the words that state it and the files that prove it. The check fails when a claim has no `proven_by`, when a listed file is gone, or when `store/` copy or `README.md` uses a watched phrase that no claim owns; it warns when a claim is registered but no copy states it any more. Run in CI next to the ARB parity check.
- **`tools/device_reset.sh` — the app-stop rule as one command.** Force-stops the app on every attached device (or one, by serial) and verifies with `pidof` that it is gone, so the overnight-drain rule in `AGENTS.md` no longer depends on remembering the command.
- **The ad funnel is measured from our side, not only inside AdMob.** `ad_funnel` records one event per step — `requested` → `filled` → `shown` — with `placement` (`banner` / `interstitial`), a `latency_ms` fill time, and the coarse `oem_family` the reminder events already carry. The two ways the funnel stops early are named separately because they are different problems: `blocked` (we never asked — `no_consent`, or the interstitial unit is still a placeholder) and `failed` (we asked and were refused, labelled `no_fill` / `network` / `internal` / `invalid_request`, never with an error message). AdMob's own report cannot distinguish those, so a revenue drop was previously unattributable.

- **A "Reminder reliability" screen that says why reminders are late or missing on HyperOS, ColorOS and Funtouch.** Settings → Reminder reliability shows the three OS switches that can stop a reminder without any error — notifications blocked, exact alarms not allowed, battery optimisation still on — and opens the matching system page for each one that is off. It re-checks every time the user comes back from those settings, so the row flips to "Allowed" as soon as the fix lands.
- **OEM-specific steps, in English and Indonesian.** The phone's manufacturer/brand picks the guidance: Xiaomi/Redmi/POCO get Autostart + "No restrictions" + lock-in-Recents, OPPO/realme/OnePlus get auto-launch + background activity + lock, vivo/iQOO get iManager autostart + background power manager + lock, and everything else gets the stock-Android advice. The autostart button deep-links into the vendor's own screen and falls back to the app-info page when the OS renamed it (they do).
- **A test reminder button on the same screen** fires a notification immediately and reports the failure inline if the app is not allowed to post one, so a user can confirm the fix without waiting for the next scheduled slot.
### Changed
- **Every question now has its own review interval, so the reminders bring back what is due.** A card's due date is not a new column — it is derived from the answer history already on the device. Each run of correct answers in a row picks a step on a ladder (1, 3, 7, 16, 35, 75 days) and that step is added to the last time the card was answered; a wrong answer drops the card back to one day, and a card never answered is due immediately. The daily draw now takes due cards first and only then tops the day up with cards that are not due yet, so the window and the daily count the user picked are unchanged while what comes back is what is about to be forgotten. Because the interval lives in `score_records` rather than on the question, nothing migrates: the schema stays at v5, the Firestore document is unchanged, undo moves a card back down the ladder by deleting the answer it counted, and a restore on a new phone reproduces the same due dates from the backup. The recency weighting from `draw_weighting.dart` now decides *which* due card is picked instead of being the whole rule.
- **A card can no longer be scheduled past its turn.** The 1 · 3 · 7 · 16 · 35 · 75-day ladder is now capped at one full pass through the collection — the number of cards divided by the daily count — so 50 cards at 3 a day caps every step at 16 days, 10 cards at 3 a day at 3 days, and 5 cards at 3 a day at 1 day. The ladder alone optimised for the size of an answer streak rather than the size of the deck: a mastered 50-card deck put every card on a 75-day step while one pass took 16 days, so no card was ever due when its turn came, every slot was filled by the top-up draw, and the spaced schedule did nothing at all. The cap only ever shortens a step, so a card can come back earlier than its own rung but never later, and the window and daily count the user picked are still untouched. A small collection is now honestly unspaced instead of falsely spaced.
- **The reminder plan re-reads every card's due date for the day it is filling, not once when the app builds it.** The week's schedule was drawn against the moment of scheduling, so a card that came due on Wednesday had been judged "not due" on every day of the plan: it fell out of the due-first group and the recency weight — which rates a freshly answered card lowest — pushed it behind the cards it had just overtaken. Each day's draw now uses that day as its reference, so the due group grows through the week and a card leads its own day. A card can be counted due up to one reminder window early, never late, which is the safe direction.
- **Reminders now lean toward the cards you get wrong.** The draw was uniform: any question not used this week was equally likely, so a card answered correctly five minutes ago competed on equal terms with one you had just missed. The pick now weights each question from the practice history already in the database — answered wrong last time is highest, never answered is equally high, and a correct answer fades in influence as it ages (a day, three days, a week, three weeks). A question with five or more answers at 80%+ correct is damped further. The weighting only decides *inside* the pool the existing rules already choose (unused this week, never twice in a day), and an empty history for every card consumes exactly the same random draw as before, so a new user's schedule is unchanged. No schema change, no sync change: `score_records` already held the answers.

### Fixed
- **`tools/preflight.py` inspects the bundle that actually ships.** With both artifacts on disk the gate picked the *last* candidate — the APK — so a release APK left over from an earlier build was alignment-checked while the freshly built AAB was never opened. It now takes the first candidate, the AAB, which is the Play upload artifact and the only thing CI has on a tag build.
- **A Fix button that cannot open a settings page now says so.** The reminder reliability screen's two system-settings buttons swallowed the failure, so on a ROM that renamed or removed the intent the row stayed red with no explanation and nothing to try. Both now show the same "could not open settings" message the autostart fallback uses.

### Removed
- **Phone sign-in is gone, and with it the profile phone controls.** Firebase has required a Cloud Billing account to send SMS since September 2024, and this project has none, so every phone sign-in ended at `BILLING_NOT_ENABLED`: a button whose only outcome was a failure. Removed: the login button, `PhoneAuthScreen`, the four `AuthService` phone methods (`verifyPhoneNumber`, `signInWithPhone`, `linkPhoneNumber`, `changePhoneNumber`), the profile phone field with its link/change actions, the recovery-email nudge only phone-only users ever saw, the phone re-authentication branch in account deletion, `OptionalEmailPromptScreen` (reachable only from that flow), 34 message keys per locale, and the phone number row in Data safety. `AuthService.isVerified` keeps its `hasPhone` input and `_ensureUserDocument` keeps writing `phone_number` when a user object already carries one: both read existing accounts, cost nothing, and removing them would have been a data-shape change for no benefit. A phone-only account can no longer sign in, so the Firebase Authentication user list has to be checked for phone-provider accounts before this ships.

## [1.1.1] — 2026-12-03
### Added
- **Reminder delivery telemetry — the missing half of the retention loop.** Reminders are how the app brings people back, but the only signal was `notification_tapped`, which says nothing about whether the reminder *arrived*. Three Analytics events now describe the pipeline end to end, each carrying a coarse `oem_family` (`xiaomi`, `samsung`, `oppo`, …) so a drop can be attributed to a vendor's battery manager rather than guessed at:
  - `reminder_scheduled` — one per slot queued, with `scheduled_at`, `scheduled_hour_of_day`, `scheduled_day_of_week`, `minutes_from_now`, `slot_index` and `exact_scheduling` (whether the OS accepted an exact alarm or fell back to inexact).
  - `reminder_shown` — reported on the next launch for slots whose time has passed, with `scheduled_at`, `delay_seconds` and `still_in_tray`. Android has no delivery callback, so this is an observation: the delay is an upper bound, and a missing tray entry (MIUI/HyperOS) is reported as `still_in_tray: 0` rather than being treated as a failure.
  - `notification_tapped` now records `oem_family`, `question_id` and `delay_seconds` (scheduled → tap), and is logged once, where the tap actually arrives. It used to be logged by the answer screen, which miscounted reminders from builds or reschedules with no mirror entry.
- `question_answered` carries `oem_family`, so answers that came from a notification can be compared across vendors.
- **`tools/preflight.py` — one gate to run before a `v*` tag.** It fails on the four things that each cost a release cycle already: a `versionCode` that is not higher than the last tag's `pubspec.yaml`, a `google-services.json` missing any of the three live signing certificates or the `serverClientId` web client v7 sign-in needs, a 64-bit `.so` in the built bundle whose `LOAD` segments are not 16 KB aligned, and store copy over Play's 80 / 4000 / 500-character limits. The store text is read out of `store/`, so it validates the exact strings that get pasted into the Console.
- **Sign-in failures are reported instead of only printed.** A non-cancel `GoogleSignInException`, a missing ID token and any `FirebaseAuthException` from the Google path now fire a `sign_in_failed` Analytics event with a `reason` (`google_sign_in.networkError`, `firebase_auth.internal-error`, …) and a non-fatal Crashlytics record grouped by that reason. Cancellations fire `sign_in_canceled` — Analytics only, no Crashlytics, because a cancellation is not an error.
- **`tools/check_arb_parity.py`, run on every PR.** A key that exists in `app_en.arb` but not `app_id.arb` does not break `flutter gen-l10n` — the app just shows English to Indonesian users, which is invisible until someone reports it. The check fails CI when the two files disagree on message keys, on `{placeholders}` (including ICU plural arguments), or when a string is empty or still says TODO. It reads the ARB files directly, so it catches the problem before generation hides it.
- **Determinism tests for the notification scheduler** (`test/core/notifications/notification_scheduler_determinism_test.dart`, 16 tests): spring-forward and fall-back days in `America/New_York`, a timezone switch that must re-anchor the window instead of reusing stale wall times, hour-window edges (degenerate, exact boundaries, overnight), and the inexact fallback (mode selection plus the two-minute registration buffer). Both bugs above fail these tests on the pre-fix code: the 1→4 window yields `04:14`, and the 9→9 window yields slots.

### Changed
- **The schedule mirror now records when a reminder was reported.** Delivered entries get a `shown_at` stamp so the startup pass cannot log the same reminder twice, and a tapped reminder is stamped immediately instead of also being counted as shown later. Delivery reporting is capped at 25 events per launch so a backlog cannot flood Analytics on cold start.
- `CI_CD_SETUP.md` documents the preflight job, the localisation gate, and the tag-hiding trick that lets preflight compare against the previous release on a tag build.
- **`Release Preflight` can now be exercised without cutting a tag.** It was tag-only, so no run had ever executed it. The workflow also accepts a manual dispatch and the `preflight-dry-run` PR label; both build the release AAB (debug-signed — the signing secrets stay tag-only) and run `tools/preflight.py --dry-run`, which reports the two tag-dependent checks (versionCode bump, re-tag) as INFO while certificates, 16 KB alignment and store copy still fail exactly as on a release. Trigger steps are in `CI_CD_SETUP.md`.

### Fixed
- **The ad banner no longer sits on top of the settings sheet's Sign out row.** The settings menu is a modal bottom sheet, and a modal sheet only strips the *top* padding from `MediaQuery` — so its content ran to the bottom edge of the screen while the persistent banner (drawn above the whole app) covered the last ~50 dp, which is exactly where Sign out sits. The sheet now consumes the same bottom padding every other page does, so the banner gets its own strip below the content.
- **GitHub Release assets were never actually renamed.** The release job passed `"app-release.apk#RandomRecall-$TAG_NAME.apk"`, but `#` is `gh`'s *display label* syntax: the page showed the friendly name while the file downloaded as `app-release.apk`. The job now renames the files before attaching them, so asset name and download name are `RandomRecall-vX.Y.Z.apk` / `.aab`, and `--verify-tag` stops a release being created against a missing tag.
- **`tools/preflight.py` now gates tags in CI.** Version code, signing certificates + `serverClientId`, 16 KB native-library alignment and store-copy limits were a manual pre-tag checklist; they now run as a `Release Preflight` job that `Create GitHub Release` depends on, so a bad tag fails the workflow instead of the Play upload.
- **A schedule built within an hour of midnight on the day before a clock change no longer skips or repeats a day.** Target days were stepped with `now.add(Duration(days: n))`, which adds real time: on the eve of spring-forward that landed on the day *after* the transition, so the transition day got no reminders at all; on the eve of fall-back it landed back on the same date, so one day was scheduled twice and the last day of the week was dropped. Each target day is now stepped on the calendar and rebuilt from local midnight, so the schedule always covers today plus the next seven days. Two new tests pin both directions (`calendar days across a DST change`).
- **Reminders no longer land outside the hours you chose on the two daylight-saving days of the year.** On a spring-forward day the scheduler spaced slots across the wall-clock length of the window (a 1→4 window counted as three hours) while only two actually exist, so the jitter correction could not pull the last slot back inside it — a 1→4 window produced an 04:14 reminder. The window is now measured in real minutes from its own start and end instants, and any slot that still falls outside `[start, end)` is dropped instead of scheduled. On the fall-back day the extra hour is included, so the repeated 01:xx wall clocks stay distinct alarms rather than colliding on one instant.
- **A window with no length no longer schedules a reminder a minute before it opens.** `startHour == endHour` (already rejected in the schedule screen, but reachable from stale preferences) spaced zero minutes and jittered the single slot backwards — 08:59 for a 9→9 window. It now schedules nothing for that day.
- **The inexact-alarm fallback is one tested decision instead of an inline ternary.** The OS alarm mode comes from `chooseScheduleMode()`, and the "is this slot still worth registering" rule from `isSlotStillSchedulable()`, both in `lib/core/notifications/schedule_mode.dart` — pure functions, assertable without a platform channel.

### Note
- **A Play signing-key rotation looks like a cancellation, not an error.** Credential Manager refuses an unregistered certificate and `google_sign_in` reports `canceled` (docs/SESSION_NOTES.md §18), so the code path that ignores cancellations would also hide the next rotation. That is why the cancellation is counted: the signal is `sign_in_canceled` climbing while `login` (method `google`) stays flat.

## [0.14.4] — 2026-11-25

### Fixed
- **Sign-in from Play was fixed at the source of truth: the Firebase project had no certificate for Google's app-signing key.** `android/app/google-services.json` carried only the upload-key (`d3a4d2ee…`) and debug (`a647ff68…`) certificates, while Google Play re-signs every upload with its own app-signing certificate (`04:0C:9B:9E:…:BD`). Credential Manager checks the calling app's signature against the Android OAuth clients registered in the project, so with only two certificates registered, `google_sign_in` returned `canceled` silently for everyone who installed from the store. The Play SHA-1 is now registered (and the matching SHA-256 in Firebase App Check → Play Integrity); the regenerated file is installed locally and re-injected into CI's `GOOGLE_SERVICES_JSON` secret.

### Changed
- **Version 0.14.4 (57)** — 56 was built and smoke-tested but never uploaded; 57 is the same code built against the refreshed `google-services.json`, so the local file, the CI secret and the console agree.

### Note
- The app-signing certificate list is **not** compiled into the APK: the bundle only packages `google_app_id` and `default_web_client_id` from that file, and Credential Manager validates the caller against the fingerprints registered in the Firebase project. The console step is therefore the fix; the JSON refresh keeps local and CI builds consistent with it.
- **The fingerprint that actually fixed the live build was Play's newer app-signing key.** `04:0C:9B:9E:…:BD`, read off the Play Console's app-signing page earlier, is not the certificate the live install validates against: the store build is signed with `C7:4B:73:59:F7:50:65:5A:2E:07:09:9B:47:EC:88:5D:87:D9:65:19` (SHA-256 `37:B5:…`). With that SHA-1 added in Firebase (and the SHA-256 in App Check → Play Integrity), Google Sign-In works on the already-published 0.14.4 (57) build — verified on the Xiaomi 12T with no new upload. A Console page can list more than one signing certificate; register all of them.

### Docs & store
- **Store copy rewritten around how people actually search.** Short description is now 78 characters with the study keywords (flashcards, spaced repetition, active recall, daily quiz) instead of the abstract "recall drills" line; both full descriptions keep the existing voice and the "Honest About the Model" section but name the methods and the use cases earlier.
- **"What's new" for 0.14.4 (57) is user-facing.** The previous block described 16 KB memory pages; it now leads with the Google sign-in fix, the smaller download and Android compatibility, and stays under Play's 500-character limit in both languages.
- **`store/TAMA-MESSAGE-0.14.4.md`** holds the paste-ready message for the Play Console owner: the three text blocks plus the "Manage store presence" access request, generated from `store/PLAY_STORE_LISTING.md` and `store/RELEASE_NOTES.md` so the two cannot drift.

---

## [0.14.3] — 2026-11-25

### Fixed
- **16 KB page-size crash risk removed.** Play flagged `base/lib/arm64-v8a/libtoolChecker.so` (and the x86_64 copy) as built against an NDK that is not 16 KB aligned — the kind of native library that crashes on 16 KB-page devices, and that Play blocks updates for from February 2027. The library came from RootBeer 0.1.0, bundled by `flutter_jailbreak_detection` 1.10.0 (unmaintained since 2023). The app now uses the maintained fork `flutter_jailbreak_detection_plus` 1.10.8, which carries RootBeer 0.1.1; every 64-bit `.so` in the bundle is 16 KB aligned (`LOAD` align `0x4000`+). The old plugin's AGP-8 namespace shim in `android/build.gradle.kts` is gone with it.
- **DEX obfuscation raised out of Play's warning band.** `proguard-rules.pro` blanket-kept `com.google.firebase.**` and `com.google.android.gms.**`, which left those AARs entirely unrenamed and put Play's obfuscation metric at 18% (below the 25% threshold, "fix by Feb 2027"). Both AARs ship their own consumer ProGuard rules, so the keeps were redundant and are removed. Measured on the built bundles: DEX 15.72 MB → 10.93 MB.

### Changed
- **Version 0.14.3 (56)** — a new `versionCode` is required because 55 is already on Play.

---

## [0.14.2] — 2026-11-18

### Fixed
- **The banner never asked for its first ad.** `AdBannerWidget` only mounts once an ad is already loaded, so requesting the banner from inside it deadlocked: nothing ever triggered the first request (`canRequestAds=true` with no `banner loaded` line). `_AdBannerWrapper` in `main.dart` is now a `StatefulWidget` that requests the banner in `didChangeDependencies`, where `MediaQuery.sizeOf(context).width` is available for the adaptive size, and re-requests it on rotation.

### Added
- **Production AdMob IDs wired in.** `ad_config.dart` now carries the real Android App ID (`ca-app-pub-5748487724665031~8799782807`) and banner unit (`…/2809264532`); Gradle injects the App ID into the manifest for release/profile builds while debug keeps Google's sample App ID, so a plain release build serves real ads with no further edits.
- **Anchored adaptive banner.** The banner now requests `AdSize.getLargeAnchoredAdaptiveBannerAdSize(screenWidth)` (falling back to the standard 320×50 banner if the platform can't size it), so it fills the width instead of being letterboxed on tall phones. The width comes from `MediaQuery.sizeOf` inside `AdBannerWidget.didChangeDependencies`, guarded to run once per mount.
- `ACCESS_NETWORK_STATE` is now declared explicitly in the manifest (the ads SDK uses it to pick ads for the current connection).

### Changed
- **Profile builds use the production units too** — `resolved*AdUnitId` keys off `kDebugMode` rather than `kReleaseMode`, so only debug builds get Google's sample IDs.
- **Banner failures are reported as non-fatal Crashlytics events** with the full `code`/`domain`/`message`, in addition to the logcat line, and the retry keeps its exponential backoff.
- **Interstitials are skipped while the unit ID is still a placeholder** (`AdMobConfig.hasRealInterstitial`) instead of firing requests that can only fail.

### CI, docs & store listing
- **The release AAB is now published on GitHub Releases**, next to the APK. It was an artifact only, so the one file the Play Console accepts could only be fetched from a workflow run that expires after 90 days; the `release` job now downloads both and attaches `RandomRecall-vX.Y.Z.aab`.
- **The Play Store listing lives in `store/`**: `PLAY_STORE_LISTING.md` (name, short/long description in EN and ID, store settings, Data Safety draft, asset inventory), `RELEASE_NOTES.md` (the 500-character "What's new" blocks), `assets/` (512px icon, 1024×500 feature graphic in EN and ID, five 1080×1920 framed screenshots in English **and Bahasa Indonesia**) and `raw/` (the untouched device captures: 1220×2712 from the 12T, 1200×2670 from the 15 for the Indonesian set).
- **Store graphics are generated, not hand-drawn**: `tools/make_store_graphics.py` builds the feature graphics and icon from `assets/icon/app_icon.png`, and `tools/make_store_screenshots.py` frames the raw captures onto a 1080×1920 canvas, per locale (`python3 tools/make_store_screenshots.py id` regenerates just the Indonesian set). A raw 20:9 phone capture breaks Play's "long side at most twice the short side" rule, which is why the framing exists.
- **`AGENTS.md` now requires two things per task**: the app is force-stopped on any test device before the turn ends (a left-running app heats the phone and drains the battery), and no change goes unwritten — `CHANGELOG.md`, `docs/SESSION_NOTES.md`, `README.md`, `CI_CD_SETUP.md`, the version lines and `store/` move in the same commit as the code.
- **`CI_CD_SETUP.md` reflects how Play uploads actually work** — no "Play pulls from GitHub" option exists, only AAB uploads are accepted, and every upload needs a higher `versionCode`.
- **The privacy policy exists and is public.** `docs/privacy/` now holds a bilingual (English + Bahasa Indonesia) policy and a separate account-deletion page, served by GitHub Pages at `https://agustiarfalahi94.github.io/random-recall/privacy/`. Both are written against what the app actually does: local-first storage, an optional Firebase account, AdMob advertising with Google's consent form, and Analytics/Crashlytics that never receive question text. This was the missing URL blocking the AdMob consent message and the Play listing.

## [0.14.1] — 2026-11-14

### Changed
- **Debug builds now serve ads without a `--dart-define`.** `AdMobConfig.debugConsentGeography` defaulted to `eea`, which on a device outside a consent-required region left `canRequestAds()` false whenever no consent message was published — i.e. a plain `flutter run` (or a locally built debug APK) showed no ads at all. The default is now `disabled` (the device's real region); forcing a geography for consent-form testing is opt-in via `--dart-define=UMP_DEBUG_GEOGRAPHY=eea|us`.
- `AdService` now logs a line when the banner finishes loading (`AdService: banner loaded (320x50)`), so ad rendering can be confirmed from `adb logcat -s AdService` without a screenshot.

## [0.14.0] — 2026-11-13

The subscription tier is gone. Random Recall now ships as **one full version**: every feature is unlocked for every user, there is no paywall and no IAP SDK, and ads (now on, with Google's UMP consent flow) are the only revenue stream. The challenge rewards also stopped handing out slot increases that had nothing left to unlock.

### Added
- **One file for every AdMob value.** `lib/core/ads/ad_config.dart` now holds the App ID, the banner and interstitial unit IDs, Google's sample IDs, the test-device list and the debug consent geography. `android/app/build.gradle.kts` reads the App ID from it and injects it as the `${admobAppId}` manifest placeholder, so a launch is three lines in one file and the manifest can no longer drift from the ad units. Debug builds always resolve to Google's sample IDs; a release build with placeholders left in logs a warning at startup instead of silently serving nothing.
- **Debug-only UMP geography override.** Debug builds pretend the device is in the EEA (`--dart-define=UMP_DEBUG_GEOGRAPHY=eea|us|disabled`), so the consent form and the Settings → Ad privacy row can be tested from anywhere; release builds always pass no debug settings, so the override cannot leak into production.
- **Google UMP consent flow for ads.** `AdService.initialize()` now refreshes consent and shows the consent form where the user's region requires it (`requestConsentInfoUpdate` → `loadAndShowConsentFormIfRequired` → `canRequestAds()`) before the Mobile Ads SDK is initialised; without consent no ad is requested and the app runs normally. A new **Ad privacy settings** row in Settings re-opens the privacy options form so consent can be changed or withdrawn at any time — the row appears only when the UMP SDK reports it as required. Withdrawing consent disposes the loaded ads and hides the banner immediately.

### Changed
- **Single full version — the subscription tier is gone.** Everything that used to be locked is now available to every user: no question or category cap, Undo without the once-per-day limit, the full per-category analytics breakdown, and the challenge badge/title rewards. The paywall screen, the upgrade bottom sheet, the premium flags (`is_premium` in SharedPreferences and in the Firestore user doc) and the entire RevenueCat client were removed. Ads therefore run for every user — they are the only revenue stream.
- **Ads are switched back on** (`kAdsEnabled = true`). The v0.13.20 typing lag cannot return: the banner is unmounted whenever the keyboard is up and the add/edit-question screen opts out entirely via `AdService.enterExcludedScreen()`.
- **Banner reloads back off exponentially** (1 → 10 min) instead of retrying every 60 s forever — a device where ad domains are filtered at the DNS level no longer storms requests — and the test-device IDs are debug-only.
- **Challenge rewards are now just the badge and a title.** `completeChallengeMode()` / `recordChallengeAnswer()` no longer take `isPremiumUser`, and the bonus question/category machinery (`bonusQuestions`, `bonusCategories`, the max/base constants, the `min()` clamping and the `rewards.bonus_*` Firestore fields) is gone. `ChallengeCompleteScreen` shows the badge and title only.
- Question/category count pills show just the count ("12 questions") instead of "12 / 20".
- **CI now produces the Play upload format** — every `v*` tag also builds and uploads `app-release.aab` (`flutter build appbundle --release`) alongside the release APK, so a release always has something the Play Console accepts. It is intentionally not obfuscated: without a Crashlytics symbol-upload step, `--obfuscate` would make crash traces unreadable.

### Fixed
- **Premium could be self-granted.** `is_premium` was restored from the user's own Firestore document, which `firestore.rules` lets that same user write — any account could set it to `true` and keep premium forever. The field is no longer read, written, or restored.
- **Account identifiers no longer reach release logs.** `debugPrint` is not stripped from release builds, so the Google `account-exists-with-different-credential` path was writing the user's email address to logcat on their own device, and `SyncService` printed the Firebase uid on every backup/restore. The email is gone from the log line; the uids are wrapped in `kDebugMode`.
- **Stale RevenueCat keep rules removed** from `android/app/proguard-rules.pro` — the IAP SDK has not existed since the single-version pivot, so the `-keep class com.revenuecat.purchases.**` entry was dead configuration in the release build.
- **GitHub no longer publishes debug APKs** — only the release-signed APK is attached to a release. CI's debug build is kept purely as a compile check (it catches Android/Gradle breakage that `analyze` and `test` can't) and is never uploaded. Debug builds for device testing are made locally.
- **Google Sign-In failed on every APK downloaded from GitHub.** Credential Manager validates the signing-cert SHA-1, and the `DEBUG_KEYSTORE_BASE64` step never actually applied the shared key — each CI run signed with a *different random* debug key (verified: v0.13.18 = `70:79:F3:E4:…`, 2026-08-13 APK = `08:47:8A:81:…`, neither matching the `D8:3D:DF:7A:…` registered in Firebase). The step had no validation, unlike the google-services.json and release-keystore steps, so it failed silently. This also meant no CI APK could ever be installed over a previous one — the exact problem the shared key was meant to prevent. Fixed by not distributing debug APKs; the release APK's fingerprint (`D3:A4:…`) is registered and works.

### Removed
- `purchases_flutter`, `SubscriptionService`, `SubscriptionScreen`, `UpgradeBottomSheet`, `PlanService`, and the `REVENUECAT_API_KEY` build define (CI included).
- The challenge reward-slot strings (`challengeRewardQuestionSlotsLabel`, `challengeRewardQuestionsDesc`, `challengeRewardCategorySlotsLabel`, `challengeRewardCategoriesDesc`) — 4 more per language — since those rewards no longer exist.
- Dead premium copy: 50 orphaned ARB strings per language (paywall, premium perks, plan-limit pills, subscription chip, analytics upsell) plus the unused plan-limit getters in `remote_config_service.dart`. The FAQ (A7–A10), the challenge title description and the login subtitle no longer mention premium — they now describe the single full version — and the "rewarded" undo claim is gone.

---

## [0.13.21] — 2026-08-14

### Fixed
- **Typing in the question/answer fields was laggy** — the AdMob banner was mounted above every screen through `MaterialApp.builder`, and `AddEditQuestionScreen` was not on the banner's excluded-screens list. On Android an `AdWidget` is a platform view, which forces the entire app onto the hybrid-composition render path, so every frame (cursor blink, each character inserted) paid native-compositing cost. The banner stayed mounted while the keyboard was up — fully occluded by the IME, so the cost bought nothing.

### Changed
- **Ads are disabled until the Play Store launch** — new `kAdsEnabled` kill switch in `lib/core/ads/ad_service.dart` (currently `false`). While off, the AdMob SDK is never initialised, no banner or interstitial loads, and `_AdBannerWrapper` is skipped entirely so no ad `Stack`/`MediaQuery` override sits above the app. The ad code, the RevenueCat premium gating and the frequency caps are all left intact — re-enabling is a one-line flip plus the real ad unit IDs.

### Notes
- No user-facing strings changed, so no ARB/FAQ updates were needed (neither `app_en.arb` nor `app_id.arb` mentions ads; the premium benefit copy never claimed "ad-free").
- The AdMob `APPLICATION_ID` meta-data stays in `AndroidManifest.xml` (still Google's test ID) so re-enabling needs no manifest work.
- 107/107 tests, 0 analyzer issues.

---

## [0.13.20] — 2026-08-07

### Added
- **Interactive spotlight tutorial for new users** — after onboarding, a guided coach-mark tour highlights the core journey: Practice Now, the question list + add button, analytics, home, settings, and the notification schedule, ending with a "You're all set" overlay (Finish button). Skip on every step; re-runnable from Settings → "Take a tour". English + Indonesian. The in-sheet schedule step uses a text-overlay fallback (the sheet stays open underneath so the tile is reachable).

### Fixed
- **Notifications never fired on Android 14+** — scheduling always used `exactAllowWhileIdle`, which requires the `SCHEDULE_EXACT_ALARM` permission (denied by default; the log showed it denied). The exact-mode call threw, the error was swallowed, and zero alarms were scheduled. Now checks `canScheduleExactNotifications()` once per run and falls back to `inexactAllowWhileIdle` (no permission needed), with a per-alarm retry.
- **Tour crash ("RenderBox was not laid out")** — the old overlay approach shared GlobalKeys between real targets and showcaseview, corrupting the element tree. Redesigned around showcaseview's real wrapping API (`Showcase` + `TourTarget`).
- **Tour steps could advance out of order** — Dart 3.11 switch cases fall through without `break`; the tour's switches were missing breaks, so `runAction` steps also ran the tab-switch logic (double-advances, wrong-page tooltips, stuck steps). Every step now advances exactly once, and only through its real interaction (target tap / overlay tap / Skip).
- **Tour could get stuck or lag at the + button** — the FAB step no longer fires the real action (no open/close sheet dance, no timers); the settings step opens the sheet through the screen's own handler and only advances when the sheet actually opened.
- **Silent logouts on every app restart** — two cold-start paths signed the user out: `currentUser.reload()` signed out on ANY failure (now only on definitive account errors), and the device-claim check silently signed out on a cloud/local device-ID mismatch (now re-claims the device instead).
- **Analytics/score data lost across logout → login** — the backup only uploaded the last 30 days of scores and deleted older cloud scores; the sign-out backup had an 8 s silently-swallowed timeout; the login restore wiped local tables first. Now: full score history is backed up (no pruning), the sign-out backup has a 20 s budget and reports success, local data is kept when the backup fails, and the restore uploads local data before wiping (gated by a per-account marker).
- **Cloud backup silently stopped working on large libraries** — backups are chunked (≤450 ops/batch) so accounts with more than ~500 items upload reliably.
- **Deleted questions/categories could come back** — deletes are tracked locally and pushed to the cloud (tombstone journal).
- **Restore could send you back to onboarding** — categories/scores-only accounts are now recognised as having data.

### Improved
- **GitHub Releases now attach a release-signed APK** (`RandomRecall-vX.Y.Z.apk`) so Google Sign-In works for anyone downloading the app from GitHub (Credential Manager validates the signing-cert SHA-1; the release fingerprint is registered). The debug APK is attached alongside for internal testing.
- **Faster random questions** — no more full-list re-sort on random picks.
- **Snappier launch** — root/jailbreak check runs after the first frame.

### Notes
- 108/108 tests (later 107/107 after the 30-day sync-window test was removed with the feature), 0 analyzer issues, debug + release APKs verified.

---

## [0.13.18] — 2026-08-06

### Fixed
- **Black launch screen on Android 12+** — `values-v31` / `values-night-v31` `LaunchTheme` were missing the splash `windowBackground`, so the window stayed black during startup on API 31+ devices (e.g., Xiaomi 15 / Android 16 in dark mode). All theme variants now show the splash.

### Changed
- **Shared CI debug keystore** — all CI-built APKs are signed with one fixed keystore (`DEBUG_KEYSTORE_BASE64` secret) so newer test builds install over older ones without uninstalling.

### Notes
- Google Sign-In on test builds requires the signing key's SHA-1 fingerprint registered in the Firebase console — fingerprints in `CI_CD_SETUP.md`.

---

## [0.13.17] — 2026-08-06

### Fixed
- **Google Sign-In broken after google_sign_in 7 migration** — the v7 Credential Manager flow requires `serverClientId` passed to `initialize()` (it no longer reads it from google-services.json). Without it, the plugin threw `missingServerClientId`, which was swallowed silently, kicking the user back to the login screen with no error. Fixed by passing the server client ID explicitly and no longer swallowing non-cancellation `GoogleSignInException`s.
- **Google sign-in with an email that already has an email/password account** — Firebase rejects the collision (`account-exists-with-different-credential`). New `AccountExistsException` + login-screen dialog: enter your password to prove ownership, and the Google credential is linked to the existing account (both providers then sign in to the same account).
- **~5s black screen on cold start** — AdMob SDK initialization (a network call) was awaited before `runApp()`. Now deferred to the background (the premium gate still runs first), so the first frame renders immediately.

### Notes
- 77/77 tests, 0 analyzer issues.

---

## [0.13.16] — 2026-08-06

### Changed
- **Dependency update pass** — Firebase family to latest majors (core 4, auth 6, firestore 6, analytics 12, crashlytics 5, app_check 0.4, remote_config 6, storage 13, performance 0.11), `flutter_local_notifications` 22 (named-param API migration), `google_mobile_ads` 9, `purchases_flutter` 10, `workmanager` 0.10, `device_info_plus` 13, `app_settings` 7, `android_intent_plus` 6, `google_sign_in` 7, `timezone` 0.11, `flutter_lints` 6, `desugar_jdk_libs` 2.1.4.
- **Skipped intentionally:** `app_settings` 8 (Swift Package Manager-only), `intl` 0.20.3 (SDK-locked by `flutter_localizations`).

---

## [0.13.15] — 2026-08-06

### Security
- **FLAG_SECURE screenshot blocking** — question and notification-question screens now block screenshots, screen recording, and recents thumbnails on Android (`screen_security.dart` + native method channel in `MainActivity.kt`); screenshots re-enabled when the screen closes.
- **Login no longer reveals registered emails** — `user-not-found` now shows the same generic *"Incorrect email or password."* as `wrong-password` (prevents account enumeration via login probing; matches the existing password-reset protection). Removed the now-unused `errorNoAccount` string.
- **Android Auto Backup disabled** — `allowBackup="false"` + `fullBackupContent="false"` so the local SQLite DB and prefs can't be extracted from Google Drive backups or persist after uninstall. Cloud sync still backs up data for logged-in users.
- **Removed dead PostHog config** — leftover `com.posthog.posthog.*` meta-data (API key + host) removed from `AndroidManifest.xml`; the PostHog SDK is not a dependency.
- **Removed unused `http` dependency** — declared in pubspec but never imported anywhere.
- **Firestore rules hardening** — writes to a user's own tree are now capped at 100 KB per document to prevent storage abuse with a leaked/debug token. ⚠️ Deploy the updated `firestore.rules` to Firebase Console (`firebase deploy --only firestore:rules`).

### Notes
- 77/77 tests passing, 0 analyzer issues, debug APK build verified.

---

## [0.13.14] — 2026-08-06

### Code Quality & Release Readiness
- **Fixed all 69 analyzer issues** — `flutter analyze` now reports **0 issues**:
  - Deprecated `withOpacity()` → `.withValues(alpha:)` across 11 files.
  - Deprecated `RadioListTile.groupValue/onChanged` → `RadioGroup` ancestor (language picker).
  - Deprecated `TextFormField.value` → `initialValue` (2 files).
  - Deprecated RevenueCat `purchasePackage` → `purchase(PurchaseParams.package(...))`.
  - `curly_braces_in_flow_control_structures` — braces added across 13 files.
  - `use_build_context_synchronously` — `mounted` guards / capture-before-await across 6 files.
  - `prefer_const_constructors` / `prefer_const_literals_to_create_immutables`.
- **Removed dead code** — unused `_keyLastDate` field in `StreakService`; unused `streak_service.dart` import in `profile_service.dart`.
- **Deleted stray empty files** — `android/app/auth_service.dart` and `android/app/login_screen.dart` (0-byte files accidentally placed outside `lib/`).
- **Formatted codebase** — `dart format` applied across `lib/`; all files pass `dart format --set-exit-if-changed`.
- **CI hardening** — `.github/workflows/flutter-build.yml` now runs plain `flutter analyze` (warnings/infos are fatal), so lint regressions block CI; release build guidance updated with `--obfuscate --split-debug-info` and `--dart-define=REVENUECAT_API_KEY`.
- **RevenueCat key no longer in source** — `_apiKeyAndroid` is read from `String.fromEnvironment('REVENUECAT_API_KEY')` instead of a hardcoded placeholder; without the build-time define, behavior is unchanged (init skipped).
- **Fixed 11 pre-existing test failures** — `streak_service_test.dart` now bootstraps fake `FirebasePlatform` / `FirebaseAuthPlatform` instances (no native channels needed), so challenge-mode tests run against an in-memory Firebase app. Test-only dev dependencies added: `firebase_core_platform_interface`, `firebase_auth_platform_interface`.

### Added
- **Root/jailbreak detection (informational, non-blocking)** — new `RootDetectionService` (`flutter_jailbreak_detection`) reports the device's root status to Firebase Analytics as a `device_root_status` event for dev visibility, and shows a one-time, dismissible warning dialog on first app open (English + Indonesian). No features are blocked or hidden based on this signal. `android/build.gradle.kts` gained a namespace + per-plugin JVM-target compatibility shim so the unmaintained plugin compiles under AGP 8 / Kotlin 2.x (debug APK build verified).

### Notes
- Test suite: **77/77 passing**. `flutter analyze`: 0 issues. App behavior unchanged except the new informational warning dialog.

---

## [0.13.13] — 2026-04-28

### Fixed
- **Challenge streak not failing on day skip** — With `IndexedStack`, `_HomeTab` is never unmounted, so `initState()` (where `checkChallengeDailyRequirement()` was called) only runs once per app process. Backgrounding and reopening the app did not re-run the check. Fixed by also calling `checkChallengeDailyRequirement()` in `didChangeAppLifecycleState(resumed)` so every app foreground checks whether a challenge day was skipped.
- **Question screen not closing / appearing twice after answering** — On MIUI/HyperOS, `_onNotificationTapped` fires twice for a single notification tap, pushing two question screens. When the first screen's 2-second auto-close fired, `Navigator.pop()` popped the second (top) screen, leaving the first screen still visible. Fixed with a 3-second debounce on `_onNotificationTapped`: duplicate calls for the same question ID within 3 seconds are ignored; different question IDs always pass through.

---

## [0.13.12] — 2026-05-05

### Fixed
- **Question screen showing twice after answering a notification** — On MIUI/HyperOS, both `_onNotificationTapped` and `handleNotificationLaunch` could fire for the same notification tap (app was in background), pushing the question screen twice. User answered the top screen, popped it, and saw the identical question again. Fixed with a `_notificationNavigationHandled` flag: `_onNotificationTapped` sets it on success; `handleNotificationLaunch` skips navigation if the flag is set.
- **Notification language not updating after locale change** — Notification title/body are baked into `zonedSchedule()` at schedule time. Changing the locale updated SharedPreferences strings but the 7-day queue of already-scheduled alarms retained the old language. `setLocale()` now triggers `scheduleNotifications()` immediately after updating the strings.

---

## [0.13.11] — 2026-05-01

### Fixed
- **Challenge title off by one** — `completeChallengeMode()` incremented the completed-count in SharedPreferences, then read it back via the getter (already incremented) and added `+1` again. All title thresholds were shifted by one: users received "Champion" after their 1st completion instead of "Challenger", etc.
- **7-day challenge required 8 calendar days** — The first correct answer in a challenge stored the date but did not call `incrementChallengeDay()`, leaving the counter at 1. Subsequent days each incremented once, so reaching `challengeDay >= 7` required 7 more increments after the first — 8 days total. The first answer now also calls `incrementChallengeDay()`.
- **Notification ID collision above 20 notifications/day** — The stable notification ID formula used a multiplier of 20 (`daysSinceEpoch × 20 + slotIndex`). When frequency exceeded 20, `slotIndex` values ≥ 20 overflowed into the next day's ID range, silently replacing those alarms. Multiplier increased to 100.
- **Ghost alarms persisted when frequency was reduced** — `scheduleNotifications()` used stable IDs to replace individual slots but never cancelled alarms no longer in the new schedule. Reducing frequency from 10 to 5 left 5 ghost alarms per day active in the OS. `cancelAll()` is now called before every reschedule.
- **Phantom notification badge after sign-out or account deletion** — `notif_schedule_mirror` was not cleared on sign-out or account delete. The next user on the same device saw a badge count pointing to the previous user's question IDs.

---

## [0.13.10] — 2026-05-01

### Fixed
- **`resetChallenge()` left timer key in SharedPreferences** — `challenge_locked_timer_seconds` was missing from the remove list, so after completing or failing a challenge the previous timer value persisted and was written into the next challenge's Firestore save and notification schedule.
- **Dead static getters with `LateInitializationError` risk** — `StreakService.getStreak()`, `.getBonusQuestions()`, and `.getFreeQuestionLimit()` had zero external callers after previous refactoring. They accessed `_instance._prefs` directly and would throw `LateInitializationError` if called before `initialize()`. Removed.
- **Lifetime achievement keys not cleared on sign-out or account deletion** — `total_7day_completed`, `total_14day_completed`, `challenge_badge_unlocked`, and `highest_title` persisted in SharedPreferences across sign-out and account deletion. A new account on the same device inherited the previous user's challenge badge and completion history.

---

## [0.13.9] — 2026-04-30

### Fixed
- **Profile tab showing loading spinner on every tab switch** — The `[tab1, tab2, tab3, tab4][index]` approach unmounted and remounted the active tab widget on every switch, causing `ProfileScreen` to re-run `initState` and fetch Firestore data each visit (showing a spinner). Switched to `IndexedStack` — all four tabs stay mounted permanently. Switching tabs only shows/hides them with no repeated Firestore reads.

---

## [0.13.8] — 2026-04-30

### Fixed
- **Notification listener registered before init completes** — The `DatabaseHelper.onDatabaseUpdated.listen()` call was placed before the `_initCompleter != null` guard, allowing concurrent `init()` callers during the async gap to register duplicate listeners. Moved registration to after init completes, guarded by a `_listenerRegistered` bool.
- **Account deletion wrote to already-deleted Firestore document** — `_deleteUserData()` called `StreakService.instance.resetChallenge()` after deleting the Firestore doc. `resetChallenge()` internally calls `_saveToFirestore()`, which re-created the deleted path. Replaced with direct `prefs.remove()` calls on all challenge and streak keys.
- **`failChallenge()` set streak to 0 before `resetChallenge()`** — `resetChallenge()` already sets `_keyStreak = 0` internally. The explicit `setInt` before calling it was redundant.
- **Successful email link counted as a skipped prompt** — `onPopInvokedWithResult` incremented `phone_only_prompted` on any pop, including the pop from a successful email link. Added `_skipAlreadyIncremented = true` to the success path so the counter is not double-incremented.

---

## [0.13.7] — 2026-04-29

### Fixed
- **Frequency slider max incorrectly changed to 20** — Reverted to max=50 (original value changed without approval).
- **Double loading spinner on profile tab** — AppProvider overlay added in v0.13.6 caused two simultaneous spinners (overlay + `ProfileScreen`'s own `_isLoading` spinner). Removed the overlay; the profile screen's own spinner remains.

---

## [0.13.6] — 2026-04-29

### Fixed
- **Account deletion left local data on device** — `_deleteUserData()` now clears SQLite and all app SharedPreferences (streak, challenge-mode keys, is_premium) in addition to Firestore, so a new account on the same device starts fresh.
- **Stale streak shown after challenge completion** — Removed redundant `streak` field from root user doc backup/restore. `StreakService` private subcollection is now the single source of truth, eliminating the stale-streak-after-challenge-reset bug.
- **Settings written outside backup batch** — Moved `last_sync_at`, `settings`, and `onboarding_complete` into the same Firestore batch commit as questions/categories, so a partial write can no longer leave them out of sync.
- **Notification init completer never cleared on timeout** — `_initCompleter` is now nulled after each init attempt so subsequent `init()` calls can re-enter; `_initialized` is set to `true` on timeout to prevent infinite init loops.
- **Source.server Firestore read blocks app startup** — Added `.timeout(5s)` to the active-device check in `_checkActiveDevice()`.
- **Phone users excluded from cloud restore at startup** — `_HomeGate._initFlow` now uses `user.emailVerified || user.phoneNumber != null` (consistent with the rest of the codebase).
- **Sign-out didn't clear challenge-mode SharedPreferences** — `signOut()` now calls `StreakService.instance.resetChallenge()` before Firebase sign-out, preventing the next user on the same device from inheriting a stale challenge session.
- **Double `_saveToFirestore()` in `failChallenge()`** — Removed the redundant explicit call after `resetChallenge()`, which already calls it internally.
- **Static streak getters bypassed singleton `_prefs` cache** — `getStreak()`, `getBonusQuestions()`, and `getFreeQuestionLimit()` now use `_instance._prefs` instead of calling `SharedPreferences.getInstance()`, keeping them consistent with instance getters and removing the dangerous side-effect streak reset from `getStreak()`.
- **Empty name error showed field label instead of error message** — Profile screen now shows `displayNameEmpty` ("Please enter a name.") instead of `nameLabel` ("Name").
- **Question limit redirected to full subscription screen** — Now shows `UpgradeBottomSheet` (consistent with category limit behavior).
- **Notification DB listener registered on every `init()` call** — Listener registration is now guarded inside the `_initialized` check so it fires at most once.
- **`showDialog` called before first frame in `_HomeTabState.initState()`** — Deferred display-name prompt to `addPostFrameCallback`.
- **Email verification polling had no time cap** — Poll now stops after 10 minutes; user can still tap the check button manually.
- **Profanity check flagged legitimate names** — Word-boundary regex (`\b`) now used instead of substring `contains`, preventing false positives on names like "Bassett", "Michelle", or "Gila".
- **Backup failures were silent** — Exceptions in `performBackup()` are now recorded to Crashlytics in addition to debug print.
- **Per-record debug logs during restore** — Removed hundreds of per-document log lines in `performRestore()` that leaked category/question metadata in development logs.

### Added
- **Profile tab loading animation** — Tapping the Profile tab now immediately shows a `CircularProgressIndicator` overlay (via `AppProvider.isLoading`) while Firestore data loads, giving instant visual feedback.

### Changed
- **Frequency slider capped at 20** (was 50) — Values above 20 notifications/day provided no practical benefit and caused the scheduler to compute unnecessarily large slot sets.
- **Banner ad padding uses actual loaded ad height** — `_AdBannerWrapper` now reads `AdService.bannerHeight` instead of the hardcoded `50.0`, so it stays correct if the ad size ever changes.
- **`_dateKey` extracted to shared utility** — `lib/core/utils/date_utils.dart` now holds the canonical date-key formatter used by `StreakService`, `PlanService`, and `AdService`.

### Removed
- **Dead code** — Deleted empty `lib/core/auth/profile_screen.dart`, unused `challenge_warning_dialog.dart`, `challenge_mode_dialog.dart`, and `existing_streak_dialog.dart`.
- **Unused imports** — `firebase_core` import removed from `email_auth_screen.dart` and `email_signup_screen.dart`.
- **Dead debug button** — "Reset Existing Streak Dialog" button replaced with a working "Reset Challenge State" button in the debug notification screen.

---

## [0.13.5] — 2026-04-28

### Fixed
- **Bonus category slots from 14-day challenge never applied** — `PlanService.canAddCategory()` checked only `freeMaxCustomCategories` (always 1) and ignored the `bonus_categories` value earned through challenges, unlike `getQuestionLimit()` which correctly adds bonus questions. Added `getCategoryLimit()` mirroring `getQuestionLimit()`, and updated `canAddCategory()` to use it. Also updated both FutureBuilders in `manage_categories_screen.dart` to display the correct limit (base + bonus).
- **Misleading "unlimited" marketing copy** — Premium was marketed as "Unlimited Questions" and "Unlimited Categories" but the actual enforced limits are 200 questions and 20 custom categories. Updated all affected strings in both `app_en.arb` and `app_id.arb`:
  - Premium screen: feature names, subtitles, and perks list
  - Limit-reached dialogs for questions and categories
  - Category banner and free-plan note in add-category sheet
  - FAQ A7 and A8

---

## [0.13.4] — 2026-04-28

### Fixed
- **Profile screen shows empty form while data loads** — `_isLoading` was initialised as `false`, so the profile screen displayed an empty name field and default subscription status for ~0.5 s while Firestore data was fetching in the background. Now initialised as `true` and cleared inside `_loadProfileData()` — a loading spinner is shown until data is ready, matching every other screen in the app.

### Changed
- **FAQ updated for accuracy** — Four entries were stale or misleading after recent feature work:
  - **Q7** (free question limit) — now mentions both 7-day (+1 question) and 14-day (+1 question +1 category) challenge rewards
  - **Q8** (free category limit) — now mentions the extra category slot earned from the 14-day challenge
  - **Q10** (Challenge Mode) — now describes both 7-day and 14-day options with their respective rewards, instead of only mentioning 7 days
  - **Q11** (timer) — now notes that during an active Challenge Mode the timer is locked between 5–10 s and cannot be disabled

---

## [0.13.3] — 2026-04-28

### Fixed
- **`challenge_failed` always reported `duration_days: 7`** — `failChallenge()` read `challengeDuration` after calling `resetChallenge()`, which removes the duration key from SharedPreferences. The getter then fell back to its default (7), so every 14-day challenge failure was recorded as a 7-day failure. Now captures the duration before resetting.
- **Boolean parameters silently dropped in Firebase Analytics** — Firebase Analytics on Android only accepts `String`, `long`, and `double` in event bundles. `bool` is not a native type and may be dropped by the plugin bridge. Converted `correct`, `from_notification` (in `question_answered`) and `random_anytime` (in `schedule_changed`) to `int` (1/0).
- **Auth method inconsistency between `login` and `onboarding_completed`** — `trackLogin()` sends `'google'`/`'email'`/`'phone'`, but `onboarding_completed` was deriving the method directly from Firebase's `providerId` (`'google.com'`/`'password'`), causing two different values for the same provider in the dashboard. Now normalised with a switch to match `trackLogin()`.

---

## [0.13.2] — 2026-04-28

### Improved
- **Firebase Analytics — complete event parameters** — All events now carry the richest possible context:
  - `app_open_detail` — adds `hour_of_day`, `day_of_week`
  - `question_answered` — adds `timer_seconds`, `time_to_answer_seconds` (-1 when no timer), `hour_of_day`, `day_of_week`
  - `onboarding_completed` — adds `auth_method` (google / password / phone)
  - `notification_tapped` — adds `hour_of_day`, `day_of_week`
  - `question_created` — adds `total_questions` (count after creation)
  - `category_created` — adds `total_categories` (count after creation)
  - `schedule_changed` — adds `active_days_count`
  - `challenge_started` — adds `timer_seconds` (locked timer)
  - `challenge_failed` — adds `duration_days` (which challenge type was abandoned)

---

## [0.13.1] — 2026-04-28

### Added
- **Firebase Analytics implemented** — `AnalyticsService` event methods were all no-ops since PostHog was removed. Now wired to Firebase Analytics with the following events:
  - `app_open` — every app launch
  - `login` / `logout` — with auth method
  - `question_answered` — with `correct` and `from_notification` parameters
  - `notification_tapped` — organic notification opens
  - `question_created` / `category_created` — content additions
  - `schedule_changed` — with frequency, random_anytime, timer_seconds
  - `onboarding_completed`
  - `challenge_started` / `challenge_completed` / `challenge_failed` — with duration/day_reached parameters
- **Firebase Analytics dependency added** — `firebase_analytics: ^11.3.3`

---

## [0.13.0] — 2026-04-28

### Added
- **Feedback now submitted to Firestore** — Feedback dialog previously showed "Feedback sent!" but made no network call (remnant of removed Sentry integration). Now writes to a `feedback` Firestore collection with UID and timestamp.

### Fixed
- **`ChallengeCompleteScreen` entirely hardcoded English** — All strings ("Challenge Complete!", "You completed the X-day challenge!", "Rewards Earned:", reward labels and descriptions) now go through l10n keys in both `app_en.arb` and `app_id.arb`.
- **Challenge titles stored as English strings displayed untranslated** — "Challenger", "Champion", "Legend" were stored as raw English in prefs/Firestore and passed directly to the UI. Now localised at display time via a key lookup in `ChallengeCompleteScreen`.

### Improved
- **`AppProvider` notification strings** — Replaced `if/else` locale check with a language-code lookup map. Adding a new locale now requires one entry here instead of hunting through the provider logic.
- **Stream controller `dispose()` methods** — Added `dispose()` to `DatabaseHelper` and `NotificationService` singletons so stream controllers are cleanly closeable in tests.
- **Extracted shared question widgets** — `_TimerBadge`, `_GradeButton`, `QuestionCard`, and `AnswerCard` were duplicated identically across `question_screen.dart` and `notification_question_screen.dart`. Extracted to `question_widgets.dart`; both screens now import from a single source.

---

## [0.12.9] — 2026-04-28

### Fixed
- **Unsafe CSV parsing crashes notification scheduler** — `int.parse` on persisted active-days CSV would throw `FormatException` on any corrupted or empty value, killing the notification scheduler. Replaced with `int.tryParse` + fallback to all-days in `notification_service.dart` and `notification_schedule_screen.dart`.
- **Phone users excluded from startup restore** — `main.dart` startup flow checked `user.emailVerified` before calling `performRestore`, excluding phone-authenticated users. Now uses `emailVerified || phoneNumber != null`.
- **Device ID check could use stale Firestore cache** — `_checkActiveDevice` read the device ID from Firestore's local cache, which could sign out users on fresh install with a stale hit. Now forces a server read with `GetOptions(source: Source.server)`.
- **Challenge daily check used 24h period instead of calendar-day boundary** — `now.difference(lastAnswerDate).inDays` counts 24-hour periods, not calendar-day crossings. A user answering at 11:59 PM and missing the next calendar day would not fail. Fixed by comparing ISO date strings (`yyyy-MM-dd`).
- **`TextEditingController` leaks in dialogs** — Password change, email re-auth, and phone re-auth dialogs created controllers but never disposed them. Now awaits the dialog and disposes immediately after close.
- **Email field leaked a new `TextEditingController` on every build** — `ProfileScreen` created a controller inline in `build()` with no reference. Moved to a state field initialised in `initState` and disposed in `dispose`.
- **Display name prompt shown on every `initState`** — Dialog could appear multiple times per session on tab re-parenting or app resume. Added `_displayNamePromptShown` session guard.
- **`checkChallengeDailyRequirement` errors silently swallowed** — `.ignore()` hid Firestore write failures that could desync challenge state. Replaced with `.catchError` debug logging.
- **Test ad unit IDs could ship to production** — Ad IDs were always the Google test IDs with no release-mode guard. Added `kReleaseMode` switch; release builds use placeholder real IDs (to be replaced before AdMob account is ready).
- **Dead code removed** — `StreakService.recordActivity` static method and its `StreakResult` class had no callers. Removed entirely.
- **Duplicate `_initCompleter` null check** — Second dead guard in `NotificationService.init()` removed.
- **`MediaQuery.of(context)` called 3× in one build** — Extracted to local `mq` variable in `_AdBannerWrapper.build`.
- **`.ignore()` on fire-and-forget restore** — Made explicit with `.ignore()` to suppress linter warning.

---

## [0.12.8] — 2026-04-28

### Fixed
- **Phone users excluded from cloud sync** — `performBackup` and `performRestore` guarded with `emailVerified` only, permanently blocking phone-authenticated users from cloud backup and restore (data loss). Now accepts phone auth users via `user.phoneNumber != null` check.
- **Account deletion orphaned all Firestore subcollections** — Deleting an account only removed the root `/users/{uid}` document; `questions`, `categories`, `score_records`, and `private` subcollections were left behind (GDPR violation). `_deleteUserData` now batch-deletes all subcollection documents before removing the root doc.
- **Silent data loss on score save failure** — `_grade()` in `NotificationQuestionScreen` swallowed all exceptions with `catch (_) {}`, meaning a failed DB write showed a success state to the user with no error reported to Crashlytics. Now reports to Crashlytics and shows a snackbar.
- **`StreakService._prefs` accessed before `initialize()` in background isolate** — WorkManager's `callbackDispatcher` called `NotificationService.scheduleNotifications()` which reads `StreakService.isChallengeActive` before `StreakService.initialize()` was called, causing a `LateInitializationError` crash in the background. Now initialises `StreakService` first.

---

## [0.12.7] — 2026-04-27

### Fixed
- **Remaining hardcoded English strings** — Password field hints ("Current Password", "New Password", "Confirm Password") in the change-password dialog, the questions list FAB tooltip ("Add"), and the challenge start error snackbar were all hardcoded English. Now wired through ARB keys in both `app_en.arb` and `app_id.arb`.

---

## [0.12.6] — 2026-04-27

### Fixed
- **Challenge Mode card entirely in English** — All strings in the home screen Challenge Mode card were hardcoded English (`"Challenge Mode"`, `"Day X / Y"`, `"7-Day"`, `"14-Day"`, `"Stop Challenge"`, stop dialog title/body/action, active/inactive descriptions). Replaced with proper l10n keys in both `app_en.arb` and `app_id.arb`.
- **Other hardcoded English strings** — Fixed remaining hardcoded strings across screens: `"Back to Home"` in `challenge_complete_screen.dart`, `"Next →"` in `first_question_page.dart`, and `"Update Profile"`, `"Confirm Password"`, `"Enter your password"`, `"Change"`, `"Delete"`, password-mismatch snackbar, and display name validation snackbars in `profile_screen.dart`.

---

## [0.12.5] — 2026-04-27

### Fixed
- **Challenge setup timer not clamped to valid range** — When opening the challenge setup screen (`isStartingChallenge: true`), the timer was initialised from the saved preference (e.g. 15 s), which is outside the 5–10 s challenge range. The slider showed an invalid value. The timer is now clamped to 5–10 s on load when starting a challenge; values below 5 s snap up to 5 s, values above 10 s snap down to 10 s.

---

## [0.12.4] — 2026-04-27

### Removed
- **Sentry** — removed `sentry_flutter` dependency and all Sentry integrations (DSN, navigator observer, user-feedback capture, error forwarding). Crash reporting is handled exclusively by Firebase Crashlytics.
- **PostHog** — removed `posthog_flutter` dependency and all event-tracking calls. `AnalyticsService` event methods are retained as no-ops so call sites are unaffected; only Crashlytics user identity is still set on login/logout.

### Fixed
- **AppBar title overflow in question screen** — When a challenge is active, the action row (day badge + timer badge + skip button) leaves very little space for the title. The category name text now truncates with an ellipsis instead of overflowing 64 px off-screen.

---

## [0.12.2] — 2026-04-26

### Fixed
- **Challenge locked settings incorrectly removed** — v0.12.1 mistakenly stripped all challenge mechanics from the notification settings screen (locked timer, frequency, active days). This is now restored: challenge setup still requires a 5 or 10 s timer, and frequency/active days/anytime mode are locked for the full challenge period.
- **Challenge not fully restored after reinstall** — On a fresh install or clear-data, re-login would restore the challenge active/day/duration from Firestore but would not re-apply the locked notification settings to SharedPreferences, so no notifications would fire. Fixed: `locked_timer_seconds` is now persisted to Firestore; `_loadFromFirestore()` writes all locked settings back to SharedPreferences; and `initializeUserSession()` reschedules notifications immediately after cloud restore when a challenge is active.

### Changed
- **Challenge entry point moved to home screen** — The old implicit trigger (setting timer ≤ 10 s in notification settings auto-activated challenge mode) is removed. Challenge is now started exclusively via the "7-Day" / "14-Day" buttons on the home screen Challenge Mode card, which opens the notification settings screen in challenge-setup mode (`isStartingChallenge: true`).
- **Home screen: Challenge Mode card** — Replaces the old Timer Challenge card. Shows "7-Day" and "14-Day" start buttons when no challenge is running. Shows day-progress bar and "Stop Challenge" button when one is active.
- **Timer setting decoupled from challenge trigger** — The notification timer (0–90 s) is now a pure UX preference outside of challenge mode. It does not activate or gate any challenge behaviour. During an active challenge the timer remains locked to the chosen 5 or 10 s value.

---

## [0.12.1] — 2026-04-26

### Added
- **Explicit Challenge Mode entry point** — Home screen now has a dedicated Challenge Mode card with "7-Day" and "14-Day" start buttons. Users opt in deliberately rather than triggering challenge mode implicitly by setting the timer to ≤ 10 s.
  - Active challenge shows a day-progress bar (e.g. Day 3 / 7) and a "Stop Challenge" confirmation button.
  - Start flow reads the current notification frequency from prefs and shows the existing rules/rewards dialog before committing.

### Fixed
- **Ad banner disappeared after second notification question** — `AdService.enterExcludedScreen()` and `exitExcludedScreen()` are called from `initState`/`dispose`, which run during Flutter's build/unmount phases. Synchronously updating the `ValueNotifier` triggered "setState called during build" exceptions, leaving the banner stuck in the hidden state after returning from a question screen. Fixed by deferring the notifier update with `Future.microtask`.
- **Ads not loading on Xiaomi 12T (free user)** — Both test devices (Xiaomi 15 and Xiaomi 12T) are now registered via `MobileAds.instance.updateRequestConfiguration(RequestConfiguration(testDeviceIds: [...]))` so the SDK serves test ads instead of silently failing with error code 0.
- **Premium user received "+1 question slot" on challenge completion** — `_isPremium` in `QuestionScreen` and `NotificationQuestionScreen` defaults to `false` and is loaded asynchronously. If the user graded before `_loadInitialSettings()` resolved, `recordChallengeAnswer(isPremiumUser: false)` ran with the wrong value. Fixed by calling `PlanService.isPremium()` fresh at the start of the grading block.

### Changed
- **Challenge Mode decoupled from timer setting** — The notification timer (0-90 s) is now a pure UX preference. It no longer triggers or gates challenge mode. Notification settings (timer, frequency, active days) are no longer locked while a challenge is active.
- **Challenge Mode header removed from Notification Settings** — The "Challenge Mode" gradient hero section and fire-emoji display are removed from the notification schedule screen. The screen now shows only notification scheduling controls.
- **Timer-streak removed** — `StreakService.recordActivity()` is no longer called from question screens. The old 7-day timer-streak card on the home screen (which accumulated a streak based on answering with a ≤ 10 s timer) is replaced by the explicit Challenge Mode card. Bonus questions are now earned exclusively through challenge completion.
- **ChallengeWarningDialog** — "Timer locked to 5–10 s only" and "Notification frequency locked" rules removed from the warning dialog, as neither constraint applies to the new flow.

---

## [0.12.0] — 2026-04-26

### Added
- **Persistent Ad Banner** — A Google Mobile Ads banner (AdSize.banner, 50dp) is now shown at the bottom of every screen for free-tier users.
  - Sits above the system gesture zone / navigation bar using `MediaQuery.viewPadding.bottom`, so it never conflicts with gesture navigation or 3-button nav (same behaviour as Baby Tracker by NIGHP SOFTWARE).
  - Stays behind the keyboard — the keyboard overlays the banner rather than pushing it up.
  - Hidden on question-answering screens (`QuestionScreen`, `NotificationQuestionScreen`) via `AdService.enterExcludedScreen()` / `exitExcludedScreen()`.
  - Hidden permanently for premium users (set at app init; never shown again during the session).
  - Implemented at `MaterialApp.builder` level so it persists across all pushed routes without any per-screen setup.
  - Retry on failed load (1-minute backoff).
- **Interstitial Ad After Organic Answer** — A full-screen interstitial is shown after the user answers an organic question.
  - Organic sources: notification-triggered questions (`NotificationQuestionScreen`) and home screen badge questions (`QuestionScreen` with `isPractice: false`).
  - NOT shown for: practice mode, test notifications.
  - Shown for all organic questions including Challenge Mode (pass and fail alike).
  - Frequency cap: max **5 interstitials per day**, minimum **10-minute gap** between any two — enforced in `AdService` and persisted across cold starts.
  - Next ad is preloaded immediately after the current one is dismissed.
  - Failures are handled silently — no user-visible error.
- **AdService** (`lib/core/ads/ad_service.dart`) — Singleton managing all ad lifecycle, frequency cap, and premium gating.
- **AdBannerWidget** (`lib/widgets/ad_banner_widget.dart`) — Thin wrapper around `AdWidget`.
- **google_mobile_ads `^5.1.0`** added to `pubspec.yaml`.
- **AndroidManifest**: Google Mobile Ads App ID added (currently test ID — replace with real ID when Google Dev Account is ready).

### Notes
- All ad unit IDs are currently **Google test IDs** that display test ads without requiring a real account. Replace with production IDs in `AdService` when your Google Dev Account and AdMob app are set up.
- Ad display is silently suppressed for users with DNS-level ad blocking (AdGuard, NextDNS, etc.) — no error state is shown.

---

## [0.11.3] — 2026-04-26

### Fixed
- **App Check provider mismatch** — Release builds now use `AndroidProvider.playIntegrity` (production attestation) instead of the debug provider. Debug builds continue to use `AndroidProvider.debug`.
- **App Check debug token timing** — Token is now seeded via `App.attachBaseContext()` (a custom `Application` subclass), which runs before Firebase's `ContentProvider` auto-initializes. Previous approach via `MainActivity.onCreate()` ran too late and was ignored.
- **Kotlin build error** — Replaced `BuildConfig.DEBUG` (which required an explicit import) with `ApplicationInfo.FLAG_DEBUGGABLE`, which resolves without any import.

### Changed
- **Android manifest** — Removed ineffective `meta-data` App Check token entry; seeding is now handled natively in `App.kt`.

---

## [0.11.2] — 2026-04-26

### Fixed
- **Streak milestone reward given to premium users** — `StreakService.recordActivity()` now accepts `isPremiumUser`; the +1 question slot is only granted to free-tier users at every 7-day milestone. The milestone dialog is also suppressed for premium users.
- **App Check debug token** — Initial fix to seed the registered debug token (`F8555F6B-CCF7-450D-9302-3E135386637F`) into Firebase App Check's native SharedPreferences before Firebase initializes. (Superseded by v0.11.3 which corrects the timing.)

---

## [0.11.1] — 2026-04-25

### Added
- **Phone Number Authentication** — Full SMS-based authentication flow alongside existing Google and email sign-in.
  - `AuthService`: `verifyPhoneNumber`, `signInWithPhone`, `linkPhoneNumber`, `changePhoneNumber`
  - `PhoneAuthScreen` with three modes: sign-in, link to existing account, change number
  - `OptionalEmailPromptScreen` — prompts phone-only users to add a recovery email address
  - Auth gate updated to allow phone-verified users through
  - Login screen: "Continue with Phone Number" button
  - Profile screen: auth-driven phone field (shows verified number, link button, or change button)
  - Delete account: re-authenticates phone users via fresh OTP before deletion
  - `ProfileService.deleteAccountPhoneAuth()` for phone-based account deletion
  - Full localization for all phone auth strings in English + Bahasa Indonesia
- **Notification schedule: exact alarm permission warning** — `exact_alarms_not_permitted` `PlatformException` is now caught and shown as a user-friendly snackbar instead of crashing.
- **Notification schedule: change detection** — Save button is visually greyed out and shows "No settings were changed" when tapped with no changes; snapshots settings on load for comparison.

### Fixed
- **Phone auth input** — Phone number field now accepts digits only, enforces max 13 digits, and requires at least 9 digits before enabling Send OTP.

### Removed
- **Auto-show existing streak dialog on home screen** — Was shown every app open which felt intrusive. Dialog is still accessible contextually when starting a new challenge via `ChallengeWarningDialog`.

---

## [0.11.0] — 2026-04-23

### Fixed
- **Challenge Mode eligibility** — Timers above 10s (15–20s, etc.) no longer count as Challenge Mode.
- **Challenge start Save Schedule black screen** — Removed unsafe double-pop navigation; saving returns safely.

### Changed
- **New Challenge Mode schedule locks** — Starting a new challenge now locks:
  - Active days (locked during the challenge)
  - “Send at any time” choice (locked for the whole challenge; start/end time is only editable when it’s OFF)
- **Challenge gameplay wiring** — Challenge Mode now visibly affects the question experience:
  - Shows “Challenge Day X/Y”
  - Wrong answer triggers challenge failure handling
  - Completion triggers the challenge completion flow and rewards

### Improved
- **Challenge notifications** — Scheduled notifications show a clearer Challenge Mode accent while a challenge is active.

---

## [0.10.0] — 2026-04-21

### Added
- **Display Name Personalization** — New dialog prompts users to set their display name on app launch (new users) or first app open (existing users without name).
  - Real-time character validation (letters, numbers, spaces, hyphens, underscores only; max 50 chars)
  - Google Safe Browsing API integration for profanity detection (stub, ready for full implementation)
  - Firebase Auth displayName sync + Firestore backup for multi-device consistency
  - Non-dismissible dialog for new users ensures all users have a display name
  - Welcome message on home screen displays personalized greeting: "Welcome, [Name]"
  - Full localization: English + Bahasa Indonesia

- **Challenge Mode** — High-difficulty 7-day or 14-day streaks with strict rules and cosmetic rewards.
  - **Rules:** Must answer ALL questions correctly (no mistakes), timer locked to 5-10 seconds, notification frequency locked, consecutive day completion required
  - **Free-tier Rewards:** +1 question slot per 7-day completion, +1 question + 1 category slot per 14-day completion (repeatable, max 200 questions / 20 categories)
  - **Premium Rewards:** 🏆 Unlock badge (shows completion count), 👑 Progressive titles (Challenger → Champion → Legend), 🔥 Special gold-bordered notification during challenge
  - **User Flow:** Frequency selection dialog (1-50 questions/day) → Warning dialog with all rules → Challenge begins with locked settings
  - **Failure Handling:** Wrong answer = instant exit + streak reset + all locks removed. Missed day (>1 day gap) auto-detected and fails challenge.
  - **Existing Streak Dialog:** Users with active streaks choose to keep old rules or start fresh challenge
  - Full Firestore persistence and multi-device sync
  - Full localization: English + Bahasa Indonesia

- **Increased Daily Notification Limit** — Expanded from 10 to 50 questions per day for more granular notification scheduling.
  - Slider range: 1-50 questions/day (previously 1-10)
  - Safety verified: 50 notifications in 60 minutes = 1.2 minute spacing (exceeds 1-minute minimum)
  - Locked during challenge mode (frequency set at challenge start)

---

## [0.9.0] — 2026-04-20

### Added
- **Profile Page** — New 4th tab in bottom navigation bar with essential account management features.
  - View email address (read-only, sourced from login provider)
  - Subscription status display (Free/Premium badge with color coding)
  - Change password button (email users only, hidden for Google sign-in users)
  - Delete account button with two-step re-authentication flow (supports both email and Google authentication methods)
- **Welcome message on home screen** — Personalized greeting using user's display name from Firebase Auth (e.g., "Welcome to Agustiar").

### Changed
- **Simplified profile page** — Removed editable name/phone fields (not used in the app) to reduce unnecessary complexity and Firestore writes.
- **Removed profile picture feature** — Profile picture upload removed to avoid Firebase Storage paid tier requirement. Email and subscription features still available.

### Fixed
- **Change Password dialog layout overflow** — Wrapped dialog content in `ConstrainedBox` + `SingleChildScrollView` to prevent confirm password field from becoming hidden when keyboard appears on Xiaomi devices.
- **Profanity check not working** — Implemented actual profanity detection with 20+ English and Indonesian words (including "fuck", "kontol", "memek", etc.). Previously was a stub that always returned false.
- **Display name mismatch between home screen and profile** — Now syncs Firebase Auth `displayName` when profile is updated in Firestore, ensuring both data sources stay in sync.
- **Home screen not updating after profile name change** — Added `FirebaseAuth.currentUser.reload()` call after profile update to refresh local auth state, ensuring home screen displays the latest name on navigation back.

---

## [0.8.18] — 2026-04-20

### Fixed
- **TextEditingController 'used after dispose' crash in feedback dialog** — Deferred controller disposal until after frame completion using `WidgetsBinding.addPostFrameCallback()` to prevent the controller from being accessed during dialog closing animation.

---

## [0.8.17] — 2026-04-20

### Added
- **Configurable category limits** — Free users limited to 1 custom category, premium users to 20. All limits tunable via Firebase Remote Config.
- **Configurable question limits** — Free users limited to 20 questions, premium users to 200 (changed from unlimited). All limits tunable via Firebase Remote Config.
- **Warning thresholds with color coding** — Category limits show amber warning at 18/20 (90%), question limits show amber at 195/200 (97.5%). Count pills transition gray → amber → red as users approach and reach limits.
- **Character limits on question and answer fields** — Questions limited to 200 characters, answers to 500 characters. Flutter renders live character counters below each field.
- **Show/hide password toggles** — Eye icon button on login and signup screens allows users to reveal password before submission.
- **Count pill displays for all users** — Both free and premium users now see question count with appropriate limits and thresholds. Premium users see category count in Manage Categories screen; free users see count showing 1/1 at limit.
- **Remote Config integration** — All limits (free_question_base, premium_question_limit, free_max_custom_categories, premium_max_custom_categories, category_warning_threshold, question_warning_threshold) now live in Firebase Remote Config with sensible defaults, allowing server-side tuning without app updates.

### Changed
- **Premium question limit** — Changed from unlimited (9999) to 200 questions max. This is a breaking change but intentional to prevent abuse and ensure fair limits for all premium users.

---

## [0.8.16] — 2026-04-20

### Added
- **Bahasa Indonesia (i18n)** — Full Indonesian localization across every screen, dialog, notification, and error message. Language can be switched at runtime from Settings.
- **GitHub Actions CI/CD** — Automated pipeline on version tags: `flutter analyze`, `flutter test`, debug APK build, Android App Bundle, and GitHub release creation.
- **Single-device policy note** — Informational text in Settings under Sync explaining that only one device can be active at a time and that signing in elsewhere auto-signs out the current session.

### Fixed
- **Sign-out stuck on current screen** — Restructured `AuthService.signOut()` with a `finally` block so Firebase sign-out and the UI callback always execute, even if the backup or DB clear throws.
- **Data loss on first email login** — `_HomeGate._initFlow()` now queries Firestore directly when local data is absent, so existing cloud data is restored before showing the home screen instead of redirecting to onboarding.
- **HomeTab not refreshing after restore** — Added a `DatabaseHelper.onDatabaseUpdated` listener in `_HomeTabState` so the home screen reflects synced data immediately after `performRestore()`.
- **Device ID not claimed after restore** — `SyncService.performRestore()` now writes `last_active_device_id` to Firestore after a successful restore, preventing the old device from retaining its claim.
- **Email login not initializing session** — `AuthService.signInWithEmail()` now calls `initializeUserSession()` (RevenueCat login + cloud restore) for verified users, matching the behaviour of Google sign-in.
- **Auth race condition on email login** — Force-reloads the Firebase user from the server after sign-in to catch accounts deleted in the console before proceeding.
- **Time picker minutes resetting to :00** — Auto-computed end time now preserves the originally picked minutes instead of always rounding down to the hour.
- **Indonesian timer unit showing "d"** — Replaced placeholder `{seconds}d` / `{threshold}d` with `{seconds} detik` / `{threshold} detik` across all five affected ARB strings.
- **Preset chip overflow for long Indonesian labels** — Wrapped each `_PresetChip` in `Expanded` so "Akhir Pekan" and other long labels scale to fit instead of overflowing.
- **Time picker appearance in Indonesian locale** — Forced English locale inside the `showTimePicker` builder so the AM/PM dial always renders correctly regardless of the app language.
- **Deleted questions reappearing after restore** — Sync restore no longer re-inserts questions that were deleted by the user.
- **Notification badge count stuck** — Badge count now updates correctly after answering a notification question.
- **Google/email sign-in parity** — Both providers now go through the same post-login initialization path.

---

## [0.8.0] — 2026-04-19

### Changed
- **BREAKING:** Replaced multi-device real-time sync with single active device model
  - Only one device per user can be logged in at a time
  - Users on multiple devices will be silently logged out on next app open
  - Cloud Firestore now acts as backup-only, not real-time sync
  - Eliminates data loss bugs from destructive reconciliation
  - Simplified codebase by removing ~150 lines of complex sync logic

### Removed
- `SyncService.startRealtimeSync()` method
- `SyncService._applyRemoteChanges()` method
- Firestore snapshot listeners for real-time category/question/score updates
- Auto-sync debounce timer (replaced with manual backup on logout/update)

### Fixed
- Fixes issue #7: Deleted questions no longer restored on sync
- Fixes issue #8: Data loss when clearing app data and logging in again

---

## [0.7.0] — 2026-04-08

### Added
- **Mandatory Permission Guard** — Enforces notification access at the app root; the app is now locked behind a requirement screen until permission is granted, ensuring core functionality is never skipped.
- **Differentiated Undo** — The Undo feature now behaves differently based on context:
    - **Organic Notifications**: Limited to exactly 1 use per day to preserve the challenge.
    - **Practice & Tests**: Unlimited uses allowed for learning.

### Fixed
- **Xiaomi Notification Reliability** — Implemented a proactive permission request on app startup (`main.dart`) and bumped test notifications to Max priority to bypass MIUI/HyperOS background restrictions.
- **Backup-on-Logout Race Condition** — Hardened the sign-out flow to force a final cloud backup completion before clearing local data.
- **Auth Restoration Logic** — Fixed a bug where `is_premium` status wasn't pulled from Firestore during the initial device login/restore.

### Improved
- **Contextual UI Feedback** — Unified and refined the wording after answering questions:
    - Organic: "Score recorded! Closing in a moment..."
    - Practice: "Next question?" / "Keep practicing!"
    - Test: "Closing in a moment..."
- **Settings UX** — Settings sheet now automatically closes when firing a test notification.
- **Debugger Cleanup** — Removed redundant OS-level alarm lists to focus on application logic mirror logs.

---

## [0.6.0] — 2026-04-08

### Added (Phase 5 — Subscriptions)
- **Subscription Foundation** — Integrated `in_app_purchase` and synced premium status from Firestore.

## [0.5.2] — 2026-04-07

### Added (Phase 4 — Cloud Sync & Multi-Device)
- **Bidirectional Real-time Sync** — Integrated Firestore Snapshots; changes made on one device reflect instantly on others logged into the same account.
- **Streak Synchronization** — Timer challenge streaks and bonus question slots are now backed up and synced across devices.
- **Manual Refresh** — Added a "Sync Data Now" button in settings for on-demand cloud retrieval.
- **Seamless Device Switching** — New installs automatically detect cloud data during login and bypass the onboarding flow.

### Fixed
- **Sync Robustness** — Hardened data models to handle legacy cloud data and prevent "Null" cast errors during restoration.
- **Logout UI Flow** — Fixed a bug where the UI didn't reset to the login screen after signing out.
- **Privacy & Cleanup** — Ensured cloud listeners stop and all local data is purged upon logout to prevent account leakage.

## [0.5.1] — 2026-04-07

### Changed
- **Email Templates** — Customized sender name, from address, and domain for a professional feel.
- **Authentication UX** — Resolved layout overflow in the settings bottom sheet, fixed the forgot password flow, and professionalized system email templates.
- **Email Authentication** — Added dedicated Login and Sign-up screens for email-based accounts.
- **Sync Preparation** — Migrated database to include `updated_at` timestamps for conflict resolution.
- **Auth Refinement** — Focused on Google and Email login; removed Facebook integration.

## [0.5.0] — 2026-04-07

### Added
- **Authentication Foundation** — Integrated Firebase Core and Auth dependencies.

## [0.4.3] — 2026-04-06

### Fixed
- **Analytics Layout** — Anchored the subscription CTA directly below the "By Category" header to prevent layout shifting as categories are added.
- **Toast Logic** — Harmonized feedback messages between notification-tap flow and in-app practice flow.

---
## [0.4.0] — 2026-04-05

### Added
- **Cheat Prevention** — Notification alerts now hide the question text until the 
  app is opened, ensuring the timer challenge cannot be bypassed.
- **Question Repeating** — If the requested daily frequency exceeds the number of 
  available questions, the app will now repeat questions to fulfill the schedule.

### Fixed
- **Sunday Scheduling Bug** — Fixed an issue where Sunday slots were not being 
  registered correctly in some timezones.
- **Notification Persistence** — Removed notification grouping that caused all 
  alerts to disappear when only one was opened.
- **Toast Logic** — Corrected feedback messages for Practice vs. Scored modes.
- **Analytics Layout** — Pinned the subscription lock section directly below the 
  category header to prevent it from shifting with list growth.

---
## [0.3.1] — 2026-04-05

### Added
- **Developer Debug Mode** — Access a hidden notification debugger by tapping the 
  "Notification Schedule" title 7 times.
- Added logic to mirror notification schedules to local storage for inspection.

---

## [0.3.0] — 2026-04-05

### Added
- **Battery optimisation whitelist** (`REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`) —
  the app now shows a one-time Android system dialog ("Allow app to always run
  in background?") immediately after notification permission is granted during
  onboarding. This ensures notifications are never blocked by Xiaomi's battery saver.
- Existing users (app update) are prompted automatically on next launch via a
  post-frame callback in `main.dart`.
- Battery optimisation fix card in Notification Settings — shown only when the
  whitelist was denied; lets users re-request at any time.

### Fixed
- **Critical** — App showing blank screen on launch: Fixed a deadlock where the 
  app got stuck waiting for the notification system. The app now opens immediately.
- **Critical** — Notifications clumping: Notifications are now spaced out properly 
  throughout the day instead of appearing all at once.
- **Critical** — Duplicate questions: If a question is already waiting in your 
  notification tray, the app will now update the existing card instead of creating a duplicate.
- **Critical** — Background Scheduler: Fixed a "WorkManager" crash that prevented 
  the app from automatically refreshing the next 7 days of notifications.

### Improved
- Added support for Android 13+ "Predictive Back" gestures.
- Optimized scheduling speed to prevent the app from lagging when saving settings.

---

## [0.2.0] — 2026-04-03

### Added
- **WorkManager background rescheduler** — rebuilds the 7-day notification
  window every 6 hours even when the app is not open; survives Doze mode,
  process death, and device reboots (`workmanager` package)
- **MIUI / HyperOS notification guide** — Xiaomi devices show a step-by-step
  tutorial immediately after onboarding and via a persistent card in
  Notification Settings; step 1 button launches Background Start settings
  directly via `android_intent_plus`, step 2 opens app info for Power setting
- `NotificationScheduler` — pure scheduling logic extracted from
  `NotificationService`; fully unit-testable with no platform channels or DB
- 18 new unit tests for `NotificationScheduler` (43 total suite tests pass)
- Onboarding notification page now matches the settings screen exactly:
  Daily / Weekdays / Weekends preset chips, individual square day chips,
  and time picker rows with sun/moon icon containers
- Active days section visible regardless of "Anytime" vs "Set time range"
- "Skip for now" button on the notification onboarding page when permission
  is denied, so users are never stuck
- Back buttons on onboarding sub-pages (Your First Question and Notifications)
- Default active days set to Daily in onboarding
- General category pre-selected by default in the Your First Question page

### Fixed
- **Critical** — Notifications stop after 7 days if the app isn't opened:
  WorkManager now reschedules automatically in the background
- **Critical** — Notifications never delivered on Xiaomi 15 / Xiaomi 12T:
  `tz.local` defaulted to UTC; fixed by calling `setLocalLocation()` with the
  device's real IANA timezone at startup
- **Critical** — `AndroidScheduleMode.exactAllowWhileIdle` silently failed
  on Android 12+ without the "Alarms & Reminders" grant; switched to
  `inexactAllowWhileIdle`
- Onboarding resets to page 1 after returning from Android notification
  settings: draft now persisted to SharedPreferences and restored on cold start
- Onboarding page state (question, answer, category) lost when navigating back
  after touching the category dropdown: fixed with `AutomaticKeepAliveClientMixin`
- Practice Now sessions no longer add to score history or streak
- Test notification no longer records a score entry or counts toward streak
- End time validation false positive: start 1:12 PM + end 1:15 PM (same hour)
  incorrectly showed "End time must be after start time"
- Default active days fallback in scheduler corrected from weekdays to daily
- Category dropdown in Add Question no longer shows locked/dimmed items

### Changed
- `scheduleNotifications()` now fetches all questions in one DB call instead of
  N per-slot queries — cleaner and faster
- Free plan category use limit removed — questions can be added to any category
  freely (1 custom category creation limit remains)
- `SCHEDULE_EXACT_ALARM` / `USE_EXACT_ALARM` removed from AndroidManifest
### Removed
- `freeCategoryLimit`, `getCategoryLimit()`, `canUseCategory()` from PlanService
- Locked dropdown item logic in Add Question screen

---

## [0.0.0] — 2026-04-02 · feature/free-limits → develop → main

### Added
- **Category management screen** — create custom categories with an emoji
  picker, rename, delete (if no questions attached)
- Default categories (General, Work) are locked and hidden from
  management screen; identified via `is_default` DB column (migration v3)
- **Challenge Mode** — timer ≤ 20s activates streak tracking and bonus
  question slots; dynamic fire emoji display (1 dimmed / 1 / 3 large)
- Timer challenge card on home screen taps through to notification settings,
  auto-scrolling to the timer section
- FAB redesigned as single "+" that opens an add-menu bottom sheet with
  "New Question" and "New Category" options
- Post-settings permission check: spinner + "Checking notification
  permission…" text while verifying on return from Android settings
- `WidgetsBindingObserver` in onboarding notification page so permission
  is re-checked only when the user actually returns to the app (not when
  Settings opens)

### Fixed
- **Critical** — Notifications never delivered: `tz.local` was defaulting
  to UTC because `setLocalLocation()` was never called; added
  `flutter_timezone` package and set correct device timezone on init
- **Critical** — `AndroidScheduleMode.exactAllowWhileIdle` silently failed
  on Android 12+ without the special "Alarms & Reminders" user grant;
  switched to `inexactAllowWhileIdle` (no special permission needed)
- Notification permission "Try again" did nothing: `AppSettings.openAppSettings()`
  resolves its Future immediately when Settings opens, not when user returns;
  fixed with `WidgetsBindingObserver.didChangeAppLifecycleState`
- Onboarding overflow by ~25px on Xiaomi 15: moved animation wrappers
  (FadeTransition/SlideTransition) outside SingleChildScrollView
- Feature chips overflow on welcome page: Row → Wrap
- `use_build_context_synchronously` warning in Add Question after async gap

### Changed
- App package renamed `com.example.random_recall` → `com.inkpebble.randomrecall`
- Challenge threshold: only timers ≤ 20s count for streak/bonus (not 90s)
- DB version bumped to 3; `is_default` column added to categories table
- Category seeding reduced to 2 defaults (General + Work)
- Free plan: 1 custom category creation limit (`freeMaxCustomCategories = 1`)
- `SCHEDULE_EXACT_ALARM` / `USE_EXACT_ALARM` removed from AndroidManifest

### Removed
- "+ Category" chip from question list filter row

---

## [0.0.3] — feature/notification-schedule

### Added
- Notification schedule settings screen with time window, frequency slider,
  active days picker with Daily / Weekdays / Weekends presets
- 7-day fresh notification scheduling (one-time slots, no repeating alarms)
- Response timer slider (0–90s in 5s steps) in notification settings
- Streak tracking: 7-day consecutive challenge streak earns +1 question slot
- Streak milestone dialog at 7-day streak
- Test notification button in settings bottom sheet

### Fixed
- Repeat question back-to-back: questions already used in same day or same
  week are deprioritised when picking notification slots

---

## [0.0.2] — feature/analytics

### Added
- Analytics screen with correct/wrong breakdown per category
- Blurred locked section for free users (premium teaser)

---

## [0.0.1] — feature/practice-improvements · feature/question-mgmt

### Added
- Practice Now button on home screen
- Add/Edit question screen
- Question list screen with category filter chips
- Answer flow screen (reveal answer, grade correct/wrong)
- Notification answer screen (shown when user taps a notification)

### Fixed
- App name display corrected

---

## [0.0.0] — Initial release

### Added
- SQLite database with questions and categories models
- Onboarding flow: welcome → first question → notification setup
- Home screen scaffold
- Notification service with basic scheduling

