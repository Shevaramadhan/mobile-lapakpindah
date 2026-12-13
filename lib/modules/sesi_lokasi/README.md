# Modul 1 — Lokasi & Sesi Jualan

**Penanggung jawab:** Anggota 1 (Ihsan Auliya Habiburrohim)
**Acuan:** PRD v2 (`Materi/PRD_Mobile_Programming_Kelompok_8_Kelas_B_Revisi.docx`) dan desain Figma layar `M1 · …`

## Tujuan
Menjawab pertanyaan *"di mana dan kapan pedagang berjualan"*. Modul ini menyimpan daftar **lokasi** jualan
dan mencatat setiap **sesi jualan** (satu kali berjualan dari lapak dibuka sampai ditutup).
Penjualan (Modul 3) dan pengeluaran (Modul 2) selalu menempel ke sebuah sesi.

## Functional Requirements
| FR | Ringkasan |
|---|---|
| **FR-01** (CRUD) | Tambah, lihat, ubah, hapus lokasi (nama tempat & catatan). Lokasi yang sudah punya sesi **tidak dapat dihapus**. |
| **FR-02** (Device GPS) | Menandai koordinat lokasi dengan GPS perangkat; koordinat tersimpan pada data lokasi. |
| **FR-03** | Buka sesi (isi rencana jam tutup) lalu tutup sesi. Tanggal, jam buka, jam tutup tercatat otomatis dan bisa dikoreksi manual. **Hanya boleh ada satu sesi aktif.** |
| **FR-04** | Menampilkan rute dari posisi pengguna ke lokasi lapak langsung di peta aplikasi (tanpa Google Maps). |
| **FR-05** (Notifikasi) | Notifikasi lokal pada rencana jam tutup jika sesi belum ditutup. |

Halaman pendukung (In Scope PRD): **riwayat sesi** dengan filter tanggal dan lokasi.

## Data (Model)
| Entitas | Atribut |
|---|---|
| `Location` | id, name, note, latitude, longitude |
| `SalesSession` | id, location_id, date, open_time, planned_close_time, close_time, status (aktif/selesai) |

## Struktur file (MVVM)
```
sesi_lokasi/
 ┣ models/
 ┃ ┣ location.dart
 ┃ ┗ sales_session.dart             (FR-03)
 ┣ repositories/
 ┃ ┣ location_repository.dart       (versi lokal + LocationRepository.auto)
 ┃ ┣ remote_location_repository.dart (versi server, REST API)
 ┃ ┣ sqlite_location_cache.dart     (salinan lokasi di SQLite, offline)
 ┃ ┣ session_repository.dart        (dipakai bersama semua modul; versi lokal + .auto)
 ┃ ┣ remote_session_repository.dart (versi server sesi, REST API)
 ┃ ┗ sqlite_session_cache.dart      (salinan sesi di SQLite, offline)
 ┣ services/
 ┃ ┣ route_service.dart             (FR-04 rute jalan OSRM + garis lurus cadangan)
 ┃ ┗ session_reminder_service.dart  (FR-05 pengingat jam tutup)
 ┣ view_models/
 ┃ ┣ location_view_model.dart
 ┃ ┣ session_view_model.dart
 ┃ ┗ trip_view_model.dart           (FR-04 perjalanan ke lokasi: GPS, rute, sudah tiba)
 ┗ views/
   ┣ location_list_screen.dart      (Figma M1·1, 1a, 1b)
   ┣ location_form_screen.dart      (M1·2 — tambah)
   ┣ location_detail_screen.dart    (M1·3, 3b)
   ┣ session_history_screen.dart    (M1·6)
   ┣ session_format.dart            (format jam/tanggal/durasi)
   ┗ widgets/
     ┣ location_card.dart
     ┣ coordinate_section.dart
     ┣ active_session_banner.dart   (banner "Sesi aktif" / "Belum ada sesi")
     ┣ open_session_sheet.dart      (M1·4 Buka lapak)
     ┣ session_times_sheet.dart     (M1·5 Tutup lapak + koreksi jam)
     ┣ session_tile.dart            (kartu Riwayat Sesi)
     ┣ time_field.dart
     ┗ trip_route_panel.dart        (FR-04 tombol/status Rute, dipakai juga Beranda)
```

## Hubungan dengan modul lain
`SessionRepository` dibuat **satu kali** di `lib/main.dart` lalu dipakai bersama, sama seperti
`LocationRepository`. Modul lain membaca sesi lewat repository (aturan MVVM no. 3).

| Pemakai | Status |
|---|---|
| Beranda | **Sudah**: kartu sesi, total pengeluaran, tombol "Tutup lapak" memakai lembar Tutup Lapak Modul 1. Total penjualan menunggu Modul 3 memakai id `String` |
| Modul 2 | Biaya tetap lokasi dipicu Modul 1 saat buka lapak (`applyLocationFixedCostsToSession`, FR-08); sesi aktif masih data contoh Modul 2 |
| Modul 3 | Belum: masih `demoSessionId` (`int`) |
| Modul 4 | Belum: masih sesi contoh sendiri |

Panduan penyambungan untuk Modul 2–4: `docs/progress/INTEGRASI_SESI_MODUL1.md`.

Tab Beranda & Lokasi memuat ulang data saat dibuka lagi (`isActive`). Saat `flutter run` (LAPAK_DEMO)
ada sesi contoh di CFD Jam Gadang; `--dart-define=LAPAK_DEMO=false` untuk mulai kosong.

## Buka & tutup sesi jualan (FR-03)
| Tahap | Yang terjadi | Kode |
|---|---|---|
| **Event** | Ketuk kartu lokasi → Detail → "Buka lapak di sini" → lembar Buka Lapak | `LocationListScreen._openDetail()`, `showOpenSessionSheet()` |
| **State** | Jam buka otomatis; rencana jam tutup diketik dalam format 24 jam (`pickTime24h` → `showTimePicker` mode ketik); `isSaving` saat menyimpan | `_OpenSessionSheetState`, `SessionViewModel.openSession()` |
| **Validation** | Lokasi wajib sudah punya koordinat (aturan kelompok; jika belum, tombol "Mulai jualan" terkunci dan ada tombol "Tandai koordinat" ke form Ubah Lokasi, dicek lagi di `SessionViewModel.openSession()`); hanya satu sesi aktif; rencana/jam tutup harus setelah jam buka; jam tutup tidak boleh di masa depan | `SessionRepository.open()/close()/correctTimes()` |
| **Feedback** | Gagal → `ErrorBanner` di lembar; berhasil → SnackBar, banner "Sesi aktif", chip "Sedang buka" | `ActiveSessionBanner`, `LocationCard` |
| **Result** | Lembar ditutup dengan `Navigator.pop(context, sesi)`; tutup lapak lewat banner/Detail/Beranda; koreksi jam lewat pensil di Riwayat Sesi. Detail Lokasi menampilkan riwayat sesi lokasi itu saja; Riwayat Sesi (tab Lokasi) berisi semua lokasi dengan filter rentang tanggal (kalender berbahasa Indonesia, `pickDateRange`) dan filter lokasi | `showCloseSessionSheet()`, `showEditSessionSheet()` |

Test otomatis: `test/session_workflow_test.dart`.

## Notifikasi pengingat jam tutup (FR-05)
| Tahap | Yang terjadi | Kode |
|---|---|---|
| **Event** | Buka lapak berhasil / tutup lapak berhasil (dari Detail, banner, Beranda, atau Riwayat) | `SessionViewModel.openSession()` / `closeSession()` |
| **Proses** | Buka → notifikasi lokal dijadwalkan tepat pada rencana jam tutup: *"Waktunya tutup lapak! Jangan lupa akhiri sesi jualanmu di [lokasi]."* Tutup → jadwal sesi itu dibatalkan, jadi tidak berbunyi setelah lapak tutup | `services/session_reminder_service.dart` → `NotificationService.scheduleSessionCloseReminder()` / `cancelSessionCloseReminder()` (core) |
| **Validation** | Pengingat hanya dijadwalkan/dibatalkan setelah sesi benar-benar tersimpan; jam tutup yang sudah lewat dilewati oleh core | `SessionViewModel._runReminder()` |
| **Feedback** | Notifikasi muncul tanpa internet (NFR-04). Kalau penjadwalan gagal (mis. izin notifikasi ditolak), sesi tetap tersimpan dan kegagalan hanya dicatat di log | `AppLogger.error(tag: 'sesi')` |

`SessionReminderService` dipisah dari ViewModel (pola sama dengan pengingat mingguan Modul 4),
jadi di test bisa diganti versi palsu. Mengetuk notifikasi belum membuka layar tertentu
(`_onNotificationTap` di core masih TODO). Test: `test/session_reminder_test.dart`.

## Ubah & hapus lokasi (FR-01)
| Tahap | Yang terjadi | Kode |
|---|---|---|
| **Event** | Detail Lokasi → ikon pensil (Ubah) / tempat sampah (Hapus) di AppBar | `LocationDetailScreen._edit()` / `_delete()` |
| **Ubah** | Form yang sama dibuka lewat `AppRoutes.locationForm` + `arguments: lokasi` (tanpa route baru); isian & koordinat lama terisi; judul "Ubah Lokasi", tombol "Simpan perubahan". Nama sendiri boleh dipakai lagi, nama lokasi lain ditolak. Id tetap sama → sesi lama tetap menempel | `LocationFormScreen` (`didChangeDependencies`), `LocationViewModel.updateLocation()`, `LocationRepository.update()` |
| **Hapus** | Cek dulu `SessionViewModel.hasSessionsAt()` (langsung dari repository). Punya sesi → dialog "Lokasi tidak dapat dihapus" (NFR-05). Belum → dialog konfirmasi → hapus → kembali ke Daftar + SnackBar | `LocationViewModel.deleteLocation()`, `LocationRepository.delete()` |
| **Result** | Detail membaca data terbaru dari `LocationViewModel.findById()`, jadi nama/peta langsung berubah setelah diubah | `location_detail_screen.dart` |

Repository lokasi tidak mengenal sesi (aturan MVVM), jadi aturan "lokasi bersesi tidak boleh
dihapus" digabung di layar/ViewModel. Nanti di SQLite/MySQL dijaga juga oleh foreign key (`409`).
Test: `test/location_edit_delete_test.dart`.

## Lokasi di server + cache SQLite (dual-mode)
| Mode | Kapan | Data lokasi |
|---|---|---|
| **Lokal** | `flutter run` / `flutter test` biasa | Di memori (`LocationRepository`), berisi data contoh `LAPAK_DEMO` |
| **Server** | `flutter run --dart-define=API_BASE_URL=https://lapakpindah.43-157-229-215.sslip.io/api/v1` | MySQL lewat REST API (`RemoteLocationRepository`) + salinan di SQLite (`SqliteLocationCache`) |

`main.dart` memakai `LocationRepository.auto(...)`, yang memilih mode server jika `ApiClient.shared`
ada (pola sama dengan `ProfitTargetRepository.auto()` Modul 4). ViewModel dan layar tidak berubah.

| Hal | Cara kerja |
|---|---|
| **Endpoint** | `GET /locations`, `POST /locations`, `PUT /locations/:id` (semua kolom dikirim, karena PUT mengganti seluruh isi), `DELETE /locations/:id` |
| **Error** | Semua `ApiException` diubah jadi `LocationException`; `422` → pesan kolom pertama; `409` saat hapus → `LocationInUseException` → pesan "tidak dapat dihapus karena sudah punya riwayat sesi" |
| **Offline** | Setiap baca berhasil, daftar disalin ke tabel SQLite `locations`. Jika internet putus, daftar dibaca dari salinan itu. Tambah/ubah/hapus tetap butuh internet |
| **Aman untuk modul lain** | Baris cache diperbarui satu per satu (update/insert), tidak dihapus semua, karena biaya tetap, harga lokasi, dan target laba di SQLite memakai `ON DELETE CASCADE` ke `locations` |
| **Nama ganda** | Dicek di aplikasi (`checkRules`) sebelum request dikirim; server belum mengecek nama ganda |

Test: `test/location_remote_test.dart` (server palsu `MockClient` + SQLite di memori).

## Sesi jualan di server + cache SQLite (dual-mode)
`main.dart` memakai `SessionRepository.auto(...)`, cara memilih modenya sama dengan lokasi. Di mode
server, sesi contoh (`session-cfd-01`) tidak dipakai. Beranda, Pengeluaran, dan Evaluasi tetap
memakai objek `SessionRepository` yang sama, jadi tidak ada yang perlu diubah di modul mereka.

| Hal | Cara kerja |
|---|---|
| **Endpoint** | `GET /sessions`, `GET /sessions/active`, `POST /sessions` (buka), `POST /sessions/:id/close` (tutup; `openedAt` ikut dikirim jika jam buka dikoreksi), `PUT /sessions/:id` (koreksi jam dari Riwayat) |
| **Aturan** | Dicek server: satu sesi aktif (`409`), lokasi wajib punya koordinat (`422`), urutan jam & jam tidak di masa depan (`422`, toleransi 2 menit). Pesan server langsung tampil di lembar |
| **Jam** | Dikirim sebagai teks ISO UTC (`toUtc().toIso8601String()`), dibaca kembali ke jam lokal HP |
| **Biaya tetap (FR-08)** | Di mode server dicatat oleh backend saat `POST /sessions`, jadi `SessionViewModel` tidak mencatatnya lagi (tidak dobel) |
| **Tutup lapak** | Koreksi jam buka + penutupan dikirim dalam satu request `close(id, jamTutup, openTime: ...)`, jadi tidak ada keadaan "jam buka sudah berubah tapi lapak belum tutup" |
| **Offline** | Riwayat & sesi aktif disalin ke tabel `sales_sessions`; saat internet putus dibaca dari situ. Buka/tutup/koreksi tetap butuh internet |
| **Aman untuk modul lain** | Baris sesi tidak pernah dihapus (pengeluaran & penjualan di SQLite memakai `ON DELETE CASCADE`), kolom `limit_notified`/`break_even_notified` tidak ditimpa, dan sesi aktif usang dari cache Modul 2 ditandai selesai agar tetap hanya satu yang aktif |
| **Perangkat lain** | `fetchActive()` membandingkan sesi aktif server dengan salinan di memori; jika beda (misal ditutup dari HP lain), daftar dimuat ulang |

Test: `test/session_remote_test.dart` (server palsu dengan aturan yang sama seperti backend).

## Rute ke lokasi di peta aplikasi (FR-04)
Hanya ada **satu perjalanan** di seluruh aplikasi (`TripViewModel`, didaftarkan di `main.dart`).
Detail Lokasi, Daftar Lokasi, dan Beranda membaca perjalanan yang sama.

```
[Tidak ada perjalanan] --"Rute ke lokasi"--> [Menghitung rute…]
   izin lokasi + posisi sekarang + rute OSRM (gagal → garis lurus putus-putus)
   ├─ izin ditolak / GPS mati → kembali + SnackBar (tombol Pengaturan / Coba lagi)
   └─ sudah ≤ 60 m dari lapak → langsung [Sudah tiba]
[Menuju lokasi]  titik biru ikut GPS (tiap 10 m); rute dihitung ulang jika ≥ 50 m DAN ≥ 30 detik
   └─ jarak ≤ 60 m (lingkaran lapak di peta) → [Sudah tiba]: GPS berhenti, garis rute hilang
[Sudah tiba] --"Buka lapak di sini"--> lapak buka, perjalanan selesai
             --"Selesai"/"Hentikan rute"--> [Tidak ada perjalanan]
```

| Tahap | Yang terjadi | Kode |
|---|---|---|
| **Event** | Detail Lokasi → **Rute ke lokasi** / **Hentikan rute** / **Selesai**; Beranda → **Lihat lokasi** / **Buka lapak** (ke Detail Lokasi) / **Hentikan rute** / **Selesai** | `TripRoutePanel`, `TripCard` (Beranda) |
| **Validation** | Rute nonaktif jika lokasi belum punya koordinat, atau **selama lapak masih buka** ("Tutup lapak di … dulu."); disembunyikan di lokasi yang lapaknya sedang buka. Masih ada perjalanan ke lokasi lain → dialog **Ganti rute?** (Batal / Ganti) | `TripRoutePanel`, `startTripWithFeedback()`, `TripViewModel.start()` |
| **Proses** | GPS lewat `LocationService` (izin diminta saat tombol ditekan). Rute: `GET router.project-osrm.org/route/v1/driving/{lng,lat};{lng,lat}` (gratis, tanpa API key, data OpenStreetMap). Gagal/lambat (8 detik)/offline → garis lurus yang jaraknya dihitung di HP | `services/route_service.dart`, `view_models/trip_view_model.dart` |
| **Feedback** | Peta: titik biru + garis rute + pin lapak, otomatis memuat semuanya. Teks "3,2 km · ± 9 menit" / "Jarak garis lurus …". Chip **Menuju ke sini** di kartu lokasi tujuan. Beranda: kartu perjalanan menggantikan "Belum ada sesi jualan" | `LocationMap`, `TripSummaryRow`, `LocationCard`, `TripCard` |

Aturan otomatis: lapak dibuka (dari mana pun) → perjalanan selesai; lokasi tujuan dihapus → selesai;
koordinat tujuan diubah → rute dihitung ulang; keluar akun → selesai; aplikasi di latar belakang →
GPS berhenti lalu lanjut saat dibuka lagi. Server umum OSRM hanya punya rute **mobil**, jadi waktu
tempuh adalah perkiraan. Navigasi suara/belokan sengaja tidak dibuat.
Test: `test/trip_test.dart` (OSRM & GPS palsu, alur perjalanan), `test/location_maps_test.dart` (tampilan).

## Ambil koordinat GPS (FR-02)
| Tahap | Yang terjadi | Kode |
|---|---|---|
| **Event** | Form Tambah Lokasi → tombol **"Ambil lokasi saat ini"** | `LocationFormScreen._takeLocation()` |
| **State** | `isLocating` = true → tombol berputar & nonaktif (tidak bisa diketuk dua kali), tombol Simpan ikut menunggu; berhasil → `pickedCoordinates` terisi | `LocationViewModel.takeCurrentLocation()` |
| **Validation** | Izin GPS mengikuti flowchart kuliah (GPS aktif? → izin? → ditolak permanen?) di `LocationService`; repository menolak koordinat yang tidak berpasangan | `lib/core/services/location_service.dart`, `LocationRepository.add()` |
| **Feedback** | Berhasil → peta OSM (`LocationMap`) + angka Lat/Lng + SnackBar. Gagal → SnackBar sesuai penyebab: GPS mati (**Pengaturan**), ditolak (pesan saja), ditolak permanen (**Buka Pengaturan**), waktu habis (**Coba lagi**) | `CoordinateSection`, `_takeLocation()` |
| **Result** | Koordinat ikut tersimpan saat **Simpan lokasi**; kartu lokasi tidak lagi menampilkan chip "Koordinat belum ditandai". Koordinat boleh dikosongkan | `LocationViewModel.addLocation()` |

Form dikosongkan (`resetForm()`) setiap kali dibuka, termasuk saat dibuka dari Modul 4.
Test otomatis: `test/location_gps_test.dart` (GPS palsu lewat `GeolocatorAdapter`).

## Practical Challenge: alur "Tambah Lokasi" (sudah dibuat)
Mode lokal menyimpan lokasi **di memori** (`LocationRepository._locations`), jadi kosong lagi setiap
aplikasi dijalankan ulang; mode server menyimpannya di MySQL (lihat *Lokasi di server + cache SQLite*). Bagian **Koordinat lokasi**
(FR-02) dijelaskan di bagian *Ambil koordinat GPS* di atas.

| Tahap | Yang terjadi | Kode |
|---|---|---|
| **Input / Event** | Tab Lokasi → tekan tombol **+** → form terbuka | `LocationListScreen._openAddForm()` → `Navigator.pushNamed(context, AppRoutes.locationForm)` |
| **State** | Isian disimpan di `TextEditingController`; saat simpan `isSaving` = true, lalu `locations` bertambah dan `notifyListeners()` membangun ulang layar | `LocationFormScreen`, `LocationViewModel.addLocation()` |
| **Validation** | Nama: wajib, 3–50 karakter, belum dipakai lokasi lain (huruf besar/kecil dianggap sama). Catatan: opsional, maks 100. Salah → pesan merah di bawah isian, tetap di form. Repository juga menolak nama ganda (pengaman kedua) | `_validateName()`, `Validators.minLength/maxLength`, `LocationRepository.add()` |
| **Feedback** | Daftar kosong → `EmptyView`; tombol Simpan berputar (loading); gagal → `ErrorBanner`; berhasil → SnackBar `Lokasi "…" ditambahkan` | `location_list_screen.dart`, `location_form_screen.dart` |
| **Navigation / Result** | Berhasil → `Navigator.pop(context, lokasiBaru)` mengirim lokasi baru ke layar Daftar; Daftar menerima `result` untuk SnackBar dan menampilkan kartu baru | `_save()` → `_openAddForm()` (`if (result is Location)`) |
| **Keluar tanpa simpan** | `PopScope`: form yang belum diubah langsung tertutup. Jika nama/catatan/koordinat sudah berbeda dari isian awal, tombol Back (Android maupun panah AppBar) memunculkan dialog **"Buang perubahan?"** (**Lanjut mengisi** / **Buang**, gaya sama dengan dialog Hapus lokasi). Saat menyimpan, Back diabaikan. Berlaku juga untuk form Ubah | `_isDirty()`, `_confirmLeave()` |

File: `models/location.dart`, `repositories/location_repository.dart`, `view_models/location_view_model.dart`,
`views/location_list_screen.dart`, `views/location_form_screen.dart`, `views/widgets/location_card.dart`.
Test otomatis: `test/location_workflow_test.dart`, `test/location_form_pop_test.dart` (PopScope).

---

## Aturan MVVM bersama (berlaku untuk semua modul)
1. **Arah ketergantungan:** View → ViewModel → Repository → Model.
   View **tidak** meng-import repository secara langsung.
2. **ViewModel tanpa UI:** import `package:flutter/foundation.dart` (bukan `material.dart`) dan
   `core/utils/view_status.dart` untuk status loading/success/error.
3. **Lintas modul:** boleh memakai `models/` dan `repositories/` modul lain.
   ViewModel modul lain yang boleh dipakai hanya `AuthViewModel` (sesi login global).
4. **Pendaftaran:** ViewModel didaftarkan di `MultiProvider` pada `lib/main.dart`;
   route didaftarkan di `lib/routes/app_routes.dart` dan dipanggil dengan `Navigator.pushNamed`.
5. **Pakai ulang dari `core/`:** `LapakTextField`, `LapakPrimaryButton`, `state_views.dart`
   (LoadingView/ErrorView/EmptyView), `validators.dart`, `format_rupiah.dart`, `location_map.dart`.
6. File `.gitkeep` hanya penanda folder kosong untuk Git; boleh dihapus setelah folder berisi file Dart.
7. **Gaya tampilan dari tema:** baca gaya lewat `Theme.of(context).textTheme` dan `.colorScheme`
   (semua diatur sekali di `core/theme/app_theme.dart`, nilainya dari Figma). Jangan menulis
   `TextStyle(fontSize: ...)` atau kode warna hex langsung di widget. Warna yang tidak punya peran
   di ColorScheme (`AppColors.success`, `successContainer`, `warningContainer`) boleh dari `AppColors`.
