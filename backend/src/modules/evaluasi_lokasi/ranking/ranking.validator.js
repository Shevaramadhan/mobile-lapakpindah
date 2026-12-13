import { throwIfInvalid } from '../../../shared/validate.js';

const DATE_RE = /^(\d{4})-(\d{2})-(\d{2})$/;

// Memeriksa tanggal YYYY-MM-DD (termasuk tanggal kalender nyata, mis. menolak 2026-02-31).
export function readDateOnly(query, field, errors, { label }) {
  const raw = query?.[field];
  if (raw === undefined || raw === null || raw === '') return null;
  if (typeof raw !== 'string') {
    errors[field] = `${label} harus berformat YYYY-MM-DD`;
    return null;
  }

  const trimmed = raw.trim();
  const match = DATE_RE.exec(trimmed);
  if (!match) {
    errors[field] = `${label} harus berformat YYYY-MM-DD`;
    return null;
  }

  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  const probe = new Date(Date.UTC(year, month - 1, day));
  const validCalendar =
    probe.getUTCFullYear() === year &&
    probe.getUTCMonth() === month - 1 &&
    probe.getUTCDate() === day;

  if (!validCalendar) {
    errors[field] = `${label} bukan tanggal yang valid`;
    return null;
  }

  return trimmed;
}

// Memvalidasi filter rentang tanggal opsional (?from=YYYY-MM-DD&to=YYYY-MM-DD).
export function validateDateRange(query) {
  const errors = {};
  const from = readDateOnly(query, 'from', errors, { label: 'Tanggal mulai' });
  const to = readDateOnly(query, 'to', errors, { label: 'Tanggal akhir' });

  if (from && to && from > to) {
    errors.to = 'Tanggal akhir tidak boleh sebelum tanggal mulai';
  }

  throwIfInvalid(errors, 'Filter tanggal evaluasi tidak valid');
  return { from, to };
}
