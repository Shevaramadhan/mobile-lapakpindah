# Panduan Arsitektur & Standar Kode LapakPindah

Dokumen ini merangkum prinsip, pola, dan aturan pengembangan dari 10 materi perkuliahan Pemrograman Mobile sebagai acuan bersama Kelompok 8 saat mengembangkan **LapakPindah**.

Dokumen terkait:
- [Panduan Backend & Integrasi Kelompok](PANDUAN_BACKEND_KELOMPOK.md): pembagian folder, alur Git 2 repo, dan cara menyambungkan Flutter ke server Express/MySQL.
- [Kontrak API](../../lapakpindah-backend/docs/api/kontrak-api.md): daftar endpoint, status code, dan format JSON.

---

## 1. Arsitektur MVVM & Lapisan Aplikasi

Acuan: *Arsitektur Aplikasi Flutter* & *Arsitektur Skalabel Flutter* (panduan resmi Flutter / Compass architecture).

### Tiga Pilar Utama
1. **Separation of Concerns:** pisahkan logika UI dari logika bisnis dan akses data, lalu kelompokkan per modul/fitur.
2. **Single Source of Truth (SSOT):** setiap jenis data punya satu sumber kebenaran, yaitu **Repository**. Jangan menduplikasi state data yang sama di banyak ViewModel.
3. **Unidirectional Data Flow:** `State` mengalir satu arah dari Data Layer → ViewModel → View (`UI = f(state)`); event pengguna (tap, submit) mengalir ke arah sebaliknya.

### Tanggung Jawab Setiap Komponen

| Komponen | Lokasi di LapakPindah | Tanggung Jawab | Aturan Batas |
|---|---|---|---|
| **View** | `lib/modules/<modul>/views/` | Merender UI deklaratif, meneruskan event pengguna ke ViewModel, animasi, layout, routing sederhana. | **Dilarang** berisi logika bisnis, query SQL, `http`, atau `SharedPreferences`. |
| **ViewModel** | `lib/modules/<modul>/view_models/` | `ChangeNotifier`: mengubah domain model menjadi UI state (`ViewStatus`), validasi form, menyediakan method/command aksi. | Hanya impor `foundation.dart` (bukan `material.dart`), berkomunikasi dengan Repository. |
| **Repository** | `lib/modules/<modul>/repositories/` | **SSOT** untuk satu jenis data: ubah JSON/Map menjadi Domain Model, caching (SQLite/memori), error handling, retry. | **Antar-repository tidak boleh saling mengenal.** Gabungkan data lintas repository di ViewModel atau *Use-case*. |
| **Service** | `lib/core/network/`, `lib/core/services/`, `lib/core/database/` | Kelas *stateless* pembungkus sumber eksternal: REST API (`ApiClient`), GPS (`LocationService`), Notifikasi (`NotificationService`), SQLite (`DbHelper`). | Tidak tahu tentang View/ViewModel; tidak menyimpan UI state. |
| **Domain Use-case** *(opsional)* | `lib/modules/<modul>/use_cases/` | Membungkus logika bisnis kompleks yang menggabungkan beberapa repository atau dipakai ulang banyak ViewModel. | Tambahkan **hanya saat dibutuhkan** (mis. kalkulasi evaluasi lintas modul jika mulai berulang). |

### Dependency Injection (DI)
- Selalu suntikkan dependensi melalui **constructor** (contoh: `LocationViewModel({required LocationRepository repository})`), agar mudah diganti dengan *Fake/Mock* saat unit testing.
- Daftarkan repository bersama dan ViewModel di `MultiProvider` pada `lib/main.dart` (atau route/screen terkait) agar instance SSOT tidak terbuat ganda.

---

## 2. Pemrograman Asinkron & REST API Data Pipeline

Acuan: *Mastering Flutter Async* & *Building the Flutter Data Pipeline*.

- **Pilih model asinkron yang tepat:**
  - `Future` (`async` / `await`) untuk operasi satu kali: panggilan REST API (`ApiClient`), baca/tulis SQLite (`DbHelper`), ambil posisi GPS sekali (`getCurrentLocation`).
  - `Stream` (`async*` / `yield` / `StreamBuilder`) untuk aliran data berkelanjutan: pelacakan GPS real-time, timer, atau event berkala.
- **Anti-pola yang dilarang:** jangan pernah memanggil `Future` (mis. `fetchData()`) langsung di dalam `Widget.build()`, karena setiap rebuild akan memicu request berulang (*infinite loop*). Jalankan di `initState()` atau method `load()` pada ViewModel.
- **Pola `try-catch-finally` wajib di ViewModel:**
  ```dart
  _status = ViewStatus.loading;
  notifyListeners();
  try {
    _items = await _repository.fetchAll();
    _status = ViewStatus.success;
  } on ApiException catch (e) {
    _errorMessage = e.message;
    _status = ViewStatus.error;
  } finally {
    // Pastikan indikator loading selalu berhenti walau terjadi error
    notifyListeners();
  }
  ```
- **REST API selalu lewat `ApiClient`:** `lib/core/network/api_client.dart` sudah menggunakan `http.Client` persisten, timeout 15 detik, header JWT otomatis, dan mengubah error HTTP menjadi `ApiException`. Jangan memanggil `http.get/post` langsung dari View atau ViewModel.
- **Serialisasi Model:** gunakan `factory Model.fromMap(Map<String, dynamic> map)` / `fromJson` dan `Map<String, dynamic> toMap()` di kelas Model (pisahkan dari kode SQL/UI).

---

## 3. Penyimpanan Lokal: `shared_preferences` vs SQLite (`sqflite`)

Acuan: *Local Storage* & *Flutter SQLite Architecture*.

### Matriks Pilihan Penyimpanan

| Kebutuhan | Alat yang Dipakai | Aturan Penting |
|---|---|---|
| Preferensi ringan (`bool`, `int`, `String`), status remember-me, flag onboarding | `shared_preferences` | Pakai konstanta nama key (`const`), selalu beri nilai fallback `??`, jangan panggil di dalam `build()`, jangan simpan JSON besar. |
| Data sensitif di build produksi (password, token finansial) | `flutter_secure_storage` | Jangan menyimpan password mentah di `shared_preferences`. *(Catatan: `api_token` saat ini disimpan di `SharedPreferences` untuk tahap pengembangan; pahami risikonya dan gunakan secure storage untuk rilis produksi).* |
| Data relasional terstruktur & cache offline (lokasi, sesi, pengeluaran, produk, penjualan, target) | **SQLite (`sqflite` + `path_provider`)** via `DbHelper` | Wajib pakai **Singleton `DbHelper.instance`** agar hanya ada 1 koneksi terbuka (mencegah *database lock*). |
| Bukti foto nota (Modul 2) & file laporan PDF (Modul 4) | File Storage (`path_provider`) | Simpan file fisiknya di direktori aplikasi, simpan **path/URL-nya** di SQLite/MySQL. |

### Menggunakan `DbHelper` (`lib/core/database/db_helper.dart`)
Fondasi SQLite sudah disiapkan oleh Koordinator dengan pola 4 lapis:
1. **Singleton Engine:** `DbHelper.instance.database` memakai `PRAGMA foreign_keys = ON` dan `path_provider` (`getApplicationDocumentsDirectory()`).
2. **Schema seragam dengan MySQL backend:** seluruh 10 tabel (`users`, `locations`, `sales_sessions`, `location_fixed_costs`, `expenses`, `expense_limits`, `products`, `location_prices`, `sales`, `profit_targets`) ada di `lib/core/database/db_schema.dart`, termasuk aturan *1 sesi aktif per pengguna* lewat partial unique index SQLite.
3. **Konvensi tipe data:**
   - Uang disimpan sebagai `INTEGER` Rupiah (tanpa pecahan desimal).
   - Waktu disimpan sebagai teks ISO 8601 UTC (`dateTime.toUtc().toIso8601String()`).
   - Boolean disimpan sebagai `INTEGER` (`0` / `1`).

---

## 4. Peta & GPS (`flutter_map` + `geolocator`)

Acuan: *Flutter Maps and GPS* & *Integrasi Google Maps Flutter*.

- **Pilihan peta LapakPindah:** kita memakai **`flutter_map` (OpenStreetMap) + `latlong2` + `geolocator`** (bukan `google_maps_flutter`), sesuai matriks rekomendasi kuliah untuk aplikasi skala menengah: gratis, tanpa API key/billing Cloud, lebih ringan, dan marker dapat berupa widget Flutter apa saja.
- **Alur perizinan GPS wajib** (sudah dibungkus di `lib/core/services/location_service.dart`):
  1. Cek `isLocationServiceEnabled()` → jika mati, beri tahu pengguna untuk menyalakan GPS (sediakan tombol buka pengaturan lokasi).
  2. Cek `checkPermission()` → jika `denied`, panggil `requestPermission()`.
  3. Jika `deniedForever` → berhenti dan arahkan pengguna ke Pengaturan Aplikasi (`openAppSettings()`).
  4. Jika diizinkan → panggil `getCurrentPosition()` sambil menampilkan indikator loading di UI agar layar tidak terlihat membeku.
- **Manajemen memori:**
  - `MapController` wajib diinisialisasi di `initState()` dan di-`dispose()` saat widget ditutup (sudah diterapkan di `lib/core/widgets/location_map.dart`).
  - Jika memakai `StreamSubscription` lokasi real-time, **wajib** di-`cancel()` di `dispose()`.

---

## 5. Kualitas, Testing, Debugging, & CI

Acuan: *Testing dan Debugging Aplikasi Flutter* & *Flutter Quality Blueprint*.

### Piramida Testing
1. **Unit Test (Fondasi — terbanyak & tercepat):** uji validasi, formatter, repository (`MockClient` / SQLite in-memory), service (`LocationService`), dan **ViewModel dengan Fake Repository** tanpa merender widget atau memanggil server sungguhan.
2. **Widget Test (Lapis tengah):** uji tampilan & interaksi (`tester.pumpWidget`, `tester.tap`, `tester.enterText`, `tester.pumpAndSettle`, `find.byKey`, `findsOneWidget`) untuk memastikan state loading, validasi, sukses, dan error tampil benar.
3. **Integration Test (Puncak — secukupnya):** uji alur pengguna end-to-end utama.

### Debugging, Logging, & Layout Safety
- **Logging:** gunakan `AppLogger` di `lib/core/utils/app_logger.dart` (`developer.log` yang dibungkus `if (kDebugMode)`). Hindari `print()` tersebar agar log debug tidak bocor ke build rilis.
- **Layout constraints (*Unbounded Height/Width*):** jika menempatkan `ListView` di dalam `Column`, **wajib** bungkus dengan `Expanded` atau `Flexible` agar tidak memicu error *RenderBox was not laid out*.
- **Inspeksi visual & performa:** gunakan *Flutter DevTools* (Inspector, Network View, Performance View), `debugPaintSizeEnabled = true` saat mencari bug layout, dan selalu ukur performa (`Timeline`, `showPerformanceOverlay`) pada **profile mode** (`flutter run --profile`), bukan debug mode.
- **CI Otomatis:** kedua repository menjalankan **GitHub Actions** di setiap push & Pull Request ke `main`:
  - `mobile-lapakpindah`: `flutter analyze` + `flutter test --coverage`
  - `backend-lapakpindah`: syntax check + `npm test`

---

## 6. Checklist Standar Kode Sebelum Pull Request

- [ ] View tidak mengandung logika bisnis, SQL, `http`, atau panggilan `Future` langsung di dalam `build()`.
- [ ] ViewModel mengembalikan status error & menghentikan loading di blok `try-catch-finally`.
- [ ] Antar-repository tidak saling mengimpor; dependensi disuntikkan lewat constructor.
- [ ] Tidak ada `print()` baru (pakai `AppLogger` jika butuh log debug).
- [ ] Minimal ada unit test untuk logika/ViewModel baru (termasuk skenario error) dan widget test untuk alur UI utama.
- [ ] `flutter analyze` menghasilkan `No issues found!` dan `flutter test` lulus 100%.
