import assert from 'node:assert/strict';
import { test } from 'node:test';
import { validateDateRange } from '../../src/modules/evaluasi_lokasi/ranking/ranking.validator.js';
import {
  validateCreateTarget,
  validateUpdateTarget,
} from '../../src/modules/evaluasi_lokasi/targets/target.validator.js';
import {
  groupTrendPoints,
  toPeriodStart,
} from '../../src/modules/evaluasi_lokasi/trend/trend.repository.js';
import { validateTrendQuery } from '../../src/modules/evaluasi_lokasi/trend/trend.validator.js';

// ── Validator rentang tanggal (FR-16 & FR-19) ──

test('validateDateRange menerima filter kosong maupun rentang YYYY-MM-DD valid', () => {
  assert.deepEqual(validateDateRange({}), { from: null, to: null });
  assert.deepEqual(
    validateDateRange({ from: '2026-11-01', to: '2026-11-30' }),
    { from: '2026-11-01', to: '2026-11-30' },
  );
});

test('validateDateRange menolak format salah, tanggal kalender palsu, dan rentang terbalik', () => {
  assert.throws(
    () => validateDateRange({ from: '01-11-2026' }),
    (err) => err.status === 422 && Boolean(err.errors.from),
  );
  assert.throws(
    () => validateDateRange({ to: '2026-02-31' }),
    (err) => err.status === 422 && Boolean(err.errors.to),
  );
  assert.throws(
    () => validateDateRange({ from: '2026-11-20', to: '2026-11-10' }),
    (err) => err.status === 422 && Boolean(err.errors.to),
  );
});

// ── Validator & pengelompokan tren (FR-17) ──

test('validateTrendQuery default period=daily dan menolak locationId/period tidak valid', () => {
  assert.deepEqual(validateTrendQuery({ locationId: '1' }), {
    locationId: 1,
    period: 'daily',
    from: null,
    to: null,
  });
  assert.deepEqual(validateTrendQuery({ locationId: '2', period: 'weekly' }), {
    locationId: 2,
    period: 'weekly',
    from: null,
    to: null,
  });

  assert.throws(
    () => validateTrendQuery({}),
    (err) => err.status === 422 && Boolean(err.errors.locationId),
  );
  assert.throws(
    () => validateTrendQuery({ locationId: '1', period: 'monthly' }),
    (err) => err.status === 422 && Boolean(err.errors.period),
  );
});

test('groupTrendPoints mengelompokkan sesi harian dan mingguan (mulai Senin) secara urut', () => {
  // 2026-11-18 = Rabu, 2026-11-22 = Minggu → keduanya minggu Senin 2026-11-16
  // 2026-11-23 = Senin → minggu baru 2026-11-23
  assert.equal(toPeriodStart('2026-11-18T10:00:00.000Z', 'weekly'), '2026-11-16');
  assert.equal(toPeriodStart('2026-11-22T10:00:00.000Z', 'weekly'), '2026-11-16');
  assert.equal(toPeriodStart('2026-11-23T01:00:00.000Z', 'weekly'), '2026-11-23');

  const sessions = [
    { openedAt: '2026-11-23T08:00:00.000Z', profit: 50000 },
    { openedAt: '2026-11-18T02:00:00.000Z', profit: 14000 },
    { openedAt: '2026-11-18T12:00:00.000Z', profit: 6000 },
    { openedAt: '2026-11-22T09:00:00.000Z', profit: 30000 },
  ];

  assert.deepEqual(groupTrendPoints(sessions, 'daily'), [
    { periodStart: '2026-11-18', profit: 20000 },
    { periodStart: '2026-11-22', profit: 30000 },
    { periodStart: '2026-11-23', profit: 50000 },
  ]);

  assert.deepEqual(groupTrendPoints(sessions, 'weekly'), [
    { periodStart: '2026-11-16', profit: 50000 },
    { periodStart: '2026-11-23', profit: 50000 },
  ]);
});

// ── Validator CRUD target laba (FR-18) ──

test('validateCreateTarget menerima nominal >= 100000 dan menolak nominal kecil/pecahan', () => {
  assert.deepEqual(validateCreateTarget({ locationId: 1, amount: 150000 }), {
    locationId: 1,
    amount: 150000,
  });

  assert.throws(
    () => validateCreateTarget({ locationId: 1, amount: 50000 }),
    (err) => err.status === 422 && Boolean(err.errors.amount),
  );
  assert.throws(
    () => validateCreateTarget({ locationId: 0, amount: 100000.5 }),
    (err) =>
      err.status === 422 &&
      Boolean(err.errors.locationId) &&
      Boolean(err.errors.amount),
  );
});

test('validateUpdateTarget menolak nominal di bawah 100000 atau melampaui batas INT', () => {
  assert.deepEqual(validateUpdateTarget({ amount: 250000 }), {
    amount: 250000,
  });
  assert.throws(
    () => validateUpdateTarget({ amount: 99999 }),
    (err) => err.status === 422 && Boolean(err.errors.amount),
  );
  assert.throws(
    () => validateUpdateTarget({ amount: 3000000000 }),
    (err) => err.status === 422 && Boolean(err.errors.amount),
  );
});
