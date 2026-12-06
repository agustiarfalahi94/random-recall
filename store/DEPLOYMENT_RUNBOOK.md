# Deployment runbook — Random Recall

Fixed, end-to-end steps from a merged release to a live app on Google Play.
Use this file for every release. Do not improvise a step.

**Who does what**

| Person | Does |
|---|---|
| Owner (Agustiar) | Builds the release, writes the copy, sends the files, checks the upload |
| Tama (Play Console owner) | Uploads the AAB, edits the store listing, completes App content, promotes the release |
| Google | Reviews the release, then serves it |

The owner has **Manage store presence** only. Tama holds the rest. Anything that needs a
permission in the tables below is a request to Tama, not a task the owner can finish alone.

**Fixed values**

| Item | Value |
|---|---|
| App name | Random Recall: Daily Practice |
| Package | `com.inkpebble.randomrecall` |
| Play listing | https://play.google.com/store/apps/details?id=com.inkpebble.randomrecall |
| Website | https://random-recall-app.web.app/ |
| Privacy policy URL | https://random-recall-app.web.app/privacy/ |
| Account deletion URL | https://random-recall-app.web.app/privacy/delete-account.html |
| Contact email | `agustiarfalahi@gmail.com` |
| AdMob app ID | `ca-app-pub-5748487724665031~8799782807` |
| AdMob publisher ID | `pub-5748487724665031` |

---

## Part A — One-time setup (do once, then skip)

### A1. Permissions for Tama to grant

1. Open **Play Console → Users and permissions**.
2. Select the owner account.
3. Grant these permissions:

| Permission | Needed for | Why it matters |
|---|---|---|
| Manage store presence | Store listing, pricing, country list | The owner cannot edit the listing without it |
| Manage policy declarations | App content: Data safety, privacy policy URL, ads, target audience, content rating | Without it the Data safety form cannot be opened, and a release cannot be published |
| Release to testing tracks | Upload the AAB to Internal testing | Without it nobody can upload a build |
| Release to production, exclude devices, and use Play App Signing | Promote a tested release | Without it the release stops at the testing track |

4. Save. Ask Tama to confirm the save, because the screen does not send a mail.

### A2. Store settings — owner, **Store settings** page

Open this page: https://play.google.com/console/u/0/developers/5283230677261898389/app/4973753372253495604/store-settings

It holds the category, the tags and the contact details. There is no "Contact details" item in the
left menu of the current console.

1. Paste the text rows of `store/PLAY_STORE_LISTING.md` into the store listing. The listing is
   edited on the **Store listings → Default store listing** page.
2. In **Store listing contact details**, click **Edit**.
3. Set **Website** to `https://random-recall-app.web.app/`.
4. Set **Privacy policy** to `https://random-recall-app.web.app/privacy/`.
5. Keep the email address.
6. Save.
7. In **App category**, click **Manage tags**. Add tags that describe the app. The limit is five.
   A tag must be obviously true for a user who never saw the app.
8. Save.

Tags do not raise a keyword rank. They group the app for **Similar apps**, for the Explore rows and
for the peer group in the console. Choose them, then do not touch them again in the same release.

**Done on 2026-12-06.** The website and the privacy URL are set. The tags are Education, Study
guide and Test preparation. A tag must match the app, so "Study" alone and the flashcard tags
are not used.

### A3. App content — Tama, **Policy → App content**

Open each row. Fill it from `store/PLAY_STORE_LISTING.md`.

| Row | Answer |
|---|---|
| Privacy policy | `https://random-recall-app.web.app/privacy/` |
| App access | All functionality is available without special access. Sign-in is optional, and every feature works signed out |
| Ads | Yes, the app contains ads |
| Content rating | Complete the questionnaire with the answers in the store file |
| Target audience | 13 and older. The app has no child-directed content |
| Data safety | Copy the table in `store/PLAY_STORE_LISTING.md` → Data safety |
| Data deletion | `https://random-recall-app.web.app/privacy/delete-account.html`, and tick that users can also request deletion inside the app |
| News app | No |
| COVID-19 apps | No |
| Government app | No |
| Financial features | None |

The Data safety form has one trap. The deletion URL is a page that deletes the account by
itself, so answer **"Users can request that their data is deleted"** and give that URL. Do not
give a page that only explains a policy.

### A4. Link AdMob to the listing — owner

There are **two apps** in the AdMob account. Only one is real:

| AdMob app | App ID | Ad units | Action |
|---|---|---|---|
| `Random Recall` | `ca-app-pub-5748487724665031~8799782807` | 2 active | Link Google Play here. This is the real app |
| `Random Recall: …` | `ca-app-pub-5748487724665031~8780059328` | 0 | Duplicate. Hide it, and do not link it |

The real app is the one with the ad units, because the units in `lib/core/ads/ad_config.dart`
belong to it. An ad unit cannot move to another AdMob app.

**The Play listing can link to one AdMob app only.** The duplicate already holds the link, so the
search shows **Added** and the **Continue** button stays grey. Clear the link on the duplicate
first. The AdMob help page 13683020 gives these steps, and it says the store ID is free to reuse
after the clear.

1. Open https://admob.google.com/v2/apps/8780059328/settings.
2. In **App store details**, click **Edit**.
3. Click **Clear store details**.
4. Click **Save**. Ad serving stops for this app. It has no ad units, so nothing is lost.
5. Open https://admob.google.com/v2/apps/8799782807/settings.
6. Click **Link to Google Play** in **App store details**.
7. Search `com.inkpebble.randomrecall` and select the listing.
8. Click **Continue**. The status moves from **Requires review** to **Ready** in 2–3 days.
9. Open https://admob.google.com/v2/apps/ list. Use **App visibility** to hide the duplicate.

**Done on 2026-12-06.** The store details on the duplicate were cleared. The store link is now on
`~8799782807`, and AdMob shows step 3 **Verify app**. AdMob is reviewing the app, and it crawls
`app-ads.txt` in this step. Wait 2–3 days, then open **App settings** and read the status.

AdMob reads the developer website from the Play listing. A4 puts it there. Then AdMob can find
`app-ads.txt` on that host.

### A4b. The app-ads.txt file — already published

`site/app-ads.txt` is live at https://random-recall-app.web.app/app-ads.txt. It holds one line:

```
google.com, pub-5748487724665031, DIRECT, f08c47fec0942fa0
```

The file must sit at the domain root. A copy in a subfolder is not found. The domain must match
the developer website in the Play listing, character for character.

The page "We couldn't verify …" appears until both A2 and A4 are done. It is not a failure of
the app. AdMob says "We didn't find a developer website in your app listing on Google Play", which
is a Play Console value, not a file on this site. Both steps are done on 2026-12-06, so the next
message from AdMob is the result of the review.

### A5. Confirm the deletion page works — part 2 done on 2026-12-06

Use a fresh email account, not a real user. A plus address on the owner's own mailbox works:
`agustiarfalahi+a5@gmail.com`. The verification mail arrives in the normal inbox.

**Part 1 — make the test account.**

1. In the app, sign out of the real account.
2. Tap **Sign Up** and use `agustiarfalahi+a5@gmail.com` with a password you can type twice.
3. Open the verification mail and tap the link. Sync stays off until the address is verified.
4. In the app, sign in with that account again.
5. Tap **+** → **New Question**, type a short question, and tap **Add Question**.
6. Make one practice record. A test notification does **not** count: it opens the practice
   screen and writes no score. Set **Notification schedule**, then answer the next real reminder
   from the notification shade. If a reminder will not come today, add one document by hand in
   Firestore under `users/{uid}/score_records` with any fields.
7. Wait 10 seconds. Auto-backup writes 5 seconds after a local change.
8. In Firestore, open `users/{uid}`. It must hold at least one `questions` document and one
   `score_records` document. Do not continue before both exist.
9. In the app, sign out again, so the app writes nothing more to this account.

**Part 2 — delete it from the browser.**

10. Open https://random-recall-app.web.app/privacy/delete-account.html.
11. Type the same email and password in the email form and sign in.
12. Type `DELETE` and press the red button.
13. Read the result. The page must say "Your account and data are deleted. You can close this
    page."

**What proves the deletion worked — check all four.**

| Check | Proof |
|---|---|
| The page | "Your account and data are deleted…" shows, and the signed-in block hides |
| Firebase Authentication → Users | The email is no longer in the list |
| Firestore → `users` | No document with that uid, and no `questions` or `score_records` under it |
| The app | Sign-in with that email and password fails with "do not match an account" |

A message is not a proof. "The server refused the request" means App Check blocked the write, and
the account still exists.

**Result on 2026-12-06.** The procedure ran on the live page with four test accounts:
`agustiarfalahi+a5@gmail.com`, `agustiarfalahi.a5b@gmail.com`, `agustiarfalahi+a5c@gmail.com` and
`agustiarfalahi+a5e@gmail.com`. The page reported success each time, and a later sign-in with each
of the four addresses returns `INVALID_LOGIN_CREDENTIALS`.

| Check | Result |
|---|---|
| The page | Pass. The success text shows, and the signed-in block hides |
| Firebase Authentication → Users | Pass. A sign-in for each of the four addresses fails |
| Firestore → `users` | Pass. The profile, one question and one practice record existed before the delete, and an admin listing of the tree printed nothing after it |
| The app | Not run. It needs a build with the `+` validator fix, and a build that App Check accepts |

A delete that comes more than a few minutes after the sign-in stops with "For your safety the
session expired". Sign in again and press the red button at once.

**The first run found a real fault: the rules blocked every write.** The page and the REST API
returned `permission-denied` for each create and update under `users/{uid}`, while the same account
could read and delete. The cause was one condition in `firestore.rules`: `request.resource.size`.
Firestore has no `size` property in rules; Cloud Storage has one. The check raised an error, and an
error is a deny. Deletes passed only because `request.resource == null` short-circuits first.
The fault was live from 2026-08-06, so cloud backup failed for every user in that time. The rules
are fixed and deployed, and A5 passed with data afterwards. Firestore rejects a document above
1 MiB by itself, so the write needs no size check.

The email validator in the app refused `+` addresses until 2026-12-06
(`^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$`). It now allows `+`, so Part 1 step 2 works on a build that
holds the fix. An older installed build still refuses the address, and a plus address is the only
fresh address that reaches the owner's inbox. The installed build is also sideloaded: App Check
reports "Too many attempts", the app sends a placeholder token, and the sign-up shows "Sign up
failed" after Firebase Authentication has already made the account.

If step 12 stops with "The form on this page is not switched on yet", the web config is missing.
See `site/README.md` → **Deletion page setup**.

### A6. "Monetize with Play" is not AdMob — no action

The app dashboard shows a **Monetize with Play** card with a **Get started** button. Do not press it
for this app.

**Monetize with Play** is the payment path for **in-app purchases and subscriptions**. It asks for a
merchant account: business details, tax data and a bank account. Google then takes 15% to 30% of
each sale.

**AdMob** is the ad path. It pays per impression and per click, it needs no merchant account, and
Google takes no share of the ad revenue. Random Recall uses AdMob only.

The app has no purchase, no subscription and no paywall. A merchant account would add legal and tax
work and earn nothing. The card stays empty, and that is correct.

---

## Part B — Every release, start to finish

### B1. Build the release — owner

1. Confirm `main` holds every fix. Merge `develop` into `main` through a release PR.
2. On `main`, run:

```bash
export PATH="$PATH:$HOME/flutter/bin"
flutter build appbundle --release
python3 tools/preflight.py
```

3. Tag the commit `vX.Y.Z` and push the tag. CI builds the AAB and attaches it to the GitHub
   Release.
4. Download the AAB **from that release**. Do not send a local build.

### B2. Send one message to Tama — owner

`store/TAMA-HANDOFF.md` holds the same five items and the same steps as one paste-ready message.
Send that file when Tama needs the whole path. Attach or link these five items:

| # | Item | Source |
|---|---|---|
| 1 | `app-release.aab` | GitHub Release asset for the tag |
| 2 | Release notes, English | `store/RELEASE_NOTES.md` |
| 3 | Release notes, Indonesian | `store/RELEASE_NOTES.md` |
| 4 | New or changed screenshots | `store/assets/screenshots/` |
| 5 | Version name and build number | `pubspec.yaml` |

Use this text for the message:

```
Random Recall X.Y.Z (build N).

1. Upload the attached AAB to Internal testing.
2. Use the release notes below for both languages.
3. Tell me when the track is live, so I can install it and check.
Do not promote to production until I reply.

Notes EN:
<copy from store/RELEASE_NOTES.md>

Notes ID:
<copy from store/RELEASE_NOTES.md>
```

### B3. Upload to Internal testing — Tama

1. Open **Play Console → Testing → Internal testing → Create new release**.
2. Upload `app-release.aab`.
3. Paste the English notes, then the Indonesian notes.
4. Resolve any error Play shows. Do not change the build number to hide an error.
5. Click **Save**, then **Review release**, then **Start rollout to Internal testing**.
6. Send the owner the confirmation.

### B4. Check the build on a phone — owner

1. Open the Internal testing opt-in link on the phone.
2. Install the build from Play. It must show the same version name and build number.
3. Check these five things once:
   - the app opens and reaches the home screen;
   - Google sign-in completes;
   - one reminder fires;
   - one question can be answered;
   - Profile → Delete Account opens the confirmation.
4. Reply to Tama with "checked" or with the failure.

### B5. Promote to production — Tama

1. Open **Production → Create new release**.
2. Select the build that passed B4. Do not upload a new file.
3. Paste the same notes.
4. Click **Start rollout to production**, with a staged rollout of 20%.
5. Send the owner the confirmation.

### B6. Close the release — owner

1. Write the result in `docs/SESSION_NOTES.md`, including what was **not** checked.
2. Raise the rollout to 100% after 3 days with no crash report.
3. Reply to any review from a user inside 48 hours.

---

## Part C — When something fails

| Symptom | Cause | Fix |
|---|---|---|
| "Version code N has already been used" | The build number did not rise | Bump the build number, rebuild, send a new AAB |
| "App content is incomplete" | A row in A3 is empty | Tama opens **App content** and finishes that row |
| "You do not have permission" | A permission in A1 is missing | Ask Tama for that row |
| Ads do not appear | AdMob still says **Requires review** | Finish A4, then wait 2–3 days |
| Review rejected for "account deletion" | The deletion URL is missing or wrong | Use the fixed URL above, and confirm A5 |
| Review rejected for "data safety" | The form disagrees with the app | Re-check the table in `store/PLAY_STORE_LISTING.md` |

---

## Part D — What the owner sends back after a release

Send these four lines to the person who maintains this repository, so the record stays true:

```
Version: X.Y.Z (build N)
Track: internal / production
Checked on device: yes or no
Problems found: none, or a short list
```
