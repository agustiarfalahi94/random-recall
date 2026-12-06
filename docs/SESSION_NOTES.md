# Session Notes — Random Recall (2026-08-06)

> Everything learned/done in the big release-readiness + bug-fixing session.
> Written so ANY new agent session (Zed, Claude Code, or other) can pick up
> where this one left off. Read this first.

---

## 1. Project at a glance

- **App:** Random Recall — Flutter quiz/notification app (questions + categories + score tracking, challenge mode, streak, ads — single full version, no subscriptions).
- **Version:** `0.14.1+54` (pubspec.yaml).
- **Stack:** Flutter 3.41.6 / Dart 3.11.4 · Firebase (Auth, Firestore, Storage, Analytics, Crashlytics, Performance, Remote Config, App Check) · AdMob (`google_mobile_ads`, **enabled**) · sqflite local DB · `provider` state mgmt · l10n EN/ID.
- **Model:** ONE full version — every feature unlocked for every user, no subscription, no IAP SDK. Ads are the only revenue.
- **Android:** package `com.inkpebble.randomrecall`, minSdk 24, R8 enabled, release keystore `android/app/release-keystore.jks` (gitignored), `key.properties` (gitignored).
- **Test device:** Xiaomi 15 · Android 16 · HyperOS 3.0.302.0 · timezone Asia/Kuala_Lumpur.

## 2. Git workflow (IMPORTANT)

- Remote: `github.com/agustiarfalahi94/random-recall` (private). **Default branch is `develop`** (by design — avoids accidental CI runs).
- Flow: work on `develop` → push → merge into `main` locally → push main → create annotated tag `vX.Y.Z` → push tag → **CI runs** (workflow triggers on `push: tags: [v*]` and PRs to develop/main; NOT on plain pushes).
- CI: `flutter analyze` (strict — infos/warnings fatal), `dart format --set-exit-if-changed lib/`, `flutter test --coverage`, `flutter build apk --debug`, then a GitHub Release with the debug APK.
- CI secrets in use: `GOOGLE_SERVICES_JSON` (base64), `DEBUG_KEYSTORE_BASE64`, and `REVENUECAT_API_KEY` (dart-define, release step only).

## 3. Release history (all 2026-08-06, all CI green)

| Version | What |
|---|---|
| 0.13.14 | Zero analyzer issues (69 fixed), formatting, dead code, streak-test Firebase fakes, RevenueCat key → `--dart-define`, root/jailbreak detection (informational: analytics + one-time warning) |
| 0.13.15 | Security batch: FLAG_SECURE screenshot blocking on quiz screens, anti-enumeration login, `allowBackup=false`, PostHog dead config removed, unused `http` dep removed, Firestore rules 100 KB write cap |
| 0.13.16 | Dependency update pass: Firebase majors (core 4 / auth 6 / firestore 6 / analytics 12 / crashlytics 5 / app_check 0.4 / remote_config 6 / storage 13 / performance 0.11), `flutter_local_notifications` 22, `google_mobile_ads` 9, `purchases_flutter` 10, `workmanager` 0.10, `device_info_plus` 13, `app_settings` 7 (8.x is SPM-only — skipped), `google_sign_in` 7, `timezone` 0.11, `flutter_lints` 6, `desugar_jdk_libs` 2.1.4. Skips: `intl` 0.20.3 (SDK-locked), `app_settings` 8 (SPM) |
| 0.13.17 | Google Sign-In fix (serverClientId + account linking), deferred AdMob init (cold start) |
| 0.13.18 | Black launch screen fix (v31 theme variants), shared CI debug keystore (upgradeable test APKs) |
| 0.14.1 | Debug ad/consent defaults fixed — debug builds serve ads with no `--dart-define` (`debugConsentGeography` default `disabled`), banner-load log added for logcat QA |
| 0.14.0 | **Single full version** — subscription tier removed (no paywall, no IAP, no entitlement), ads on for everyone with the UMP consent flow + Settings → Ad privacy, all AdMob IDs in one file, release-logs PII fixed, CI builds the Play AAB |
| 0.13.21 | **Ads switched OFF** (`kAdsEnabled = false`) — fixes typing lag in the question/answer fields caused by the AdMob platform view sitting above every screen |

**Current work (unreleased, on `develop`):** Sync & stability batch — tombstone-based deletes (`sync_deletions` table, schema v5), chunked ≤450-op backup (fixes the Firestore 500-op write cap) with tombstone-first writes + 30-day cloud score prune, paginated tombstone-aware restore (`_fetchAllDocs`, 500-doc pages, drops orphaned scores) + the `dataFound` fix (categories/scores-only users no longer pushed back to onboarding), `AuthService.isVerifiedUser` consolidation, random-OFFSET question query, root detection off the first frame. Tests: **105/105**. Version NOT bumped (still `0.13.18+49`) — changelog entry is under `[Unreleased]`.

Branches: `develop` & `main` in sync. Working tree should be clean after commits.

## 4. Google Sign-In (v7) — critical knowledge

- `google_sign_in` 7.x uses Android **Credential Manager** and **requires `serverClientId` passed to `GoogleSignIn.initialize()`** — it no longer reads it from google-services.json. Implemented in `AuthService._ensureGoogleInitialized()` (value mirrors oauth_client type 3 in `android/app/google-services.json`).
- **Silent `canceled` after picking an account = SHA-1 fingerprint not registered** in Firebase Console (Project settings → Your apps → Android → Add fingerprint). Registered fingerprints:
  - ~~CI test APKs: `D8:3D:DF:7A:0C:69:B8:AC:46:C6:B2:5B:43:F1:E6:6B:56:BF:5C:91`~~ — **obsolete (v0.13.21)**. CI never actually used this key: the `DEBUG_KEYSTORE_BASE64` step silently produced a *different random* fingerprint on every run (verified: v0.13.18 APK = `70:79:F3:E4:…`, 2026-08-13 APK = `08:47:8A:81:…`), so Google Sign-In could never work on a CI debug APK. CI no longer publishes debug APKs at all — build them locally, where the fingerprint below is registered. The `DEBUG_KEYSTORE_BASE64` secret is now unused and can be deleted.
  - Local debug builds: `A6:47:FF:68:C3:3F:36:3D:EC:6A:ED:76:C0:E9:94:89:DE:E0:64:E4`
  - Release keystore: `D3:A4:D2:EE:B9:94:1B:35:05:61:64:9B:ED:90:53:2E:96:8E:A0:BD`
- **`account-exists-with-different-credential`**: Google email already used by an email/password account → `AccountExistsException` → login dialog asks for the password → `linkGoogleToExistingAccount()` links both providers (v0.13.17).
- v7 only exposes `idToken` (no access token) — `GoogleAuthProvider.credential(idToken:)` is sufficient.

## 5. Build/signing gotchas

- **CI APK signature mismatch** ("App not installed" when updating): fixed by the shared debug keystore (`DEBUG_KEYSTORE_BASE64` secret decoded to `~/.android/debug.keystore` in the workflow). All CI APKs are now upgradeable over each other.
- **HyperOS blocks `adb install`** (`INSTALL_FAILED_USER_RESTRICTED`): push the APK to the phone (`adb push app-debug.apk /sdcard/Download/`) and install from the Files app, OR enable Developer options → "USB debugging (Security settings)" (needs Mi account).
- **Old plugins + AGP 8 / Kotlin 2**: `android/build.gradle.kts` has shims — namespace for `flutter_jailbreak_detection` (`appmire.be.flutterjailbreakdetection`) and per-plugin Kotlin `jvmTarget` matching each module's Java level (1.8 vs 17).
- Stale `GeneratedPluginRegistrant.java` in `android/app/src/main/java/io/flutter/plugins/` breaks builds after plugin upgrades → delete it or `flutter clean`.

## 6. Known runtime notes (Xiaomi 15 / Android 16)

- **Exact alarms**: `SCHEDULE_EXACT_ALARM` denied by default on Android 16 → user must grant manually (Settings → Apps → Random Recall → Special access → Alarms & reminders). Notifications still work inexactly.
- Black launch screen fixed (v31 styles now include `@drawable/launch_background`).
- `getActiveNotifications()` can return `[]` on MIUI/HyperOS — handled in `NotificationService` (badge logic relies on the mirror log + always fires the refresh event).
- Cold start 2–3 s in debug builds is normal (JIT + Firebase init); release builds are faster. AdMob init is deferred to the background.

## 7. Testing

- `flutter analyze` → 0 issues. `dart format --set-exit-if-changed lib/ test/` clean. `flutter test` → **77/77**.
- `test/core/streak/streak_service_test.dart` uses fake `FirebasePlatform` / `FirebaseAuthPlatform` (dev deps `firebase_core_platform_interface ^8.1.0`, `firebase_auth_platform_interface ^9.0.6`; classes `InternalUserDetails` not `PigeonUserDetails`).
- Useful: `adb logcat -s flutter -v time` (app logs only), `adb shell dumpsys package com.inkpebble.randomrecall | grep versionName`, `gh run list/watch -R agustiarfalahi94/random-recall`.

## 8. Still open (from the user's side)

- **AdMob — ads are ENABLED** (`kAdsEnabled = true`). Every user sees ads (single full version). Mechanics: UMP consent is gathered before the SDK is initialised (`canRequestAds` gates everything, see §12), banner hidden while the keyboard is up and on `AddEditQuestionScreen` (platform-view typing lag), interstitials after organic answers only (≤5/day, ≥10 min apart), exponential backoff on load failures (1 → 10 min), test-unit IDs in debug / placeholder release IDs until the real ones arrive.
  **IDs:** the production App ID (`ca-app-pub-5748487724665031~8799782807`) and banner unit (`ca-app-pub-5748487724665031/2809264532`) are configured in `lib/core/ads/ad_config.dart`; Gradle injects the App ID into the manifest for release/profile, debug keeps Google's sample IDs. **Still required:** a production **interstitial** unit ID (currently a placeholder, so interstitials are skipped rather than failing) and a **message published in AdMob → Privacy & messaging** so the consent form and the Settings → Ad privacy row have something to show.
  **Local UMP testing:** the debug geography defaults to `disabled` (the device's real region), so a plain `flutter run`/debug APK **serves ads without any define**. To test the consent form and the Settings row from a region Google does not treat as consent-required, run `flutter run --dart-define=UMP_DEBUG_GEOGRAPHY=eea` (or `us`) — that only shows a form once a message is published in AdMob → Privacy & messaging; the stored consent is only cleared by wiping the app's data (the device must be listed in `AdMobConfig.testDeviceIds`).
- **No IAP / no entitlement** — RevenueCat and `purchases_flutter` were removed. Do not add a client-trusted `is_premium` flag back (it used to be restored from the user-writable Firestore doc, i.e. self-grantable).
- **iOS**: dependency upgrades changed iOS plugin versions — run `flutter build ios --no-codesign` to validate before any iOS release. **STATUS: explicitly deferred — iOS is not a near-term target ("maybe next year, maybe never"). Do NOT spend time on iOS validation unless the user says they're targeting iOS.** (Note: `app_settings` 8.x was skipped because it requires Swift Package Manager; revisit that choice only if iOS becomes real.)
- **Play Store**: release signing exists locally; CI release signing + Play upload steps are commented out in the workflow ("FUTURE" section in `CI_CD_SETUP.md`). Data Safety form + privacy policy needed.
- Firestore rules: deployed ✅. The 100 KB write cap that was live from 2026-08-06 is removed, because it blocked every write (section 44b).
- **Device test 2026-11-14 (Xiaomi 12T / 22071212AG, Android 15, Wi-Fi):** installed the `0.14.0+53` debug APK. With Private DNS set to `dns.adguard.com` **no ad can load** — GMS logs `CronetUrlRequest: net::ERR_CONNECTION_REFUSED` and `Ad failed to load : 0`, because AdGuard refuses the ad domains. Turning Private DNS off fixes it immediately. With it off: `canRequestAds=true`, `banner loaded (320x50)`, and the banner is visible on Home, Settings and Profile, absent on the question screen (`enterExcludedScreen()`), and back on Home after closing it. Question-screen screenshots are black **by design** — `MainActivity` sets `FLAG_SECURE` around quiz screens via `lib/core/utils/screen_security.dart`; use `uiautomator dump` (`grep 'Test Ad'`) to verify the banner structurally instead of `screencap`. Note: the "Ad privacy settings" row does not appear in Settings while the debug geography is `disabled` and no consent message is published — that is the documented UMP behaviour, not a bug.
- **Production-readiness audit (2026-11-13) — code is launch-ready, the release package is not.** Verified good: per-user Firestore rules with default deny, App Check wired (Play Integrity in release), no keystore/`google-services.json`/`key.properties`/`.env` in git, `targetSdk 36` / `minSdk 24` / `versionCode 52`, Crashlytics + Analytics wired, seven maintained docs. Still open: **Play App Signing SHA-1 not registered in Firebase** (Google Sign-In will fail for Play installs — the top blocker), App Check *enforced* per product in the Firebase console, real AdMob IDs + a published consent message, privacy-policy and account-deletion URLs, Data Safety form, store assets, closed testing (12 testers / 14 days). CI now also builds the Play AAB on `v*` tags. PII in release logs and the dead RevenueCat proguard keeps were fixed in the same pass.

## 9. Files map (key ones)

- `lib/main.dart` — startup init order (device id → Firebase → AppCheck → crash/perf/remote config → root detection → streak → premium → ads deferred).
- `lib/core/auth/auth_service.dart` — AuthService, AccountExistsException, Google v7 flow.
- `lib/core/notifications/notification_service.dart` — scheduling (named-param API of v22), channel migration, mirror log, badge logic.
- `lib/core/notifications/notification_scheduler.dart` — pure slot computation (heavily unit-tested).
- `lib/core/database/database_helper.dart` — schema v5 + `sync_deletions` tombstone journal table (categories/questions deleted locally get a journal row; the next backup deletes those cloud docs).
- `lib/core/sync/sync_service.dart` — Firestore backup/restore; chunked ≤450-op tombstone-aware backup (delete-first, 30-day score prune) + paginated tombstone-aware restore via `_fetchAllDocs` (500-doc pages, skips tombstoned docs, drops orphaned score records); device-claim write historically hit permission-denied when rules weren't deployed.
- `lib/core/ads/ad_service.dart` — `kAdsEnabled` kill switch (currently `false`), premium gating, banner/interstitial, daily caps.
- `lib/core/utils/screen_security.dart` + `MainActivity.kt` — FLAG_SECURE channel.
- `lib/core/services/root_detection_service.dart` — jailbreak/root detection (informational).
- `android/build.gradle.kts` — plugin compat shims (namespace + JVM targets).
- `docs/SESSION_NOTES.md` — this file.

---

## 10. PLAY STORE RELEASE RUNBOOK (when the user says "release to Play Store")

This is the checklist for taking the current app state to production. Most items
are prerequisites the USER must do in consoles; the agent's job is to prepare
and verify everything on the code side and walk the user through the console steps.

### A. Agent-side (code/CI — do these when asked to "prepare release")

1. **Run the full validation**: `flutter analyze` (0 issues), `dart format --set-exit-if-changed lib/ test/`, `flutter test` (165/165).
2. **Bump version** in `pubspec.yaml` (e.g. `0.13.19+50`) + add a `CHANGELOG.md` entry for it.
3. **Build the release AAB locally** and verify it compiles + is obfuscated:
   ```bash
   flutter build appbundle --release --obfuscate --split-debug-info=build/debug-info --dart-define=REVENUECAT_API_KEY=<real key>
   ```
   Keep `build/debug-info` for symbolication of Crashlytics stack traces.
4. **Release-signing in CI (optional but recommended)**: add GitHub secrets `KEYSTORE_BASE64` (base64 of `release-keystore.jks`) and `KEYSTORE_PROPERTIES` (contents of `key.properties`); uncomment the "Build App Bundle (release)" + Play upload steps in `.github/workflows/flutter-build.yml` (they're already drafted in the "FUTURE" section).
5. **Verify tag flow**: merge develop → main → tag `vX.Y.Z` → CI runs → GitHub Release created.
6. **Push the AAB** to the user (or let CI upload it to the Play Console internal track).

### B. User-side prerequisites (consoles — the user must do these)

1. **AdMob** (apps.admob.com) — **note: ads are currently switched off via `kAdsEnabled = false`; flip it back to `true` as part of this step**: create account → register app `com.inkpebble.randomrecall` → create **banner** + **interstitial** ad units → give the agent the real IDs to replace in `lib/core/ads/ad_service.dart` and the manifest `APPLICATION_ID` meta-data (currently Google test IDs → real ads need real IDs; also add the user's device as a test device in `RequestConfiguration.testDeviceIds` while developing).
2. **No IAP setup needed** — the subscription tier was removed; ads are the only revenue stream. (RevenueCat is no longer a dependency, and the old `REVENUECAT_API_KEY` secret can be deleted.)
3. **Firebase console**: verify App Check **enforcement is ON** for Firestore (release uses Play Integrity — already coded); the release SHA-1 fingerprint `D3:A4:D2:EE:B9:94:1B:35:05:61:64:9B:ED:90:53:2E:96:8E:A0:BD` must be registered (for Google Sign-In on the release app).
4. **Play Console** (play.google.com/console): create app → **Data Safety form** (collects: email/phone for auth, analytics, ads; no financial data unless subscriptions live) → **Privacy policy URL** (host anywhere) → store listing (icon 512×512, feature graphic, screenshots, short/full description EN + ID) → content rating questionnaire → set pricing (free; IAP available).
5. **App signing in Play Console**: Play App Signing will be used — upload the AAB; Play generates/reuses the upload key. The app's signing key stays `release-keystore.jks` for the first upload; after that Play manages updates.
6. **Testing**: upload the AAB to the **Internal testing** track first → install via the opt-in link on the test device → run the priority scenarios from `QA_TEST_SCENARIOS.md` → then Closed → then Production (phased rollout 10-25-50-100%).

### C. Post-launch checks (agent + user)

1. Confirm **Crashlytics + Analytics** events arrive (launch the release build and check Firebase console live view).
2. Verify **Play Integrity App Check** passes (Firebase App Check console shows Play Integrity tokens).
3. Test **Google Sign-In on the release build** (fingerprint D3:A4… registered — Step B3).
4. Keep `CHANGELOG.md`, `CI_CD_SETUP.md`, and this file in sync for every subsequent release.
5. Monitor subscription/entitlement events in RevenueCat after any purchase flow is enabled.

---

## 11. CURRENT WORK — resume point (2026-08-07)

> If you are a fresh agent session, this is where work stands. Read this before anything else.

**Interactive spotlight tutorial — REDESIGNED, ENABLED, on-device-tested.**

- Design spec: `docs/superpowers/specs/2026-08-06-interactive-tutorial-design.md`
- Implementation plan: `docs/superpowers/plans/2026-08-06-interactive-tutorial.md`
- **How it works now (stable):** real target widgets are wrapped in `Showcase(key: ..., child: ...)` via `TourTarget` (`lib/widgets/tour/tour_overlay.dart`); `TourOverlay` hosts the controller + step logic around the HomeScreen Scaffold; `TourService.enabled = true`. Every step locks the screen (`disableBarrierInteraction: true` everywhere — the default barrier tap calls `next()` and used to advance the tour without doing the step's real action). Steps 1–8: practice → Questions tab → + FAB (tap-to-advance — fires no real action) → Analytics tab → Home tab → settings gear (sheet opens via `onOpenSettings` callback, only advances when it actually opened) → text overlay over the sheet → done overlay (button says **Finish**; step 7 keeps Skip). Placeholder showcases for steps 7/8 are `Showcase.withWidget(container: SizedBox.shrink())` + the global Skip action is hidden for them, so no stray white tooltip bubble can render.
- **CRITICAL Dart 3.11 gotcha (root of several "tour does nothing/double-advance" bugs): switch statement cases FALL THROUGH without `break`.** Every switch with non-empty cases must end each case with `break`/`return`. Verified empirically with a standalone snippet. All tour switches now have explicit breaks.
- **Do NOT reuse a target's GlobalKey on a showcase** — showcaseview attaches its key to an internal child; shared keys corrupt the element tree ("RenderBox was not laid out"). One key per showcase, created once in `TourService` (never `GlobalKey()` inline in a getter).
- Debug aids: `TourOverlay` logs every transition (`Target tapped —`, `tabSwitch … → index`, `runAction … fired=`, `onOpenSettings threw`). `TourService.resetCompleted()` re-enables auto-start.
- **Notifications exact-alarm fix (v0.13.20)** — `canScheduleExactNotifications()` check with `inexactAllowWhileIdle` fallback + per-alarm retry. **User still needs to confirm an organic (scheduled) notification actually fires** — pending on-device verification.

**Auth/session fixes (v0.13.20, all on local `develop`, NOT pushed):**
- `main.dart` no longer signs out on transient `currentUser.reload()` failures — only definitive account errors (`user-not-found`, `user-disabled`, `invalid-user-token`, `user-token-expired`).
- `_HomeGate._checkActiveDevice` no longer silently signs out on a cloud/local device-ID mismatch (fresh installs + failed claim writes caused a logout loop) — it re-claims the current device instead.
- `SyncService`: full score history is backed up (30-day window + cloud prune REMOVED — analytics data must survive logout/login); `performBackup` returns success/failure; sign-out backup budget is 20 s and local data is kept when it fails; initial-login restore uploads local data BEFORE the wipe (pre-wipe backup, gated by `SyncService.localDataOwnerKey` marker so accounts never mix).

**GitHub distribution (v0.13.20):** the workflow now builds a **release APK** signed with the release keystore and attaches `RandomRecall-vX.Y.Z.apk` to GitHub Releases (debug APK kept alongside for internal testing). This is what makes Google Sign-In work for downloaders (Credential Manager validates the signing-cert SHA-1; release fingerprint `D3:A4:…` is registered). **USER TODO (one-time):** add secrets — `base64 -i android/app/release-keystore.jks | gh secret set KEYSTORE_BASE64` and `gh secret set KEYSTORE_PROPERTIES < android/key.properties`. The build job fails loudly if they're missing. Release APK verified locally (R8 + signing) on 2026-08-07.

**NOT RELEASED YET:** everything above is on local `develop` only (CI outage from 2026-08-06 is over — the earlier `v0.13.19` tag was deleted; `v0.13.20` tag was pushed but its CI never ran). Next: user confirms the organic notification fires → push develop → merge to main → tag `v0.13.20` → CI runs (now also producing the distribution APK).

---

## 12. Full-version pivot (2026-11-13) — premium removed, ads switched on

> Read this before touching monetization, feature gating, or `ad_service.dart`.

**Decision.** Random Recall ships as **one full version**: every feature is
unlocked for every user, there is no subscription and no IAP. Ads are the only
revenue stream. This removed the need for a paid-product setup in the Play
Console (which matters because the app is published through a friend's Play
developer account while the AdMob account and its payouts stay with the owner).

**What was deleted**
- `lib/core/plan/plan_service.dart`, `lib/core/plan/subscription_service.dart`
  (the whole `lib/core/plan/` directory), `lib/screens/settings/subscription_screen.dart`,
  `lib/widgets/upgrade_bottom_sheet.dart`.
- Dependency `purchases_flutter` (RevenueCat), the `REVENUECAT_API_KEY`
  `--dart-define`, the CI secret reference, and the `.env.example` entry.
- 50 orphaned ARB strings per language (paywall, premium perks, plan-limit
  pills, subscription chip, analytics upsell) — including `premiumPerkUndo`,
  which claimed a "rewarded" undo that never existed.
- The unused plan-limit getters in `remote_config_service.dart`
  (`notifFrequencyFree` stays: `notification_service.dart` uses it).

**Behaviour changes**
- No question/category caps; the count pills show a plain count
  (`questionCountTotal` / `categoryCountTotal`, EN + ID).
- Undo is always available after a wrong answer — no premium gate, no
  once-per-day limit (`undoOncePerDay` string deleted, `undoButton` used).
- The notification question screen no longer auto-closes after a **wrong**
  answer (it stays open so Undo is reachable); it still auto-closes after a
  correct one.
- Challenge completion always awards badge + title. The bonus question/category
  bookkeeping inside `StreakService` was kept at first (the tests asserted it)
  but was removed in the simplification pass below — it gated nothing once the
  caps were gone.
- `is_premium` is no longer read, written, or restored. **It used to be
  restored from the user's own Firestore document, which the client can write**
  — i.e. a free-premium exploit. Do not reintroduce any entitlement that the
  client itself can set.

**Ads (`lib/core/ads/ad_service.dart`)**
- `kAdsEnabled = true`; the banner is shown to everyone, `AdService.initialize()`
  takes no arguments.
- Banner is unmounted while the keyboard is up, and `AddEditQuestionScreen`
  calls `enterExcludedScreen()` — this is what prevents the v0.13.20 typing lag
  from returning now that ads are always on.
- Banner reload failures back off 1 → 10 min (exponential) instead of a fixed
  60 s retry.
- Test-device IDs are `kDebugMode`-only.

**Simplification pass (paywall leftovers)**
- `StreakService.completeChallengeMode(int duration)` and
  `recordChallengeAnswer({required bool isCorrect})` no longer take
  `isPremiumUser`. Every completer gets the badge and a title; those are the
  only rewards left.
- Deleted the bonus-slot machinery: `questionsMax`, `categoriesMax`,
  `questionBase`, `categoryBase`, `_keyBonusQuestions`, `_keyBonusCategories`,
  the `bonusQuestions`/`bonusCategories` getters, the `dart:math` `min()`
  clamping, and the `rewards.bonus_questions` / `rewards.bonus_categories`
  Firestore keys (write **and** read). Old values in existing user docs are
  simply ignored.
- `ChallengeCompletion` lost `questionsEarned`/`categoriesEarned`, so
  `ChallengeCompleteScreen` shows badge + title only; the four reward-slot ARB
  strings per language went with them.
- Legacy preference keys (`timer_streak_bonus_questions`, `bonus_categories`,
  `is_premium`) are still purged in `auth_service`/`profile_service` on sign-out
  and account deletion — that cleanup is intentional and stays.

**UMP / GDPR consent (`AdService`)**
- `initialize()` now gathers consent **before** touching the Mobile Ads SDK:
  `requestConsentInfoUpdate` → `loadAndShowConsentFormIfRequired` →
  `canRequestAds()`. If consent is absent the SDK is never initialised and no
  ad is requested; the rest of the app works normally.
- The consent fetch is wrapped in a `Completer` with a 20 s timeout so a slow
  network can never block startup.
- Settings → **Ad privacy settings** calls `ConsentForm.showPrivacyOptionsForm()`.
  The row is rendered by a `FutureBuilder` on
  `getPrivacyOptionsRequirementStatus()` and only appears when the SDK reports
  `required` (Google's rule: the entry point must exist wherever the form is
  required, and need not appear elsewhere).
- If the user withdraws consent from that form, `_applyConsentChange()` disposes
  the banner/interstitial immediately and hides the banner via
  `bannerVisible`; if they grant it after startup, ads start loading.
- Ads that were already loaded keep the consent signal the SDK stored, so
  non-personalized selections are honoured without extra plumbing.
- Testing note: the form only appears after a message is published in the AdMob
  console (Privacy & messaging). With no message configured the flow completes
  silently and `canRequestAds` stays `true` outside consent-required regions.
- **Still required before upload:** the three real IDs in `ad_config.dart`
  (see below); plus a consent message published in the AdMob console
  (Privacy & messaging) — the code path exists, but until a message is
  published the form simply does not appear.

**AdMob IDs: one file (`lib/core/ads/ad_config.dart`)**
- `AdMobConfig` holds all three values — `appId`, `bannerAdUnitId`,
  `interstitialAdUnitId` — plus Google's sample IDs, the test-device list and
  the debug consent geography. Launch = edit those three lines.
- `android/app/build.gradle.kts` parses `appId` out of that file with
  `static const String appId = '([^']+)'` and injects it as the
  `${admobAppId}` manifest placeholder (`defaultConfig` = release value,
  `buildTypes.debug` = Google's sample App ID). The manifest no longer
  hard-codes an App ID, so the App ID and the ad units cannot drift apart —
  keep that Dart line on one line, in single quotes, or Gradle stops with a
  clear error.
- `AdMobConfig.resolvedBannerAdUnitId` / `resolvedInterstitialAdUnitId` return
  the sample units in debug and the real ones in release; `AdService` has no ID
  literals left. The App ID deliberately has no Dart getter — Gradle injects it
  into the manifest, so nothing reads it at runtime.
- **Debug UMP geography**: `AdMobConfig.debugConsentGeography` (defaults to
  `disabled`, i.e. the real region, in every build) is turned into a
  `ConsentDebugSettings(debugGeography:, testIdentifiers:)` by
  `AdService._consentDebugSettings()`. Release builds always pass `null`, so a
  `--dart-define` cannot leak into production. Override per run:
  `flutter run --dart-define=UMP_DEBUG_GEOGRAPHY=eea|us|disabled`.
- The override only applies on devices listed in `AdMobConfig.testDeviceIds`;
  add the hash the SDK prints to the console when using a new phone.

**Ad-blocker circumvention (deliberately not implemented).** The app does not
try to defeat DNS-level filtering (e.g. `dns.adguard.com`). It would require a
VpnService or a proxy to redirect the SDK's endpoints, which is an unauthorised
modification of ad delivery under AdMob/AdSense program policies and risks the
AdMob account (the only income). Instead the app degrades cleanly: no ads load,
nothing crashes, every feature keeps working, and requests back off.

**Environment note.** `flutter build apk` failed on this machine because
`flutter config --jdk-dir` pointed at a Homebrew JDK that had been replaced
(`openjdk@17/17.0.20` → `17.0.20.1`). Fixed with
`flutter config --jdk-dir=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home`.
If the build dies with `JAVA_HOME is set to an invalid directory`, check
`flutter config --list` first.

**Validation after the pivot:** `flutter analyze` 0 issues ·
`dart format --set-exit-if-changed lib/ test/` clean · `flutter test` 105/105 ·
`flutter build apk --debug` OK.


---

## 13. Release + store listing pass (2026-11-20)

**Shipped 0.14.2.** Commit `6e12fa2` (ads: first-banner fix, adaptive size, production
AdMob IDs). Both branches are ruleset-protected, so the release went through
PR #40 (`release/0.14.2` → `main`, merge commit) and PR #41 (same branch → `develop`).
Tag `v0.14.2` pushed; CI built and published the GitHub Release.

**Releasing from a protected repo — the actual sequence:**

```bash
git checkout develop && git pull
git checkout -b release/X.Y.Z && git push -u origin release/X.Y.Z
gh pr create --base main --head release/X.Y.Z
gh pr merge <n> --merge --auto     # direct merge is refused while checks are pending
git checkout main && git pull && git tag -a vX.Y.Z -m "…" && git push origin vX.Y.Z
# then the same branch back into develop — the merge does not carry across
```

A plain `git push origin develop` is rejected with `GH013 … Changes must be made through a
pull request`; that is expected, not a broken remote.

**Store screenshots: FLAG_SECURE is the blocker.** Question screens set `FLAG_SECURE`, so
`adb exec-out screencap` returns pure black (mean pixel value 0 — a quick way to test it).
Working capture route:

1. Add a temporary `if (const bool.fromEnvironment('SCREENSHOT_MODE')) return;` to both
   functions in `lib/core/utils/screen_security.dart` (revert with `git checkout --` after).
2. `flutter build apk --profile --dart-define=SCREENSHOT_MODE=true`.
3. `zipalign -f -p 4` then `apksigner sign` with the **release keystore**, so the APK installs
   over the release build with `adb install -r` and keeps the Firebase login and study data.
   A debug-signed profile build would force an uninstall and a fresh Google Sign-In.
4. Profile (not debug) matters: debug resolves the sample ad units and prints a debug banner.

**Ad banners ruin store screenshots** (Trip.com, Pinduoduo). Turning wifi + data off before
launch makes the banner fail to load and collapse, which also moves the bottom tab bar down
~190 px — always re-check tab bounds with `uiautomator dump` instead of reusing coordinates.

**Play graphic rules that bit us:** a 1220×2712 capture is 20:9, which breaks Play's
"long side ≤ 2× short side" rule. `tools/make_store_screenshots.py` pads each shot onto a
1080×1920 canvas with a caption, which fixes the ratio and looks deliberate.

**Never put these in a listing:** the Profile screen (shows the signed-in email and phone
number) and any screen with personal study content if the user would rather not publish it.

**AdMob consent languages:** the GDPR message's "additional languages" list only offers
EEA/UK/Swiss official languages (Greek, Hungarian, Icelandic, Italian, …) — Indonesian is not
there and cannot be added. That is correct: the European message is only shown to users in
those regions, so English is the right default. The US-states message is the same story.

**Device hygiene:** every task that touches a device ends with
`adb shell am force-stop com.inkpebble.randomrecall`, plus restoring anything changed for the
capture (`policy_control null` for immersive mode, `accelerometer_rotation 1`).

---

## 14. Public privacy policy (2026-11-20)

**The URL that blocked two things at once.** Play requires a privacy policy URL and an account
(deletion) URL for any app with accounts; AdMob's GDPR/US-states messages refuse to publish
without one. Neither existed, so every ad-consent route dead-ended.

**Where it lives:** `docs/privacy/index.html` (policy, English then Bahasa Indonesia on one
page), `docs/privacy/delete-account.html` (Play's "delete account" requirement), and
`docs/privacy/style.css`. `docs/.nojekyll` stops Jekyll from touching the folder, so raw files
are served as-is.

**Pages configuration** — branch source, not an Actions workflow, because a workflow would be a
second deployment path to maintain:

```bash
gh api -X POST repos/<owner>/<repo>/pages \
  -f 'source[branch]=main' -f 'source[path]=/docs'
```

Resulting URLs (both stable, both on `main`):

- `https://agustiarfalahi94.github.io/random-recall/privacy/`
- `https://agustiarfalahi94.github.io/random-recall/privacy/delete-account.html`

**Content rules that came out of the code, not from a template:** notifications are local
(`flutter_local_notifications` + `workmanager`, no FCM), so the policy can promise no question
text leaves the device for reminders; there is no Firebase Storage upload in `lib/`, so no photo
collection is declared; Analytics events carry correctness/timing/hour but never the question
or answer text. Re-check those three claims against the code if the notification or sync layer
changes.

**Gotcha:** Pages only serves from `main` (or `gh-pages`), so the policy is live only after the
docs PR lands on `main` — a `develop`-only merge leaves a 404 that looks like a broken Pages
setup.

**Indonesian screenshots (Xiaomi 15).** The 15 shoots 1200x2670. Rather than tapping through the
Settings screen to the language row, the app language was switched the same way a user would:
Settings gear on Home → Language → Bahasa Indonesia (`app_locale` lives in
`shared_prefs/FlutterSharedPreferences.xml`; editing it with `run-as` does **not** survive, the
app rewrites the file at start-up — use the UI).

Crop values differ per device: 96/200 for the 12T (with the ad strip), 140/60 for the 15, whose
captures were taken with the network off so the banner collapsed and nothing needed cutting at
the bottom. Captions and crops are now per locale in `tools/make_store_screenshots.py`; it writes
`store/assets/screenshots/` and `store/assets/screenshots/id/`. The English output is byte-stable
across runs, so regenerating it never shows up as a diff.

**Screenshot content is the user's own notes.** The first practice question was about a vape
pod, which has no business on a Play listing, so the pass skipped forward (skipping records no
answer) to a photography question instead. Check every capture's text before publishing it.

---

## 15. AdMob US-states consent validated on device (2026-11-24)

**The hash in `testDeviceIds` had gone stale, and it fails silently.** `AdMobConfig.testDeviceIds`
listed `511C623543A19E3BE41273359A5C2BE8` for the Xiaomi 12T, but the UMP SDK printed
`5D3CF4F41CC3120913A9E49299188C0E` — an unlisted device means `UMP_DEBUG_GEOGRAPHY=us` is **ignored
without an error**, so the consent form never appears and it looks like a broken console message
instead of a wrong device ID. The SDK does say so, but only as a console line:

```
Use new ConsentDebugSettings.Builder().addTestDeviceHashedId("5D3CF4F41CC3120913A9E49299188C0E") to set this as a debug device.
```

`testDeviceIds` now carries the current 12T hash. **When the override "does nothing", grep the UMP
log for `addTestDeviceHashedId` before touching AdMob** — Android's advertising ID hash changes with
a factory reset or a cleared GMS data store, so this is a recurring, not a one-time, gotcha.

**Why the validation build was a profile build.** The 12T runs the release-signed `0.14.2+55` APK and
is not debuggable, so `flutter run` cannot attach and a debug build would resolve Google's sample ad
units. The build used the real App ID and units with the debug consent geography enabled:

```bash
flutter build apk --profile --dart-define=UMP_DEBUG_GEOGRAPHY=us
zipalign -f -p 4 app-profile.apk app-profile-aligned.apk
apksigner sign --ks android/app/release-keystore.jks ... app-profile-aligned.apk
```

Signing it with the **release keystore** let it install over the existing release app, so the app's
data and its stored consent survived — no uninstall, no re-login.

**What the device proved** (Xiaomi 12T / `22071212AG`, Android 15, US-states message published):

- `AdService: UMP debug geography = us` and `canRequestAds=true`.
- The SDK stored a US-privacy signal: `IABGPP_GppSID=7`, `IABGPP_HDR_GppString=DBABL~BAAAAAAAAg`.
- Settings → **Ad privacy settings** appeared (the `FutureBuilder` on
  `getPrivacyOptionsRequirementStatus()` returning `required`, which only happens once a message is
  published) and opened **My data preferences** with "Allow the sale or sharing of my data" /
  "Don't sell or share my data" / "Save and close". Screenshot: `device-validation/us-consent.png`.
- Nothing was saved, so the tester's consent choice is unchanged.

**Limits of this proof:** one regulated state matched, which confirms the message is live and the
opt-out form renders — it does **not** prove the targeting list. That is an AdMob console value
(US states → Targeting = all current and future supported states); check it there. The EEA/GDPR
message was not exercised in this pass.

**Restore afterwards.** The original release APK was reinstalled from the pre-install copy and the
app force-stopped; `versionName=0.14.2`, `versionCode=55` unchanged. MIUI raised its battery-saver
screen over the app on cold launch both times — `adb shell input keyevent 4` returns to the app.

## 16. Play production caveats fixed (2026-11-25) — 16 KB native libs + DEX obfuscation

The app is live on Play (`com.inkpebble.randomrecall`, internal production release `0.14.2 (55)`), and
the Play Console -> Production page raised two blocking issues with a February 2027 deadline:

1. **"Your app could crash on 16 KB devices"** — named `base/lib/arm64-v8a/libtoolChecker.so` and
   `base/lib/x86_64/libtoolChecker.so`.
2. **"DEX code optimization is below your threshold"** — Obfuscation 18%, threshold 25%.

**Where `libtoolChecker.so` actually comes from.** Not Flutter, not the ads SDK: it is RootBeer's native
library, bundled by `flutter_jailbreak_detection` 1.10.0 — a package last published in 2023 that pinned
`com.scottyab:rootbeer:0.1.0`, compiled against a pre-NDK-r28 toolchain. Trace it with:

```bash
find "$HOME/.gradle/caches" -name 'libtoolChecker.so'   # -> .../transformed/rootbeer-0.1.0/jni/...
```

**Fix:** swapped to `flutter_jailbreak_detection_plus` 1.10.8 (maintained fork, same MethodChannel, class
renamed `FlutterJailbreakDetection` -> `FlutterJailbreakDetectionPlus`, RootBeer 0.1.1). Only
`lib/core/services/root_detection_service.dart` changed. The AGP-8 namespace shim for the old plugin in
`android/build.gradle.kts` was deleted — the fork declares its own namespace.

**How to verify 16 KB support without a device** (Play's console report is slow and vague): unzip the AAB
and read the ELF `LOAD` segment alignment of every 64-bit `.so`; it must be `0x4000` (16 KB) or larger.
Python one-liner in this repo's history is enough — parse `e_phoff` at `0x20`, then `p_align` at offset
48 of each 64-bit program header. Current bundle: all 64-bit libs pass (`libapp`, `libflutter`,
`libdartjni`, `libsqlite3`, `libdatastore_shared_counter`, `libtoolChecker`). `armeabi-v7a` is still 4 KB
aligned, which is fine — the requirement is 64-bit only.

**Why obfuscation sat at 18%.** `proguard-rules.pro` kept `com.google.firebase.**` and
`com.google.android.gms.**` in full. Every Firebase/Play-services AAR already ships consumer ProGuard
rules (e.g. `firebase-common-22.2.0/proguard.txt`), so the blanket keeps renamed nothing in the largest
part of the DEX. Removing them (and keeping `io.flutter.**`, which Flutter does need) took the bundle
from 15.72 MB of DEX to 10.93 MB. Play's percentage only refreshes after the next upload + processing.

**Deliberately not done:** `-repackageclasses ''` / `-allowaccessmodification`. They would push the
metric further but change class names wholesale, and no device was attached this session to smoke-test
a release build — not worth risking a production update that Tama cannot roll back cheaply.

**Play's "3 actions recommended" are advisory, not blocking:** edge-to-edge display and deprecated
edge-to-edge APIs are raised against the Flutter engine's own DEX (this app never calls
`SystemChrome`/`SystemUiMode`, and no `statusBarColor`/`navigationBarColor` exists in `res/values*`),
and "recompile with 16 KB alignment" is the same item as issue 1, resolved by the plugin swap.

**Still outstanding — Play App Signing fingerprints.** Google Play re-signs every upload, so the
certificate Firebase must trust is Google's, not the local keystore's
(`CN=Agustiar Falahi ... D3:A4:D2:EE:...`, upload key). Console-supplied app signing certificate:

- SHA-1: `04:0C:9B:9E:B7:71:0F:70:56:00:DA:02:D3:CA:BD:92:DF:1C:EA:BD`
- SHA-256: `98:A6:84:38:52:66:D0:02:A8:06:41:5D:59:C6:BC:7E:1E:41:B5:8A:B3:EF:77:29:3E:82:E0:2A:B4:79:6E:15`

`android/app/google-services.json` still lists only the upload-key and debug hashes. Until the Play
SHA-1 is added in Firebase (Project settings -> Your apps -> Add fingerprint) **and** the regenerated
`google-services.json` is committed, Google Sign-In fails silently for everyone who installed from Play.
The SHA-256 additionally belongs in Firebase App Check -> Play Integrity settings, or release App Check
tokens stay unverified.

## 17. Play signing fingerprints wired in (2026-11-25) — 0.14.4 (57)

Section 16 left one gap: Firebase knew the upload-key and debug certificates but not Google Play's
app-signing certificate, so a Play-installed build could not sign in. The console side is now done by
the user (Project settings -> Your apps -> Add fingerprint, twice; App Check -> Play Integrity for the
SHA-256), and the regenerated `google-services.json` is installed locally and in the CI secret by this
section's change.

**What the new file contains.** Three `client_type: 1` Android OAuth clients, one per signing
certificate — `d3a4d2ee…` (upload key), `a647ff68…` (debug), `040c9b9e…` (Play app signing) — plus the
unchanged `client_type: 3` web client `737631418905-koc163…`, which is the `serverClientId` v7 sign-in
requires. Verify in one line:

```bash
grep -c certificate_hash android/app/google-services.json   # must print 3
```

SHA-256 exists nowhere in the file: Play Integrity validates it only against the App Check settings in
the console, so there is nothing to commit for it.

**The certificate hashes are not compiled into the app.** The google-services plugin only emits
`google_app_id`, `gcm_defaultSenderId`, `google_api_key`, `project_id` and `default_web_client_id`
(`build/app/generated/res/processReleaseGoogleServices/values/values.xml`); confirm on a finished bundle
with `unzip -p app.aab base/resources.pb | strings | grep -c 040c9b` → 0. Credential Manager validates
the installed signature **server-side** against the Android OAuth clients registered in the Firebase
project, so **the console step is the actual fix** — the JSON is a local mirror of that registration.
Anyone debugging a future sign-in failure should check the Firebase fingerprint list first, not the
bundled file.

**The file is gitignored** (`.gitignore` line 53) and is injected at build time by CI from the
`GOOGLE_SERVICES_JSON` repository secret. Local builds use whatever sits in
`android/app/google-services.json`; a tag build uses the secret. Rotating fingerprints therefore means
re-setting that secret too, otherwise CI's release AAB — the one attached to a GitHub Release — still
carries the old copy:

```bash
base64 -w 0 android/app/google-services.json   # -> paste into GOOGLE_SERVICES_JSON
```

**Why 0.14.4 (57).** 56 was built and smoke-tested on the Xiaomi 15 but never uploaded; it was cheaper to
cut a clean versionCode than to reason about which console state 56 was built in. 0.14.3 (56)'s
release-notes block in `store/RELEASE_NOTES.md` is marked superseded so it is not uploaded by mistake.

**Gotcha for future signing changes.** Any new certificate (a new upload key, Play key rotation, a
second developer's debug key) needs the same three steps: add SHA-1 in Firebase, re-download
`google-services.json`, rebuild with a higher `versionCode`. There is no way to pick the file up at
runtime.

## 18. Play install still failed sign-in (2026-11-30) — the wrong certificate was registered

Section 17 registered a Play app-signing SHA-1 (`04:0C:9B:9E:…:BD`) read off the Console and shipped
0.14.4 (57). The live Play build still returned `AuthService: Google Sign-In cancelled (canceled)`
on the Xiaomi 12T.

**Root cause.** The Console's app-signing page lists more than one certificate, and the one the live
install validates against is Play's newer key: SHA-1 `C7:4B:73:59:F7:50:65:5A:2E:07:09:9B:47:EC:88:5D:87:D9:65:19`,
SHA-256 `37:B5:…`. `04:0C:9B…` was registered but is not the signing key for that build, so
Credential Manager saw an unknown certificate and `google_sign_in` reported `canceled` — the same
silent failure as section 17, one certificate further along.

**Fix (console only, no upload).** Added the `C7:4B` SHA-1 in Firebase → Project settings → Your apps,
and the matching SHA-256 in App Check → Play Integrity; downloaded the regenerated
`google-services.json` (now `d3a4d2ee…` upload, `a647ff68…` debug, `c74b7359…` Play). The
already-published 0.14.4 (57) signs in afterwards, because the app-signing certificate is validated
server-side and never ships inside the bundle (section 17). Verified on the live store build.

**CI secret name.** The workflow reads `GOOGLE_SERVICES_JSON`, not `GOOGLE_SERVICES_JSON_BASE64`;
the docs said the latter and were corrected (PR #49), and the secret was re-set to the regenerated
file as a single-line Base64 string.

**Lesson.** Before assuming a fingerprint is wrong, check which key the *installed* build is signed
with (`apksigner verify --print-certs` on the installed split, or Play Console → App integrity →
App signing key certificate, all of them). Register every certificate the Console lists.

**Store copy.** Short description (78 characters), both full descriptions and the 0.14.4 "What's new"
blocks were rewritten to be user-facing and keyword-aware; the paste-ready message for Tama —
three text blocks plus the "Manage store presence" ask — is `store/TAMA-MESSAGE-0.14.4.md`, generated
from `store/PLAY_STORE_LISTING.md` and `store/RELEASE_NOTES.md`.

HEAD
## 19. The pre-tag gate and sign-in telemetry (2026-12-01)

Two things that protect the *next* release, both from failures that shipped silently.

**`tools/preflight.py`.** Run it after `flutter build appbundle --release` / `flutter build apk
--release` and before `git tag`. It has no dependencies beyond Python 3 and git, and it reads the
real files rather than a copy of them:

| Group | What it refuses | The failure it prevents |
|---|---|---|
| version | a `versionCode` not higher than the last `v*` tag's `pubspec.yaml`, or a tag that already exists for this version | a Play upload rejected for a duplicate versionCode — after the AAB is built |
| certificates | a missing SHA-1 from the three live keys, or a `serverClientId` that is not a `client_type: 3` client in the file | silent `canceled` sign-in for whoever installs that build (§17, §18) |
| 16 KB | any 64-bit `.so` whose `LOAD` `p_align` is below `0x4000` | the 16 KB crash + Play update block (§16) |
| store copy | app name > 30, short > 80, long > 4000, "What's new" > 500, or no notes block for this version | the Console refusing the paste, or shipping last release's notes |

**The certificate check is "all three present", not "exactly three".** The file currently lists
four hashes — `040c9b9e…` from §17 is still there next to `c74b7359…` from §18 — and that is fine:
the extra entry is the certificate that turned out not to be the signing key, it costs nothing, and
removing it is one more chance to remove the right one by mistake. The three that matter are
`d3a4d2ee…` (upload key), `a647ff68…` (debug) and `c74b7359…` (Play app signing).

**The 16 KB check parses the bundle, not the source.** It walks `base/lib/{arm64-v8a,x86_64,riscv64}/*.so`
in the zip and reads `p_align` from each `PT_LOAD` program header of the ELF64 header
(`e_phoff` at `0x20`, `p_align` at offset 48 of the 56-byte header). `armeabi-v7a` is skipped on
purpose — the requirement is 64-bit only. Validated against the NDK's own aarch64 runtime libraries
as well as the shipped bundle.

**Sign-in telemetry.** `AuthService.signInWithGoogle` used to `debugPrint` non-cancel failures and
rethrow, which is invisible on a release build: the user sees a snackbar and nothing reaches the
console. Now every path reports:

- `sign_in_failed` — Analytics event with `method` and a low-cardinality `reason`, plus a non-fatal
  Crashlytics record grouped by that reason (release builds only). Labels come from
  `AuthService.signInFailureReason`: `google_sign_in.<code>`, `firebase_auth.<code>`,
  `unexpected.<Type>`. Never a message, never an address.
- `sign_in_canceled` — Analytics only, no Crashlytics. A back-press is not an error and a record per
  back-press would bury the real ones.

**Why count cancellations at all.** §18's entire failure mode was `canceled`: an unregistered
certificate makes Credential Manager refuse before any UI-specific error exists. So a key rotation
cannot be reported as an error — it has to be inferred from shape: `sign_in_canceled` rising while
`login` (method `google`) stays flat. That comparison is the chart to read before believing the next
"sign-in is broken" report is a user problem. It is also why the cancellation codes are a named
predicate (`AuthService.isGoogleUserCancellation`) instead of an inline `||` chain: the tests pin the
set, so adding `userMismatch` to the silent group would fail before it ships.

**Not instrumented.** Email/password and phone sign-in (the user asked for the Google path; those two
surface their own `FirebaseAuthException` strings in the UI already), and the
`account-exists-with-different-credential` branch, which is a supported path handled by the linking
dialog rather than a failure.


## 20. Ad banner covered the settings sheet (2026-12-01) — P0

**Symptom.** Opening Settings, the banner sat on top of the Sign out row instead of in its own strip.

**Why.** The banner is not per-page: `_AdBannerWrapper` in `main.dart` wraps the whole app in a `Stack` whose second child is the `AdWidget`, positioned `bottom: viewPadding.bottom`. Everything inside the `Navigator` — pages *and* modal routes — therefore draws underneath it. The wrapper's half of the contract is that it adds the banner height to `MediaQuery.padding.bottom`, so a page that consumes that padding leaves the strip free. Scaffold does not inset its body (see the SDK doc comment on `Scaffold`), which is why every page in this app wraps its content in `SafeArea`.

Settings is `_SettingsSheet` (`lib/screens/home/home_screen.dart`), opened with `showModalBottomSheet(isScrollControlled: true)`. `ModalBottomSheetRoute` applies `MediaQuery.removePadding(removeTop: true)` only — the bottom padding reaches the sheet intact, but the sheet's `SingleChildScrollView` never consumed it, so its content ran to the screen edge.

**Fix.** Wrap the sheet's scroll view in `SafeArea(top: false)`. Nothing else changes: the padding is already inflated by the banner, so the content stops exactly at the banner's top edge, and it collapses to the normal nav-bar inset when the banner is not visible. Any other bottom sheet added later needs the same one line — a sheet that ends in a button will always lose it to the banner otherwise.


## 21. Crashlytics release-build receipt probe (2026-12-02)

*Numbered from `develop` as it stands today; PRs #53–#55 add sections of their own, so the numbers
may interleave when they land.*

**Why.** The Crashlytics stack was upgraded (`firebase_crashlytics` 5.2.7 → Crashlytics 20.1.0) and
`lib/main.dart` only enables collection outside debug (`setCrashlyticsCollectionEnabled(!kDebugMode)`).
The `sign_in_failed` non-fatal added on the telemetry branch is only worth anything if a *release*
build actually reaches the backend, so this was tested rather than assumed.

**Method.** A temporary probe in `lib/main.dart`, deliberately never committed: a release-only
`FirebaseCrashlytics.instance.recordError(...)` carrying marker `crashlytics_receipt_probe_20261202`
and reason `crashlytics_receipt_probe`. Then `flutter build apk --release` (66 MB), `adb install -r` on
the ADVAN XTab (`model:8004`, Android 13 / SDK 33, arm64-v8a). The local release key from
`android/key.properties` signed it, so the update went in place and kept app data. The probe was
reverted with `git checkout -- lib/main.dart`; no probe code exists in any commit.

**What the release build showed.**

- Crashlytics 20.1.0 initialised, settings reporting `collect_reports: true` and
  `collect_logged_exceptions: true`.
- logcat: `I flutter : CRASHLYTICS_PROBE: non-fatal recorded`.
- The SDK's transport POSTed to
  `https://crashlyticsreports-pa.googleapis.com/v1/firelog/legacy/batchlog` → **HTTP 200**; a second
  request to `firebaselogging-pa.googleapis.com` also returned 200.

**The run was repeated on stock GMS.** The first pass was recorded without checking which Play
services package the app actually binds, and the XTab has *both* ReVanced microG
(`app.revanced.android.gms`) *and* stock Play services (`com.google.android.gms` 26.45.31, enabled)
installed, with both signed-in accounts (`type=com.google` and `type=app.revanced`)
`agustiarfalahi94@gmail.com`. A second probe (`stock_gms_receipt_probe_20261202`, reason
`stock_gms_receipt_probe`) built and installed the same way at 20:53–20:54 showed the batchlog POST
returning **200** at 20:53:30, a second POST to `firebaselogging-pa.googleapis.com` at 20:54:22, and a
call stack resolving through
`com.google.android.gms.dynamite_cronetdynamite@264531029` — i.e. the unpatched app talks to
**stock GMS**, not microG. The App Check 403 recorded below comes from the same run.

**What that proves, and what it does not.** A 200 means Google accepted the upload: the release
build's Crashlytics path (init → recording → transport → authenticated endpoint) is live, and a
non-fatal from a release install is no longer a guess. It is *not* proof that the issue is visible in
the console — grouping and display are server-side and can lag (up to ~24 h for a first signature).
Reading the console needs the user's Google session, so that check is theirs; when it is read, the
issue must be matched on the marker in the stack rather than the title (a bare `Exception` groups as
`Non-fatal Exception`), on version `0.14.4 (57)`, on device `ADVAN_XTAB`, first seen ~10:51–10:55.

**Caveat — sideloaded builds fail App Check with 403.** The same stock-GMS run logged
`firebase_app_check/unknown`: HTTP **403**, `body: App attestation failed.` The app uses
`AndroidPlayIntegrityProvider()` (no debug fallback outside `kDebugMode`), and Play Integrity will
not attest an APK installed through `adb install` under the local release key — so any
App-Check-gated surface (sign-in, Firestore) is **unverifiable on sideloaded builds**. Crashlytics
still uploads, because it does not require attestation. Auth and Firestore therefore remain
unverified until the app is exercised through a Play-signed build (internal testing track or a
Play-delivered update); do not read a sideloaded 403 as a product bug, and do not read this Crashlytics
result as evidence that the rest of Firebase works.

**Clean-up.** The probe APK was replaced by a probe-free release build from `478cd2e` — rebuilt,
`adb install -r`, marker scanned as 0 occurrences inside `lib/arm64-v8a/libapp.so`, and
`firstInstallTime` unchanged so the data survived — then the app was force-stopped. Leaving a probe
build installed would have written a fake non-fatal on every launch and polluted the issue list.

**How to repeat.** Add the probe, `flutter build apk --release`, `adb install -r`, watch
`adb logcat | grep -i crashlytics`, and grep the log for
`com.google.android.gms` vs `app.revanced.android.gms` so the next run states which Play services
package answered instead of assuming microG. Then revert the probe *before* committing and rebuild.
Expect an App Check 403 on the sideloaded build; that is the install path, not the SDK. Confirm the
shipped binary is clean with
`unzip -p build/app/outputs/flutter-apk/app-release.apk lib/arm64-v8a/libapp.so | strings | grep -c crashlytics_receipt_probe`
(expect `0`), and finish with `adb shell am force-stop com.inkpebble.randomrecall`.


## 22. Reminder delivery telemetry (2026-12-02)

*Numbered from `develop` as it stands today; PR #56 (Crashlytics receipt verification) also adds a
section, so the numbers may interleave when they land.*

**Why.** Reminders are the only reason a lapsed user comes back, and the only reminder signal was
`notification_tapped` — an *engagement* event that says nothing about whether the notification ever
arrived. Without the delivery half, a fall in taps is indistinguishable from a fall in sends, and
every OEM battery-manager bug gets diagnosed by anecdote. This session added the "asked for" and
"actually fired" halves and tags all of it with the device vendor.

**What is now logged** (all in `AnalyticsService`, all carrying `oem_family`):

| Event | When | Key parameters |
|---|---|---|
| `reminder_scheduled` | once per slot, right after `zonedSchedule()` returns | `scheduled_at` (ISO 8601 local), `scheduled_hour_of_day`, `scheduled_day_of_week`, `minutes_from_now`, `slot_index`, `exact_scheduling` |
| `reminder_shown` | on the next launch, for slots whose time has passed and that were not already reported | `scheduled_at`, `delay_seconds`, `still_in_tray`, `observed_hour_of_day` |
| `notification_tapped` | where the tap arrives (`_onNotificationTapped`, `handleNotificationLaunch`) | `oem_family`, `question_id`, `delay_seconds` (scheduled → tap; `-1` when no mirror entry) |
| `question_answered` | unchanged, now also tagged | `oem_family` added alongside `from_notification` |

**Design decisions worth keeping.**

- **No delivery callback exists.** `flutter_local_notifications` gives no "it fired" signal, so
  `reminder_shown` is an *observation* pass (`NotificationService.logDeliveredReminders`, called from
  `main.dart` after `cleanStaleMirrorEntries()` and before `handleNotificationLaunch()`). An entry
  counts as delivered if the OS still holds the ID in the tray, or — on MIUI/HyperOS where
  `getActiveNotifications()` always reads back empty — if it fired within the last 24 h. `delay_seconds`
  is therefore an upper bound on lateness, not a stopwatch; treat a uniformly large value as
  "observed late in the day", and read the tray-vs-clock split from `still_in_tray`.
- **`still_in_tray: 0` is not a failure.** It means only "we inferred the fire from the clock". A real
  non-delivery shows up as a scheduled slot with no `reminder_shown` *and* no tap — which is exactly
  why `reminder_scheduled` is logged per slot rather than aggregated.
- **`oem_family` is a coarse family, not `Build.MANUFACTURER`.** Raw strings are high-cardinality and
  inconsistent (`Redmi`/`POCO` are Xiaomi, `realme`/`OnePlus` are OPPO). `oemFamilyFor` collapses them
  onto eleven families plus `other`/`unknown` (`lib/core/notifications/reminder_telemetry.dart`), and
  it is also set once as a user property so later reports can segment without re-reading the device.
- **Tap logging moved out of the answer screen.** `NotificationQuestionScreen` used to call
  `trackNotificationTapped()` after loading the question; that point has no notification ID, so no
  intended fire time, and it also fired for reminders with no mirror entry. The event is now logged
  where the response arrives (background tap and cold-start launch), the tap path stamps `shown_at` so
  the startup pass will not count the same reminder twice, and the screen keeps only a comment
  explaining why it no longer logs there. Test notifications still log nothing.
- **`shown_at` lives in the existing `notif_schedule_mirror` JSON.** No new storage, no schema
  migration; `cleanStaleMirrorEntries` and the preserved-delivered path already rewrite that list, so
  the stamp travels with the entry.
- **Capped at 25 reported deliveries per launch**, so a long absence cannot burst a hundred Analytics
  events during cold start. The remainder are reported on following launches.

**Verification.** `flutter analyze` clean, `dart format` clean, `flutter test` **113/113** (8 new tests
in `test/core/notifications/reminder_telemetry_test.dart` cover the OEM mapping, sub-brands, unknown/
missing manufactures, and the delay clamp/cap). **Not verified on a device** — the events are wired but
no build was installed in this session, so end-to-end delivery in the Firebase console is unconfirmed
and needs a release build plus DebugView.

**Known gap.** `EnhancedMeasurement`/session context aside, GA4 keeps custom event parameters only when
registered; `scheduled_at` is a free-string parameter, fine for BigQuery exports, but the GA4 UI shows
it as a dimension only after registration. If the intent is to *chart* exact fire times in the console,
register `scheduled_hour_of_day`/`scheduled_day_of_week` and use those.

## 23. Release gate in CI, ARB parity, artifact naming (2026-12-03)

**Why.** Three things could only fail late: the pre-tag checklist (`tools/preflight.py`, written in
PR #54) had to be *remembered*; a missing `app_id.arb` key degraded silently to English; and the
GitHub Release attached files with the wrong names. All three are now checked by CI or fixed outright.

**1. Preflight runs on tags.** New `Release Preflight` job in `flutter-build.yml`, `needs: [build]`,
with `Create GitHub Release` depending on it. It decodes `google-services.json` (the certificate check
needs it), downloads the AAB artifact and runs
`python3 tools/preflight.py --aab build/app-release.aab`.

The awkward part: preflight compares `pubspec.yaml`'s `versionCode` against the newest `v*` tag and
fails if that tag already exists — which is always true on a tag build. The job runs
`git tag -d "$TAG_NAME"` in the runner's clone (after `git fetch --tags --force`) so it compares
against the *previous* release. Local-only mutation, nothing remote touched. This is why the job is
tag-only: on a PR the version is legitimately unchanged, so the check would always fail.

**2. ARB parity (`tools/check_arb_parity.py`, runs in the analyze job on every PR).**
`flutter gen-l10n` never fails on a missing translation, so the drift was invisible. The checker
reports: keys missing in either direction, placeholder sets that differ per locale, empty strings,
`TODO` markers, and `@key` metadata that declares placeholders the string does not use (informational:
this file only annotates keys that take arguments, so bare strings are fine).

Placeholders are found with a brace-depth scan, not a regex: `{count, plural, =0{No questions}}`
contains prose that a flat `\{\w+` pattern reads as an argument named `No`. First draft did exactly
that and produced two false positives (`categoryCountTotal`, `questionCountTotal`), plus a second one
for `day{plural}` where a lookbehind rejected a real placeholder because it followed a letter. The
depth scan handles both; verified against a deliberately broken copy of `app_id.arb` (missing key +
changed placeholder → exit 1).

**3. Release assets are renamed now.** `gh release create "file#label"` sets a *display label*; the
downloaded file kept its original name, so users got `app-release.apk` while the release page and
`CI_CD_SETUP.md` both said `RandomRecall-vX.Y.Z.apk`. The job now `mv`s the files first. Also dropped
the stale claim that a debug APK is attached (it is not — debug builds are local).

**Verification.** `python3 tools/check_arb_parity.py` → exit 0, 471 messages in each locale; the
negative test → exit 1 with the expected failures. `python3 tools/preflight.py` locally: 4/6 PASS, and
the two failures are the *expected* ones on an already-tagged tree (`versionCode 57`, `tag v0.14.4
exists`) — exactly what the CI tag-deletion step exists to avoid. Workflow YAML parses and the job
graph is `analyze → test → build → preflight → release`.

**Not verified (as merged in #58).** The preflight job has never run on GitHub — it only executed on a
`v*` tag, and no tag was cut here.


## 23a. Preflight dry run (2026-12-03, follow-up to §23)

**Why.** §23 shipped a job with no way to run it: `Release Preflight` was tag-gated, so the one part
of that change nobody had ever observed was the part that can block a release. A wrong artifact
name, a missing AAB, a `git tag -d` typo or a broken `--aab` path would all surface for the first
time mid-release.

**How it can run early now.** Two triggers in `flutter-build.yml`:

1. `workflow_dispatch` — Actions → *Flutter Build & Test* → *Run workflow*. GitHub only renders that
   button for workflows on the **default branch (`main`)**, so it appears after this lands on `main`.
2. **`pull_request` + `labeled`**, gated on the PR label `preflight-dry-run`. Works on any PR
   immediately (this one), which is why it exists: the dispatch button alone could not be tested in
   the PR that adds it.

The `build` job gained a job-level `env.RELEASE_ARTIFACTS` (tag OR dispatch OR the label) and the
five release-artifact steps now test `env.RELEASE_ARTIFACTS == 'true'` instead of
`startsWith(github.ref, 'refs/tags/v')`. **`Install release signing keys` stays tag-only** on purpose:
`build.gradle.kts` already falls back to the debug signing config when `key.properties` is absent, so
a dry-run AAB builds without the keystore and is debug-signed. Preflight checks `.so` alignment and
store copy, never the signature — but a dry-run AAB must never be uploaded to Play.

**`tools/preflight.py --dry-run`.** Two of the six checks can only pass on a real tag: *versionCode
higher than the last release* and *tag `vX.Y.Z` is not already taken*. `Report.add(...,
tag_dependent=True)` renders those as `INFO` (not counted as failures) when `--dry-run` is set; the
other four still fail. The CI step picks the mode from `$GITHUB_REF`: `refs/tags/*` → tag mode with
the tag hidden; anything else → `--dry-run`. Without this, a dispatch on `develop` (version 0.14.4+57
vs tag `v0.14.4`) would fail immediately, which is a correct *gate* and a useless *smoke test*.

**Verified locally** on the existing `build/app/outputs/flutter-apk/app-release.apk`:

```
--dry-run  → exit 0   INFO versionCode 57 … / INFO tag v0.14.4 already exists
                      PASS 4 certificate hashes · PASS serverClientId · PASS 10 libs 16 KB · PASS store copy
(default)  → exit 1   2 of 6 checks failed — do not tag yet.
```

and the workflow YAML parses with `on: [push, pull_request, workflow_dispatch]` and jobs
`analyze → test → build → preflight → release`.

**First real run (PR #58, run 47036862665).** The `preflight-dry-run` label fired a
`pull_request`/`labeled` run, `Release Preflight` executed for the first time and passed:

```
##[notice]Dry run — tag-only checks are reported as INFO.
Random Recall — release preflight (com.inkpebble.randomrecall · version 0.14.4+57 · dry run)
  INFO  versionCode 57 (from 0.14.4+57)
  INFO  tag v0.14.4 already exists
  PASS  4 certificate hashes registered (3 required)
  PASS  serverClientId matches a web OAuth client in google-services.json
  PASS  12 64-bit libraries in app-release.aab
  PASS  Play character limits
Dry run: 4 checks passed, 2 tag-only check(s) reported as INFO — no gate applied.
```

That confirms the artifact path (`download-artifact` → `build/app-release.aab`), the
`google-services.json` decode from the secret, and the `case "$GITHUB_REF"` branch. The same PR's
push-triggered run 47036838797 (queued before the label existed) shows `Release Preflight: skipped`,
which is the gate behaving correctly — the job only appears when it is asked for or on a tag.

**Still unobserved:** the manual `workflow_dispatch` button (GitHub only offers it once this workflow
is on `main`) and the real tag path with `git tag -d` + the release jobs.

## 24. Scheduler determinism tests + the DST window bug (2026-12-03)

Sections 19–23a cover the same day's work and were merged just before this one (PRs #53–#58),
so this section is §24 rather than the §22 it was written as.

**What was added.** `test/core/notifications/notification_scheduler_determinism_test.dart` — 16 tests
over `NotificationScheduler.computeSlots` and the two helpers in
`lib/core/notifications/schedule_mode.dart`, all pure (no channel, no DB):

- **Spring forward** (`America/New_York`, Sunday 2026-03-08, 1→4 window): every slot inside
  01:00–03:59, at four slots for the day, for several jitter seeds.
- **Fall back** (Sunday 2026-11-01, 0→3 window): slots inside 00:00–02:59, strictly increasing
  instants, and no two alarms sharing one instant even though 01:xx happens twice.
- **Timezone change**: one absolute instant (`2026-04-06T01:00Z`, Monday 08:00 in Jakarta and
  Sunday 21:00 in New York) computed in both zones — the window is re-anchored to the new local
  wall clock and no slot from the old zone is in the past. One question ID is used so the
  question-ID-seeded jitter is identical in both zones; with a multi-question pool the picks (and
  therefore the minutes) legitimately differ, which made the naive "same clock time" assertion fail.
- **Hour-window edges**: `startHour == endHour` emits nothing, no slot at/before the start hour or
  at/after the end hour across seeds, overnight 23→2 keeps its wall-clock bounds, and slots sit on
  a whole minute.
- **Inexact fallback**: `chooseScheduleMode()` maps `canScheduleExact` to exact/inexact, and
  `isSlotStillSchedulable()` is strict at its two-minute buffer (two minutes exactly → false).

**The bug the tests found.** `computeSlots` spaced slots across the *wall-clock* length of the
window (`(end - start) * 60`) but built the slot from `windowStart.add(Duration(minutes: …))`, which
adds real time. On a spring-forward day a 1→4 window is 120 real minutes, not 180, so the fourth
slot landed at 04:14; the existing "pull it back" correction (`subtract(jitter + 1)`) only moves a
slot by at most 59 minutes and could not rescue a 14-minute overshoot at all — and when it did fire,
nothing re-checked the *start* edge, which is why a 9→9 window produced 08:59.

**The fix** (same commit, `notification_scheduler.dart`):

```dart
final windowStart = tz.TZDateTime(tz.local, y, m, d, effectiveStart);
var windowEnd = tz.TZDateTime(tz.local, y, m, d, effectiveEnd);   // +1 day when overnight
final totalMinutes = windowEnd.difference(windowStart).inMinutes; // real minutes, DST included
if (totalMinutes <= 0) continue;                                  // degenerate window → no slots
...
if (slotTime.isBefore(windowStart) || !slotTime.isBefore(windowEnd)) continue;
```

Also wired in `notification_service.dart`: `_scheduleOneTimeNotification` now calls
`chooseScheduleMode(canScheduleExact: …)` instead of the inline ternary, so the helper the tests
assert is the code that actually runs.

**Regression proof.** Temporarily reverting only `notification_scheduler.dart`
(`git stash push -- lib/core/notifications/notification_scheduler.dart`) and rerunning the new file
fails exactly two tests: `slot 2026-03-08 04:14:00.000-0400 fell outside the 01:00–04:00 window
(whole day: [01:03, 01:50, 03:38, 04:14])` and `a start == end window schedules nothing` (2 slots
instead of none). With the fix: 16/16, whole suite 133/133.

## 24a. Calendar days replaced the +24 h walk (2026-12-03, follow-up to §24)

§24 left one gap open: `targetDate = now.add(Duration(days: dayOffset))` steps *real* time, not the
calendar. The note in §24 predicted the wrong symptom, which is why it took a second pass to pin:
the window never drifted, because both edges were already rebuilt from `targetDate`'s y/m/d. What
drifted was the **date itself**, and only for runs inside an hour of midnight:

- **Spring forward.** `2026-03-07 23:30` + 24 h = `2026-03-09 00:30` (the day lost an hour), so
day 1 became 9 March and **8 March — the transition day — was never scheduled**.
- **Fall back.** `2026-10-31 00:30` + 24 h = `2026-10-31 23:30` (the next day gained an hour), so
day 2 repeated 1 November and **7 November was dropped** — 7 unique dates instead of 8.

**The fix.** Step a DST-free calendar and rebuild local midnight from its y/m/d:

```dart
final firstDay = DateTime.utc(now.year, now.month, now.day);
for (int dayOffset = 0; dayOffset < daysToSchedule; dayOffset++) {
  final day = firstDay.add(Duration(days: dayOffset));
  final targetDate = tz.TZDateTime(tz.local, day.year, day.month, day.day);
```

`daysToSchedule` now counts local calendar days (today + 7), which is what the UI means by "the next
week" and what the old code did on every day that was not a transition day.

**New tests (2, in the `calendar days across a DST change` group).** Both walk the produced dates and
require eight consecutive days starting today with no gap and no repeat: 00:30 on 31 Oct 2026
(fall-back eve) and 23:30 on 7 Mar 2026 (spring-forward eve). On the previous code they fail with
`days covered: [10-31 … 11-06]` (Nov 1 twice, Nov 7 missing) and `Actual: DateTime:<2026-03-09>`
(Mar 8 skipped); with the fix, 16/16 and the suite at 133/133.

## 25. Reporting template, Play notes draft, `main` before Play (2026-12-03)

Four process rules the user asked for after the post-release summary, plus the version decision,
all now written down rather than remembered:

1. **The report shape is the default.** `AGENTS.md` → "How to report to the user" now carries the
   exact template used for the post-release summary: state first (three lines), then one block per
   work item with *the change* / *what it means non-technically* / *what it improves*, then the
   Mine–Yours table with "Why it matters", then one decision with literal reply options.
2. **Stop repeating the shipping status.** The old rule told the agent to announce "not uploaded"
   in every answer. The user already knows the pipeline is fix → `develop` → release PR → `main` →
   Play; repeating it reads as a warning. It is stated once, in one line, then dropped.
3. **Play "What's new" gets the impactful item, in plain language.** `store/RELEASE_NOTES.md` now
   holds a DRAFT `1.1.1 (58)` block (en + id) covering the reminder clock-change fix and the Google
   sign-in error reporting, written from the non-technical layer of the summary. The preflight
   store check only reads the section for the version being tagged, so an unshipped draft block
   cannot break a release gate — and `AGENTS.md` says it is never pasted until `pubspec.yaml`
   carries that version.
4. **`main` carries every fix before an upload.** `AGENTS.md` Git flow and
   `CI_CD_SETUP.md` → Pre-release checklist now state it explicitly: merge the `release/X.Y.Z` PR
   into `main`, tag that commit, build the AAB from it, never upload from `develop` or a feature
   branch.

5. **The next version is `1.1.1+58`, not `0.15.0`.** The user chose a deliberate scheme: the major
   number becomes `1` because the app is live on Play for real users, the minor `1` marks the major
   fix (Google Sign-In and cloud backup working again), and the patch `1` covers the minor fixes and
   stability work bundled with it — the reminder DST/calendar-day fix, the sign-out ad-banner fix,
   reminder telemetry and the sturdier sign-in error reporting. `pubspec.yaml`, the `AGENTS.md`
   version line and the release-notes heading all say `1.1.1` so preflight reads one version
   everywhere. The scheme is written into `AGENTS.md` → Project so later bumps follow it.

No `lib/` or `test/` file touched in §25's docs work; only `pubspec.yaml` moved (`0.14.4+57` →
`1.1.1+58`), and `preflight --dry-run` confirms versionCode 58 > the `v0.14.4` tag.

6. **`CHANGELOG.md` carries `## [1.1.1] — 2026-12-03`, and `[Unreleased]` is empty again.** The whole
   1.1.1 body (telemetry, preflight gate, sign-in error reporting, ARB parity check, determinism
   tests, DST window + calendar-day fixes, settings-sheet banner fix, release-asset rename) was
   under `[Unreleased]`, so the release PR would have had to re-sort 30 bullets at the last moment.
   The heading was inserted above the existing bullets and nothing else moved, so preflight still
   reads the `1.1.1` store block (324 / 339 characters) and all five checks pass on the bumped tree.
7. **`store/TAMA-MESSAGE-1.1.1.md` is the paste-ready hand-off for the upload.** Same two-language
   shape as `TAMA-MESSAGE-0.14.4.md`, but this one is a real upload: the AAB is the
   `RandomRecall-v1.1.1.aab` asset on the `v1.1.1` GitHub Release, so the store build is the commit
   `main` points at. Blocks are copied verbatim from `store/PLAY_STORE_LISTING.md` and
   `store/RELEASE_NOTES.md` and were checked mechanically (each block appears exactly twice — once
   per language version — in the message). The listing text is flagged "check only" because it has
   not changed since 0.14.4; only the release notes and the upload steps are new work for Tama.

8. **The 1.1.1 "What's new" copy was rewritten to say only what `CHANGELOG.md` documents.** The first
   draft claimed a reminder could "land an hour early" and blamed "flying to another time zone";
   neither is in the changelog. §24 documents a slot landing *outside the chosen hours* (04:14 in a
   1→4 window, 08:59 in a 9→9 window); §24a documents a skipped or repeated **day** (Mar 8 never
   scheduled, Nov 7 dropped, Nov 1 twice). The timezone switch is covered by a test asserting the
   window re-anchors — a guarantee, not a fixed bug. Sign-in changed from "sturdier" to "clearer",
   because the change is failure *reporting*, not reliability. Blocks are now 324 (en) / 339 (id)
   characters; every literal that quoted 306 / 353 was regenerated from the block itself.

## 26. The reminder draw leans toward what you got wrong (2026-12-04)

Until now the draw was uniform: `_pickQuestion` preferred questions not used this week, then not
used today, then anything, and inside each of those pools it called `rng.nextInt(pool.length)`.
A card answered correctly five minutes ago competed on identical terms with one just missed — the
only protection was the weekly no-repeat, which is oblivious to how the answer went.

**Why it is not (yet) spaced repetition.** `questions` has no per-card schedule state — no interval,
no due date, no ease — so nothing makes a card return *later* because it was recalled well. What
shipped here is a tilt, not a schedule: it decides who wins inside the pool the existing rules
already built. That distinction is the open decision in the spaced-repetition discussion (make it a
real due-date scheduler vs. keep the tilt and defend the claim vs. drop the claim), and this change
is deliberately written to be either the final answer or the fill rule under a real scheduler.

> **Superseded by §33 (2026-12-05).** A real due-date schedule now sits on top of this tilt:
> `review_schedule.dart` derives a per-card interval from the streak in `score_records` and the
> scheduler draws due cards first. Everything below still describes how the card is chosen *inside*
> a due pool; it is no longer the whole rule.

**The rule** (`lib/core/notifications/draw_weighting.dart`, pure):

| History | Weight |
|---|---|
| Never answered | 3.0 |
| Answered **wrong** last | 3.0 |
| Correct, < 1 day ago | 0.5 |
| Correct, < 3 days | 1.0 |
| Correct, < 7 days | 1.5 |
| Correct, < 21 days | 2.0 |
| Correct, older | 2.5 |
| …and ≥ 5 answers at ≥ 80% correct | × 0.7 |

**The compatibility trick.** `pickWeighted` checks whether every candidate carries the same weight
and, if so, calls `rng.nextInt(n)` — one draw, the exact call the old code made. So a brand-new user
(or an all-equal pool) produces a bit-identical schedule for the same seed; the test
`no history of any kind produces the same schedule as before` builds both an empty map and an
all-answered-correctly map and requires identical question sequences.

**Where the history comes from.** `DatabaseHelper.getQuestionPractice()` — two queries per
reschedule, not per slot: one `GROUP BY question_id` aggregate for last answer time and the
tally, and the newest 200 `score_records` rows to learn *whether the last answer was correct*
(the first row seen for a question is its latest, so no window functions and no SQLite version
dependency). A question whose last answer predates those 200 rows arrives without
`lastWasCorrect`, which only makes the draw more cautious. No schema change, no sync change —
`score_records` already held this.

**Tests (12, `test/core/notifications/draw_weighting_test.dart`)**: the weight table above, the
strong-record damping (and that a *bad* record is not damped), the one-`nextInt` equivalence
across five seeds, a wrong-now card beating a right-now card ~6:1 over 500 draws, an unknown id in
the history map being ignored, the identical-schedule guarantee, a wrong card recurring on
repeat days, and no card twice in one day. Whole suite 145/145 after this change (133 + 12).

**First draft failed and taught the assertion.** The wrong-vs-right test originally compared a
9-day-old correct answer (weight 2.0) against a wrong one (3.0) and demanded a 2× margin; 500
draws gave 294:206, which is the correct 3:2 and a wrong test. The fixture is now "answered right
two hours ago" so the expected ratio really is 6:1.

## 27. Ad funnel instrumentation (2026-12-04)

Ads are the only revenue and the app had no view of its own ad pipeline: AdMob reports impressions and
eCPM after the fact, but it cannot say whether *we* asked, whether the SDK answered, or why not.
Every question about a bad revenue week ("is it consent?", "is it no-fill?", "is DNS filtering?") had
to be guessed at.

**One event, four stages** (`lib/core/ads/ad_telemetry.dart` holds the vocabulary):

| stage | meaning |
|---|---|
| `requested` | we handed a request to the SDK |
| `filled` | the SDK returned an ad (`latency_ms` = request → fill) |
| `shown` | banner impression / interstitial actually displayed |
| `failed` | asked and refused, `reason` = `no_fill` \| `network` \| `internal` \| `invalid_request` \| `show_failed` \| `other` |
| `blocked` | we never asked: `no_consent` (banner + interstitial at init), `no_ad_unit` (interstitial placeholder) |

One event name with a `stage` parameter, not five event names: the console reports on `ad_funnel`
filtered by stage, and a new stage never needs a new registration. `reason` is always one of the
labels above — never `error.message`, which is high-cardinality and can carry a request id — and
`adFailureReason` maps the four Google Mobile Ads codes, with everything else collapsing to `other`
so one unknown code cannot turn a report into hundreds of rows.

**Where the calls are** (`lib/core/ads/ad_service.dart`): banner `requested` before `load()`,
`filled` / `failed` in the banner listener (fill latency measured from `_bannerRequestedAt`), `shown`
in `onAdImpression`; interstitial `requested` before `load()`, `filled` / `failed` in
`InterstitialAdLoadCallback`, `shown` in `onAdShownFullScreenContent`, `failed` with `show_failed`
in `onAdFailedToShowFullScreenContent`. The `no_ad_unit` case is logged once per process: it is a
permanent property of this build, not something an answer should spam.

**Reading it.** `requested` flat while `filled` drops → inventory/geo. `blocked/no_consent` high →
the UMP message or the consent gate is wrong. `failed/network` high with `no_fill` low → the device
is filtering ad domains. `filled` high but `shown` low → we are loading ads we never place, i.e. the
banner is being unmounted by the excluded screens.

Tests: 4 in `test/core/ads/ad_telemetry_test.dart` (the code → label map, unknown codes → `other`,
no label may carry a digit, the stage/placement names). Suite 149/149 after this change (145 + 4).

## 28. Three repo tools: claims, version, device reset (2026-12-04)

Scripts, not app code: `lib/` and `test/` are untouched in this step and the suite stays at 149/149.
All three exist because the same class of mistake has already cost a release cycle.

### `tools/check_claims.py` + `tools/claims.json`

The 1.1.1 docs pass had to rewrite three sentences in `store/RELEASE_NOTES.md` that described fixes
the changelog did not contain. That is the failure mode this gate addresses: a promise a user reads
with nothing in the repository responsible for keeping it true. `claims.json` registers five claims
(spaced repetition, active recall, works offline, unlimited questions, ads-only), each with the words
that state it, the files that state it and the files that prove it.

Failures: no `proven_by`; a listed file missing; a `WATCH` phrase present in
`store/PLAY_STORE_LISTING.md`, `store/RELEASE_NOTES.md` or `README.md` with no claim covering it.
Warning only: a claim no copy states any more (removing copy is a decision, not a bug).

The spaced-repetition entry carries the honest note instead of a comfortable one: the app spaces
reminders over days and now tilts toward weak cards, but stores no per-card interval, so the entry
points at §26 and says so. If the claim is ever challenged, that note is the answer, and if it is
ever made into a real due-date scheduler, the entry's `proven_by` list is where the new code lands.

### `tools/bump_version.py`

Four places carry the version and only `pubspec.yaml` is machine-readable, so the other three drifted
silently — the tool's first dry run found `CLAUDE.md` still claiming `v0.14.1+54` while the app was
`1.1.1+58`. `--apply` rewrites `pubspec.yaml`, inserts `## [X.Y.Z] — date` under `[Unreleased]` in
`CHANGELOG.md`, and replaces the `vX.Y.Z+N` token in `AGENTS.md` / `CLAUDE.md`. Dry run by default,
refuses a build number that does not rise, and prints (never edits) prose mentions in `docs/` and
`store/` — `SESSION_NOTES` and the release notes describe what happened and must stay as written.

### `tools/device_reset.sh`

The app-stop rule in `AGENTS.md` was a command to remember. The script force-stops on every attached
device (or one, by serial) and proves it with `pidof`, so "I forgot" is no longer a failure mode.

`CI_CD_SETUP.md` documents the claims gate as a CI step (it now runs in the analyze job beside the
ARB parity check) and the bump flow; `README.md` lists all four tools next to `preflight.py`.

## 29. Data safety re-declared, restore verification still open (2026-12-04)

### The declaration was describing a different app

`store/PLAY_STORE_LISTING.md` carried a "Data safety (draft)" table with four rows: email, study
progress, crash logs, advertising ID. The app has collected a **phone number** since phone sign-in
landed, and now also emits usage events (`ad_funnel`, the reminder trio, `sign_in_failed`), a
non-fatal crash record per failed sign-in, and a coarse device-vendor label. A Data safety form is a
statement of fact, not an aspiration, and a mismatch is a policy risk.

The table is now nine rows, each naming the file that sends the data: email, **phone number**,
display name, study progress (local always, uploaded only when signed in), usage events, crash and
performance data, advertising ID (shared with AdMob), Firebase app-instance/installation ID, and the
vendor family from `Build.MANUFACTURER` — the last one spelled out as *not* a unique identifier,
because it is a label read off the device, not an ID we mint. The four Play declarations
(encrypted in transit, in-app deletion, nothing sold, nothing else collected) are listed underneath,
and the section says what to do next time an event or SDK is added: re-check this table before the
upload. `tools/claims.json` covers the store's *promises*; it cannot cover this form.

Full description character counts were re-read afterwards (2232 / 2382, `preflight --dry-run`
5/5 PASS) because the edited file is the same one preflight measures.

### Restore-into-a-fresh-install: NOT verified

No device was attached to this machine (`adb devices` empty), so this step was not run and nothing in
this section should be read as a result. The procedure, for when a phone is connected:

1. On the old install: sign in, confirm questions/categories/scores exist, and let a sync finish
   (Profile → Sync, or any edit that flips the sync state to up to date).
2. `adb uninstall com.inkpebble.randomrecall` — not "clear data": a fresh install has to prove the
   *account* path, and clearing data leaves the same install behind.
3. `flutter install --release` (or install the built APK), sign in with the same account, and wait for
   the restore to finish.
4. Check, in this order: question count matches; categories match (including custom icons); scores
   and streak are present; an answer offline while signed in still syncs afterwards; and that a
   second sign-in on the same device does not duplicate rows.
5. `tools/device_reset.sh` when finished.

What is already covered without a device: the restore path has unit coverage (tombstone-aware
pagination, orphaned-score drop, the `dataFound` fix for categories-only users) in
`test/core/sync/`. What only a real install can show is the Firebase round trip plus the Play-signing
certificate — and that last one is the failure mode of 0.14.4 (see §18).

## 30. Release Preflight ran for the first time (2026-12-04)

§23a built the dry-run path but never used it, so the gate that decides whether a tag becomes a
release had produced exactly zero output. It has now run both ways.

**CI, via the label.** PR #66 got the `preflight-dry-run` label (adding a label fires the workflow only
because `pull_request.types` includes `labeled`), run
[47297616651](https://github.com/agustiarfalahi94/random-recall/actions/runs/47297616651): analyze,
tests, build and preflight all green, release job skipped as it should be on a non-tag. The step printed
`Random Recall — release preflight (… · version 1.1.1+58 · dry run)`, then `PASS versionCode 58 …
last release tag v0.14.4 carries versionCode 57`, certificates `4 registered (3 required)`,
`12 64-bit libraries in app-release.aab` all 16 KB aligned, and store copy
`2232/4000` + `2382/4000` with the 1.1.1 notes at `324/500` + `339/500`. Verbatim output is in
`CI_CD_SETUP.md` → "First real run of both paths".

**Tag mode, locally, without pushing a tag.** The dry run reports the two version checks as INFO, so
it cannot show whether the `git tag -d` hiding step works. A throwaway local tag `v1.1.1` proved
both branches on the same commit: with the tag present preflight fails with
`last release tag v1.1.1 carries versionCode 58 — bump the build number` and
`tag v1.1.1 already exists`; after `git tag -d v1.1.1` (what the workflow does) it passes against
`v0.14.4 (57)`. The tag was deleted and never pushed — the tag list is unchanged.

Still untested until a real tag: the workflow's `case "$GITHUB_REF"` branch selection and the
runner's `git fetch --tags --force`. Neither changes what the script decides, which is why the local
simulation is a fair substitute.

## 31. Phone sign-in removed (2026-12-05)

Firebase refuses SMS on a project with no Cloud Billing account (§26), so the phone path could only
ever end at `BILLING_NOT_ENABLED`. The user chose removal over attaching billing, and asked for the
profile phone section to go with it because it no longer had a purpose.

**Deleted.** The login button and `_handlePhoneSignIn`, `PhoneAuthScreen` (329 lines),
`AuthService.verifyPhoneNumber` / `signInWithPhone` / `linkPhoneNumber` / `changePhoneNumber`, the
profile phone field with its link/change actions and the recovery-email nudge nested inside it, the
phone branch of account deletion (`_reauthenticatePhone` and
`ProfileService.deleteAccountPhoneAuth`), `OptionalEmailPromptScreen` (reachable only from the phone
flow), and 34 message keys (plus their placeholder metadata) per locale. `phone_auth_error.dart` and its tests never existed on this branch:
they lived only on #63, which was closed unmerged for the same reason.

**Kept on purpose.** `AuthService.isVerified(hasPhone:)` and the `phone_number` field written by
`_ensureUserDocument`. Both read a user object that may already carry a number; deleting them would be
a data-shape change with no user-visible benefit, and the gate is what keeps an existing account from
being bounced to `VerifyEmailScreen` on launch. `optionalEmailPasswordMismatch` was renamed
`passwordsDoNotMatch` because its only remaining caller is the change-password dialog in Profile.

**Counts.** Suite 145/145 (was 149/149 on `develop`; the four that went were the phone-gate table),
`flutter analyze` clean, ARB parity 440 x 2, `tools/check_arb_parity.py` and `tools/check_claims.py`
green. Docs moved with the code: Data safety lost its phone number row, both privacy pages lost the
"or with a phone number" sentences in EN and ID, and the delete-account page no longer offers an SMS
re-authentication.

**Not verified, and it blocks the upload.** Whether any real account signed in with a phone provider.
That is a Firebase Authentication console check, not something the repo can answer, and such an
account cannot sign in at all after this change.

## 36. 1.2.1: the cap folded in, and a pre-ship code review of the whole release (2026-12-05)

1.2.0 was packaged and waiting as PR #71 (packaging note §34, on `release/v1.2.0`) when the interval
cap (§35) passed its own tests. Shipping them as two uploads meant two Play releases for content built
from the same `develop`, so 1.2.0 was dropped and the whole thing ships as **1.2.1+59**:
`release/1.2.1` cut from `develop`, `feat/interval-cap` merged in, one CHANGELOG section containing
both. The versionCode is 59 because `1.2.0+59` was never uploaded — it existed as a local and CI build
only — so 59 is still above the 58 on Play. `release/v1.2.0` is abandoned; the one thing it carried
that `develop` lacked was the preflight artifact fix, copied over by hand.

**Code review of everything that ships.** One behavioural defect, one silent failure, two stale
comments:

- *Due dates were frozen at build time.* `computeSlots` built the whole week from one `now`, so the due
group described the moment of scheduling. A card answered today on a one-day step is due tomorrow,
yet on tomorrow's slots it was still "not due": it fell into the top-up pool carrying the lowest
recency weight there is (0.5, answered just now) and lost to cards it had already overtaken. The cap
(§35) made this worse, not better, because short intervals mean most cards come due *inside* the
window. Each day's draw now anchors on the day it is filling (`max(now, day)`), so the due group grows
through the week. A card can be counted due up to one window early, never late. New test: "a card that
comes due during the week leads its own day".
- *The reliability screen's Fix buttons could fail silently.* Both system-settings buttons swallowed
the exception, so on a ROM that renamed the intent the row stayed red with no explanation — on the one
screen a user opens because something is already broken. They now show the same
`reminderHealthOpenSettingsFailed` snackbar the autostart fallback uses.
- `draw_weighting.dart` still claimed it was "not a due-date schedule" and that the app stores no
interval; `getQuestionPractice`'s doc block still described the two-query design it replaced. Both
comments corrected.

**Looked at, deliberately not changed.** (a) `answered_at` is a TEXT ISO-8601 string and the streak
query orders by it as text: correct while every row is written by `ScoreRecord.toMap` in one zone, and
a restore replays exactly those strings, so a mixed-format row cannot appear today. (b) `weekUsedIds`
means "used this week", which the due-first pool narrows further; that is the 1.1.1 draw policy, and
re-working it is a design change, not a bug fix.

**Checks.** `flutter analyze` clean, `dart format` 0 changed, `flutter test` **173/173** (172 before the
review, plus the mid-week due test), ARB parity 484×2, `check_claims.py` OK, `flutter build appbundle
--release`, `tools/preflight.py` all five checks (versionCode 59 > 58, certificates, 16 KB alignment on
the AAB, Play limits).

**Not verified on a device.** All of the above is unit-tested arithmetic plus one build: no reminder was
allowed to fire on the XTab, and the reliability screen's fallback branch is still unexercised. That is
exactly what the Internal testing track step in `AGENTS.md` is for.

## 35. The interval cap: no card outlives one pass through the deck (2026-12-05)

The simulation that measured §33 found the ladder working only in a band. With 1–5 cards almost
every reminder was a top-up; with 50 cards at 3 a day every due card arrived late. The cause was
simple and embarrassing: the ladder is a function of the streak, and the streak says nothing about
how many cards the user owns. A mastered card in a 50-card deck got a 75-day step while one pass
through that deck takes 16 days, so the card was not due on any of its four passes and every slot of
those passes was filled from the top-up tier. The schedule was present in the code and absent from
the behaviour.

**The fix.** `reviewIntervalCap(cardCount:, dailyCount:)` returns `cardCount ~/ dailyCount`, clamped
to 1…75, and every rung is `min(rung, cap)`. Floored, not rounded, because the goal is "due by its
turn", and a cap rounded up (17 for 50÷3) would be one day longer than the pass, which is exactly the
late-week bug in miniature. 50 cards at 3 a day → 16, 10 at 3 → 3, 5 at 3 → 1, 1 at 3 → 1. A daily
count of 0 or less cannot happen (`computeSlots` returns early), but it returns the raw ladder rather
than dividing by zero.

**Deliberately not folded in: active days.** A user who asks for reminders Mon/Wed/Fri has a true
cycle of `cardCount × 7 ÷ (3 × dailyCount)` days, longer than the cap. Folding that in would raise
the cap, and raising it is the failure direction — every error here should make a card due sooner,
never later, because a card that is due too early is still in the pool while a card that is due too
late is skipped.

**Where it sits.** `reviewIntervalDays`, `reviewDueAt` and `isReviewDue` grew an optional `maxDays`;
null keeps the raw ladder, so every existing ladder test is unchanged and the cap is tested on its
own. `computeSlots` computes it once from `questionIds.length` and `frequency` and passes it into
`_pickQuestion`. No schema, no sync, no settings — the cap is derived from numbers the scheduler
already has.

**Tests.** Two new groups (5 cap tests, 1 capped-deck due test) and three scheduler fixtures re-based,
because in a small collection almost everything is now due and the old fixtures no longer described
a not-due card: two cards at one a day caps at two days, six cards at two a day at three days, nine
cards at two at four days. Two of them also had to move from "three days ago" to "four days ago"
because the scheduler's `now` in that group is 07:00 while the file's shared `now` is 09:00 — a
three-day-old card was not yet due at 07:00. `flutter test test/core/notifications/` → 63/63.

**Not covered.** The 1.2.0 packaging note written for `release/v1.2.0` never lands: that release was
folded into 1.2.1 instead (§36), so this section sits below the note that superseded it and §34 stays
unused.

## 33. SRS-lite: a due date per card, derived not stored (2026-12-05)

The 1.1.x reminder draw (§26) decided *who wins* inside a pool, but nothing made a card return
later because it was recalled well — every card was in the draw every week regardless. The store
copy has said "spaced repetition" since the listing was written. This closes that gap with the
smallest change that makes the sentence true, and deliberately not with SM-2.

**The decision (option A).** Ladder 1 → 3 → 7 → 16 → 35 → 75 days by *consecutive* correct
answers; a wrong answer → 1 day; never answered → due now. No per-card ease factor, no grade
scale, no stored interval. The user's window and daily count are untouched: those are the user's,
not the scheduler's.

**Where the interval lives.** Not in a column. `reviewIntervalDays(streak)` adds a step to
`score_records`' newest `answered_at` for that card, and `isReviewDue` compares it with now. That
choice removes four pieces of work at once:

- no schema bump (`_dbVersion` stays **5**) and no migration;
- no Firestore field, so `sync_service` pushes and restores the same documents as before — and
  since restore already replays the **full** score history, a new phone produces the same due
  dates with zero defaulting code;
- undo works for free: `_undoGrade` deletes the newest `score_records` row, which is exactly the
  row the streak was counted from;
- two devices cannot disagree about a schedule neither of them stores.

**What migrates: nothing.** A user who updates opens the app with their existing answer history,
which is already the schedule: a card answered right six times in a row becomes due in 75 days, a
card they never touched is due in the first slot. The 8-day look-ahead is rebuilt on the next
reschedule, as it already was.

**Files.**

- `lib/core/notifications/review_schedule.dart` (new, pure): `kReviewIntervalDays`,
  `reviewIntervalDays`, `reviewDueAt`, `isReviewDue`.
- `lib/models/question_practice.dart`: `consecutiveCorrect` (default 0 = wrong-or-unknown).
- `lib/core/database/database_helper.dart`: `getQuestionPractice()` is now **one** ordered pass
  (`orderBy: 'question_id ASC, answered_at DESC, id DESC'`) instead of a `GROUP BY` plus a
  newest-200 window. The first row of a group is the latest answer; the leading run of correct
  rows is the streak. The `recentAnswers` window is gone: the old design silently lost
  `lastWasCorrect` for any question whose last answer was older than the 200 newest rows, and a
  streak cannot be truncated that way.
- `lib/core/notifications/notification_scheduler.dart`: `_pickQuestion` draws due & unused-this-week
  → due & unused-today → all & unused-this-week → all & unused-today → anything. The last three
  tiers are the old behaviour, which is what keeps the daily count full when fewer cards are due
  than slots.
- `lib/core/notifications/draw_weighting.dart`: unchanged. It now decides *which* due card wins.

**Compatibility was the constraint, and the old tests enforce it.** An empty history marks every
card due, so tier 1 is exactly the pool the old code built, and `pickWeighted` still consumes one
`nextInt` for an even pool — `no history of any kind produces the same schedule as before` and all
16 determinism tests pass untouched. The weighting test that puts a wrong card ahead on repeat days
still passes because every card there is *not* due (all answered within a day).

**Gotcha found: a `group()` body runs at declaration time.** The first draft built
`tz.TZDateTime(tz.local, ...)` as a group-level `final`; the whole file then failed to load with
`Field '_local@…' has not been initialized`, because `setUpAll(tz_data.initializeTimeZones)` had
not run yet. Build the zone-dependent instant inside the helper, as `draw_weighting_test.dart`
already did.

**Tests (11, `test/core/notifications/review_schedule_test.dart`)**: the ladder table and its
clamping, never-answered due now, a wrong answer due the next day (not the same minute), a
three-in-a-row card waiting exactly seven days, a wrong answer dropping a strong card back to one
day, a due card beating an equally weighted not-due card for a whole week, the daily count being
topped up when only one of three cards is due, the due card leading the day it appears on, and a
full week still being scheduled when every card sits on a 75-day interval. Whole suite 156/156
(145 on `develop` + 11).

**Where the claim stands.** `tools/claims.json` `spaced-repetition` now lists
`review_schedule.dart` and its test under `proven_by`, and the note describes a real due-date
schedule instead of disclaiming one.
## 32. Reminder reliability screen for HyperOS / ColorOS / Funtouch (2026-12-01)

**Why.** Reminders stop arriving on vendor Android for three ordinary reasons, none of which shows an
error: the user denied `POST_NOTIFICATIONS` (Android 13+), `SCHEDULE_EXACT_ALARM` is denied by
default on Android 14+ so the app silently falls back to inexact delivery, or the vendor battery
manager pauses the app (the whole reason §17's MIUI path existed). The app already handled all three
in code, but the only place a user could learn about them was the onboarding sheet and the MIUI
bottom sheet — nothing on the settings path, and nothing for OPPO/realme/OnePlus or vivo/iQOO.

**What was added.** `lib/core/notifications/reminder_health.dart` probes the three live states and
maps manufacturer/brand onto `OemFamily {hyperos, colorOs, funtouch, stock}`. `oemFamilyFor` is pure
and takes both fields because the vendor name lands in `manufacturer` on one device and in `brand` on
another (Redmi reports `brand: Redmi`, POCO `brand: POCO`, realme `brand: realme`). The screen is
`lib/screens/settings/reminder_health_screen.dart`, reachable from the settings sheet, and it re-probes
on `AppLifecycleState.resumed` because every fix takes the user out of the app.

**Deep links are best-effort by design.** Autostart activities are renamed between OS versions and
carried by different packages (`com.coloros.safecenter`, `com.oplus.safecenter`,
`com.oneplus.security`). The screen tries each candidate for the detected family and falls back to
`AppSettings.openAppSettings()`, which always exists. A failed deep link must never block the steps —
the numbered instructions are the actual fix, the button is a shortcut.

**Deliberate omissions.** No WorkManager keep-alive and no "reliability score" — this screen reports
what the OS reports and nothing more. The probe fails *open* (platform-channel errors read as
"allowed"), because a false alarm on this screen would send users to change settings for no reason.
Reusing `MiuiBatteryDialog` was rejected: it is a two-step MIUI-only sheet with no state, and the new
screen has to show live state plus two more vendors.

**Tests.** `test/core/notifications/reminder_health_test.dart` pins the manufacturer/brand mapping
(including empty and mixed-case builds) and the issue list order. The probes themselves need a
device, so they are untested here. Suite 165/165 after this branch (156 on `develop`).

**Rebased onto `develop` twice on 2026-12-05.** The branch had been written against 2026-12-01 and
sat 29 commits behind, conflicting in three files; the second rebase, after the SRS-lite merge
(§33), conflicted only here in `SESSION_NOTES.md` and was resolved by keeping both sections (§33
above this one, newest first). The section above was renumbered from §19 to §32 on the first
rebase (that number had since been taken by the pre-tag gate), its three CHANGELOG bullets were
folded into the existing `### Added` list instead of opening a second one, and the settings tile was
re-inserted above the Manage categories row because `develop` had changed the same block.

## 37. Paid-ad creatives for Meta and Google, and three release-evidence rules (2026-12-05)

**Why.** The banner ad is the only revenue, and AdMob reported IDR554 over the last 7 days from 9
impressions — growth has to come from installs, and paid installs need creatives. None existed:
`store/assets/` holds the Play listing graphics, which are the wrong shape for a feed or a story and
have a different job (describe the app) than an ad (say one thing fast).

**What was added.** `tools/make_promo_ads.py` generates six PNGs in `store/promo/` from the same
`store/raw/` captures the Play screenshots are built from: 1:1 (`meta-feed`, 1080x1080), 9:16
(`meta-story`, 1080x1920) and 1.91:1 (`google-display`, 1200x628), each in en and id.
`store/PROMO_ADS.md` carries the copy that goes into the ad units next to the creative — headline,
primary text, description and call to action per platform, with character counts — plus the
pre-spend checklist.

**Layout gotcha, caught by looking at the render.** The first draft pinned "Available on Google Play"
to the bottom of the canvas and dropped the device on top of it, so the two overlapped in both tall
sizes. The device is now sized from the space left under the copy, allowed to overshoot by 40% so its
bottom edge crops off the canvas the way a print ad does, and the foot line sits under the button.
Worth recording because the overlap was invisible in the code and obvious in the PNG.

**Copy rule.** Every claim in the creatives is also a claim in `store/PLAY_STORE_LISTING.md` — free,
no subscription, no IAP, works offline, ads-supported. `tools/claims.json` stays the arbiter: an ad
may not say something the listing would not.

**Three release-evidence rules, imported from outside this repo.** A codex-era release-evidence
folder in `~/Documents/Codex/` (another project's PR/verdict/tester trail, no rules file in it)
showed three habits worth keeping, now in `AGENTS.md` under "Release evidence": verify the
*downloaded* published artifact (version, certificate, digest) rather than the local build; re-review
the amended diff of a scoped fix instead of restarting the whole branch; and write down what a
session could not check instead of letting the next one assume it passed.

**1.2.1 smoke test on the XTab (post-`main`).** The release APK built from the tagged `main` commit
installed cleanly and the package reports `versionName=1.2.1`, `versionCode=59`. Cold start 2.7 s, the
welcome screen and the email login screen both render, and logcat shows no `FATAL` / `E.`-level Flutter
error. **Not covered:** this XTab is signed out, so sign-in was not completed, no reminder was fired
and no question flow was exercised — those paths are still only covered by the unit tests.

## 38. The interstitial ad unit is real (2026-12-05)

**What changed.** `AdMobConfig.interstitialAdUnitId` was the placeholder
`ca-app-pub-REPLACE/REPLACE`. It is now the production unit
`ca-app-pub-5748487724665031/3438646461`. The app ID (`…~8799782807`, tilde) is a different thing
and was already correct; a tilde ID is the app, a slash ID is an ad unit.

**Why nothing else had to change.** `AdService._preloadInterstitialAd` already returns early with
`blocked / no_ad_unit` while `hasRealInterstitial` is false, and the show path already enforces the
daily count and the minimum gap between ads. Filling in the constant is the whole switch — no
screen, service or message change. `ad_funnel` already records `requested → filled → shown` for the
`interstitial` placement, so whether the unit actually serves is visible in Analytics, not only in
AdMob.

**What to watch after the release.** If the unit was created with the wrong format in AdMob (a
banner unit used as an interstitial), every load fails with `invalid_request` and the funnel records
`failed / invalid_request`: no crash, no revenue, and the only symptom is an interstitial count that
stays at zero. Check the placement's format in AdMob if that happens.

**Not covered.** No device test of the interstitial. Debug builds resolve to Google's public sample
interstitial, and the production unit exists only in a release build, so the first real check is
after 1.2.2 is on the Internal testing track.

## 39. 1.2.2: the interstitial unit rides with the skipped 1.2.1 (2026-12-05)

**Why a 1.2.2 at all.** 1.2.1 was merged to `main` and tagged, but it was never uploaded to Play.
The user chose to skip it and ship the interstitial together with it rather than upload twice, so
the build that reaches users for the first time in months is 1.2.2 (60), and its "What's new" has to
describe 1.2.1's user-visible work as well.

**What is in it.** Everything 1.2.1 carried (SRS-lite due dates, the interval cap, per-day due
checks, the reminder reliability screen, phone sign-in removed) plus one line in
`lib/core/ads/ad_config.dart`: the interstitial unit is the production
`ca-app-pub-5748487724665031/3438646461` instead of the placeholder.

**Branching gotcha worth remembering.** `release/1.2.2` was cut from `develop` at first, which was
wrong twice over: `develop` is deliberately behind `main` (the 1.2.1 back-merge is still an open PR),
so the branch was missing the 1.2.1 changelog, release-notes block and session sections, and
`pubspec.yaml` there still read `1.1.1+58`, so the version tool computed build 59 — the same number
as the `v1.2.1` tag, which `tools/preflight.py` rejects because a versionCode must rise above the
last tag. The branch was reset onto `main` and the one app file was taken from the feature branch
instead. Rule of thumb: **when `develop` is behind `main`, cut the release branch from `main`.**

**Also learned:** `tools/bump_version.py --version` takes a bare `x.y.z` and always computes `+N`
itself; passing `1.2.2+60` is rejected with `--version must look like 1.2.3`.

## 40. Landing page on Firebase Hosting (2026-12-05)

**Why Firebase Hosting.** The privacy policy now lives on GitHub Pages, and Pages needs a public
repository on a free plan. The user wants the repository private. A private repository removes the
Pages site, and the Play Console and AdMob links would break. Firebase Hosting serves files at
deploy time and does not read GitHub, so both needs fit in one place: private repo, public site.

**What was added.** A `site/` folder with `index.html`, `assets/style.css`, `assets/main.js`,
copied screenshots, the icon and a social cover, plus a copy of `docs/privacy/`. A root
`firebase.json` publishes `site/` with cache and security headers. `site/README.md` holds the deploy
steps. The page carries `MobileApplication` and `FAQPage` JSON-LD for Google and AI answer engines.

**Copy rule.** The page repeats store claims: free, no subscription, offline, no data sold. These
come from `store/PLAY_STORE_LISTING.md`, so a change to one needs the same change in the other.
`tools/check_claims.py` reads `store/` only. It does not read `site/`.

**Deploy (2026-12-05).** `firebase-tools` 15.38.1 came from npm. The owner signed in as
`agustiarfalahi@gmail.com`. A root `.firebaserc` links project `random-recall-app`. The hosting
site ID is also `random-recall-app`, so the free URL is `https://random-recall-app.web.app/`.
`firebase deploy --only hosting` uploaded 14 files and released a version.

**Checked after the deploy.** Every path answered 200 with the right content type: `/`,
`/assets/style.css`, `/assets/main.js`, `/assets/icon-512.png`, `/assets/screenshots/home.png`,
`/assets/og-cover.png`, `/privacy/`, `/privacy/delete-account.html` and `/privacy/style.css`.
The canonical URL, `og:image` and `og:url` now hold the absolute domain.

**Not covered.** The page has not been viewed in a browser at any width. The privacy copy exists
twice (`docs/privacy/` and `site/privacy/`) until Pages is turned off. Keep them the same or
delete one. The Play Console and AdMob URLs still point at GitHub Pages, and they need a manual
change in the consoles.

## 41. Account deletion runs on the website, and the release path is written down (2026-12-05)

**Why the page changed.** Play accepts "a link that initiates account deletion, a customer service
email or a form". The page led with "fastest way: inside the app" and pushed a reader who no longer
had the app to a 30-day email wait. A page that sends people back to the app is the weakest form
of that list.

**What the form does.** `docs/privacy/delete.js` signs the visitor in (Google popup, or email and
password), deletes the four subcollections the app writes (`questions`, `categories`,
`score_records`, `private`) in batches of 400, deletes `users/{uid}`, then calls `deleteUser` and
signs out. That is the same order as `ProfileService._deleteUserData`, which matters: Firestore
does not cascade, and the auth session must still exist while the data goes.

**Why it needs no server.** The visitor's own credentials carry the write. `firestore.rules` allows
`write` only when `request.auth.uid == userId`, and a delete has `request.resource == null`, so
the existing rule already permits it. A Cloud Function would have needed the Blaze plan, which this
project does not have.

**Two states, both compliant.** `firebase-config.js` ships with an empty `apiKey`. While it is
empty the page hides the form, says the form is not on yet, and keeps the email route. Nothing
breaks if the owner never fills it in.

**Setup, done the same day.** `firebase apps:create web delete-account-page` added the Web app
`1:737631418905:web:a01175c2c8c7809981c888`, and `firebase apps:sdkconfig WEB <id>` printed the four
public values now in both copies of `firebase-config.js`. A wrong-password sign-in on the live page
returns "That email and password do not match an account", which proves the key is accepted and the
Auth endpoint answers. Still open: the Google popup has not been tried, and App Check enforcement
for Firestore is unverified — an enforced App Check rejects a browser with no token and the page
says "The server refused the request".

**The runbook.** `store/DEPLOYMENT_RUNBOOK.md` is the fixed path: permissions Tama must grant, the
one-time App content and store settings, the five files to send per release, the upload steps, the
five device checks, and the failure table. The owner holds only `Manage store presence` and
`Manage policy declarations` is still missing, so the runbook writes every such step as a request
to Tama.

**Not covered.** No account has actually been deleted through the form: that needs a real test
account and a real password. Do A5 in the runbook before a release depends on it.

## 42. app-ads.txt, and why AdMob said it could not verify the app (2026-12-05)

**The AdMob banner.** "We couldn't verify Random Recall: Daily Practice (Android)" is not an app
failure. The page names the cause itself: "We didn't find a developer website in your app listing
on Google Play." AdMob crawls the developer website in the Play listing and reads
`https://<that-domain>/app-ads.txt`. With no website in the listing there is nothing to crawl, so
the check fails before it ever reaches a file.

**What was added.** `site/app-ads.txt` with one line:
`google.com, pub-5748487724665031, DIRECT, f08c47fec0942fa0`, taken from the AdMob snippet. It is
at the domain root because AdMob looks only there. Deployed and checked: 200, `text/plain`, body
matches.

The `f08c47fec0942fa0` value is Google's certification authority ID. It is the same in every
app-ads.txt for every publisher, so it is not a secret and not account-specific.

**Two remaining steps are in Play Console, not on this site.** The developer website field must
hold `https://random-recall-app.web.app/`, and AdMob → App settings → **Link to Google Play** must
point at the package. Until both exist AdMob cannot start the crawl, and it keeps the app on
"Requires review".

**Not covered.** The AdMob crawl has not run against the new file: it needs the Play listing field
first.

### 42b. The two AdMob apps (2026-12-06)

The AdMob account holds two Android apps for the same product, and they are not equal.

| AdMob app ID | Ad units | Google Play link |
|---|---|---|
| `~8799782807` | 2 active (banner `…/2809264532`, interstitial `…/3438646461`) | none |
| `~8780059328` | 0 | `com.inkpebble.randomrecall` |

The app is built against `~8799782807`. The ad unit IDs in `ad_config.dart` sit under it, and an
ad unit cannot move between AdMob apps. So `~8799782807` is the real app, and it is the one that
needs the store link. `~8780059328` is an empty duplicate made by a second **Add app** run. It can
be hidden with **App visibility**, but AdMob does not delete apps.

Linking the store to `~8780059328` would look correct in the apps list and be wrong in practice:
the verified app would carry no traffic, and the app that serves ads would stay unverified.

**The block found on 2026-12-06.** The search in **Add stores to app** shows the Play listing as
**Added**, and **Continue** is grey, because the duplicate holds the link. A store ID links to one
AdMob app at a time. AdMob help 13683020 is the fix: duplicate → App settings → App store details →
**Edit** → **Clear store details** → Save. The page states that a clear lets you "reuse its package
name or store ID in a different app". Then the real app takes the link, and the duplicate loses ad
serving. It has no ad units, so the loss is zero.

**Play Console paths that changed.** The current console has no "Contact details" item in the left
menu. The website and the privacy URL are on **Store settings → Store listing contact details →
Edit**. Tags are on the same page, under **App category**. The owner's app ID in the console URL is
`4973753372253495604` and the developer ID is `5283230677261898389`.

### 42c. Gmail "Send mail as" ends in January 2027 (2026-12-06)

Google support page 17101213 says that from January 2027 Gmail stops the "Send as" feature for
addresses that Google does not host, on the web and in the mobile apps. Gmailify and POP fetching
stop in the same month. Gmail aliases and Workspace identities continue to work.

The free custom-domain plan must not depend on that feature. Forwarding into Gmail stays, so mail
is read there. To answer from `support@`, use the mail host's own webmail or add the account to
the Gmail mobile app, which Google keeps.

## 43. The Play and AdMob blocks are cleared (2026-12-06)

**Play Console.** The developer website and the privacy URL are now on **Store settings → Store
listing contact details**. The tags are Education, Study guide and Test preparation. "Study"
alone and the flashcard tags were left out, because a tag must be obvious to a user who never saw
the app.

**AdMob.** The store details on the duplicate app `~8780059328` were cleared with the help page
13683020 procedure. The Play listing now links to the real app `~8799782807`, which holds the two
ad units. The wizard shows step 3 **Verify app**, so the link and the verification request are in.
AdMob crawls `https://random-recall-app.web.app/app-ads.txt` in this step. The review takes 2–3
days, and the owner reads the result on **App settings**.

**Email: no paid domain.** The owner chose to skip a custom domain. The support address stays
`agustiarfalahi@gmail.com`, and no DNS records are needed. Section 42c stays as a record only: it
matters again if an address on a custom domain is ever bought. Nothing in the store listing or the
site changes now.

**A5 has a trap: a test notification writes no practice record.** Runbook A5 asks for one question
and one practice record. Two code facts make that harder than it reads.

- A score record comes only from a real reminder. `sendTestNotification` routes to the practice
  screen with `isPractice: true`, and both question screens skip `insertScoreRecord` in that case.
  So the owner answers a scheduled reminder, or adds one `score_records` document by hand.
- An email sign-up stays unverified until the link is tapped, and `SyncService.performBackup`
  returns early for an unverified user. A test account with no verified address never reaches
  Firestore, so the deletion test would prove nothing.

The runbook now gives the full step list and the four proofs. A page message is not a proof. The
account being absent from **Authentication → Users** is.

**"Monetize with Play" is not AdMob.** The dashboard offers a merchant account for in-app purchases
and subscriptions. It has no link to AdMob, which pays per impression. The app sells nothing, so the
card stays empty. Runbook A6 records this, so a later session does not sign up for tax and bank work
that earns nothing.

**The first A5 attempt stopped at the verification mail.** The XTab was reachable for one command
(`8004`, app 1.2.1 build 59) and then dropped off adb. It holds one Google account, the owner's, so
a Google sign-up would attach the test data to the real account. That is not acceptable. The email
path needs the link from `agustiarfalahi+a5@gmail.com`, and no agent tool reads that inbox.

**Not covered.** AdMob has not answered the review. Runbook A5 part 2 ran later the same day;
section 44 holds the result and the two limits it found.

## 44. A5 runs on the live page, and two limits stop the rest (2026-12-06)

The owner connected the Gmail app to the agent, so the verification link is now readable. Three
test accounts went through the live delete page: `agustiarfalahi+a5@gmail.com`,
`agustiarfalahi.a5b@gmail.com` and `agustiarfalahi+a5c@gmail.com`. Each run showed "Your account
and data are deleted. You can close this page.", hid the signed-in block, and left an address that
no longer signs in (`INVALID_LOGIN_CREDENTIALS`). The page, the form, the `DELETE` gate and the
sign-out all work against the real project.

**The page needs a fresh sign-in.** The first delete stopped with "For your safety the session
expired" because ten minutes had passed since the sign-in. A second sign-in and an immediate press
of the red button deleted the account. The runbook now says this.

**Limit 1: the live ruleset is not the file in this repository.** The page and the REST API got
`permission-denied` for every create and update under `users/{uid}` with a verified, own-uid
account, while `getDoc`, a collection list and a delete of a missing document were accepted. App
Check is not the cause: enforcement rejects reads as well, and the reads passed. The repository
rules allow that write, so the live ruleset must differ. No document was ever created for a test
account, so the four-proof table is complete except the Firestore row. If writes fail for all
clients, cloud backup is broken for every user, and that is a release blocker. Read
**Firestore → Rules** in the console before the next release.

**Limit 2: the app rejects the runbook's own test address.** `email_signup_screen.dart` and
`email_auth_screen.dart` validate with `^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$`, which has no `+`. A plus
address is the only fresh address that reaches the owner's inbox: a dotted address is a different
Gmail mailbox, not the same one. Part 1 step 2 of A5 therefore fails as written. The installed
build is also sideloaded, and App Check reports "Too many attempts", so the app sends a placeholder
token and shows "Sign up failed" after Firebase Authentication has already made the account.

**Not covered.** No Firestore document was deleted, because none could be created. The app-side
proof (a sign-in that fails after deletion) was not run.

**Two possible fixes, not applied.** Allow `+` in both validators, and read the live rules against
`firestore.rules`. Both need an owner decision, because one changes the app and the other can change
what every client may write.

### 44b. Root cause: Firestore has no `size` property, so every write failed (2026-12-06)

The owner answered with option B and asked for the rules to be deployed. The deploy printed
"latest version of firestore.rules already up to date, skipping upload", so the live ruleset was
the repository file all along. The fault was inside that file.

**The line.** `allow write: if ... && (request.resource == null || request.resource.size < 100000)`.
`request.resource.size` is a Cloud Storage property. In Cloud Firestore the `Resource` type has
`data` and `id`, and no size. The expression raises an error, and the rules engine treats an error
as a deny.

**Why only writes failed, and why nobody saw it.**

1. A create or an update evaluates the right side of the `||`, which errors, so the write is denied.
2. A delete makes `request.resource == null` true, and the `||` short-circuits, so the delete passes.
3. `SyncService` catches the `permission-denied`, so the app shows no error and the local data stays
   on the phone.

The commit `ebe235c` added the cap on 2026-08-06. From that day to this one, no account could save
to Firestore. This session found it only because A5 tried to write a test document.

**The fix.** The condition is removed, and a comment in `firestore.rules` names the reason. Firestore
already refuses a document above 1 MiB, which is the limit the cap was trying to copy. The rule now
reads `allow write: if request.auth != null && request.auth.uid == userId;`. `firebase.json` gained a
`firestore` target that points at the file, because the deploy could not find one. Deployed on
2026-12-06.

**A5 then passed, with data.** Account `agustiarfalahi+a5e@gmail.com` held a profile document, one
question and one practice record. The page deleted the tree and the account, the success text
showed, and a sign-in returns `INVALID_LOGIN_CREDENTIALS`. An admin listing of
`users/{uid}` printed nothing afterwards; on an empty path that command prints nothing, which was
checked against a path that never held a document.

**Not covered.** The app-side proof still needs an account the app can make. The `+` validator
blocks the runbook address, and the sideloaded build fails App Check. That is section 44, and it is
not fixed yet.

## 45. The `+` validator is fixed, and the runbook gets a message for Tama (2026-12-06)

**The validator.** `email_signup_screen.dart` and `email_auth_screen.dart` both checked the address
with `^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$`. The pattern has no `+`, so `agustiarfalahi+a5e@gmail.com`,
the address runbook A5 tells the owner to use, was refused before Firebase Authentication saw it.
Both patterns now read `^[\w\-\.+]+@([\w-]+\.)+[\w-]{2,4}$`, and a comment names the reason. The
rest of the check is unchanged: one `@`, a dot in the domain, and a 2–4 letter last part.

This is the owner's answer **A** to the decision in section 44b. It travels inside PR #81, so the
fix and the record of the A5 run that found it land together.

**Why the fix is safe.** A plus sign is a legal character in the local part of an address, and
Firebase Authentication accepts it. The field is a convenience check only; the server still decides
whether an address is valid and whether it exists. An address without `+` behaves exactly as before.

**The runbook question.** In a company the runbook is a contract between teams: it names who does a
step and who validates it, and the signature is what makes a release auditable. This project has
three actors, not two teams — the owner, Tama, and Google — and one of the two people cannot read
this repository. So the file has two jobs here, and they are separate:

1. **A permission map.** It says which step needs a Play Console permission, and it writes that step
   as a request to Tama. That is the job that keeps a release from stalling.
2. **A validation record.** Only step B4 and the A5 proof are real validation. Every other step is a
   description of an action, not a check with a signature.

The gap is visible: no step names who validates it. `store/TAMA-HANDOFF.md` closes the half that can
be closed without a second person — it gives Tama the steps and gives the owner the three things to
read after Tama replies.

**The new file.** `store/TAMA-HANDOFF.md` holds the message for Tama in two parts: the two requests
open today (three permissions and the App content rows), and the five files plus ten steps of a
release. Indonesian first, English copy for the record. It points at runbook A1, A3, B2, B3 and B5,
so the two files must change together.

**The XTab holds the fix now.** A debug APK built from `c3ba52a` is installed on the ADVAN XTab
(`1.2.2`, debuggable). A debug build uses the App Check debug provider, so it prints a secret
instead of failing. The install replaces the sideloaded release build and clears the app data. The
secret is `270a68da-c415-4445-acca-1acaa5e77e4e`. Add it in the Firebase console before A5 part 1
runs: App Check → Apps → the Android app → **Manage debug tokens**. Without it Firestore refuses
every write. `ProfileService.deleteAccountEmailAuth` deletes the Firestore data before it deletes
the account, so the delete stops at the first refused write and the account stays.

**A limit on the pre-send check.** The owner account holds **Manage store presence** only. **Policy →
App content** needs **Manage policy declarations**, so that screen can refuse to open for the owner.
The "Before sending" section of `store/TAMA-HANDOFF.md` now says to send the App content list
unchanged when Play refuses the screen.

**Not covered.** No new AAB exists, so the validator fix is not on Play. A5 part 1 still needs the
debug token above, and then one signed-in delete on the XTab.

