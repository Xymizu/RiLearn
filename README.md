# RiLearn

Aplikasi belajar bahasa Jepang berbasis flashcard yang bisa dipakai **offline**. Materi bawaan berupa Kotoba dan Kanji N5–N3, plus dukungan impor deck CSV sendiri, penjadwalan manual maupun FSRS, streak harian, dan backup/restore lokal.

Dibangun dengan **Flutter** (Android, iOS, Windows, Web) menggunakan Provider untuk state management.

## Fitur

- **Materi bawaan offline** — 5.083 kartu dalam 6 deck: Kotoba N5/N4/N3 dan Kanji N5/N4/N3.
- **Impor CSV sendiri** — format 2 kolom (`front,detail`) atau 3 kolom dengan ID tetap; parsing di background isolate, batas file 5 MB.
- **Dua mode belajar**
  - Manual: filter semua/belum hafal/hafal/sulit, tanda hafal & susah.
  - FSRS: antrean kartu jatuh tempo + kartu baru per hari, rating Lagi/Sulit/Bagus/Mudah.
- **Kelola kartu & deck** — tambah/edit/hapus kartu, deck kustom, sembunyikan deck bawaan, grup deck.
- **Progres & streak** — target harian, riwayat aktivitas harian, persentase hafalan.
- **Backup & restore JSON** — restore otomatis membuat backup kondisi saat ini lebih dulu; versi skema tak dikenal ditolak.
- **Penyimpanan aman** — penulisan file diantrekan, file sementara unik, backup `.bak`, dan pemulihan file `.corrupt`.

## Teknologi

- Flutter + Provider
- `path_provider`, `file_picker`
- Paket `fsrs` untuk penjadwalan ulang kartu

## Menjalankan

Dari folder `app`:

```bash
flutter pub get
flutter run
```

Validasi:

```bash
flutter analyze
flutter test
```

Build APK release:

```bash
flutter build apk --release
```

## Struktur proyek

```text
app/
├─ lib/
│  ├─ core/              # tema, widget umum, router
│  ├─ data/
│  │  ├─ repositories/   # StudyStore: state + penyimpanan JSON
│  │  ├─ services/       # FSRS, impor CSV
│  │  └─ sources/        # parser CSV kartu
│  ├─ domain/models/     # model kartu, progres, settings, backup
│  └─ presentation/      # halaman UI
├─ assets/data/          # 6 CSV materi bawaan
├─ test/                 # unit & widget test
├─ DATA_SOURCES.md       # asal-usul materi & format data
└─ tool/                 # importer historis
```

## Format CSV

**Materi bawaan (3 kolom, tanpa header):**

```csv
id,front,detail
kotoba-n5-0001,わたし,saya
```

**Impor pengguna (2 kolom, tanpa header):**

```csv
みます (見ます／診ます),"melihat, memeriksa"
有る (ある),ada
```

- Kotoba: `kata (kanji),arti`
- Kanji: `kanji,bacaan — arti`
- Simpan sebagai UTF-8, tanpa header, maksimal 5 MB.

## Lokasi data di perangkat

- Data utama: `rilearn.json` di folder dokumen aplikasi (berisi settings, progres, streak, riwayat, metadata deck, override, grup).
- Kartu impor/kustom: `decks/<deckId>.json`.
- Cadangan & pemulihan: `rilearn.json.bak`, file rusak dipindah ke `.corrupt`.
- Backup otomatis sebelum restore: `backups/pre-restore-*.json`.
- Instalasi lama dengan `jpnarabu.json` otomatis disalin ke `rilearn.json` saat pertama buka.

## Backup & restore

Menu **Pengaturan → Backup dan restore** mengekspor seluruh progres, deck kustom, kartu, override, dan grup ke satu file JSON. Restore menimpa data saat ini setelah membuat backup otomatis terlebih dahulu.

## Sumber materi

Materi bawaan berasal dari file lokal dan **status lisensinya belum dikonfirmasi**; jangan dipublikasikan atau didistribusikan sebelum hak tiap sumber jelas. Detail ada di [`app/DATA_SOURCES.md`](app/DATA_SOURCES.md).

## Catatan

- Nama internal package/pubspec masih `jpnarabu_app` dan `applicationId` Android `com.example.jpnarabu_app` agar update tetap kompatibel dengan instalasi lama.
- Fitur Gerbang Hafalan/blokir aplikasi sudah dihapus total.
- APK yang ada di folder `releases/` adalah build lama; build ulang dari source untuk versi terbaru.

<!--
## Tangkapan layar

Tambahkan gambar mockup ke `docs/screenshots/` lalu ganti bagian ini dengan tabel:

| Dashboard | Flashcard | Mode FSRS |
|---|---|---|
| ![Dashboard](docs/screenshots/dashboard.png) | ![Flashcard](docs/screenshots/flashcard.png) | ![FSRS](docs/screenshots/fsrs.png) |
-->
