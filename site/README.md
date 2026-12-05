# Landing page (Firebase Hosting)

The public site for Random Recall. Static HTML, one stylesheet, one small script. No build
step and no framework, so a deploy uploads the files as they are.

Live target: `https://random-recall-app.web.app/`. The Firebase project is `random-recall-app`
and it is already linked in `.firebaserc` at the repo root.

## Files

| Path | Purpose |
|---|---|
| `site/index.html` | Landing page: hero, how it works, features, screenshots, pricing story, FAQ, JSON-LD |
| `site/assets/style.css` | Styles and motion (nav, hero, cards, gallery, FAQ, reveal on scroll) |
| `site/assets/main.js` | Reveal on scroll, sticky nav. No libraries |
| `site/assets/screenshots/` | Phone screenshots, copied from `store/assets/screenshots/` |
| `site/assets/icon-512.png` | App icon |
| `site/assets/og-cover.png` | Social preview image, copied from the Play feature graphic |
| `site/app-ads.txt` | AdMob seller record. Must be at the domain root, not in a subfolder |
| `site/privacy/` | Copy of `docs/privacy/`. The privacy policy and the delete-account page |
| `site/privacy/delete.js` | The delete page's form: sign in, delete the Firestore tree, delete the auth account |
| `site/privacy/firebase-config.js` | Public Firebase web settings for that form. Empty until the owner adds a Web app |
| `firebase.json` (repo root) | Hosting config: publishes `site/`, adds cache and security headers |

`site/privacy/` is a copy, not a link. Change `docs/privacy/` and copy the files again, or
move the source of truth here. Keep both places the same while GitHub Pages still serves them.

## Deploy

1. Install the CLI: `npm install -g firebase-tools`.
2. Sign in: `firebase login`.
3. Test locally: `firebase serve --only hosting`.
4. Publish: `firebase deploy --only hosting`.

The project is linked, so `firebase use --add` is not needed. The canonical URL, `og:image`
and `og:url` in `site/index.html` already hold the absolute live address.

## Deletion page setup

The delete page can remove an account by itself. It needs one public setting file, one time.

1. Open <https://console.firebase.google.com/project/random-recall-app/settings/general>.
2. Scroll to **Your apps** and click the web icon (`</>`).
3. Name the app `delete-account-page` and click **Register app**. Do not tick Hosting.
4. Copy `apiKey`, `authDomain`, `projectId` and `appId` from the snippet.
5. Paste the four values into `docs/privacy/firebase-config.js`, then copy that file to
   `site/privacy/`.
6. Deploy, then run step A5 of `store/DEPLOYMENT_RUNBOOK.md`.

Until step 5 the page hides the form and keeps the email request. It stays compliant.

Done on 2026-12-05: the Web app `delete-account-page` exists
(`1:737631418905:web:a01175c2c8c7809981c888`) and its four values are in both copies of
`firebase-config.js`. Create the app again only if it is deleted.

Check App Check in the console. If Firestore enforcement is on, a browser without a token is
refused and the page says so. Either keep enforcement off for web or add a reCAPTCHA key for the
web app.

## Add a screenshot

1. Put the framed image in `store/assets/screenshots/`.
2. Copy it to `site/assets/screenshots/`.
3. Add a `<figure>` in the `#screens` gallery with `width="1080" height="1920"` and useful
   `alt` text.

## Notes

- The repo can be private. Firebase Hosting reads files from this folder at deploy time. It
  does not read the GitHub repository.
- The site makes no network calls except Google Fonts. Remove the two `<link>` tags to use
  system fonts only.
- Any new claim ("free", "offline", "no subscription") must stay true in the app. `store/`
  copy and this page are read by the same people.
