# Hand-off to Tama — access, App content, and the steps for each release

`store/DEPLOYMENT_RUNBOOK.md` is the full path from a merged release to a live app. This file is
the message for Tama. It has two parts. The last section says what to check before you send it.

- **Part 1 — send now.** Two requests. There is no build file, because no new release waits on it.
- **Part 2 — every release.** The five items to send, then the steps Tama follows.

Tama reads the Indonesian text. The English text is a copy for the record. The runbook holds the
same steps as A1, A3, B2, B3 and B5; change both files together.

The owner holds **Manage store presence** only. Every step below needs a permission that only Tama
holds, so each one is a request to him.

---

## Part 1 — send now: two requests, no build file

Attach or link these four items:

| # | Item | Source | Why it matters |
|---|---|---|---|
| 1 | The message below | this file | Both requests in one message |
| 2 | Data safety table | `store/PLAY_STORE_LISTING.md` → **Data safety** | The form must match what the app sends, and a mismatch can fail the review |
| 3 | Content rating notes | `store/PLAY_STORE_LISTING.md` → **Content rating notes** | The questionnaire asks about ads and user content |
| 4 | Account deletion URL | https://random-recall-app.web.app/privacy/delete-account.html | Play needs a page that deletes the account, not a page that explains a policy |

Do not send an AAB with this message. The five release files belong to a release; Part 2 lists them.

---

## Version 1 — Bahasa Indonesia

--- BEGIN ---

Halo Tama! Ada dua hal yang perlu dibantu untuk Random Recall. Belum ada build baru, jadi tidak ada
file yang perlu di-upload sekarang.

=====================================================================
1) IZIN UNTUK AKUN SAYA
Play Console → Users and permissions → pilih akun agustiarfalahi@gmail.com → tambahkan:
- Manage policy declarations
- Release to testing tracks
- Release to production, exclude devices, and use Play App Signing
Lalu klik Save. Kabari saya setelah disimpan, karena layar itu tidak mengirim email.
Kenapa: tanpa "Manage policy declarations", App content tidak bisa dibuka dan rilis tidak bisa
dipublikasikan. Upload dan promote tetap kamu yang pegang.
=====================================================================

=====================================================================
2) APP CONTENT — Policy → App content
Buka setiap baris, lalu cocokkan dengan daftar ini:
- Privacy policy: https://random-recall-app.web.app/privacy/
- App access: semua fitur bisa dipakai tanpa akses khusus. Login opsional, dan semua fitur jalan
  tanpa login.
- Ads: Yes, aplikasi berisi iklan.
- Content rating: isi kuesioner. Catatannya ada di file yang saya kirim: ada iklan, konten buatan
  pengguna tetap di perangkat dan tidak dibagikan, tanpa lokasi, kamera, mikrofon, atau kontak.
- Target audience: 13 tahun ke atas. Tidak ada konten untuk anak.
- Data safety: pakai tabel Data safety yang saya kirim.
- Data deletion: https://random-recall-app.web.app/privacy/delete-account.html, dan centang bahwa
  pengguna juga bisa minta hapus dari dalam aplikasi.
- News app: No.
- COVID-19 apps: No.
- Government app: No.
- Financial features: None.

Satu jebakan di Data safety: halaman itu menghapus akun sendiri, jadi jawab "Users can request
that their data is deleted" dan isi URL di atas. Jangan isi halaman yang hanya menjelaskan kebijakan
privasi.

Kalau satu baris sudah terisi dan benar, lewati saja. Kabari baris mana yang masih kosong.
=====================================================================

Terima kasih! Tidak ada yang perlu di-upload untuk dua permintaan ini.

--- END ---

---

## Version 2 — English

--- BEGIN ---

Hi Tama! Two things need your help for Random Recall. There is no new build, so nothing needs
uploading right now.

=====================================================================
1) PERMISSIONS FOR MY ACCOUNT
Play Console → Users and permissions → select agustiarfalahi@gmail.com → add:
- Manage policy declarations
- Release to testing tracks
- Release to production, exclude devices, and use Play App Signing
Then click Save. Tell me when you saved it, because that screen sends no mail.
Why: without "Manage policy declarations" the App content rows cannot be opened, and a release
cannot be published. The upload and the promotion stay with you.
=====================================================================

=====================================================================
2) APP CONTENT — Policy → App content
Open each row and match it to this list:
- Privacy policy: https://random-recall-app.web.app/privacy/
- App access: all functionality is available without special access. Sign-in is optional, and
  every feature works signed out.
- Ads: Yes, the app contains ads.
- Content rating: complete the questionnaire. The notes in the file I send cover it: the app shows
  ads, user content stays on the device and is never shared, and there is no location, camera,
  microphone or contacts access.
- Target audience: 13 and older. There is no child-directed content.
- Data safety: use the Data safety table I send.
- Data deletion: https://random-recall-app.web.app/privacy/delete-account.html, and tick that
  users can also request deletion inside the app.
- News app: No.
- COVID-19 apps: No.
- Government app: No.
- Financial features: None.

One trap in Data safety: that page deletes the account by itself, so answer "Users can request that
their data is deleted" and give the URL above. Do not give a page that only explains a policy.

If a row is already correct, skip it. Tell me which rows are still empty.
=====================================================================

Thanks! Nothing needs uploading for these two requests.

--- END ---

---

## Part 2 — every release: the five items, then the steps

Send one message with these five items. The runbook step B2 holds the same list.

| # | Item | Source |
|---|---|---|
| 1 | `app-release.aab` | The GitHub Release asset for the tag of that version |
| 2 | Release notes, English | `store/RELEASE_NOTES.md` |
| 3 | Release notes, Indonesian | `store/RELEASE_NOTES.md` |
| 4 | New or changed screenshots | `store/assets/screenshots/` |
| 5 | Version name and build number | `pubspec.yaml` |

Add this text to the message:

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

### The steps Tama follows

1. Open **Play Console → Testing → Internal testing → Create new release**.
2. Upload the AAB from the GitHub Release for that tag. Do not upload a rebuild.
3. Paste the English notes, then the Indonesian notes.
4. Resolve each error Play shows. Do not change the build number to hide an error.
5. Click **Save**, then **Review release**, then **Start rollout to Internal testing**.
6. Send the owner the confirmation. Do not promote yet.
7. After the owner replies "checked", open **Production → Create new release**.
8. Select the build that passed the device check. Do not upload a new file.
9. Paste the same notes.
10. Click **Start rollout to production**, with a staged rollout of 20%.

The owner installs that exact build from Play and checks five things before he says "checked": the
app opens, Google sign-in completes, one reminder fires, one question can be answered, and
**Profile → Delete Account** opens the confirmation. Runbook step B4 holds this list.

---

## Before sending

- Open **Users and permissions** and read the four rows. Remove a permission that is already on, so
  Tama sees only the work that is left.
- **Policy → App content** can refuse to open for the owner. The owner account holds **Manage store
  presence** only, and this screen needs **Manage policy declarations**. If Play shows "You do not
  have permission", send the App content list unchanged. That refusal is the reason request 1
  exists.
- Do not claim a permission is missing without reading that screen on the day you send the message.

## After Tama replies

1. **Users and permissions** shows the four permissions as on for the owner account.
2. **App content** shows no empty row, and the deletion URL holds
   `https://random-recall-app.web.app/privacy/delete-account.html`.
3. Write the result in `docs/SESSION_NOTES.md`, with the date. Runbook A1 and A3 stay true only
   while this record exists.
