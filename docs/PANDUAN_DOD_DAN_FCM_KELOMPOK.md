# Panduan Kriteria Selesai Modul (Definition of Done) & Penerapan FCM Kelompok 8

Dokumen ini menjadi pedoman bersama seluruh anggota **Kelompok 8 (LapakPindah)** untuk menjawab dua hal utama:
1. **Kapan sebuah modul dianggap sudah siap/selesai dan boleh di-merge ke `main`?** (*Definition of Done* berdasarkan Aturan Project Mobile 2026, Module 1–4, Praktikum 2–3, dan 10 materi perkuliahan).
2. **Bagaimana menerapkan Push Notification (FCM — Modul Praktikum 3) per modul** menggunakan 1 project Firebase resmi TB LapakPindah tanpa bentrok antar anggota.

Dokumen terkait:
- **Panduan Lengkap per Modul (buka panduan modul Anda dari awal s.d. siap merge):**
  - [Modul 1 — Lokasi & Sesi Jualan (Anggota 1, FR-01 s.d. FR-05)](panduan_modul/MODUL_1_LOKASI_DAN_SESI.md)
  - [Modul 2 — Pengeluaran & Bukti Nota (Anggota 2, FR-06 s.d. FR-10)](panduan_modul/MODUL_2_PENGELUARAN.md)
  - [Modul 3 — Pencatatan Penjualan (Anggota 3, FR-11 s.d. FR-15)](panduan_modul/MODUL_3_PENJUALAN.md)
  - [Modul 4 — Evaluasi Lokasi (Anggota 4, FR-16 s.d. FR-20 — Referensi Selesai)](panduan_modul/MODUL_4_EVALUASI_LOKASI.md)
- [Panduan Backend & Integrasi Kelompok](PANDUAN_BACKEND_KELOMPOK.md): pembagian folder, alur Git 2 repo, dan koneksi ke VPS.
- [Panduan Arsitektur & Standar Kode](PANDUAN_ARSITEKTUR_DAN_STANDAR_KODE.md): ringkasan MVVM, Async, SQLite `DbHelper`, GPS `LocationService`, Testing & CI.
- [Detail FR per Modul](progress/detail_fr_per_modul.md): spesifikasi detail FR-01 s.d. FR-20.

---

## 1. Kriteria Selesai Modul (*Definition of Done*) Sebelum Merge ke `main`

Sebuah modul **baru boleh di-merge / Pull Request ke `main`** apabila seluruh checklist di keempat gerbang (*Gate*) di bawah ini sudah terpenuhi.

### Gate 1 — Backend & Database (`backend-lapakpindah`)
- [ ] Seluruh endpoint modul pada `docs/api/kontrak-api.md` sudah terimplementasi dan tersambung ke MySQL (bukan array dummy di memori).
- [ ] Validasi input dan aturan bisnis berjalan di server (`400`/`404`/`409`/`422` mengembalikan pesan error jelas).
- [ ] Ada test otomatis modul di `test/<modul>/` dan `npm test` lulus **100%**.
- [ ] Sudah lolos verifikasi live pada VPS (`https://lapakpindah.43-157-229-215.sslip.io/api/v1`) setelah di-deploy.

### Gate 2 — Fungsionalitas & Integrasi Flutter (`mobile-lapakpindah`)
- [ ] Seluruh **5 FR** pada modul berjalan nyata (CRUD lengkap, aturan lintas modul, fitur perangkat, dan notifikasi modul sendiri).
- [ ] **Tidak menggunakan Firebase untuk penyimpanan data** (Aturan Project #3d: database wajib MySQL via REST API dan/atau SQLite `DbHelper`; Firebase hanya dipakai untuk Push Notification FCM).
- [ ] **Tidak ada Fake UI / angka hardcode** di layar — seluruh data dibaca dari `ViewModel` → `Repository`.
- [ ] **Dual-mode berjalan mulus:** terhubung ke server saat `--dart-define=API_BASE_URL=...` (dengan cache SQLite jika relevan), serta tetap aman di mode lokal/demo agar test lama tidak rusak.
- [ ] Aturan ketergantungan antar-modul dipatuhi:
  - **Modul 1:** maksimal **1 sesi aktif** per user; lokasi yang sudah punya riwayat sesi tidak boleh *hard delete* (gunakan *soft delete* / `RESTRICT`).
  - **Modul 2 & 3:** tombol input pengeluaran dan kasir **wajib nonaktif** jika belum ada sesi aktif dari Modul 1; produk yang pernah terjual tidak boleh *hard delete*.
  - **Modul 4:** bersifat *read-only* terhadap data Modul 1–3 dan aman dari *division by zero*.

### Gate 3 — Standar Kode & Materi Perkuliahan (Module 2–4, Praktikum 2–3, 10 PPTX)
- [ ] **Arsitektur MVVM & OOP:**
  - `View` (`views/`) hanya menampilkan UI dan meneruskan event; **dilarang** berisi query SQL, `http`, atau `SharedPreferences`.
  - `ViewModel` (`ChangeNotifier`) hanya mengimpor `foundation.dart` (bukan `material.dart`), semua field state **`_private` + getter *read-only***, dan dependensi disuntik lewat constructor.
  - **Antar-repository tidak boleh saling mengimpor** (gabungkan data lintas modul lewat ViewModel atau endpoint backend).
- [ ] **Form, Validasi, & Edge Cases (Praktikum 2 & Module 4):**
  - Memakai `Form` + `GlobalKey<FormState>` + `TextFormField.validator` (`Validators`).
  - Seluruh `TextEditingController`, `MapController`, dan `StreamSubscription` **wajib di-`dispose()`**.
  - Memakai `PopScope` untuk konfirmasi keluar saat form sudah diisi (*dirty*).
  - Menerapkan **anti *double-submit*** (`isSaving`), blok `try-catch-finally`, pemeriksaan `if (!mounted) return;` setelah setiap `await`, dan **tidak menghapus isian pengguna** saat gagal simpan.
- [ ] **4 Status Tampilan Lengkap (Praktikum 2):** `LoadingView`, `EmptyView`, `ErrorView` (dengan tombol *Coba Lagi*), dan `Success`.
- [ ] **Navigasi Terpusat (Praktikum 2 & Module 4):** semua pindah layar lewat **Named Routes** (`AppRoutes` + `onGenerateRoute` + `onUnknownRoute`), **tanpa** `Navigator.push(MaterialPageRoute(...))` liar, dan mengembalikan data hasil form lewat `Navigator.pop(context, result)`.
- [ ] **Material 3 & Layout Responsif (Module 3):** membaca `Theme.of(context).colorScheme`, `.textTheme`, dan `AppSpacing` (hindari warna hardcoded berulang); form dibungkus `SingleChildScrollView` + `ConstrainedBox(maxWidth: 600)` agar tidak overflow di layar kecil (`360×640`) maupun tablet.
- [ ] **Kualitas, Testing, & Anti-Conflict:**
  - Tidak ada `print()` (gunakan `AppLogger` di `lib/core/utils/app_logger.dart`).
  - Hanya mengubah folder milik modul sendiri (`lib/modules/<modul>/` dan `test/`). File bersama (`app_routes.dart`, `pubspec.yaml`, `main.dart`) wajib melalui Koordinator.
  - Jalankan `dart format` hanya pada file modul sendiri → **`flutter analyze` = 0 issues** → **`flutter test` = 100% lulus** (minimal ada unit test ViewModel/Repository + 1 widget test alur utama modul).

### Gate 4 — Uji Perangkat Nyata & Kesiapan Review (Aturan Project #3 & #6)
- [ ] Sudah dites langsung di HP Android terhubung ke VPS tanpa crash/overflow, termasuk uji **Notifikasi Lokal** dan **Push Notification FCM** (*Foreground*, *Background*, *Terminated*).
- [ ] Setiap anggota siap menjawab **5-Question Principle** saat review dosen (*What does this code do? Why this approach? How does it work? What are the risks? How to test?*) dan melengkapi **AI Usage Log** (Tujuan, Prompt, Output, Perubahan, Verifikasi) untuk laporan akhir.

---

## 2. Panduan Penerapan Push Notification FCM (Praktikum 3) untuk Seluruh Modul

Sesuai arahan praktikum, FCM langsung diterapkan pada **TB LapakPindah** memakai **1 project Firebase resmi Kelompok 8** yang disiapkan Koordinator dan di-merge ke `main`.

### A. Fondasi yang Sudah Disiapkan Koordinator
Teman-teman **tidak perlu** memasang Firebase CLI/FlutterFire CLI atau membuat project Firebase baru. Setelah menarik `main` (`git pull origin main`), fondasi berikut sudah aktif otomatis:
1. Paket `firebase_core` & `firebase_messaging`, `minSdk = 24` pada `android/app/build.gradle.kts`, dan `<meta-data>` FCM (termasuk `firebase_messaging_installation_id_enabled = true`) pada `android/app/src/main/AndroidManifest.xml`.
2. **`lib/core/services/fcm_service.dart`** (terpisah dari `notification_service.dart` agar **notifikasi lokal FR-05/10/15/20 dan Push Notification FCM berjalan berdampingan**):
   - Meminta izin notifikasi dan mendaftarkan perangkat untuk memperoleh **Firebase Installation ID (FID)** melalui `onRegistered` + `register()` *(bukan `getToken()` yang usang)*.
   - Menangani **3 keadaan aplikasi**:
     - **Foreground (`onMessage`):** menampilkan SnackBar berisi judul notifikasi + tombol **Lihat**.
     - **Background (`onMessageOpenedApp` + `@pragma('vm:entry-point')` top-level handler):** menavigasi ke layar tujuan saat notifikasi ditekan.
     - **Terminated (`getInitialMessage()`):** menyimpan navigasi tertunda dan membuka layar tujuan otomatis setelah sesi login aktif.
3. Kartu **Status Perangkat FCM & tombol Salin Installation ID (FID)** pada aplikasi untuk pengujian langsung dari Firebase Console.

### B. Kontrak Payload FCM per Modul (Custom Data)

Setiap modul memiliki nilai `type` dan kunci data sendiri di kolom **Advanced options → Custom data** pada Firebase Console:

| Modul & PIC | Kejadian Notifikasi | `type` | Kunci ID | Aksi / Layar Tujuan |
|---|---|---|---|---|
| **Modul 1** (Lokasi & Sesi) | Pengingat sesi jualan melewati rencana jam tutup agar segera menutup lapak. | `tutup_lapak` | `locationId` / `sessionId` | Membuka tab **Lokasi** (atau route detail lokasi/sesi saat sudah siap) |
| **Modul 2** (Pengeluaran) | Peringatan total pengeluaran sesi aktif mendekati atau melewati batas modal harian. | `batas_pengeluaran` | `sessionId` | Membuka tab **Biaya** (atau form batas/pengeluaran saat route didaftarkan) |
| **Modul 3** (Penjualan) | Pemberitahuan penjualan sesi aktif telah mencapai titik balik modal (*break-even*). | `balik_modal` | `sessionId` | Membuka tab **Penjualan** (atau route riwayat penjualan saat didaftarkan) |
| **Modul 4** (Evaluasi) | Pengingat evaluasi target laba mingguan untuk meninjau target lokasi tertentu. | `target_laba` | `locationId` | Membuka layar **Kelola Target Laba** (`AppRoutes.targetForm`) dengan `locationId` terpilih otomatis |

### C. Langkah Penerapan & Pengujian untuk Anggota 1, 2, dan 3
1. Tarik pembaruan terbaru dari `main`:
   ```bash
   git fetch origin
   git checkout <branch-modul-anda>
   git merge origin/main
   flutter pub get
   ```
2. Jika modul Anda ingin notifikasi FCM membuka **layar detail / form khusus** (bukan sekadar tab modul), pastikan layar tersebut:
   - Menerima argumen ID (`String`) dengan aman (tampilkan pesan/fallback ramah jika ID tidak ditemukan, tidak boleh crash).
   - Kabari Koordinator untuk mendaftarkan named route-nya di `lib/routes/app_routes.dart` dan menyambungkan `case` `type`-nya di `lib/core/services/fcm_service.dart`.
3. **Cara Menguji di HP Android (wajib lulus 3 kondisi):**
   - Jalankan aplikasi di HP (`flutter run --dart-define=API_BASE_URL=https://lapakpindah.43-157-229-215.sslip.io/api/v1`), login dan centang **"Ingat akun ini di perangkat ini"**.
   - Buka halaman **Beranda** → ketuk **ikon Profil (pojok kanan atas)** → pilih **Status Perangkat FCM** → salin nilai **Installation ID (FID)**.
   - Buka **Firebase Console** (minta Koordinator mengundang email Anda sebagai *Editor* jika belum) → **Messaging** → **Create your first campaign** → **Firebase Notification messages**.
   - Isi **Notification title** & **Notification text**, lalu buka **Advanced options → Custom data** dan isi `type` + kunci ID sesuai tabel di atas.
   - Klik **Send test message** → tempel FID di **Add an FID** → klik `+` → klik **Test** pada 3 kondisi:
     1. **Foreground** (aplikasi terbuka di layar): muncul SnackBar + tombol **Lihat**; tekan **Lihat** → berpindah ke layar/tab modul.
     2. **Background** (tekan tombol Home): terminal mencetak `Pesan background diterima`, notifikasi tampil di bar Android; tekan notifikasi → berpindah ke layar/tab modul.
     3. **Terminated** (tutup aplikasi dari *Recents*, jangan *Force Stop*): kirim ulang → tekan notifikasi → aplikasi menyala dan otomatis masuk ke layar/tab modul.

---

## 3. Ringkasan Tugas Tersisa per Anggota Menuju Selesai (DoD)

> Lihat detail lengkap (endpoint, baris bug yang harus diperbaiki, standar kode, tes wajib, dan contoh 5-Question Principle) di masing-masing file panduan pada folder `docs/panduan_modul/`.

### Anggota 1 — Modul 1: Lokasi & Sesi (`sesi_lokasi`, FR-01 s.d. FR-05)
→ **Panduan lengkap:** [MODUL_1_LOKASI_DAN_SESI.md](panduan_modul/MODUL_1_LOKASI_DAN_SESI.md)
1. **Backend:** `locations` & `GET /sessions/active` sudah ✅ di `main`; lengkapi `GET /sessions?locationId=`, `POST /sessions` (panggil `applyFixedCosts` dalam transaksi MySQL), dan `POST /sessions/:id/close` + test di `test/sesi_lokasi/`.
2. **Mobile:** lengkapi Edit & Delete Lokasi (tangani `409`), fitur **Buka/Tutup Sesi** (aturan 1 sesi aktif), tombol **GPS** memakai `LocationService` (`lib/core/services/location_service.dart`), dan navigasi **Google Maps** (`url_launcher` lewat Koordinator); hubungkan ke `ApiClient` + SQLite `DbHelper`.
3. **Notifikasi & Test:** tambahkan **Notifikasi Lokal FR-05** (pengingat jam tutup lapak), uji **FCM `tutup_lapak`**, dan lengkapi unit/widget test.

### Anggota 2 — Modul 2: Pengeluaran & Nota (`pengeluaran`, FR-06 s.d. FR-10)
→ **Panduan lengkap:** [MODUL_2_PENGELUARAN.md](panduan_modul/MODUL_2_PENGELUARAN.md)
1. **Backend:** isi fungsi **`applyFixedCosts()`** (prioritas 1, ditunggu Modul 1) dan implementasikan 12 endpoint `expenses` (+ upload foto nota via `multer`), `fixed-costs`, `expense-limit`, dan `expense-limit/notified` + test di `test/pengeluaran/`.
2. **Mobile:** hubungkan ke `ApiClient` + SQLite + **Sesi Aktif Modul 1** (disable tombol tambah jika belum ada sesi aktif), **perbaiki 5 `TextEditingController` tanpa `.dispose()`** di `pengeluaran_screen.dart` (baris 121–122, 333, 602–603), pindahkan `MaterialPageRoute` ke `AppRoutes.expenseForm`, pecah `pengeluaran_screen.dart` (849 baris), dan selaraskan warna ke `Theme.of(context)`.
3. **Notifikasi & Test:** sambungkan **Notifikasi Lokal FR-10** (sudah ada) ke data sesi nyata + `POST /expense-limit/notified`, uji **FCM `batas_pengeluaran`**, dan lengkapi unit/widget test.

### Anggota 3 — Modul 3: Penjualan (`penjualan`, FR-11 s.d. FR-15)
→ **Panduan lengkap:** [MODUL_3_PENJUALAN.md](panduan_modul/MODUL_3_PENJUALAN.md)
1. **Backend:** implementasikan 12 endpoint `products`, `location-prices`, `sales`, `sales/break-even`, dan `sales/break-even/notified` + test di `test/penjualan/`.
2. **Mobile:** hubungkan ke `ApiClient` + SQLite + **Sesi Aktif Modul 1** & **Total Pengeluaran Modul 2** (kunci kasir jika lapak tutup), **hapus impor `sale_repository.dart` di `product_repository.dart`**, pindahkan 3 `MaterialPageRoute` ke `AppRoutes`, hapus data dummy/flag simulasi di `SaleViewModel`, selaraskan warna ke `Theme.of(context)`, dan jalankan `dart format lib/modules/penjualan`.
3. **Notifikasi & Test:** tambahkan **Notifikasi Lokal FR-15** (notifikasi saat pertama kali balik modal), uji **FCM `balik_modal`**, dan tambahkan file unit & widget test khusus Modul 3.

### Anggota 4 & Koordinator — Modul 4: Evaluasi Lokasi (`evaluasi_lokasi`, FR-16 s.d. FR-20)
→ **Panduan & Referensi Selesai:** [MODUL_4_EVALUASI_LOKASI.md](panduan_modul/MODUL_4_EVALUASI_LOKASI.md)
- **Status:** seluruh endpoint backend (7 endpoint, 16/16 test lulus, live di VPS), seluruh fitur mobile FR-16 s.d. FR-20 (REST API + SQLite cache + PDF export/share + notifikasi lokal mingguan + refactor standar M3/OOP/Adaptive UI), dan fondasi **FCM (Praktikum 3)** untuk seluruh 4 modul **sudah selesai di `main`** (`flutter analyze` = 0 issues, `flutter test` = **78/78 lulus**).
