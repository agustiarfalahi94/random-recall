# Release notes ("What's new" in the Play Console)

Play limits this to 500 characters per language. Paste the block for the version being
uploaded; the block matching the version in `pubspec.yaml` is the one that ships. A block marked
DRAFT is written ahead of the bump and is never pasted until `pubspec.yaml` carries that version.

Only the most impactful user-visible change of a release goes here, in plain language: no file
names, no test counts, no build jargon.

---

## 1.2.2 (60)

> Written 2026-12-05 for the build that actually goes up. 1.2.1 was tagged but never uploaded, so
> this block carries its user-visible work as well as the new ad unit. Paste it after the
> `release/1.2.2` PR has merged into `main`, the AAB is built from that commit, and that build has
> been checked once on the Internal testing track.

**en-US**

```
Questions now come back when they are due, and never later than their turn in the queue. A card you
get right waits longer each time — a day, then three, then a week — and a card you get wrong comes
back sooner. The hours and the daily count you picked are unchanged.

If reminders arrive late or not at all, Settings → Reminder reliability shows which phone setting is
stopping them and opens the screen where you fix it.

Occasional full-screen ads keep it free.
```

**id-ID**

```
Pertanyaan kini kembali saat sudah waktunya, dan tidak pernah melewati gilirannya.
Kartu yang kamu jawab benar menunggu lebih lama setiap kali — sehari, lalu tiga hari, lalu seminggu —
sedangkan kartu yang salah kembali lebih cepat. Jam dan jumlah harian yang kamu pilih tidak berubah.

Kalau pengingat terlambat atau tidak muncul, Pengaturan → Keandalan pengingat menunjukkan
pengaturan ponsel yang menghalangi dan membuka layar perbaikannya.

Iklan layar penuh sesekali membuatnya tetap gratis.
```

---

## 1.1.1 (58) — DRAFT, not uploaded

> Written 2026-12-03. `pubspec.yaml` already reads `1.1.1+58`; do not paste this into the Play
> Console until the `release/1.1.1` PR has merged into `main` and the AAB is built from that commit.

**en-US**

```
Reminders now appear on the day you picked, even when the clocks change. Around a daylight-saving
switch, a reminder could land outside the hours you chose, or a day of the week could be
skipped or repeated — that is fixed.

Google sign-in is clearer too: if it fails, the app now tells you why instead of stopping silently.
```

**id-ID**

```
Pengingat kini muncul di hari yang kamu pilih, bahkan saat jam berubah. Saat pergantian waktu
musim panas, pengingat bisa muncul di luar jam yang kamu pilih, atau satu hari bisa terlewat
atau dobel — itu sudah diperbaiki.

Masuk dengan Google juga lebih jelas: kalau gagal, aplikasi kini memberi tahu penyebabnya, tidak
berhenti diam-diam.
```

---

## 0.14.4 (57)

**en-US** (fits 500 characters; user-facing, no build jargon)

```
Signing in with Google works again in the Play Store version, so cloud backup and sync are back.
The app is also a smaller download and built for the newest Android versions, so it keeps
installing and running on more phones.

Everything else is unchanged — your questions, streaks and stats are exactly where you left them.
```

**id-ID**

```
Masuk dengan Google di versi Play Store sudah berfungsi lagi, jadi cadangan dan sinkronisasi cloud
kembali normal. Ukuran unduhan juga lebih kecil dan aplikasi dibangun untuk Android versi terbaru,
jadi tetap bisa dipasang dan berjalan di lebih banyak ponsel.

Selain itu tidak ada yang berubah — pertanyaan, streak, dan statistikmu tetap seperti sebelumnya.
```

---

## 0.14.3 (56)

> Never uploaded — superseded by 0.14.4 (57). Kept for the record only.

**en-US**

```
Compatibility update: Random Recall is now built for newer Android devices with 16 KB memory
pages, so it keeps working (and keeps installing) as phones and Play itself move to that format.
Smaller app download, too.

No feature changes.
```

**id-ID**

```
Pembaruan kompatibilitas: Random Recall kini dibangun untuk perangkat Android baru dengan
halaman memori 16 KB, jadi aplikasi tetap berjalan (dan tetap bisa dipasang) saat ponsel dan
Play beralih ke format tersebut. Ukuran unduhan juga lebih kecil.

Tidak ada perubahan fitur.
```

---

## 0.14.2 (55)

**en-US**

```
Ads now work properly: the banner loads on the first open instead of waiting for a reload,
and it fills the full width of your screen on tall phones.

Reminder scheduling and study features are unchanged. Smaller fixes under the hood keep
purchases out and the app ad-supported only.
```

**id-ID**

```
Iklan sekarang berjalan semestinya: banner muncul sejak pertama kali dibuka, tidak lagi
menunggu muat ulang, dan lebarnya memenuhi layar di HP bertubuh tinggi.

Jadwal pengingat dan fitur belajar tidak berubah. Perbaikan kecil di balik layar menjaga
aplikasi tetap tanpa langganan dan hanya didukung iklan.
```

---

## Notes for future releases

- Play requires the same `versionCode` to be uploaded only once; bump `version` in
  `pubspec.yaml` (`X.Y.Z+build`) for every upload, including re-uploads of a fixed build.
- Keep the three blocks (listing copy, this file, `CHANGELOG.md`) agreeing with each other.
  `CHANGELOG.md` is the developer-facing record; this file is the user-facing one.
