# Modul 3 — Pencatatan Penjualan (FR-11–FR-15)

Implementasi route Modul 3 mengikuti `docs/api/kontrak-api.md` §5. Semua route berada di `src/modules/penjualan/index.js`; file sudah didaftarkan oleh `src/app.js` dan berada di belakang middleware autentikasi.

## Endpoint

- `GET|POST /products`
- `PUT|DELETE /products/:id`
- `GET /location-prices?locationId=`
- `PUT /location-prices`
- `DELETE /location-prices/:id`
- `GET|POST /sales`
- `DELETE /sales/:id`
- `GET /sales/break-even`
- `POST /sales/break-even/notified`

## Aturan yang diterapkan

- Semua data produk/harga/transaksi dibatasi berdasarkan pemilik token.
- Harga transaksi diputuskan server: harga khusus lokasi sesi aktif, atau harga standar produk; nilai disimpan sebagai snapshot `unit_price`.
- Penjualan dan koreksi transaksi hanya berlaku untuk sesi aktif.
- Produk yang pernah terjual tidak dapat dihapus (409); produk dapat dinonaktifkan melalui PUT.
- Break-even membaca total dari `sales` dan `expenses`; notifikasi ditandai pada `sales_sessions.break_even_notified`.
- Validasi mengembalikan 422 dengan `errors` per-field.

## Pengujian

Butuh Node.js 20+, dependensi terpasang, MySQL dengan migrasi/schema Modul 1–3, dan akun uji. Jalankan `npm test` dari root backend. Pengujian HTTP integrasi membutuhkan database yang sudah disiapkan; jangan menjalankannya terhadap database produksi.
