# Message to Tama — 1.1.1 (58) upload + "What's new"

Unlike 0.14.4, this release is a **real upload**: 1.1.1 (58) is a new build, so someone with
access to the Play Console must upload the AAB and roll it out. The listing text does not change.

Download the bundle from the GitHub Release for tag `v1.1.1` — the file is
`RandomRecall-v1.1.1.aab`. Do not upload a bundle built anywhere else: that tag is the commit
`main` points at, and building from anywhere else makes the store build disagree with the repo.

Everything between the `--- BEGIN ---` / `--- END ---` markers is ready to paste into
WhatsApp or email as one message. The Indonesian version goes first (Tama's language).

The listing blocks are copied from `store/PLAY_STORE_LISTING.md` and the two "What's new"
blocks from `store/RELEASE_NOTES.md`, so the message and the repo cannot disagree. Character
counts (Play limits in brackets): short description 78 (80), full description 2232 / 2382 (4000),
"what's new" 324 / 339 (500).

---

## Version 1 — Bahasa Indonesia

--- BEGIN ---

Halo Tama! Kali ini Random Recall 1.1.1 (58) perlu di-upload ke Play Store — ini build baru,
bukan cuma edit teks. Deskripsi toko tidak berubah.

File build-nya ada di halaman GitHub Release untuk tag `v1.1.1`, namanya
`RandomRecall-v1.1.1.aab`. Pakai file itu saja ya, jangan build ulang dari tempat lain.

=====================================================================
1) UPLOAD BUILD 1.1.1 (58)
Play Console → pilih Random Recall → Release → Production → "Create new release"
Upload file `RandomRecall-v1.1.1.aab` (Play akan mengisi nama rilis "1.1.1 (58)" sendiri).
Jangan ubah signing key — pakai key yang sama seperti 0.14.4.
=====================================================================

=====================================================================
2) RELEASE NOTES ("What's new") untuk 1.1.1 (58)
Di halaman rilis yang sama, kolom "Release notes", isi untuk en-US dan id-ID.
Batasan Play: 500 karakter per bahasa. Teks di bawah 324 dan 339 karakter.
=====================================================================
English (en-US):
Reminders now appear on the day you picked, even when the clocks change. Around a daylight-saving
switch, a reminder could land outside the hours you chose, or a day of the week could be
skipped or repeated — that is fixed.

Google sign-in is clearer too: if it fails, the app now tells you why instead of stopping silently.

Bahasa Indonesia (id-ID):
Pengingat kini muncul di hari yang kamu pilih, bahkan saat jam berubah. Saat pergantian waktu
musim panas, pengingat bisa muncul di luar jam yang kamu pilih, atau satu hari bisa terlewat
atau dobel — itu sudah diperbaiki.

Masuk dengan Google juga lebih jelas: kalau gagal, aplikasi kini memberi tahu penyebabnya, tidak
berhenti diam-diam.

=====================================================================
3) LANJUTKAN RILIS
Setelah build dan release notes terisi: Next → Save → Review release → pastikan tidak ada
error merah → Start rollout to Production → Rollout.
Release notes masih bisa diedit setelah rollout, tidak perlu upload build baru.
=====================================================================

=====================================================================
4) DESKRIPSI TOKO — cek saja, tidak perlu diganti
Play Console → Grow → Store presence → Main store listing
Deskripsi sekarang seharusnya sudah berisi teks di bawah ini (dipasang saat 0.14.4).
Kalau isinya berbeda, ganti dengan teks ini. Kalau sama, lewati saja.
=====================================================================
SHORT DESCRIPTION (80 karakter, teks ini 78):
Turn your notes into flashcards. Spaced repetition, active recall, daily quiz.


FULL DESCRIPTION — English (default language):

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


FULL DESCRIPTION — Bahasa Indonesia (id-ID):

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

=====================================================================
5) CATATAN KECIL
Ikon, screenshot, kategori, data safety, dan kebijakan privasi tidak berubah — tidak perlu
disentuh untuk rilis ini.

Terima kasih! Kabari kalau rollout sudah jalan, nanti aku cek hasilnya di halaman Play Store.

--- END ---

---

## Version 2 — English

--- BEGIN ---

Hi Tama! This time Random Recall 1.1.1 (58) needs uploading to Play — it's a new build, not
just a text edit. The store description does not change.

The bundle is on the GitHub Release page for tag `v1.1.1`, named `RandomRecall-v1.1.1.aab`.
Please use that file, not a rebuild from somewhere else.

=====================================================================
1) UPLOAD BUILD 1.1.1 (58)
Play Console → Random Recall → Release → Production → "Create new release"
Upload `RandomRecall-v1.1.1.aab` (Play fills in the release name "1.1.1 (58)" itself).
Don't touch the signing key — use the same one as 0.14.4.
=====================================================================

=====================================================================
2) RELEASE NOTES ("What's new") for 1.1.1 (58)
Same release page, "Release notes" field, for en-US and id-ID.
Play's limit: 500 characters per language. These are 324 and 339.
=====================================================================
English (en-US):
Reminders now appear on the day you picked, even when the clocks change. Around a daylight-saving
switch, a reminder could land outside the hours you chose, or a day of the week could be
skipped or repeated — that is fixed.

Google sign-in is clearer too: if it fails, the app now tells you why instead of stopping silently.

Bahasa Indonesia (id-ID):
Pengingat kini muncul di hari yang kamu pilih, bahkan saat jam berubah. Saat pergantian waktu
musim panas, pengingat bisa muncul di luar jam yang kamu pilih, atau satu hari bisa terlewat
atau dobel — itu sudah diperbaiki.

Masuk dengan Google juga lebih jelas: kalau gagal, aplikasi kini memberi tahu penyebabnya, tidak
berhenti diam-diam.

=====================================================================
3) FINISH THE RELEASE
Once the build and release notes are in: Next → Save → Review release → make sure nothing is
red → Start rollout to Production → Rollout.
Release notes stay editable after rollout; no new build needed to fix them.
=====================================================================

=====================================================================
4) STORE DESCRIPTION — check only, normally nothing to change
Play Console → Grow → Store presence → Main store listing
The listing should already carry the text below (pasted for 0.14.4). If it differs, replace it
with this. If it matches, skip it.
=====================================================================
SHORT DESCRIPTION (80 max, this one is 78):
Turn your notes into flashcards. Spaced repetition, active recall, daily quiz.


FULL DESCRIPTION — English (default language):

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


FULL DESCRIPTION — Bahasa Indonesia (id-ID):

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

=====================================================================
5) SMALL NOTE
The icon, screenshots, category, data safety and privacy policy are unchanged — nothing to
touch for this release.

Thanks! Let me know when the rollout is running and I'll check the store page.

--- END ---

---

## Before sending

- The tag `v1.1.1` must exist and its GitHub Release must carry `RandomRecall-v1.1.1.aab`.
  Open the release page yourself and check the asset name before telling Tama it is there.
- The message is only true once `main` contains the merged `release/1.1.1` PR — the tag is cut
  from that commit, so the uploaded AAB is the code `main` has.

## After Tama replies

1. Play Console → Release → Production shows 1.1.1 (58) as **In review** or **Available**.
2. Open the store page and check "What's new" starts with "Reminders now appear on the day you
   picked".
3. Install from Play on the test device and confirm the version string reads `1.1.1 (58)`.
