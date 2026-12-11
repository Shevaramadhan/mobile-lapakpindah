# Panduan & Referensi Implementasi Modul 4 — Evaluasi Lokasi

**PIC:** Anggota 4 & Koordinator (Sheva Ramadhan — `2411523020`)  
**Branch resmi (kedua repo):** `modul4-evaluasi-lokasi`  
**Cakupan PRD:** `FR-16` s.d. `FR-20`  
**Status Saat Ini:** **SELESAI 100% di `main`** (Backend live di VPS, Mobile lulus audit semua materi kuliah + FCM, `flutter analyze` = 0 issues, `flutter test` = 78/78 lulus, `npm test` = lulus 100%).

> **Fungsi dokumen ini ada dua:**
> 1. Menjadi **contoh referensi nyata (*gold standard*)** bagi Anggota 1, 2, dan 3 saat menerapkan pola Backend Express/MySQL, Dual-Mode `ApiClient` + SQLite Cache, MVVM + OOP Encapsulation, Material 3, Adaptive UI, Notifikasi Lokal, Push Notification FCM, dan Testing.
> 2. Menjadi **checklist final demo, review dosen (5-Question Principle), dan tugas Koordinator** (merilis rute bersama, meninjau PR Anggota 1–3, dan deploy ke VPS).

---

## 1. Batas Folder & Peran Ganda

| Repo | Folder Modul 4 (Anggota 4) | Folder Bersama (Koordinator) |
|---|---|---|
| **Backend** (`lapakpindah-backend/`) | `src/modules/evaluasi_lokasi/`<br>`database/schema/04_evaluasi_lokasi.sql`<br>`test/evaluasi_lokasi/` | `src/app.js`, `src/shared/`, `src/middleware/`, `src/config/`, `src/modules/auth/`, `database/seeds/`, `package.json`, `docs/api/kontrak-api.md` |
| **Mobile** (`lapakpindah/`) | `lib/modules/evaluasi_lokasi/`<br>`test/evaluation_*.dart`, `test/evaluasi_*.dart` | `lib/core/`, `lib/main.dart`, `lib/routes/app_routes.dart`, `lib/modules/auth/`, `lib/modules/home/`, `pubspec.yaml`, `android/`, `docs/` |

---

## 2. Peta Lengkap Implementasi Modul 4 (FR-16 s.d. FR-20) — Referensi untuk Tim

| FR | Fitur | Implementasi Backend (`lapakpindah-backend`) | Implementasi Mobile (`lapakpindah`) |
|---|---|---|---|
| **FR-16** | **Kalkulasi & Peringkat Lokasi** (*read-only* JOIN Modul 1–3, aman *division by zero*) | `GET /api/v1/evaluation/ranking?from=&to=`<br>`src/modules/evaluasi_lokasi/ranking/{controller,repository,validator}.js` | `EvaluationScreen` + `RankingCardContent` (`lib/modules/evaluasi_lokasi/views/widgets/ranking_card_content.dart`) menampilkan seluruh lokasi terurut dari laba tertinggi (lokasi tanpa sesi = Rp 0, tidak NaN/crash). |
| **FR-17** | **Grafik Tren Laba** (Harian / Mingguan) | `GET /api/v1/evaluation/trend?locationId=&period=daily\|weekly`<br>`src/modules/evaluasi_lokasi/trend/{controller,repository,validator}.js` | `TrendCardContent` + `ProfitTrendChart` (`views/widgets/profit_trend_chart.dart`) memakai warna semantik profit/loss dan selector lokasi + periode. |
| **FR-18** | **CRUD Target Laba per Lokasi** + Progress Bar | `GET/POST/PUT/DELETE /api/v1/profit-targets` (`409` jika lokasi sudah punya target)<br>`src/modules/evaluasi_lokasi/targets/{controller,repository,validator}.js` | `TargetProgressCard`, `ProfitTargetFormScreen` (Named Route `AppRoutes.targetForm`), `TargetResultScreen` (`AppRoutes.targetResult`), lengkap dengan validasi form, `PopScope`, `dispose()`, dan cache offline SQLite (`SqliteProfitTargetCache`). |
| **FR-19** | **Ekspor & Bagikan Laporan PDF** (Device Storage + Share) | `GET /api/v1/evaluation/report?from=&to=`<br>`src/modules/evaluasi_lokasi/report/report.controller.js` | `EvaluationPdfService` (`services/evaluation_pdf_service.dart`) menyusun PDF dengan paket `pdf`, menyimpan via `path_provider`, dan membagikan via `share_plus`, lengkap dengan indikator loading anti *double-tap* di `EvaluationToolsCards`. |
| **FR-20** | **Notifikasi Lokal Mingguan** + **Push Notification FCM** | Tidak butuh endpoint tambahan (lokal terjadwal + FCM Console). | `WeeklyReminderService` (`services/weekly_reminder_service.dart`) + `NotificationService.scheduleWeeklyEvaluationReminder()` (rutin Minggu pukul 21:00 WIB dengan tombol uji langsung & boot receiver di `AndroidManifest.xml`), serta **FCM `type: target_laba` + `locationId`** yang membuka `AppRoutes.targetForm` otomatis. |

---

## 3. Contoh File Referensi di Modul 4 yang Bisa Ditiru Anggota 1–3

Anggota 1, 2, dan 3 dapat langsung membuka file Modul 4 berikut sebagai acuan resmi pola yang sudah lulus audit:

1. **Dual-Mode Repository (`ApiClient` + Fallback Lokal):**
   - `lib/modules/evaluasi_lokasi/repositories/evaluation_repository.dart` (kontrak abstrak + implementasi lokal)
   - `lib/modules/evaluasi_lokasi/repositories/remote_evaluation_repository.dart` (implementasi REST API)
   - `lib/modules/evaluasi_lokasi/repositories/remote_profit_target_repository.dart` (REST API + sinkronisasi cache SQLite)
2. **Cache SQLite memakai Singleton `DbHelper.instance`:**
   - `lib/modules/evaluasi_lokasi/repositories/sqlite_profit_target_cache.dart`
3. **ViewModel Encapsulation (`_private` + getter *read-only* + Constructor DI + `try-catch-finally`):**
   - `lib/modules/evaluasi_lokasi/view_models/evaluation_view_model.dart`
   - `lib/modules/evaluasi_lokasi/view_models/profit_target_view_model.dart`
4. **View Modular, Material 3 (`Theme.of(context)`), & Named Routes:**
   - `lib/modules/evaluasi_lokasi/views/evaluation_screen.dart` (dipecah rapi menjadi `evaluation_card.dart`, `target_progress_card.dart`, `evaluation_tools_cards.dart`, `ranking_card_content.dart`, `trend_card_content.dart`)
   - `lib/modules/evaluasi_lokasi/views/profit_target_form_screen.dart` (`Form`, `GlobalKey`, `Validators`, `PopScope`, `dispose()`, `ConstrainedBox(maxWidth: 600)`, `if (!mounted) return;`)
   - `lib/routes/app_routes.dart` (`onGenerateRoute` bertipe generik + `onUnknownRoute`)
5. **Adaptive UI & Global FCM Shell:**
   - `lib/modules/home/views/main_navigation_screen.dart` (`NavigationBar` di ponsel, `NavigationRail` pada layar `>= 840px` / extended `>= 1024px`, `GlobalKey` pada `IndexedStack`)
   - `lib/core/services/fcm_service.dart` & `lib/core/widgets/fcm_registration_card.dart`
6. **Pola Unit Test & Widget Test:**
   - Backend: `lapakpindah-backend/test/evaluasi_lokasi/evaluasi_lokasi.test.js` (16 skenario)
   - Mobile Remote (`MockClient` + SQLite in-memory): `test/evaluasi_lokasi_remote_test.dart`
   - Mobile PDF & Reminder: `test/evaluasi_pdf_and_reminder_test.dart`
   - Mobile Workflow & Adaptive UI: `test/evaluation_workflow_test.dart`, `test/adaptive_and_audit_standards_test.dart`
   - Mobile FCM: `test/core/fcm_service_test.dart`

---

## 4. Pengujian FCM Modul 4 di HP Android (Praktikum 3)

- **Kontrak `Custom data` Firebase Console untuk Modul 4:**
  - `type` = `target_laba`
  - `locationId` = `1` *(atau ID lokasi mana pun yang ada di server; jika kosong/tidak ditemukan tetap aman tanpa crash)*
  - **Hasil yang diharapkan:** membuka **Tab Evaluasi (`tabIndex: 4`)** lalu langsung mendorong layar **`ProfitTargetFormScreen` (`AppRoutes.targetForm`)** dengan lokasi tersebut otomatis terpilih.
- **Alternatif umum:** `type` = `evaluasi` (tanpa `locationId`) → membuka **Tab Evaluasi (`tabIndex: 4`)**.
- **Wajib teruji pada 3 kondisi di HP Android:**
  1. **Foreground:** SnackBar + tombol **Lihat** → membuka `ProfitTargetFormScreen` dengan lokasi terpilih.
  2. **Background:** log `Pesan background diterima` muncul di terminal, ketuk notifikasi di tray → membuka `ProfitTargetFormScreen`.
  3. **Terminated:** tutup app dari *Recents* → kirim test message ke FID → ketuk notifikasi → app menyala, auto-login (*Ingat akun*), dan langsung menuju `ProfitTargetFormScreen`.

---

## 5. Checklist Tugas Koordinator (Integrasi Menuju Demo Akhir)

Sebagai Koordinator Kelompok 8, berikut tugas yang perlu diselesaikan saat Anggota 1–3 mulai mengerjakan PR:

- [ ] **Firebase Console Access:** undang email Anggota 1, 2, dan 3 sebagai *Editor* di project **`notifikasi-lapakpindah`** agar mereka bisa menguji FCM modulnya masing-masing dari Firebase Console.
- [x] **Fondasi File Bersama di `main` (Selesai):**
  - Paket `url_launcher` (+ `<queries>` Android 11+) sudah terpasang di `pubspec.yaml` & `AndroidManifest.xml` untuk Modul 1 (FR-04).
  - `AppRoutes.expenseForm` (Modul 2) serta `AppRoutes.saleHistory`, `AppRoutes.productCatalog`, `AppRoutes.productForm` (Modul 3) sudah terdaftar di `lib/routes/app_routes.dart`.
  - Method notifikasi lokal FR-05 (`scheduleSessionCloseReminder` / `cancelSessionCloseReminder`) dan FR-15 (`showBreakEvenAchieved`) sudah tersedia di `lib/core/services/notification_service.dart`.
- [ ] **Review PR & Deploy VPS:** setiap PR backend Anggota 1–3 yang lulus `npm test` dan di-merge ke `main`, jalankan di VPS:
  ```bash
  cd /opt/lapakpindah-backend && git pull origin main && ./deploy.sh --host-db
  ```
  Lalu verifikasi `https://lapakpindah.43-157-229-215.sslip.io/api/health` dan uji end-to-end lintas 4 modul dari 1 HP Android (Buka Sesi M1 → Biaya Tetap & Nota M2 → Kasir & Balik Modal M3 → Peringkat, Grafik, Target, PDF, & Notifikasi M4).
- [ ] **Pastikan seluruh verifikasi tetap hijau di setiap merge:**
  - `flutter analyze` = `No issues found!`
  - `flutter test` = 100% lulus (saat ini **78/78**)
  - `npm test` di `lapakpindah-backend` = 100% lulus

---

## 6. Kesiapan Review Dosen: *5-Question Principle* & *AI Usage Log*

Siapkan penjelasan lugas untuk sesi demo & review dosen (Aturan Project Mobile 2026 #6):
1. **What does this code do?** — *"Modul 4 menggabungkan data transaksi dari Modul 1–3 secara read-only untuk menyusun peringkat lokasi berdasarkan laba bersih, grafik tren harian/mingguan, pengelolaan target laba per lokasi, ekspor laporan PDF, pengingat mingguan lokal, serta fondasi Push Notification FCM untuk keempat modul."*
2. **Why this approach?** — *"Agregasi JOIN dilakukan di backend MySQL agar hemat bandwidth dan konsisten lintas perangkat, sementara pembuatan file PDF dilakukan di perangkat (`EvaluationPdfService`) agar bisa langsung dibagikan lewat `share_plus`. Cache SQLite (`SqliteProfitTargetCache` lewat Singleton `DbHelper`) menjaga target tetap terbaca saat offline, dan `FcmService` dipisah dari `NotificationService` agar push notification & notifikasi lokal tidak saling menimpa."*
3. **How does it work?** — *"Jelaskan alur MVVM (`EvaluationScreen` → `EvaluationViewModel` → `Remote/LocalEvaluationRepository` → `ApiClient`), pencegahan *division by zero* dengan `COALESCE`/`NULLIF`, Adaptive UI `NavigationBar`/`NavigationRail` dengan `GlobalKey` pada `IndexedStack`, serta alur FID (`onRegistered` sebelum `register()`) + pending payload handoff (`markHomeReady()`) saat aplikasi dibuka dari kondisi terminated."*
4. **What are the risks?** — *"Lokasi baru tanpa sesi (berisiko *division by zero*), ekspor PDF yang berat jika tombol ditekan berulang (`isExporting`), atau notifikasi FCM masuk sebelum halaman Beranda siap — semuanya sudah ditangani dengan guard nol, state loading anti *double-submit*, dan antrean `_pendingPayload`."*
5. **How to test?** — *"16 tes backend (`npm test`), 78 tes Flutter (`flutter test` termasuk `MockClient`, SQLite in-memory `sqflite_common_ffi`, widget test Adaptive UI, PDF/Reminder, dan unit test payload FCM), plus uji langsung di HP Android melawan VPS."*

**Pengingat AI Usage Log (wajib dilampirkan di laporan akhir kelompok):**
Catat setiap pemakaian AI (refactor standar materi kuliah, PDF/Reminder, setup FCM, dan dokumentasi) dalam tabel berkolom: **Tujuan | Prompt Ringkas | Ringkasan Output AI | Perubahan Mandiri | Cara Verifikasi**.
