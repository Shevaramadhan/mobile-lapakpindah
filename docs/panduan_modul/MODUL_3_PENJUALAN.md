# Panduan Lengkap Pengerjaan Modul 3 — Pencatatan Penjualan

**PIC:** Anggota 3  
**Branch resmi (kedua repo):** `modul3-pencatatan-penjualan`  
**Cakupan PRD:** `FR-11` s.d. `FR-15`  
**Peran dalam sistem:** **Pengelola Arus Kas Masuk (Kasir & Balik Modal).** Bergantung pada **Sesi Aktif** Modul 1 (untuk mengunci kasir saat lapak tutup dan membaca `locationId` demi harga khusus) serta membaca **Total Pengeluaran Sesi** dari Modul 2 (untuk menghitung status balik modal / *break-even*).

> **Tujuan dokumen ini:** Memberikan peta kerja lengkap dari awal hingga siap di-merge ke `main` — mencakup perbaikan 4 temuan audit kode yang sudah ada, pembangunan 12 endpoint backend, integrasi Flutter (REST API + SQLite + Sesi Aktif + Break-Even), notifikasi lokal FR-15 & FCM, standar penilaian dosen, sampai kesiapan sesi review.

---

## 1. Batas Folder & Aturan Anti-Conflict

Kerjakan **hanya** di dalam folder milik Anggota 3:

| Repo | Folder Milik Anggota 3 | File Bersama (WAJIB lewat Koordinator) |
|---|---|---|
| **Backend** (`lapakpindah-backend/`) | `src/modules/penjualan/`<br>`database/schema/03_penjualan.sql`<br>`test/penjualan/` | `src/app.js`, `src/shared/`, `package.json`, `docs/api/kontrak-api.md` |
| **Mobile** (`lapakpindah/`) | `lib/modules/penjualan/`<br>`test/penjualan_workflow_test.dart` (+ file test baru Modul 3 di `test/`) | `lib/core/`, `lib/routes/app_routes.dart`, `lib/main.dart`, `pubspec.yaml`, `android/` |

### Permintaan ke Koordinator yang Perlu Anda Ajukan (Jangan Edit Sendiri!)
1. **`lib/routes/app_routes.dart`:** minta Koordinator mendaftarkan 3 Named Routes baru untuk Modul 3:
   - `AppRoutes.saleHistory = '/penjualan/riwayat'` → `SaleHistoryScreen`
   - `AppRoutes.productCatalog = '/penjualan/produk'` → `ProductCatalogScreen`
   - `AppRoutes.productForm = '/penjualan/produk/form'` → `ProductFormScreen(product: args as Product?)` (lewat `onGenerateRoute`)
   Setelah didaftarkan, Anda **wajib** menghapus seluruh 3 `Navigator.push(MaterialPageRoute(...))` di Modul 3.
2. **`lib/core/services/notification_service.dart`:** minta Koordinator menambahkan method `showBreakEvenAchieved({required String sessionId, required String locationName, required int totalSales, required int totalExpense})` untuk **FR-15** (notifikasi lokal saat pertama kali balik modal).
3. **`lib/core/services/fcm_service.dart`:** saat ini `type: 'balik_modal'` otomatis mengarahkan ke **tab Penjualan (`tabIndex: 3`)**. Jika nanti ingin langsung membuka `AppRoutes.saleHistory`, kabari Koordinator setelah named route-nya terdaftar.
4. *(Catatan: paket `http`, `sqflite`, `flutter_local_notifications`, dan `firebase_messaging` **sudah terpasang semua** di `pubspec.yaml`.)*

---

## 2. Audit Kondisi Saat Ini (Sudah Ada vs Wajib Diperbaiki & Dikerjakan)

### A. Kondisi Backend (`lapakpindah-backend/`)
- **Sudah selesai ✅ di `main`:**
  - Tabel `products`, `location_prices`, dan `sales` di `database/schema/03_penjualan.sql` (termasuk `ON DELETE RESTRICT` pada `sales.product_id` dan `UNIQUE (product_id, location_id)` pada `location_prices`).
  - Kerangka `src/modules/penjualan/index.js` dan helper bersama `requireActiveSession(req.userId)` di `src/shared/active-session.js`.
- **Harus dikerjakan ⏳:**
  - Seluruh **12 endpoint** Modul 3 di `kontrak-api.md` §5 (`products`, `location-prices`, `sales`, `sales/break-even`, `sales/break-even/notified`).
  - Test backend di `test/penjualan/`.

### B. Kondisi Mobile (`lapakpindah/lib/modules/penjualan/`)
- **Yang sudah baik (pertahankan!):**
  - Alur layar utama sudah ada: `sale_screen.dart`, `sale_history_screen.dart`, `product_catalog_screen.dart`, `product_form_screen.dart`, `break_even_card.dart`, dan `product_card.dart`.
  - `SaleViewModel` sudah mengimpor `foundation.dart`, menerima repository lewat constructor, dan sudah men-`dispose` `_quantityController` di `SaleScreen`.
- **4 TEMUAN AUDIT WAJIB DIPERBAIKI (Acuan Module 3–4, Praktikum 2, & PPTX Arsitektur Skalabel):**
  1. **Pelanggaran Batas Repository (`lib/modules/penjualan/repositories/product_repository.dart:2`):**
     - `product_repository.dart` mengimpor `sale_repository.dart` dan memanggil `SaleRepository().hasSalesForProduct(id)` di dalam `deleteProduct()`.
     - **Aturan materi kuliah (Arsitektur Skalabel):** *Antar-repository DILARANG saling mengimpor!* Selain itu, `ProductRepository` masih memakai `static final List<Product> _products` (state statis global membuat unit test saling mengotori).
     - **Solusi wajib:** pindahkan pengecekan *"apakah produk punya riwayat penjualan"* ke `SaleViewModel` (menggabungkan `_saleRepository` & `_productRepository` di ViewModel untuk mode lokal; di mode remote cukup serahkan ke backend `DELETE /products/:id` yang mengembalikan **`409`**), dan ubah `_products` menjadi instance field (bukan `static`).
  2. **3 Navigasi `MaterialPageRoute` liar (Module 4 Slide 32):**
     - `sale_screen.dart:78–83` (`SaleHistoryScreen`)
     - `sale_screen.dart:204` (`ProductFormScreen` & `ProductCatalogScreen`)
     - `product_catalog_screen.dart:13–16` (`ProductFormScreen`)
     - **Solusi wajib:** ganti semuanya ke `Navigator.pushNamed(...)` menggunakan konstanta di `AppRoutes` setelah Koordinator mendaftarkannya.
  3. **Kode tidak terformat rapi (Module 3 Slide 19):**
     - `sale_screen.dart:204` dan `product_repository.dart` menumpuk 1 baris > 250 karakter tanpa indentasi standar.
     - **Solusi wajib:** jalankan `dart format lib/modules/penjualan` (HANYA folder Modul 3!).
  4. **Data dummy hardcoded & flag simulasi masih aktif (`sale_view_model.dart:26–33`, `sale_screen.dart:136–146`, `product_catalog_screen.dart:61,67,86`):**
     - `SaleViewModel.demoSessionId`, `demoLocationId`, `demoLocationName`, dan `demoLoading = true` masih tampil langsung di UI (*"Sesi #... · Data sementara"*).
     - `product_catalog_screen.dart` masih memakai warna hardcoded `Color(0xFFFFFAF5)` dan `Color(0xFFE87924)` alih-alih `Theme.of(context)`.
- **Yang belum ada / harus dilengkapi:**
  1. Koneksi **`ApiClient`** (`RemoteProductRepository`, `RemoteLocationPriceRepository`, `RemoteSaleRepository`) + cache **SQLite (`DbHelper`)**.
  2. **Kunci Kasir jika belum ada Sesi Aktif** (membaca `GET /sessions/active` dari Modul 1 — saat ini kasir selalu terbuka dengan sesi dummy).
  3. **Mode Kasir Cepat *Touch-Friendly* (FR-12 & Pembagian Tugas):** sediakan Grid/daftar kartu menu besar yang cukup diketuk (*tap*) untuk mencatat `+1` (serta opsi jumlah/koreksi) sehingga pedagang keliling tidak repot mengetik keyboard saat ramai.
  4. **FR-15 (Notifikasi Lokal Balik Modal):** belum terpasang sama sekali.
  5. **Testing Modul 3:** saat ini **belum ada satu pun file test khusus Modul 3** di folder `test/`!
  6. **FCM (Praktikum 3):** belum diuji 3 kondisi untuk `type: balik_modal`.

---

## 3. Peta Lengkap 5 FR & Aturan Bisnis Kritis

| FR | Fitur | Aturan Bisnis & Edge Case Wajib |
|---|---|---|
| **FR-11** | **CRUD Produk / Katalog Menu** (Nama, harga jual standar, aktif/nonaktif) | - Nama wajib diisi; `sellingPrice` wajib bilangan bulat `> 0`.<br>- **INTEGRITAS DATA (NFR-05):** Produk yang **sudah pernah terjual** di tabel `sales` **DILARANG dihapus permanen** (`DELETE /products/:id` mengembalikan **`409 Conflict`**). Tangkap `409` di UI dan tawarkan opsi **Nonaktifkan (`isActive: false`)** agar histori keuangan lama tetap utuh. |
| **FR-12** | **Pencatatan Penjualan / Kasir Cepat** (+ Riwayat & Hapus Salah Catat) | - **ATURAN KRITIS:** Wajib memeriksa **Sesi Aktif** dari Modul 1 (`GET /sessions/active`). Jika belum ada sesi aktif (`null`), **kunci/nonaktifkan layar Kasir** dan tampilkan banner *"Buka lapak terlebih dahulu di tab Lokasi!"*.<br>- Desain kasir harus *touch-friendly* (NFR-03): ketuk kartu produk untuk mencatat penjualan cepat pada sesi aktif, dengan proteksi anti *double-submit* saat request berjalan.<br>- Sediakan tombol hapus (`DELETE /sales/:id`) di riwayat sesi aktif untuk koreksi salah catat. |
| **FR-13** | **Harga Khusus per Lokasi** | - Produk punya harga standar (`sellingPrice`), namun bisa memiliki harga berbeda di lokasi tertentu (`location_prices`, misal Es Teh Rp 5.000 standar → Rp 8.000 di Pantai).<br>- **ATURAN SERVER:** saat `POST /sales` (`{ productId, quantity }`), **server-lah** yang menentukan `unitPrice` (cek `location_prices` sesuai `location_id` sesi aktif; jika tidak ada pakai `products.selling_price`) lalu menyimpannya sebagai *snapshot* di `sales.unit_price` agar riwayat lama tidak berubah bila harga diubah di kemudian hari. |
| **FR-14** | **Status Selisih Balik Modal (*Break-Even*)** | - Tarik **Total Pengeluaran Sesi Aktif** dari tabel `expenses` Modul 2 (`GET /sales/break-even`).<br>- Hitung `difference = totalSales - totalExpense` dan `isBreakEven = totalSales >= totalExpense` (selama `totalExpense > 0` atau sesuai kontrak `kontrak-api.md`).<br>- Tampilkan real-time di `BreakEvenCard` pada layar Kasir (misal *"Kurang Rp 20.000 untuk balik modal"* atau *"Sudah balik modal! +Rp 14.000"*). |
| **FR-15** | **Notifikasi Lokal Balik Modal** | - Ketika transaksi baru menyebabkan `totalSales` **pertama kali** melampaui/mencapai `totalExpense` pada sesi hari itu (`isBreakEven == true && !notified`):<br>  1. Tembak notifikasi lokal: *"Selamat! Lapakmu hari ini sudah balik modal!"*<br>  2. Panggil `POST /sales/break-even/notified` agar server menandai `sales_sessions.break_even_notified = 1` dan notifikasi **tidak muncul dua kali** di sesi yang sama. |

---

## 4. Tahap 1 — Panduan Backend (`lapakpindah-backend`)

### A. Daftar 12 Endpoint Modul 3 (Acuan `docs/api/kontrak-api.md` §5)

| Status | Method & Endpoint | Body / Query | Response & Status Code |
|---|---|---|---|
| ⏳ | `GET /api/v1/products` | – | `200` `Product[]` milik `req.userId` |
| ⏳ | `POST /api/v1/products` | `{ name, sellingPrice }` | `201` `Product` · `422` validasi |
| ⏳ | `PUT /api/v1/products/:id` | `{ name, sellingPrice, isActive }` | `200` `Product` · `404` / `422` |
| ⏳ | `DELETE /api/v1/products/:id` | – | `204` · **`409`** jika produk sudah pernah terjual (`sales`) |
| ⏳ | `GET /api/v1/location-prices` | `?locationId=` | `200` `LocationPrice[]` |
| ⏳ | `PUT /api/v1/location-prices` | `{ productId, locationId, price }` | `200` `LocationPrice` (upsert tambah/ubah) · `404` / `422` |
| ⏳ | `DELETE /api/v1/location-prices/:id` | – | `204` · `404` |
| ⏳ | `GET /api/v1/sales` | `?sessionId=` (tanpa ini = sesi aktif) | `200` `Sale[]` (termasuk `productName`, `unitPrice`, `total`) |
| ⏳ | `POST /api/v1/sales` | `{ productId, quantity }` | `201` `Sale` · **`409`** tanpa sesi aktif · `404` produk · `422` |
| ⏳ | `DELETE /api/v1/sales/:id` | – | `204` · `404` |
| ⏳ 🔗 | `GET /api/v1/sales/break-even` | – | `200` `BreakEven` sesi aktif (baca `SUM(amount)` dari `expenses` Modul 2!) |
| ⏳ | `POST /api/v1/sales/break-even/notified` | – | `204` (set `sales_sessions.break_even_notified = 1`) |

### B. Detail Logika Kritis Backend
1. **Struktur folder (`src/modules/penjualan/`):** buat 3 subfolder `products/`, `location_prices/`, dan `sales/` (masing-masing `*.validator.js`, `*.repository.js`, `*.controller.js`), lalu daftarkan semuanya di `src/modules/penjualan/index.js`.
   - **Penting:** daftarkan `GET /sales/break-even` dan `POST /sales/break-even/notified` **sebelum** route berparameter `/sales/:id`!
2. **Menentukan `unitPrice` di `POST /sales` (FR-13):**
   ```sql
   SELECT COALESCE(lp.price, p.selling_price) AS unit_price, p.name AS product_name
   FROM products p
   LEFT JOIN location_prices lp
     ON lp.product_id = p.id AND lp.location_id = ?
   WHERE p.id = ? AND p.user_id = ? AND p.is_active = 1
   ```
   Simpan `unit_price` hasil query ini ke kolom `sales.unit_price`.
3. **Menghitung Break-Even di `GET /sales/break-even` (FR-14 — baca Modul 2):**
   - Ambil sesi aktif dengan `requireActiveSession(req.userId)`.
   - `totalSales = SELECT COALESCE(SUM(quantity * unit_price), 0) FROM sales WHERE session_id = ?`
   - `totalExpense = SELECT COALESCE(SUM(amount), 0) FROM expenses WHERE session_id = ?` *(boleh `SELECT` tabel Modul 2, dilarang mengubahnya!)*.
   - Kembalikan `{ sessionId, totalSales, totalExpense, difference: totalSales - totalExpense, isBreakEven: totalSales >= totalExpense && totalSales > 0, notified: Boolean(session.break_even_notified) }`.
4. **Proteksi hapus produk (`DELETE /products/:id` — FR-11):**
   - Cek `SELECT 1 FROM sales WHERE product_id = ? LIMIT 1`; jika ada baris (atau tangkap MySQL `ER_ROW_IS_REFERENCED_2`), lempar `new HttpError(409, 'Produk sudah memiliki riwayat penjualan. Nonaktifkan produk sebagai gantinya.')`.

---

## 5. Tahap 2 — Panduan Integrasi Mobile Flutter (`lapakpindah`)

### A. Perbaiki Arsitektur & Sambungkan ke `ApiClient` + SQLite (`DbHelper`)
Tiru langsung pola **Modul 4 (`lib/modules/evaluasi_lokasi/repositories/`)**:
1. Pisahkan kontrak abstrak + versi lokal + versi remote untuk Modul 3:
   - `ProductRepository` → `LocalProductRepository` (tanpa `static` dan **tanpa mengimpor `sale_repository.dart`**!) & `RemoteProductRepository(ApiClient)`.
   - `LocationPriceRepository` → `LocalLocationPriceRepository` & `RemoteLocationPriceRepository(ApiClient)`.
   - `SaleRepository` → `LocalSaleRepository` & `RemoteSaleRepository(ApiClient)` (mengambil sesi aktif via `GET /sessions/active`, mencatat penjualan via `POST /sales`, memuat `GET /sales/break-even`, dan memanggil `POST /sales/break-even/notified`).
   - Tambahkan cache lokal di tabel `DbTables.products`, `DbTables.locationPrices`, dan `DbTables.sales` melalui **`DbHelper.instance.database`**.
2. Di constructor `SaleViewModel`, pilih otomatis versi remote bila `ApiClient.shared != null` (tanpa mengubah `main.dart`!).
3. **Hapus flag dummy & hardcoded:**
   - Ubah `demoLoading = false` dan hapus ketergantungan UI pada `demoSessionId` / `demoLocationName` saat sesi nyata tersedia.
   - Tampilkan banner ramah + **kunci form/grid kasir** saat `activeSession == null`.

### B. Standar UI, Form, & Kualitas Kode (Wajib Lulus Audit)
1. **Ganti seluruh 3 `MaterialPageRoute`** (`sale_screen.dart:78`, `sale_screen.dart:204`, `product_catalog_screen.dart:13`) menjadi `Navigator.pushNamed(...)` lewat `AppRoutes`.
2. **Gunakan `Theme.of(context).colorScheme` & `.textTheme`** (ganti `Color(0xFFFFFAF5)` & `Color(0xFFE87924)` di `product_catalog_screen.dart` dan warna statis lainnya).
3. **Pastikan `ProductFormScreen` memakai:** `Form` + `GlobalKey<FormState>` + `Validators`, `dispose()` semua `TextEditingController`, `PopScope` untuk konfirmasi keluar saat form *dirty*, `SingleChildScrollView` + `ConstrainedBox(maxWidth: 600)`, dan `if (!mounted) return;` setelah `await`.
4. **4 Status Layar:** sediakan `LoadingView`, `EmptyView`, `ErrorView` (dengan tombol *Coba Lagi*), dan `Success` pada kasir, katalog produk, dan riwayat penjualan.
5. **Layout Kasir *Touch-Friendly*:** sediakan tombol/grid kartu produk cepat (`+1` sekali ketuk) yang responsif memakai `LayoutBuilder` (2 kolom di HP, 3–4 kolom di tablet) selain opsi atur jumlah.
6. Jalankan `dart format lib/modules/penjualan` dan pastikan tidak ada `print()` (gunakan `AppLogger`).

---

## 6. Tahap 3 — Notifikasi Lokal (FR-15) & Push Notification FCM (Praktikum 3)

### A. Notifikasi Lokal Balik Modal (FR-15)
- Minta Koordinator menambahkan ke `lib/core/services/notification_service.dart`:
  - `showBreakEvenAchieved({required String sessionId, required String locationName, required int totalSales, required int totalExpense})` → pesan: *"Selamat! Lapakmu hari ini sudah balik modal!"*
- Di `SaleViewModel.saveSale()` / `quickTapSale()`:
  1. Setelah penjualan tersimpan, refresh data `break-even` (`GET /sales/break-even`).
  2. Jika `breakEven.isBreakEven && !breakEven.notified`:
     - Panggil `NotificationService().showBreakEvenAchieved(...)`.
     - Panggil `POST /sales/break-even/notified` agar tidak berbunyi lagi pada transaksi berikutnya di sesi yang sama.

### B. Push Notification FCM (Modul Praktikum 3)
Fondasi FCM **sudah aktif di `main`**. Tarik `main` lalu uji kontrak payload Modul 3 di HP Android sungguhan:

- **Kontrak `Custom data` Firebase Console untuk Modul 3:**
  - `type` = `balik_modal`
  - `sessionId` = `2`
  - **Hasil yang diharapkan:** otomatis membuka **Tab Penjualan (`tabIndex: 3`)**.
- **Wajib diuji pada 3 kondisi di HP Android** (pakai **FID** dari kartu *Status Perangkat FCM* di Beranda, login dengan *"Ingat akun ini di perangkat ini"*):
  1. **Foreground:** SnackBar + tombol **Lihat** → pindah ke Tab Penjualan.
  2. **Background:** terminal mencetak `Pesan background diterima`, ketuk notifikasi di tray → pindah ke Tab Penjualan.
  3. **Terminated:** tutup app dari *Recents* (bukan *Force Stop*) → ketuk notifikasi → app terbuka & otomatis masuk ke Tab Penjualan.

---

## 7. Tahap 4 — Testing, Checklist Merge ke `main`, & Persiapan Review Dosen

### A. Test Wajib yang Harus Ditulis (Modul 3 Belum Punya File Test Sendiri!)
1. **Backend (`lapakpindah-backend/test/penjualan/`):**
   - Validator `products`, `location-prices`, dan `sales` (`422` untuk harga ≤ 0 atau qty ≤ 0).
   - Verifikasi harga khusus lokasi (`FR-13`), proteksi hapus produk yang pernah terjual (`409`), dan kalkulasi `break-even` (`FR-14`).
2. **Mobile (`lapakpindah/test/`):**
   - **Unit test `RemoteSaleRepository` & `RemoteProductRepository`** memakai `MockClient` (`test/penjualan_remote_test.dart` — tiru `test/evaluasi_lokasi_remote_test.dart`): uji sukses 200/201, `409` tanpa sesi aktif / hapus produk, dan `422` validasi.
   - **Unit test `SaleViewModel`** memakai Fake Repository: cek harga khusus lokasi vs standar, kunci kasir saat sesi null, hitung selisih balik modal, dan notifikasi FR-15 hanya terpicu sekali.
   - **Widget test (`test/penjualan_workflow_test.dart`):** uji tampilan kasir terkunci saat sesi kosong, mencatat penjualan sukses + update `BreakEvenCard`, CRUD katalog produk, dan tampilnya SnackBar/error.

### B. Perintah Verifikasi Sebelum Pull Request
```bash
# 1. Di lapakpindah-backend/
git fetch origin && git merge origin/main
npm run db:fresh
npm test                                    # WAJIB 100% lulus

# 2. Di lapakpindah/
git fetch origin && git merge origin/main
flutter pub get
dart format lib/modules/penjualan test/penjualan_workflow_test.dart
flutter analyze                             # WAJIB: No issues found!
flutter test                                # WAJIB: 100% lulus

# 3. Uji langsung di HP Android melawan server VPS:
flutter run --dart-define=API_BASE_URL=https://lapakpindah.43-157-229-215.sslip.io/api/v1
```
*(Gunakan `git add lib/modules/penjualan test/...` — **jangan** `git add .` dan **jangan** `dart format .`!)*

### C. Checklist Siap Merge ke `main` (DoD Modul 3)
- [ ] Semua 12 endpoint Modul 3 di `kontrak-api.md` berstatus ✅ dan lulus `npm test`.
- [ ] FR-11 (CRUD + blokir `409` hapus produk terjual), FR-12 (kasir cepat + kunci jika sesi kosong), FR-13 (harga khusus lokasi ditentukan server), FR-14 (balik modal real-time baca Modul 2), dan FR-15 (notifikasi lokal 1x/sesi) berjalan nyata dengan MySQL/API + SQLite cache (tanpa Firebase DB).
- [ ] Seluruh 4 temuan audit sudah beres: **0 impor antar-repository** (hapus impor `sale_repository.dart` di `product_repository.dart`), **0 `MaterialPageRoute` liar** (`AppRoutes`), sudah `dart format`, warna `Theme.of(context)`, 0 data dummy hardcoded di UI, 0 `print()`.
- [ ] Sudah ada file unit test & widget test khusus Modul 3 dan semuanya lulus 100%.
- [ ] Sudah dites di HP Android: transaksi kasir + harga khusus + balik modal + notifikasi lokal FR-15 + FCM `balik_modal` (Foreground, Background, Terminated).
- [ ] `flutter analyze` = 0 issues, `flutter test` = 100% lulus, `npm test` = 100% lulus, dan hanya file milik Anggota 3 yang berubah di PR.

### D. Kesiapan Review Dosen: *5-Question Principle* & *AI Usage Log*
Siapkan jawaban lugas untuk 5 pertanyaan wajib review dosen (Aturan Project #6):
1. **What does this code do?** — *"Modul 3 mengelola katalog produk, harga khusus per lokasi, pencatatan transaksi kasir pada sesi aktif, serta memantau status balik modal terhadap pengeluaran sesi."*
2. **Why this approach?** — *"Penentuan `unitPrice` (harga khusus vs standar) dilakukan di server dan disimpan sebagai snapshot di tabel `sales` agar perubahan harga di masa depan tidak merusak laporan laba historis. Produk yang sudah terjual dinonaktifkan (`is_active = false`) bukan dihapus permanen untuk menjaga integritas foreign key (`ON DELETE RESTRICT`)."*
3. **How does it work?** — *"Jelaskan pemisahan `ProductRepository`, `LocationPriceRepository`, dan `SaleRepository` yang digabungkan di `SaleViewModel` (tanpa antar-repository saling impor), serta cara `GET /sales/break-even` membaca agregat `expenses` Modul 2."*
4. **What are the risks?** — *"Mencatat penjualan saat lapak belum dibuka (`409`), menghapus produk yang sudah laku (`409`), double-submit saat kasir ramai, atau notifikasi balik modal muncul berulang — semuanya ditangani oleh validasi sesi aktif, status `isSaving`, dan flag `break_even_notified`."*
5. **How to test?** — *"Test validator & kalkulasi backend (`npm test`), `MockClient` + Fake Repository + widget test kasir (`flutter test`), serta uji langsung di HP Android melawan VPS termasuk notifikasi FR-15 dan FCM 3 kondisi."*

**Format AI Usage Log (wajib dicatat setiap memakai AI untuk laporan akhir):**
```markdown
| No | Tujuan | Prompt Ringkas | Ringkasan Output AI | Perubahan yang Dilakukan Sendiri | Cara Verifikasi |
|---|---|---|---|---|---|
| 1 | ... | ... | ... | ... | `flutter test` / tes di HP |
```
