import { throwIfInvalid } from '../../../shared/validate.js';
import { readDateOnly } from '../ranking/ranking.validator.js';

const ALLOWED_PERIODS = new Set(['daily', 'weekly']);

// Memvalidasi query GET /evaluation/trend?locationId=&period=daily|weekly
export function validateTrendQuery(query) {
  const errors = {};

  const rawLocationId = query?.locationId;
  const locationId =
    rawLocationId === undefined || rawLocationId === null || rawLocationId === ''
      ? null
      : Number(rawLocationId);

  if (locationId === null) {
    errors.locationId = 'Lokasi wajib dipilih';
  } else if (!Number.isInteger(locationId) || locationId <= 0) {
    errors.locationId = 'ID lokasi harus bilangan bulat lebih dari 0';
  }

  const rawPeriod = query?.period;
  const period =
    rawPeriod === undefined || rawPeriod === null || rawPeriod === ''
      ? 'daily'
      : String(rawPeriod).trim().toLowerCase();

  if (!ALLOWED_PERIODS.has(period)) {
    errors.period = 'Periode tren harus daily atau weekly';
  }

  const from = readDateOnly(query, 'from', errors, { label: 'Tanggal mulai' });
  const to = readDateOnly(query, 'to', errors, { label: 'Tanggal akhir' });
  if (from && to && from > to) {
    errors.to = 'Tanggal akhir tidak boleh sebelum tanggal mulai';
  }

  throwIfInvalid(errors, 'Parameter tren evaluasi tidak valid');
  return { locationId, period, from, to };
}
