# Play Store listing — Random Recall

Copy-paste source of truth for the Play Console. Assets live in `store/assets/`; the raw device
captures they were built from are in `store/raw/` (regenerate with `tools/make_store_graphics.py`
and `tools/make_store_screenshots.py`).

Package: `com.inkpebble.randomrecall` · Category: **Education** · Price: **Free, contains ads**

---

## App name (max 30)

```
Random Recall: Daily Practice
```

## Short description (max 80)

```
Turn your notes into flashcards. Spaced repetition, active recall, daily quiz.
```

Count: 78 characters. Keeps the study keywords Play's search uses (flashcards, spaced
repetition, active recall, quiz) while still describing what the app does.

## Full description (max 4000) — English

```
Random Recall turns the notes you already keep into flashcards and a few seconds of daily practice.

Write your own questions and answers — interview prep, a language you are learning,
a course you are taking, exam facts — and the app brings one back at random, as often
as you want, until it actually sticks. No spreadsheet, no separate flashcard app, no
copying your study notes anywhere: if you can write it down, you can practice it.

WHY IT WORKS
Answering from memory (active recall) is one of the most reliable ways to remember
something. Spacing those questions out over days — spaced repetition — is the other half.
Re-reading a note feels productive but does very little. Random Recall makes both
proven methods the easy ones, without asking you to build a schedule by hand.

HOW IT WORKS
1. Add a question and its answer. Group them by topic — coffee, cooking, networking,
   whatever you are studying.
2. Choose when the reminders arrive: which days, what hours, and how many per day.
3. When a notification lands, answer it in your head, then reveal the answer and mark
   whether you got it.
4. Watch the streak and the per-topic statistics build up.

WHAT IS INSIDE
• Your own flashcard deck: questions, answers and topics, unlimited
• Spaced reminders from a few to many times per day, on the days you choose
• Practice anytime from the home screen, without waiting for a notification
• A short daily quiz with streaks, so a study habit builds itself
• 7-day and 14-day challenge modes with badges and titles
• Per-topic stats: accuracy, attempts, weak spots
• Undo, and an interactive first-run tour
• Optional account with cloud backup, so a new phone does not start from zero
• Works offline; your questions stay on the device until you choose to sync
• English and Bahasa Indonesia

HONEST ABOUT THE MODEL
One full version. No subscription, no in-app purchases, no locked features, no limits on
how many questions you can add. The app is supported by ads only, so the occasional banner
is what keeps it free.

PRIVACY
Your questions are stored locally. An account is optional and only used for backup and
sync. Nothing is sold.

Questions, feedback or a bug? Send it from Settings → Send feedback inside the app.
```

## Full description (max 4000) — Bahasa Indonesia

```
Random Recall mengubah catatan yang sudah kamu punya menjadi flashcard dan latihan singkat setiap hari.

Tulis pertanyaan dan jawabanmu sendiri — persiapan interview, bahasa yang sedang dipelajari,
materi kuliah, atau fakta ujian — lalu aplikasi memunculkannya secara acak sesering yang
kamu mau, sampai benar-benar melekat. Tanpa spreadsheet, tanpa aplikasi flashcard lain,
tanpa menyalin catatan ke mana-mana: kalau bisa kamu tulis, bisa kamu latih.

KENAPA CARA INI BEKERJA
Menjawab dari ingatan (active recall) adalah salah satu cara paling andal untuk mengingat
sesuatu. Memunculkannya berulang dengan jeda beberapa hari (spaced repetition) adalah
separuh lainnya. Membaca ulang catatan terasa produktif, tapi hasilnya kecil. Random Recall
membuat kedua cara yang terbukti itu jadi cara yang paling mudah, tanpa kamu harus menyusun
jadwalnya sendiri.

CARA PAKAI
1. Tambahkan pertanyaan dan jawabannya, kelompokkan per topik — kopi, masak, jaringan,
   apa pun yang sedang kamu pelajari.
2. Atur kapan pengingatnya datang: hari apa, jam berapa, dan berapa kali sehari.
3. Saat notifikasi muncul, jawab di kepala, buka jawabannya, lalu tandai benar atau salah.
4. Lihat streak dan statistik per topik terus bertambah.

YANG ADA DI DALAMNYA
• Dek flashcard milikmu sendiri: pertanyaan, jawaban, dan topik tanpa batas
• Pengingat berjeda dari beberapa kali hingga sering dalam sehari, di hari pilihanmu
• Latihan kapan saja dari halaman utama, tanpa menunggu notifikasi
• Kuis harian singkat dengan streak, jadi kebiasaan belajar terbentuk sendiri
• Mode tantangan 7 hari dan 14 hari dengan badge dan gelar
• Statistik per topik: akurasi, percobaan, bagian yang masih lemah
• Undo, dan tur interaktif saat pertama kali membuka
• Akun opsional dengan cadangan di cloud, jadi ganti HP tidak mulai dari nol
• Bisa dipakai offline; pertanyaan tetap di perangkat sampai kamu memilih sinkron
• Bahasa Indonesia dan Inggris

SOAL MODEL BISNIS
Satu versi penuh. Tanpa langganan, tanpa pembelian dalam aplikasi, tanpa fitur terkunci,
tanpa batas jumlah pertanyaan. Aplikasi ini didukung iklan, jadi banner sesekali adalah
yang membuatnya tetap gratis.

PRIVASI
Pertanyaanmu disimpan di perangkat. Akun bersifat opsional dan hanya dipakai untuk cadangan
dan sinkronisasi. Tidak ada data yang dijual.

Ada pertanyaan, masukan, atau bug? Kirim dari Settings → Send feedback di dalam aplikasi.
```

---

## Graphics inventory (`store/assets/`)

| Play Console slot | File | Spec | Status |
|---|---|---|---|
| App icon | `play-store-icon-512.png` | 512×512, 32-bit PNG | ✅ |
| Feature graphic (default) | `feature-graphic-en.png` | 1024×500 PNG | ✅ |
| Feature graphic (id-ID) | `feature-graphic-id.png` | 1024×500 PNG | ✅ |
| Phone screenshots (en-US) | `screenshots/home.png`, `question.png`, `answer.png`, `questions.png`, `settings.png` | 1080×1920 PNG | ✅ 5 of 8 |
| Phone screenshots (id-ID) | `screenshots/id/home.png`, `question.png`, `answer.png`, `questions.png`, `settings.png` | 1080×1920 | ✅ 5 of 8 |
| 7" / 10" tablet screenshots | — | — | ⬜ only if tablet support is claimed |

Play's limits: 2–8 screenshots per device type, each side between 320 and 3840 px, and the
long side no more than twice the short side. A raw 1220×2712 capture (20:9) breaks that
2:1 rule, which is why the framer pads each shot onto a 1080×1920 canvas.

## Store settings

| Field | Value |
|---|---|
| App name | Random Recall: Daily Practice |
| Category | Education |
| Tags | Study, Flashcards, Learning |
| Contact email | `agustiarfalahi@gmail.com` |
| Website | https://random-recall-app.web.app/ |
| Privacy policy URL | https://random-recall-app.web.app/privacy/ |
| Account deletion URL | https://random-recall-app.web.app/privacy/delete-account.html |
| Ads | Yes, contains ads |

Both URLs are served by Firebase Hosting from `site/privacy/` (project `random-recall-app`, see
`docs/SESSION_NOTES.md` §40). Edit the pages in `docs/privacy/` and copy them to `site/privacy/`,
never by hand on the live site.

Play requires two deletion paths for an app with accounts: one inside the app and one on this web
page. The page deletes the account by itself (sign in, confirm, done), and the app has the in-app
path in the profile screen. Keep both. `store/DEPLOYMENT_RUNBOOK.md` holds the full release path.

## Data safety (paste into the Console — verified against the code 2026-12-04)

Every row below is something the app actually sends, with the file that sends it. Phone sign-in was
removed from the app (`CHANGELOG.md` → Unreleased), so the **phone number** row this table used to
carry no longer applies: the app does not accept a number, link one, or ask for an SMS code.

| Data type | Collected | Shared | Purpose | Where it comes from |
|---|---|---|---|---|
| Email address | Yes — only when the user signs in with email or Google | No | Account management, cloud backup | `lib/core/auth/auth_service.dart` |
| Name (display name) | Yes — optional, chosen by the user | No | Account / personalisation | `lib/services/display_name_service.dart` |
| App activity: questions, answers, practice history, streaks | Yes — stored on the device at all times; uploaded only when signed in | No | Cloud backup and sync; product improvement | `database_helper.dart` (local), `sync_service.dart` (upload) |
| App activity: usage events (app open, question answered, reminder scheduled/shown/tapped, sign-in attempts, ad funnel stages) | Yes | No | Analytics — deciding what to fix next | `lib/core/services/analytics_service.dart` |
| App info and performance: crash logs, non-fatal errors, startup traces | Yes | No | Diagnostics | `lib/core/services/analytics_service.dart` (Crashlytics), `notification_service.dart` (Performance) |
| Device or other IDs: advertising ID | Yes | Yes — Google AdMob | Advertising | `google_mobile_ads` SDK, `ad_service.dart` |
| Device or other IDs: Firebase app-instance ID and installation ID | Yes | No | Analytics, crash grouping, Remote Config | Firebase SDKs (automatic) |
| Other: device vendor family (e.g. `xiaomi`, `samsung`) — a coarse label read from `Build.MANUFACTURER`, not a unique identifier | Yes | No | Diagnostics: attributing reminder-delivery drops to a vendor's battery manager | `lib/core/notifications/reminder_telemetry.dart` |

Also declare (Play asks these separately):

- Data is **encrypted in transit** (HTTPS to Firebase/AdMob).
- Users can **delete their account and data from inside the app** (Profile → Delete account) and
  **on the web page** at `docs/privacy/delete-account.html`, which deletes the account by itself
  after a sign-in. The page also takes an email request as a fallback.
- **No data is sold.** Nothing is shared with third parties except the advertising ID, with Google
  AdMob, for advertising.
- **No** location, contacts, camera, microphone, files, health or financial data.

When a new event, SDK or identifier is added, this table is the thing to re-check before the next
upload — `tools/claims.json` covers the store's promises, not this form.

## Content rating notes

- Ads present, but the app itself serves no ads inside the question flow.
- User-created content stays on the device and is never published or shared with other users.
- No location, no camera, no microphone, no contacts.
