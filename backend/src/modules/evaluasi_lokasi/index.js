import { Router } from 'express';
import * as ranking from './ranking/ranking.controller.js';
import * as report from './report/report.controller.js';
import * as targets from './targets/target.controller.js';
import * as trend from './trend/trend.controller.js';

// Pemilik: Anggota 4 — Modul 4 Evaluasi Lokasi (FR-16 s.d. FR-20).
// Kontrak lengkap: docs/api/kontrak-api.md bagian Modul 4.
// File ini hanya diubah oleh pemilik modul.
export const evaluasiLokasiRoutes = Router();

// FR-16: Peringkat lokasi berdasarkan rata-rata laba per sesi.
evaluasiLokasiRoutes.get('/evaluation/ranking', ranking.list);

// FR-17: Tren laba satu lokasi (harian atau mingguan).
evaluasiLokasiRoutes.get('/evaluation/trend', trend.show);

// FR-19: Ringkasan data evaluasi untuk ekspor PDF di aplikasi Flutter.
evaluasiLokasiRoutes.get('/evaluation/report', report.show);

// FR-18: CRUD target laba per lokasi.
evaluasiLokasiRoutes.get('/profit-targets', targets.list);
evaluasiLokasiRoutes.post('/profit-targets', targets.create);
evaluasiLokasiRoutes.put('/profit-targets/:id', targets.update);
evaluasiLokasiRoutes.delete('/profit-targets/:id', targets.remove);
