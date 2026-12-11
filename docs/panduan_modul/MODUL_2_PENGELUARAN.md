# Panduan Lengkap Pengerjaan Modul 2 — Pengeluaran & Bukti Nota

**PIC:** Anggota 2  
**Branch resmi (kedua repo):** `modul-2-pengeluaran`  
**Cakupan PRD:** `FR-06` s.d. `FR-10`  
**Peran dalam sistem:** **Pengelola Arus Uang Keluar.** Semua pengeluaran menempel pada **Sesi Aktif** Modul 1, menyuplai fungsi biaya tetap otomatis (`applyFixedCosts`) saat Modul 1 membuka lapak, dan menyediakan total pengeluaran sesi yang dibaca Modul 3 (balik modal) serta Modul 4 (evaluasi laba).

> **Tujuan dokumen ini:** Memberikan peta kerja lengkap dari awal hingga siap di-merge ke `main` — mencakup perbaikan temuan audit kode yang sudah ada, pembangunan 12 endpoint backend + upload foto nota, penyambungan API/SQLite/Sesi Aktif, notifikasi lokal & FCM, standar penilaian dosen, sampai kesiapan sesi review.

---

## 1. Batas Folder & Aturan Anti-Conflict

Kerjakan **hanya** di dalam folder milik Anggota 2:

| Repo | Folder Milik Anggota 2 | File Bersama (WAJIB lewat Koordinator) |
|---|---|---|
| **Backend** (`lapakpindah-backend/`) | `src/modules/pengeluaran/`<br>`database/schema/02_pengeluaran.sql`<br>`test/pengeluaran/` | `src/app.js`, `src/shared/`, `package.json`, `docs/api/kontrak-api.md` |
| **Mobile** (`lapakpindah/`) | `lib/modules/pengeluaran/`<br>`test/pengeluaran_workflow_test.dart` (+ file test baru Modul 2 di `test/`) | `lib/core/`, `lib/routes/app_routes.dart`, `lib/main.dart`, `pubspec.yaml`, `android/` |

### Permintaan ke Koordinator yang Perlu Anda Ajukan (Jangan Edit Sendiri!)
1. **`lib/routes/app_routes.dart`:** konstanta `AppRoutes.expenseForm = '/pengeluaran/tambah'` **sudah dibuat**, tetapi **belum didaftarkan di `onGenerateRoute`**. Minta Koordinator mendaftarkan route tersebut agar menerima argumen `sessionId` (`String`) dan membungkus `TambahPengeluaranScreen` dengan `ChangeNotifierProvider<TambahPengeluaranViewModel>`, sehingga Anda bisa mengganti `Navigator.push(MaterialPageRoute(...))` di `pengeluaran_screen.dart:48`.
2. **`lib/core/services/fcm_service.dart`:** saat ini `type: 'batas_pengeluaran'` otomatis mengarahkan ke **tab Biaya (`tabIndex: 2`)**. Jika nanti ingin membuka form/detail khusus, kabari Koordinator setelah named route-nya siap.
3. *(Catatan: paket `image_picker`, `flutter_local_notifications`, `sqflite`, `http`, `firebase_messaging`, dan di backend `multer` **sudah terpasang semua** — tidak perlu menambah paket baru).*

---

## 2. Audit Kondisi Saat Ini (Sudah Ada vs Wajib Diperbaiki & Dikerjakan)

### A. Kondisi Backend (`lapakpindah-backend/`)
- **Sudah selesai ✅ di `main`:**
  - Tabel `location_fixed_costs`, `expenses`, dan `expense_limits` di `database/schema/02_pengeluaran.sql`.
  - Kerangka file `src/modules/pengeluaran/index.js` dan stub titik sambung `src/modules/pengeluaran/fixed_costs/apply-fixed-costs.js`.
  - Helper bersama `requireActiveSession(req.userId)` di `src/shared/active-session.js` serta paket `multer` sudah terpasang.
- **Harus dikerjakan ⏳:**
  - **PRIORITAS 1 (ditunggu Modul 1!):** isi fungsi `applyFixedCosts(connection, { sessionId, locationId, recordedAt })` di `src/modules/pengeluaran/fixed_costs/apply-fixed-costs.js`.
  - Seluruh **12 endpoint** Modul 2 di `kontrak-api.md` §4 (`expenses`, `receipt` upload/delete, `fixed-costs`, `expense-limit`, `expense-limit/notified`).
  - Test backend di `test/pengeluaran/`.

### B. Kondisi Mobile (`lapakpindah/lib/modules/pengeluaran/`)
- **Yang sudah baik (pertahankan!):**
  - Alur UI sudah kaya: daftar pengeluaran + filter kategori, form tambah (`tambah_pengeluaran_screen.dart`), kamera nota (`image_picker`), detail sheet, kelola biaya tetap, batas modal + progress bar, serta **Notifikasi Lokal FR-10** (`NotificationService().showExpenseLimitWarning(...)`) sudah terpasang.
  - `PengeluaranViewModel` sudah mengimpor `foundation.dart` (bukan `material.dart`), memakai state `_private` + getter, dan sudah mengecek `hasActiveSession`.
- **TEMUAN AUDIT WAJIB DIPERBAIKI (Acuan Module 3–4 & Praktikum 2):**
  1. **Memory Leak — 5 `TextEditingController` tidak pernah di-`dispose()` (`pengeluaran_screen.dart`):**
     - Baris `121`–`122` di `_editExpense`: `descController` & `amountController`
     - Baris `333` di `_editLimit`: `controller`
     - Baris `602`–`603` di `_addFixedCost`: `descController` & `amountController`
     - **Solusi wajib:** panggil `.dispose()` di blok `finally` setelah `await showDialog(...)` selesai, atau jadikan dialog tersebut widget `StatefulWidget` terpisah di `views/widgets/` dengan `dispose()` yang benar!
  2. **Navigasi tidak terpusat (`pengeluaran_screen.dart:48–53`):**
     - Masih memakai `Navigator.of(context).push<Expense>(MaterialPageRoute(...))`.
     - **Solusi wajib:** setelah Koordinator mendaftarkan `AppRoutes.expenseForm` di `onGenerateRoute`, ganti menjadi `Navigator.pushNamed<Expense>(context, AppRoutes.expenseForm, arguments: sessionId)`.
  3. **File terlalu besar & 24 warna hardcoded (`pengeluaran_screen.dart` — 849 baris):**
     - Terdapat 24 `Color(0x...)` hardcoded (contoh baris `65`, `86`, `323`).
     - **Solusi wajib:** pecah dialog (`_editExpense`, `_editLimit`, `_addFixedCost`) dan bagian riwayat/biaya tetap ke widget terpisah di `views/widgets/`, lalu gunakan `Theme.of(context).colorScheme` / `AppColors` agar konsisten dengan standar Material 3.
- **Yang belum tersambung (Integrasi):**
  1. `PengeluaranRepository` (609 baris) saat ini masih **data contoh di memori** — belum terpecah menjadi `abstract class` + `LocalPengeluaranRepository` + `RemotePengeluaranRepository` (`ApiClient`) + cache SQLite (`DbHelper`).
  2. Data sesi aktif belum membaca dari endpoint nyata **`GET /sessions/active`** milik Modul 1.
  3. Upload foto nota (`POST /expenses/:id/receipt`) belum memakai `ApiClient.uploadFile(...)` dan menampilkan gambar dari server (`receiptPhotoUrl`) saat mode remote aktif.
  4. **FCM (Praktikum 3):** belum diuji 3 kondisi untuk `type: batas_pengeluaran`.

---

## 3. Peta Lengkap 5 FR & Aturan Bisnis Kritis

| FR | Fitur | Aturan Bisnis & Edge Case Wajib |
|---|---|---|
| **FR-06** | **CRUD Pengeluaran** (Keterangan, nominal Rupiah, kategori) | - Semua pengeluaran **wajib terikat ke `session_id` aktif**.<br>- **ATURAN KRITIS:** Jika belum ada sesi aktif dari Modul 1 (`GET /sessions/active` mengembalikan `null`), tombol **Tambah Pengeluaran wajib nonaktif (disabled)** dan tampilkan pesan *"Buka lapak terlebih dahulu di tab Lokasi!"*.<br>- Kategori harus persis mengikuti kontrak: `bahanBaku`, `operasional`, `sewaRetribusi`, `kemasan`, `lainnya`. |
| **FR-07** | **Foto Bukti Nota / Struk (Kamera)** | - Pakai `image_picker` (`ImageSource.camera` / galeri bila diperlukan) di dalam `try-catch` (tangani jika user menekan batal/cancel, izin kamera ditolak, atau penyimpanan penuh — **jangan crash**).<br>- Mode remote: upload foto lewat `ApiClient.uploadFile('expenses/$id/receipt', field: 'photo', filePath: path)` (maks 5 MB, format JPG/PNG/WEBP).<br>- Foto ditampilkan dalam bingkai rapi dan bisa diketuk untuk *preview* membesar. |
| **FR-08** | **Biaya Tetap per Lokasi (Otomatisasi)** | - User dapat CRUD biaya tetap untuk tiap lokasi (mis. *"Retribusi CFD Rp 10.000"*).<br>- **TITIK SAMBUNG KRITIS:** Saat Modul 1 memanggil `POST /sessions`, backend Modul 1 memanggil fungsi `applyFixedCosts()` milik Anda sehingga seluruh `location_fixed_costs` milik lokasi itu otomatis masuk ke tabel `expenses` dengan `is_fixed_cost = 1`. |
| **FR-09** | **Batas Pengeluaran Harian (Limit Modal)** | - User dapat mengatur `limitAmount` (> Rp 0) untuk sesi aktif.<br>- Hitung & tampilkan real-time: **Total Pengeluaran**, **Sisa Kuota** (`limit - total`, tidak negatif), dan **Persentase Pemakaian (0–100%)**. |
| **FR-10** | **Notifikasi Lokal Batas Modal** | - Saat total pengeluaran (`FR-06 + FR-08`) menyentuh atau melampaui `limitAmount` (`>= limit`), tampilkan notifikasi lokal lewat `NotificationService().showExpenseLimitWarning(...)` **cukup 1 kali per sesi**.<br>- Panggil `POST /expense-limit/notified` agar server menandai `sales_sessions.limit_notified = 1` dan tidak mengulang notifikasi saat aplikasi dibuka ulang. |

---

## 4. Tahap 1 — Panduan Backend (`lapakpindah-backend`)

### A. Daftar 12 Endpoint Modul 2 (Acuan `docs/api/kontrak-api.md` §4)

> **Aturan bersama:** semua endpoint transaksi pengeluaran mewajibkan sesi aktif lewat `requireActiveSession(req.userId)` dari `src/shared/active-session.js` (otomatis mengembalikan **`409`** jika belum ada sesi aktif).

| Status | Method & Endpoint | Body / Query | Response & Status Code |
|---|---|---|---|
| ⏳ | `GET /api/v1/expenses` | `?sessionId=` (tanpa ini = sesi aktif) | `200` `Expense[]` |
| ⏳ | `POST /api/v1/expenses` | `{ description, amount, category }` | `201` `Expense` · `409` tanpa sesi aktif · `422` validasi |
| ⏳ | `PUT /api/v1/expenses/:id` | `{ description, amount, category }` | `200` `Expense` · `404` / `422` |
| ⏳ | `DELETE /api/v1/expenses/:id` | – | `204` · `404` |
| ⏳ | `POST /api/v1/expenses/:id/receipt` | multipart field `photo` (JPG/PNG/WEBP, maks 5 MB) | `200` `Expense` (`receiptPhotoUrl` terisi) · `400`/`422` |
| ⏳ | `DELETE /api/v1/expenses/:id/receipt` | – | `200` `Expense` (`receiptPhotoUrl: null`) |
| ⏳ | `GET /api/v1/fixed-costs` | `?locationId=` | `200` `FixedCost[]` |
| ⏳ | `POST /api/v1/fixed-costs` | `{ locationId, description, amount }` | `201` `FixedCost` · `404` lokasi · `422` |
| ⏳ | `PUT /api/v1/fixed-costs/:id` | `{ description, amount }` | `200` `FixedCost` · `404` / `422` |
| ⏳ | `DELETE /api/v1/fixed-costs/:id` | – | `204` · `404` |
| ⏳ | `GET /api/v1/expense-limit` | – | `200` `ExpenseLimit` sesi aktif (`409` tanpa sesi aktif) |
| ⏳ | `PUT /api/v1/expense-limit` | `{ limitAmount }` | `200` `ExpenseLimit` · `409` / `422` |
| ⏳ | `POST /api/v1/expense-limit/notified` | – | `204` (set `sales_sessions.limit_notified = 1`) |

### B. Implementasi Wajib `applyFixedCosts()` (Ditunggu Modul 1!)

Buka `lapakpindah-backend/src/modules/pengeluaran/fixed_costs/apply-fixed-costs.js` dan isi query-nya **tanpa mengubah nama fungsi maupun parameternya**:

```js
export async function applyFixedCosts(connection, { sessionId, locationId, recordedAt }) {
  await connection.query(
    `INSERT INTO expenses (session_id, description, amount, category, is_fixed_cost, recorded_at)
     SELECT ?, description, amount, 'sewaRetribusi', 1, ?
     FROM location_fixed_costs
     WHERE location_id = ?`,
    [sessionId, recordedAt, locationId],
  );
}
```
*(Pastikan kolom sesuai `database/schema/02_pengeluaran.sql`.)*

### C. Struktur File & Upload Foto Nota (`multer`)
- Buat 3 subfolder di `src/modules/pengeluaran/`: `expenses/`, `fixed_costs/`, dan `limits/` (masing-masing punya `*.validator.js`, `*.repository.js`, `*.controller.js`), lalu daftarkan semuanya di `src/modules/pengeluaran/index.js`.
- Untuk `POST /expenses/:id/receipt`, gunakan `multer` (`diskStorage` ke folder `uploads/`, filter MIME hanya `image/jpeg`, `image/png`, `image/webp`, batas `fileSize: 5 * 1024 * 1024`). Simpan `receipt_photo_url` seperti `'/uploads/<filename>'`.
- Selalu verifikasi kepemilikan data dengan `req.userId` (melalui JOIN `sales_sessions` atau `locations`), gunakan placeholder `?`, dan gunakan helper `src/shared/validate.js` (`readText`, `readRupiah`, `parseId`, `throwIfInvalid`).

---

## 5. Tahap 2 — Panduan Integrasi Mobile Flutter (`lapakpindah`)

### A. Pecah Repository ke Pola Dual-Mode + Cache SQLite
Tiru pola **Modul 4 (`lib/modules/evaluasi_lokasi/repositories/`)**:
1. Ubah `PengeluaranRepository` menjadi `abstract class PengeluaranRepository` dan pindahkan implementasi memori lama ke `LocalPengeluaranRepository`.
2. Buat `RemotePengeluaranRepository implements PengeluaranRepository` yang memakai `ApiClient`:
   - Ambil sesi aktif dari **`GET /sessions/active`** (bukan hardcoded demo!).
   - Panggil `GET/POST/PUT/DELETE /expenses`, `POST /expenses/:id/receipt` via `_api.uploadFile(...)`, `GET/POST/PUT/DELETE /fixed-costs`, `GET/PUT /expense-limit`, `POST /expense-limit/notified`.
   - Simpan/baca cache dari tabel `DbTables.expenses`, `DbTables.locationFixedCosts`, `DbTables.expenseLimits` melalui **`DbHelper.instance.database`**.
   - **Jangan menangkap error di repository** — biarkan `ApiException` naik ke ViewModel.
3. Di constructor `PengeluaranViewModel` dan `TambahPengeluaranViewModel`, pilih repository otomatis:
   ```dart
   PengeluaranViewModel({PengeluaranRepository? repository})
     : _repository = repository ??
           (ApiClient.shared != null
               ? RemotePengeluaranRepository(ApiClient.shared!)
               : LocalPengeluaranRepository());
   ```

### B. Refactor Wajib Temuan Audit (Module 3–4 & Praktikum 2)
1. **Perbaiki 5 `TextEditingController` bocor** di `pengeluaran_screen.dart` (baris `121`, `122`, `333`, `602`, `603`) — pindahkan ke widget dialog `StatefulWidget` terpisah di `views/widgets/` atau pastikan `.dispose()` dipanggil di `finally`.
2. **Ganti `Navigator.push(MaterialPageRoute(...))`** (`pengeluaran_screen.dart:48`) menjadi `Navigator.pushNamed<Expense>(context, AppRoutes.expenseForm, arguments: sessionId)` setelah Koordinator mendaftarkan route-nya.
3. **Pecah `pengeluaran_screen.dart` (849 baris)** menjadi sub-widget modular di `views/widgets/` (misal `expense_history_tab.dart`, `fixed_cost_sheet.dart`, `expense_dialogs.dart`) agar tiap file ringkas (~250–350 baris) dan mudah dibaca saat review dosen.
4. **Ganti warna `Color(0x...)` hardcoded** di `views/` dengan `Theme.of(context).colorScheme` dan `AppColors`.
5. Pastikan form memakai `SingleChildScrollView` + `ConstrainedBox(maxWidth: 600)`, `Form` + `GlobalKey<FormState>`, `PopScope`, `try-catch-finally`, `if (!mounted) return;`, 4 status layar (`LoadingView`, `EmptyView`, `ErrorView`, `Success`), dan 0 `print()`.

---

## 6. Tahap 3 — Fitur Perangkat, Notifikasi Lokal (FR-10), & FCM (Praktikum 3)

### A. Fitur Perangkat (Aturan Project #3g)
- **Kamera (`image_picker`)** untuk memotret nota/struk belanja dan menampilkannya pada kartu/detail pengeluaran, lalu mengunggahnya ke backend (`POST /expenses/:id/receipt`) saat mode server aktif.
- Di tampilan gambar nota, dukung **dua sumber**: file lokal (`Image.file`) untuk foto baru/mode lokal, dan URL server (`Image.network`) ketika `receiptPhotoPath` diawali `/uploads/` atau `http`.

### B. Notifikasi Lokal (FR-10)
- `NotificationService().showExpenseLimitWarning(...)` **sudah tersedia** di `lib/core/services/notification_service.dart`.
- Pastikan saat `PengeluaranViewModel` mendeteksi `totalExpense >= limitAmount` dan `!limit.notified`:
  1. Memicu `showExpenseLimitWarning(...)`.
  2. Memanggil `POST /expense-limit/notified` agar flag `limit_notified` tersimpan di server dan notifikasi tidak muncul berulang kali.

### C. Push Notification FCM (Modul Praktikum 3)
Fondasi FCM **sudah aktif di `main`**. Tarik `main` lalu uji kontrak payload Modul 2 di HP Android sungguhan:

- **Kontrak `Custom data` Firebase Console untuk Modul 2:**
  - `type` = `batas_pengeluaran`
  - `sessionId` = `2`
  - **Hasil yang diharapkan:** otomatis membuka **Tab Biaya (`tabIndex: 2`)**.
- **Wajib diuji pada 3 kondisi di HP Android** (pakai **FID** dari kartu *Status Perangkat FCM* di Beranda, login dengan *"Ingat akun ini di perangkat ini"*):
  1. **Foreground:** SnackBar + tombol **Lihat** → pindah ke Tab Biaya.
  2. **Background:** terminal mencetak `Pesan background diterima`, ketuk notifikasi di tray → pindah ke Tab Biaya.
  3. **Terminated:** tutup app dari *Recents* (bukan *Force Stop*) → ketuk notifikasi → app terbuka & otomatis masuk ke Tab Biaya.

---

## 7. Tahap 4 — Testing, Checklist Merge ke `main`, & Persiapan Review Dosen

### A. Test Wajib yang Harus Ditulis
1. **Backend (`lapakpindah-backend/test/pengeluaran/`):**
   - Validator `expenses` (kategori tidak valid, nominal ≤ 0, keterangan kosong → `422`), `fixed-costs`, `expense-limit`.
   - Verifikasi `applyFixedCosts` menyalin biaya tetap dengan `is_fixed_cost = 1`.
2. **Mobile (`lapakpindah/test/`):**
   - **Unit test `RemotePengeluaranRepository`** dengan `MockClient` (CRUD `expenses`, upload receipt, `fixed-costs`, `expense-limit`, dan error `409`/`422`).
   - **Unit test `PengeluaranViewModel`** dengan Fake Repository (cek `hasActiveSession == false`, `isLimitReached`, filter kategori, dan notifikasi tidak terpanggil 2 kali).
   - **Widget test (`test/pengeluaran_workflow_test.dart`):** pastikan tetap lulus 100% setelah refactor dan tambahkan verifikasi tombol tambah nonaktif saat sesi kosong.

### B. Perintah Verifikasi Sebelum Pull Request
```bash
# 1. Di lapakpindah-backend/
git fetch origin && git merge origin/main
npm run db:fresh
npm test                                    # WAJIB 100% lulus

# 2. Di lapakpindah/
git fetch origin && git merge origin/main
flutter pub get
dart format lib/modules/pengeluaran test/pengeluaran_workflow_test.dart
flutter analyze                             # WAJIB: No issues found!
flutter test                                # WAJIB: 100% lulus

# 3. Uji langsung di HP Android melawan server VPS:
flutter run --dart-define=API_BASE_URL=https://lapakpindah.43-157-229-215.sslip.io/api/v1
```
*(Gunakan `git add lib/modules/pengeluaran test/...` — **jangan** `git add .` dan **jangan** `dart format .`!)*

### C. Checklist Siap Merge ke `main` (DoD Modul 2)
- [ ] `applyFixedCosts()` terisi & seluruh 12 endpoint Modul 2 di `kontrak-api.md` berstatus ✅ serta lulus `npm test`.
- [ ] FR-06 (CRUD + blokir jika sesi kosong), FR-07 (kamera + upload multipart nota), FR-08 (biaya tetap otomatis), FR-09 (limit + sisa real-time), FR-10 (notifikasi lokal 1x/sesi) berjalan nyata dengan MySQL/API + SQLite cache (tanpa Firebase DB).
- [ ] Seluruh temuan audit sudah beres: **0 controller bocor**, **0 `MaterialPageRoute` liar** (`AppRoutes.expenseForm`), `pengeluaran_screen.dart` sudah dipecah modular, warna memakai `Theme.of(context)`, 0 `print()`.
- [ ] Sudah dites di HP Android: kamera foto nota + tampil dari server, notifikasi lokal FR-10, dan FCM `batas_pengeluaran` (Foreground, Background, Terminated).
- [ ] `flutter analyze` = 0 issues, `flutter test` = 100% lulus, `npm test` = 100% lulus, dan hanya file milik Anggota 2 yang berubah di PR.

### D. Kesiapan Review Dosen: *5-Question Principle* & *AI Usage Log*
Siapkan jawaban lugas untuk 5 pertanyaan wajib review dosen (Aturan Project #6):
1. **What does this code do?** — *"Modul 2 mencatat seluruh pengeluaran harian pada sesi aktif lengkap dengan bukti foto nota, menyisipkan biaya tetap lokasi otomatis saat lapak dibuka, serta memantau batas modal harian."*
2. **Why this approach?** — *"Foto nota disimpan di file storage server (`uploads/` via `multer`) dan hanya path/URL-nya yang disimpan di MySQL/SQLite agar database tetap ringan. Flag `limit_notified` disimpan di server agar peringatan batas modal hanya muncul sekali per sesi."*
3. **How does it work?** — *"Jelaskan alur MVVM (`PengeluaranScreen` → `PengeluaranViewModel` → `Remote/LocalPengeluaranRepository` → `ApiClient`/`DbHelper`), kontrak `applyFixedCosts` dengan Modul 1, serta cara dialog men-`dispose` controller untuk mencegah memory leak."*
4. **What are the risks?** — *"Pengguna membatalkan kamera, file foto > 5 MB atau format bukan gambar, mencatat biaya saat lapak belum dibuka (`409`), atau kebocoran memori dari `TextEditingController` — semuanya sudah ditangani dengan validasi, `try-catch`, dan `dispose()`."*
5. **How to test?** — *"Test backend `npm test`, `MockClient` + Fake Repository di `flutter test`, serta uji langsung di HP Android untuk kamera, upload nota ke VPS, notifikasi lokal FR-10, dan FCM 3 kondisi."*

**Format AI Usage Log (wajib dicatat setiap memakai AI untuk laporan akhir):**
```markdown
| No | Tujuan | Prompt Ringkas | Ringkasan Output AI | Perubahan yang Dilakukan Sendiri | Cara Verifikasi |
|---|---|---|---|---|---|
| 1 | ... | ... | ... | ... | `flutter test` / tes di HP |
```
