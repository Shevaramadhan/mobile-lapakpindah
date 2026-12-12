# Panduan Lengkap Pengerjaan Modul 1 — Lokasi & Sesi Jualan

**PIC:** Anggota 1  
**Branch resmi (kedua repo):** `modul1-lokasi-sesijualan`  
**Cakupan PRD:** `FR-01` s.d. `FR-05`  
**Peran dalam sistem:** **"Kunci Starter" LapakPindah.** Modul 2 (Pengeluaran), Modul 3 (Penjualan), dan Modul 4 (Evaluasi) bergantung pada data lokasi dan sesi aktif dari modul ini.

> **Tujuan dokumen ini:** Memberikan peta kerja lengkap dari awal hingga siap di-merge ke `main` — mencakup fitur PRD, endpoint backend, integrasi Flutter (REST API + SQLite + GPS + Maps), notifikasi lokal & FCM, standar penilaian dosen (Aturan Project Mobile 2026, Module 1–4, Praktikum 2–3, dan 10 materi kuliah), sampai persiapan sesi review dosen.

---

## 1. Batas Folder & Aturan Anti-Conflict

Kerjakan **hanya** di dalam folder milik Anggota 1 agar tidak pernah bentrok (*merge conflict*) dengan anggota lain:

| Repo | Folder Milik Anggota 1 | File Bersama (WAJIB lewat Koordinator) |
|---|---|---|
| **Backend** (`lapakpindah-backend/`) | `src/modules/sesi_lokasi/`<br>`database/schema/01_sesi_lokasi.sql`<br>`test/sesi_lokasi/` | `src/app.js`, `src/shared/`, `package.json`, `docs/api/kontrak-api.md` |
| **Mobile** (`lapakpindah/`) | `lib/modules/sesi_lokasi/`<br>`test/location_workflow_test.dart` (+ file test baru Modul 1 di `test/`) | `lib/core/`, `lib/routes/app_routes.dart`, `lib/main.dart`, `pubspec.yaml`, `android/` |

### Fondasi Bersama yang Sudah Disiapkan Koordinator di `main` (Langsung Pakai!)
1. **`pubspec.yaml` & `AndroidManifest.xml`:** paket **`url_launcher`** (+ `<queries>` `https` & `geo` untuk Android 11+) sudah terpasang bersama `geolocator`, `flutter_map`, `latlong2`, `sqflite`, `http`, `flutter_local_notifications`, dan `firebase_messaging`. Cukup jalankan `flutter pub get` setelah menarik `main` — **jangan** menjalankan `flutter pub add`.
2. **`lib/core/services/notification_service.dart`:** method **`scheduleSessionCloseReminder(...)`** dan **`cancelSessionCloseReminder(...)`** untuk **FR-05** sudah siap pakai di `main`.
3. **`lib/routes/app_routes.dart`:** jika nanti form lokasi mendukung mode **Edit Lokasi** (argumen `Location?`) atau Anda menambah layar baru (`SessionManagerScreen`), kabari Koordinator untuk mendaftarkannya di `AppRoutes.onGenerateRoute`.
4. **`lib/core/services/fcm_service.dart`:** saat ini `type: 'tutup_lapak'` otomatis mengarahkan ke **tab Lokasi (`tabIndex: 1`)**. Jika nanti ingin langsung membuka layar detail sesi aktif, kabari Koordinator setelah named route-nya siap.

---

## 2. Audit Kondisi Saat Ini (Sudah Ada vs Harus Dikerjakan)

### A. Kondisi Backend (`lapakpindah-backend/`)
- **Sudah selesai ✅ di `main`:**
  - Tabel `locations` dan `sales_sessions` di `database/schema/01_sesi_lokasi.sql` (termasuk aturan 1 sesi aktif).
  - CRUD lokasi lengkap: `GET /locations`, `GET /locations/:id`, `POST /locations`, `PUT /locations/:id`, `DELETE /locations/:id` (menolak `409` jika lokasi sudah punya sesi) di `src/modules/sesi_lokasi/locations/`.
  - `GET /sessions/active` di `src/modules/sesi_lokasi/sessions/session.controller.js` (sudah dipakai Modul 2 & 3).
  - Unit test validator lokasi di `test/sesi_lokasi/location.validator.test.js`.
- **Harus dikerjakan ⏳:**
  - `GET /sessions?locationId=` (daftar riwayat sesi terbaru dulu).
  - `POST /sessions` (buka sesi + wajib panggil `applyFixedCosts` milik Modul 2 dalam transaksi MySQL yang sama).
  - `POST /sessions/:id/close` (tutup sesi aktif).
  - Test backend sesi di `test/sesi_lokasi/`.

### B. Kondisi Mobile (`lapakpindah/lib/modules/sesi_lokasi/`)
- **Yang sudah baik (pertahankan!):**
  - Gaya kode di `location_list_screen.dart`, `location_form_screen.dart`, `location_view_model.dart`, dan `location_repository.dart` **sudah paling rapi di antara Modul 1–3**: sudah memakai `Theme.of(context)`, `AppRoutes.locationForm`, field `_private` + getter di ViewModel, dan `PopScope` / validasi form.
- **Yang belum ada / harus dilengkapi:**
  1. `LocationRepository` saat ini **baru in-memory** (hilang saat aplikasi ditutup) dan baru mendukung Create + Read. Belum ada **Update**, **Delete**, koneksi **`ApiClient`**, dan cache **SQLite (`DbHelper`)**.
  2. Parameter `latitude` dan `longitude` belum disimpan dari `LocationFormScreen` / `CoordinateSection` ke repository & API.
  3. **FR-02 (GPS):** tombol ambil koordinat GPS belum tersambung ke `LocationService` (`lib/core/services/location_service.dart`) yang sudah disiapkan Koordinator.
  4. **FR-03 (Buka/Tutup Sesi):** belum ada model `SalesSession`, `SessionRepository`, `SessionViewModel`, dan tampilan Buka/Tutup Lapak + Riwayat Sesi.
  5. **FR-04 (Navigasi Maps):** belum ada tombol `FilledButton.icon` navigasi Google Maps di daftar/kartu lokasi.
  6. **FR-05 (Notifikasi Lokal):** belum ada penjadwalan notifikasi pengingat jam tutup lapak.
  7. **FCM (Praktikum 3):** belum diuji 3 kondisi (Foreground, Background, Terminated) untuk `type: tutup_lapak`.

---

## 3. Peta Lengkap 5 FR & Aturan Bisnis Kritis

| FR | Fitur | Aturan Bisnis & Edge Case Wajib |
|---|---|---|
| **FR-01** | **CRUD Lokasi Jualan** (Nama, catatan, koordinat opsional) | - Nama lokasi wajib diisi dan tidak boleh duplikat (case-insensitive).<br>- **INTEGRITAS DATA (NFR-05):** Sebelum menghapus lokasi, cek apakah sudah punya riwayat sesi. Di backend, `DELETE /locations/:id` mengembalikan **`409 Conflict`**. Tangkap error `409` di UI dengan pesan ramah (jangan crash, dan jangan merusak riwayat keuangan). |
| **FR-02** | **Ambil Koordinat GPS** di Form Lokasi | - Wajib menggunakan `LocationService` (`lib/core/services/location_service.dart`) yang sudah mengikuti flowchart perizinan kuliah:<br>  1. GPS mati (`serviceDisabled`) → tampilkan pesan + tombol buka pengaturan lokasi (`openLocationSettings()`).<br>  2. Izin ditolak (`permissionDenied`) → tampilkan pesan ramah.<br>  3. Izin ditolak permanen (`permissionDeniedForever`) → arahkan ke `openAppSettings()`.<br>  4. Timeout → tawarkan coba lagi.<br>- Tampilkan loading pada tombol saat mengambil koordinat agar tidak *double tap*. |
| **FR-03** | **Manajemen Sesi Jualan** (Buka Lapak, Rencana Jam Tutup, Tutup Lapak, Riwayat Sesi) | - **ATURAN EMAS:** Maksimal **1 sesi aktif** per pengguna di seluruh aplikasi.<br>- Jika user mencoba buka lapak baru saat masih ada sesi aktif, sistem **wajib menolak** (`409 Conflict` di backend + tombol Buka Lapak terkunci/tampilkan banner sesi aktif di UI).<br>- `plannedCloseAt` harus lebih besar dari waktu buka (`openedAt`).<br>- **Titik sambung FR-08:** saat `POST /sessions` dipanggil, server otomatis menyalin biaya tetap lokasi milik Modul 2 ke tabel `expenses`. |
| **FR-04** | **Navigasi Google Maps** dari Lokasi Tersimpan | - Di `LocationCard` / detail lokasi, tampilkan tombol `FilledButton.icon` (ikon petunjuk arah) jika koordinat (`latitude` & `longitude`) tersedia.<br>- Buka `https://www.google.com/maps/search/?api=1&query=<lat>,<lng>` memakai `url_launcher` (`LaunchMode.externalApplication`).<br>- Jika lokasi belum punya koordinat, nonaktifkan tombol atau tampilkan SnackBar ramah; tangani error jika aplikasi Maps tidak tersedia. |
| **FR-05** | **Notifikasi Lokal Pengingat Jam Tutup** | - Saat **Buka Lapak** berhasil, jadwalkan notifikasi lokal tepat pada `plannedCloseAt` dengan pesan: *"Waktunya tutup lapak! Jangan lupa akhiri sesi jualanmu."*.<br>- Saat **Tutup Lapak** dilakukan lebih awal (sebelum `plannedCloseAt`), **batalkan jadwal notifikasi** agar tidak tetap berbunyi setelah lapak tutup! |

---

## 4. Tahap 1 — Panduan Backend (`lapakpindah-backend`)

### A. Daftar Endpoint Modul 1 (Acuan `docs/api/kontrak-api.md` §3)

| Status | Method & Endpoint | Body / Query | Response & Status Code |
|---|---|---|---|
| ✅ | `GET /api/v1/locations` | – | `200` `Location[]` urut nama |
| ✅ | `GET /api/v1/locations/:id` | – | `200` `Location` · `404` jika tidak ada/bukan milik user |
| ✅ | `POST /api/v1/locations` | `{ name, note?, latitude?, longitude? }` | `201` `Location` · `422` jika tidak valid |
| ✅ | `PUT /api/v1/locations/:id` | sama dengan POST | `200` `Location` · `404` / `422` |
| ✅ | `DELETE /api/v1/locations/:id` | – | `204` · `409` jika sudah punya sesi |
| ✅ 🔗 | `GET /api/v1/sessions/active` | – | `200` `ActiveSession` atau `null` |
| ⏳ | `GET /api/v1/sessions` | `?locationId=` (opsional) | `200` `Session[]` urut terbaru dulu |
| ⏳ | `POST /api/v1/sessions` | `{ locationId, plannedCloseAt }` | `201` `Session` · **`409`** jika masih ada sesi aktif · `404` lokasi tidak ditemukan · `422` validasi |
| ⏳ | `POST /api/v1/sessions/:id/close` | – | `200` `Session` (`status: "selesai"`, `closedAt` terisi) · `404` / `409` jika sudah ditutup |

### B. Struktur File Backend & Transaksi Wajib FR-08

Tambahkan file berikut di `lapakpindah-backend/src/modules/sesi_lokasi/sessions/` (tiru pola `locations/`):
- `session.validator.js` — validasi `locationId` (`readPositiveInt`) dan `plannedCloseAt` (`readDateTime`, wajib di masa depan dibanding `openedAt`).
- `session.repository.js` — query SQL dengan parameter `?` (anti SQL Injection) dan selalu filter `WHERE user_id = ?` (`req.userId`).
- `session.controller.js` — lengkapi `list`, `create`, `close` (pertahankan `active` yang sudah ada!), lalu daftarkan route-nya di `src/modules/sesi_lokasi/index.js` **setelah** `GET /sessions/active`.

**WAJIB pada `POST /sessions` (Titik sambung Modul 1 → Modul 2):**
Jalankan pembuatan sesi + biaya tetap di dalam **satu transaksi MySQL** agar jika salah satu gagal, keduanya di-`rollback`:

```js
import { pool } from '../../../config/database.js';
import { applyFixedCosts } from '../../pengeluaran/fixed_costs/apply-fixed-costs.js';

const connection = await pool.getConnection();
try {
  await connection.beginTransaction();
  // 1. Cek apakah user sudah punya sesi aktif -> jika ya lempar HttpError(409, 'Tutup sesi aktif terlebih dahulu')
  // 2. Cek apakah locationId milik req.userId -> jika tidak lempar HttpError(404, 'Lokasi tidak ditemukan')
  // 3. INSERT INTO sales_sessions (...)
  // 4. Panggil titik sambung Modul 2:
  await applyFixedCosts(connection, { sessionId, locationId, recordedAt: openedAt });
  await connection.commit();
} catch (err) {
  await connection.rollback();
  throw err;
} finally {
  connection.release();
}
```

### C. Verifikasi Backend
1. Buat unit test validator & aturan bisnis sesi di `test/sesi_lokasi/session.validator.test.js`.
2. Jalankan `npm run db:fresh` dan `npm test` — pastikan **100% lulus**.
3. Tes manual dengan token login demo (`081234567890` / `123456`) pada `http://localhost:3000/api/v1`:
   - `POST /sessions` → `201`
   - Panggil `POST /sessions` lagi saat sesi belum ditutup → harus **`409`**!
   - `GET /sessions/active` → menampilkan sesi yang baru dibuat.
   - `POST /sessions/:id/close` → `200`, `status: "selesai"`, `closedAt` terisi.
   - `GET /sessions/active` → kembali `null`.
4. Kabari Koordinator untuk memperbarui status ⏳ → ✅ di `kontrak-api.md` dan deploy ke VPS setelah PR merge.

---

## 5. Tahap 2 — Panduan Integrasi Mobile Flutter (`lapakpindah`)

### A. Pola Arsitektur & Standar Kode (Wajib Sesuai Materi Kuliah)
Tiru langsung pola yang sudah lulus audit di **Modul 4 (`lib/modules/evaluasi_lokasi/`)**:
1. **Satu kontrak abstrak, dua implementasi + Cache SQLite:**
   - Ubah `LocationRepository` menjadi `abstract class LocationRepository`, pindahkan versi memori ke `LocalLocationRepository` (agar test lama tetap lulus tanpa server).
   - Buat `RemoteLocationRepository implements LocationRepository` yang memakai `ApiClient` (`_api.get('locations')`, `post`, `put`, `delete`) + simpan/baca cache dari tabel `DbTables.locations` melalui **`DbHelper.instance.database`** (offline fallback).
   - Buat pula `abstract class SessionRepository`, `LocalSessionRepository`, dan `RemoteSessionRepository` (memakai `GET /sessions/active`, `GET /sessions`, `POST /sessions`, `POST /sessions/:id/close` + cache tabel `DbTables.salesSessions`).
   - Pilih otomatis di constructor ViewModel (Constructor Dependency Injection):
     ```dart
     LocationViewModel({LocationRepository? repository})
       : _repository = repository ??
             (ApiClient.shared != null
                 ? RemoteLocationRepository(ApiClient.shared!)
                 : LocalLocationRepository());
     ```
2. **Enkapsulasi OOP & MVVM Ketat:**
   - `LocationViewModel` dan `SessionViewModel` **hanya mengimpor `package:flutter/foundation.dart`** (bukan `material.dart`).
   - Semua state field wajib **`_private`** dengan getter *read-only* (`List.unmodifiable(...)`).
   - Jangan pernah memanggil `Future` di dalam `Widget.build()` — panggil `load()` di `initState()` via `WidgetsBinding.instance.addPostFrameCallback`.
   - Selalu gunakan **`try-catch-finally`** di ViewModel dan **`if (!mounted) return;`** setelah setiap `await` di View.
3. **Form, Validasi, Navigasi, & Material 3:**
   - Gunakan `Form` + `GlobalKey<FormState>` + `Validators` (`lib/core/utils/validators.dart`).
   - **Dispose** semua `TextEditingController`, `MapController`, dan `StreamSubscription` di `dispose()`.
   - Pertahankan `PopScope` untuk mencegah data hilang saat tombol Back ditekan ketika form sudah terisi.
   - Gunakan **Named Routes (`AppRoutes`)** — **dilarang** `Navigator.push(MaterialPageRoute(...))`. Kembalikan data hasil simpan lewat `Navigator.pop(context, savedLocation)`.
   - Baca warna & tipografi dari `Theme.of(context).colorScheme` dan `Theme.of(context).textTheme` (hindari `Color(0x...)` baru).
   - Bungkus form/konten utama dengan `SingleChildScrollView` + `ConstrainedBox(maxWidth: 600)` agar rapi di HP kecil (`360×640`) hingga tablet.
   - Tampilkan lengkap **4 status layar**: `LoadingView`, `EmptyView`, `ErrorView` (dengan tombol *Coba Lagi*), dan `Success`.
   - Jangan gunakan `print()` — pakai `AppLogger` (`lib/core/utils/app_logger.dart`).

### B. Alur Layar & Interaksi yang Harus Lengkap
1. **Tab Lokasi (`LocationListScreen`):**
   - **Bagian atas — Kartu Sesi Aktif (FR-03):**
     - Jika ada sesi aktif: tampilkan nama lokasi, jam buka, rencana jam tutup, badge "Aktif", dan tombol **"Tutup Lapak"** (dengan dialog konfirmasi sebelum menutup).
     - Jika belum ada sesi aktif: tampilkan pesan *"Belum ada lapak yang dibuka"* dan tombol **"Buka Lapak"** (memilih lokasi + rencana jam tutup dengan `showTimePicker`).
   - **Bagian daftar — Daftar Lokasi (FR-01 & FR-04):**
     - Tiap `LocationCard` menampilkan nama, catatan, status koordinat, tombol **Edit**, tombol **Hapus** (dialog konfirmasi; tangani error `409` jika punya sesi), dan tombol **`FilledButton.icon` "Buka di Maps"** (FR-04).
   - **Riwayat Sesi:** tab/section atau layar khusus untuk melihat riwayat sesi selesai (FR-03).
2. **Form Tambah/Edit Lokasi (`LocationFormScreen` — FR-01 & FR-02):**
   - Mendukung mode **Tambah** maupun **Edit** (mengisi awal controller jika ada argumen `Location`).
   - Tombol **"Ambil Koordinat Saat Ini"** memanggil `LocationService().getCurrentLocation()`, mengisi field koordinat + memindahkan pin pada `LocationMap` (`lib/core/widgets/location_map.dart`), serta menangani semua `LocationErrorCode` (`serviceDisabled`, `permissionDenied`, `permissionDeniedForever`, `timeout`).

---

## 6. Tahap 3 — Fitur Perangkat, Notifikasi Lokal (FR-05), & FCM (Praktikum 3)

### A. Fitur Perangkat (Aturan Project #3g)
- **GPS (`LocationService` / `geolocator`)** untuk mengambil titik koordinat lapak saat ini (FR-02).
- **External Maps Launcher (`url_launcher`)** untuk membuka rute arah ke titik lokasi lapak di Google Maps (FR-04).

### B. Notifikasi Lokal (FR-05)
- Method berikut **sudah tersedia** di `lib/core/services/notification_service.dart` (`main`):
  - `NotificationService().scheduleSessionCloseReminder(sessionId: ..., locationName: ..., plannedCloseAt: ...)` → menjadwalkan notifikasi pada `plannedCloseAt` dengan teks: *"Waktunya tutup lapak! Jangan lupa akhiri sesi jualanmu di $locationName."* (otomatis aman jika waktu sudah terlewat).
  - `NotificationService().cancelSessionCloseReminder(sessionId)` → membatalkan jadwal saat sesi ditutup lebih awal.
- Panggil `scheduleSessionCloseReminder` di `SessionViewModel.openSession()` (setelah berhasil buka sesi) dan `cancelSessionCloseReminder` di `SessionViewModel.closeSession()`.

### C. Push Notification FCM (Modul Praktikum 3)
Fondasi FCM (`lib/core/services/fcm_service.dart`, `google-services.json`, kartu salin FID di Beranda) **sudah aktif di `main`**. Anda cukup menarik `main` lalu menguji kontrak payload Modul 1 di HP Android sungguhan:

- **Kontrak `Custom data` Firebase Console untuk Modul 1:**
  - `type` = `tutup_lapak`
  - `locationId` = `1` *(atau `sessionId` = `2`)*
  - **Hasil yang diharapkan:** otomatis membuka **Tab Lokasi (`tabIndex: 1`)**.
- **Wajib diuji pada 3 kondisi di HP Android** (pakai **Installation ID / FID** dari kartu *Status Perangkat FCM* di Beranda, login dengan centang *"Ingat akun ini di perangkat ini"*):
  1. **Foreground:** aplikasi terbuka → muncul SnackBar judul + tombol **Lihat** → tekan **Lihat** → pindah ke Tab Lokasi.
  2. **Background:** tekan Home → terminal mencetak `Pesan background diterima`, notifikasi muncul di tray → ketuk notifikasi → pindah ke Tab Lokasi.
  3. **Terminated:** tutup app dari *Recents* (jangan *Force Stop*) → kirim pesan → ketuk notifikasi → app terbuka & otomatis pindah ke Tab Lokasi.

---

## 7. Tahap 4 — Testing, Checklist Merge ke `main`, & Persiapan Review Dosen

### A. Test Wajib yang Harus Ditulis
1. **Backend (`lapakpindah-backend/test/sesi_lokasi/`):**
   - Validator lokasi (sudah ada) + validator sesi (`plannedCloseAt` tidak valid, `locationId` tidak valid).
   - Aturan bisnis 1 sesi aktif (`409`) dan tutup sesi.
2. **Mobile (`lapakpindah/test/`):**
   - **Unit test `RemoteLocationRepository` & `RemoteSessionRepository`** memakai `MockClient` (`package:http/testing.dart`) — minimal 1 kasus sukses (200/201) + 1 kasus error (`409` & `422`), tiru `test/evaluasi_lokasi_remote_test.dart`.
   - **Unit test `SessionViewModel` & `LocationViewModel`** memakai Fake Repository (cek anti-2-sesi-aktif, error 409 hapus lokasi, dan panggilan GPS mock).
   - **Widget test (`test/location_workflow_test.dart`):** perluas agar menguji tambah/edit/hapus lokasi, buka/tutup lapak, dan kondisi error/empty.

### B. Perintah Verifikasi Sebelum Pull Request
```bash
# 1. Di lapakpindah-backend/
git fetch origin && git merge origin/main
npm run db:fresh
npm test                                    # WAJIB 100% lulus

# 2. Di lapakpindah/
git fetch origin && git merge origin/main
flutter pub get
dart format lib/modules/sesi_lokasi test/location_workflow_test.dart
flutter analyze                             # WAJIB: No issues found!
flutter test                                # WAJIB: 100% lulus

# 3. Uji langsung di HP Android melawan server VPS:
flutter run --dart-define=API_BASE_URL=https://lapakpindah.43-157-229-215.sslip.io/api/v1
```
*(Gunakan `git add lib/modules/sesi_lokasi test/...` — **jangan** `git add .` dan **jangan** `dart format .`!)*

### C. Checklist Siap Merge ke `main` (DoD Modul 1)
- [ ] Semua 9 endpoint Modul 1 di `kontrak-api.md` berstatus ✅, lulus `npm test`, dan `POST /sessions` memanggil `applyFixedCosts` dalam transaksi MySQL.
- [ ] FR-01 (CRUD + proteksi `409` hapus lokasi), FR-02 (GPS `LocationService` + error handling), FR-03 (Buka/Tutup Sesi + aturan 1 sesi aktif), FR-04 (Google Maps), dan FR-05 (Notifikasi lokal jam tutup) berjalan nyata dengan MySQL/API + SQLite cache (tanpa Firebase DB).
- [ ] Standar kode lulus: MVVM/OOP `_private` + DI, `Theme.of(context)`, `AppRoutes` (0 `MaterialPageRoute` liar), `dispose()` semua controller, `PopScope`, 4 status layar, 0 `print()`.
- [ ] Sudah dites di HP Android: GPS nyata, Google Maps terbuka, Notifikasi Lokal FR-05, dan Push Notification FCM `tutup_lapak` (Foreground, Background, Terminated).
- [ ] `flutter analyze` = 0 issues, `flutter test` = 100% lulus, `npm test` = 100% lulus, dan hanya file milik Anggota 1 yang berubah di PR.

### D. Kesiapan Review Dosen: *5-Question Principle* & *AI Usage Log*
Sesuai **Aturan Project Mobile 2026 (#6)**, saat presentasi/review Anda harus mampu menjawab 5 pertanyaan ini untuk kode Modul 1:
1. **What does this code do?** — *"Modul 1 mengelola daftar lokasi lapak beserta koordinat GPS-nya dan siklus buka/tutup sesi jualan sebagai fondasi data bagi Modul 2, 3, dan 4."*
2. **Why this approach?** — *"Aturan 1 sesi aktif dijaga ganda di UI, backend (`409 Conflict`), dan constraint database (`uq_one_active_session`). Pembuatan sesi dan penyalinan biaya tetap (`applyFixedCosts`) dibungkus dalam satu transaksi MySQL agar data atomik."*
3. **How does it work?** — *"Jelaskan alur View → ViewModel (`ChangeNotifier`) → `Remote/LocalRepository` → `ApiClient` / `DbHelper`, alur izin GPS `LocationService`, serta cara `FcmService` membaca payload `type: tutup_lapak`."*
4. **What are the risks?** — *"GPS bisa mati/ditolak permanen, koneksi putus saat buka sesi, atau user menghapus lokasi yang sudah dipakai berjualan — semuanya ditangani lewat `LocationErrorCode`, cache SQLite, dan `ON DELETE RESTRICT` (`409`)."*
5. **How to test?** — *"Unit test validator backend (`npm test`), `MockClient` + Fake Repository di Flutter (`flutter test`), serta uji langsung di HP Android untuk GPS, Maps, notifikasi lokal FR-05, dan FCM 3 kondisi."*

**Format AI Usage Log (wajib dicatat setiap memakai AI untuk laporan akhir):**
```markdown
| No | Tujuan | Prompt Ringkas | Ringkasan Output AI | Perubahan yang Dilakukan Sendiri | Cara Verifikasi |
|---|---|---|---|---|---|
| 1 | ... | ... | ... | ... | `flutter test` / tes di HP |
```
