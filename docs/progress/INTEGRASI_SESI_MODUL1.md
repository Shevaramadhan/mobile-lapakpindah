# Integrasi sesi jualan Modul 1 untuk Modul 2, 3, dan 4

Modul 1 sudah menyediakan sesi jualan (FR-03): buka lapak, tutup lapak, koreksi jam, dan Riwayat Sesi.
Beranda sudah membaca sesi ini. Modul 2, 3, dan 4 **belum diubah** dan masih memakai sesi contoh
masing-masing, jadi tiap pemilik modul yang menyambungkan modulnya.

Catatan ini menjelaskan apa yang tersedia dan apa yang perlu diubah di tiap modul.

## Yang disediakan Modul 1

Satu `SessionRepository` dibuat di `lib/main.dart` (`_sessions`) dan dipakai bersama, sama seperti
`LocationRepository` (`_locations`). Suntikkan keduanya lewat konstruktor ViewModel atau repository
modul kamu di `main.dart`. Sesuai aturan MVVM bersama, modul lain memakai **repository**, bukan
`SessionViewModel`.

### Model `SalesSession` (`lib/modules/sesi_lokasi/models/sales_session.dart`)

| Field | Tipe | Keterangan |
|---|---|---|
| `id` | `String` | id sesi, contoh `'sesi-1730000000000'` |
| `locationId` | `String` | id `Location` dari Modul 1 |
| `openTime` | `DateTime` | jam buka (tanggal sesi = tanggal jam buka) |
| `plannedCloseTime` | `DateTime` | rencana jam tutup |
| `closeTime` | `DateTime?` | `null` selama lapak masih buka |
| `isActive` | getter `bool` | `true` jika `closeTime == null` |

### Method `SessionRepository` (`lib/modules/sesi_lokasi/repositories/session_repository.dart`)

| Method | Kegunaan |
|---|---|
| `Future<SalesSession?> fetchActive()` | Sesi yang sedang berjalan, atau `null`. Untuk Modul 2 dan 3. |
| `SalesSession? activeSession` | Sama seperti di atas, versi sinkron. |
| `List<SalesSession> closedSessions` | Sesi yang sudah ditutup. Untuk Modul 4. |
| `Future<List<SalesSession>> fetchAll()` | Semua sesi, terbaru di atas. |

Nama lokasi diambil lewat `LocationRepository.findById(session.locationId)?.name`.

### Biaya tetap (FR-08)
Saat lapak dibuka, `SessionViewModel.openSession()` memanggil
`PengeluaranRepository.applyLocationFixedCostsToSession(sessionId, locationId)` milik Modul 2.
Biaya tetap baru tercatat kalau `locationId` biaya tetap sama dengan id `Location` Modul 1.

### Data contoh (LAPAK_DEMO)
Saat `flutter run`, Modul 1 membuat lokasi `'demo-cfd'` (CFD Jam Gadang) dan sesi aktif
`'session-cfd-01'` yang dibuka hari ini 06.10 dengan rencana tutup 10.30.
`--dart-define=LAPAK_DEMO=false` untuk mulai kosong.

## Kesepakatan yang perlu dibahas
1. **Semua id bertipe `String`**, termasuk id sesi dan id lokasi.
2. **Id lokasi data contoh dibuat sama**: `'demo-cfd'` dipakai di Modul 1, 4, dan Beranda, sedangkan Modul 2 masih memakai `'loc-cfd'`.
3. **Setiap tab dimuat ulang saat dibuka lagi**, karena sesi bisa dibuka/ditutup dari tab Lokasi. Caranya sama seperti `EvaluationScreen(isActive: ...)`:
   - di `didUpdateWidget`, panggil load **setelah frame** dengan `WidgetsBinding.instance.addPostFrameCallback`;
   - jangan memanggil load langsung di `didUpdateWidget`, karena `notifyListeners` saat build menyebabkan error.

## Yang perlu disesuaikan per modul

### Modul 2 — Pengeluaran
- `PengeluaranViewModel.loadData()`: ambil sesi aktif dari `SessionRepository.fetchActive()`, lalu ubah ke `SessionInfo` (nama lokasi dari `LocationRepository.findById`).
- `PengeluaranRepository`:
  - `_activeSession` dan `_allSessions` jangan lagi ditulis langsung (hardcode);
  - id `'loc-cfd'` disamakan dengan id lokasi Modul 1.
- `pengeluaran_screen.dart` (`_addFixedCost`): `locationId: 'loc-cfd'` dan `'CFD Jam Gadang'` diganti lokasi sesi aktif.
- Tab Biaya: tambahkan `isActive` agar data dimuat ulang saat tab dibuka.

### Modul 3 — Penjualan
- `Sale.sessionId` dan `LocationPrice.locationId`: `int` → `String`, termasuk parameter di `SaleRepository` dan `LocationPriceRepository`.
- `SaleViewModel`:
  - ganti `demoSessionId` / `demoLocationId` / `demoLocationName` dengan sesi aktif dari `SessionRepository`;
  - `sessionExpense` diambil dari `PengeluaranRepository.fetchExpensesBySession(sessionId)`, bukan `demoSessionExpense`.
- `sale_screen.dart`: tambahkan keadaan "Belum ada sesi berjalan" (misalnya tombol ke tab Lokasi) dan `isActive`.
- Setelah id sesi menjadi `String`, beri tahu Ihsan: total penjualan di Beranda (`home_repository.dart`, baris `TODO(Modul 3)`) tinggal diganti `SaleRepository().getTotalBySession(session.id)`.

### Modul 4 — Evaluasi
- `EvaluationRepository.fetchSessions()`: tambahkan `SessionProfit` dari `SessionRepository.closedSessions`:
  - `revenue` = total penjualan sesi (Modul 3);
  - `expense` = jumlah pengeluaran sesi (Modul 2), dibulatkan ke `int`.
- Data contoh (`demo`) boleh tetap ada.

Contoh lengkap perubahan untuk ketiga modul pernah dicoba di branch `modul1-lokasi-sesijualan` lalu dibatalkan,
supaya tiap modul diubah oleh pemiliknya sendiri. Ihsan bisa menunjukkan contohnya kalau diperlukan.
