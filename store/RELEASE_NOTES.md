# Release notes ("What's new" in the Play Console)

Play limits this to 500 characters per language. Paste the block for the version being
uploaded; the block matching the version in `pubspec.yaml` is the one that ships. A block marked
DRAFT is written ahead of the bump and is never pasted until `pubspec.yaml` carries that version.

Only the most impactful user-visible change of a release goes here, in plain language: no file
names, no test counts, no build jargon.

---

## 0.15.0 — DRAFT, not uploaded (ships with the next version bump)

> Written 2026-12-03. The code behind it is on `develop` (`#59`, `#60`); do not paste this into the
> Play Console until `pubspec.yaml` reads `0.15.0` and the release PR has merged into `main`.

**en-US**

```
Reminders now appear on the day you picked, even when the clocks change. Around a daylight-saving
switch or after flying to another time zone, a reminder could land an hour early or skip a day —
that is fixed.

Google sign-in is sturdier too: if it fails, the app now says why instead of stopping silently.
```

**id-ID**

```
Pengingat kini muncul di hari yang kamu pilih, bahkan saat jam berubah. Saat pergantian waktu
musim panas atau setelah terbang ke zona waktu lain, pengingat bisa muncul satu jam lebih awal
atau melewati satu hari — itu sudah diperbaiki.

Masuk dengan Google juga lebih andal: kalau gagal, aplikasi kini menjelaskan penyebabnya, tidak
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
