import { db } from '../../../config/db.js';

// Mengubah Date/ISO string menjadi YYYY-MM-DD (UTC), atau Senin minggu tersebut untuk weekly.
export function toPeriodStart(dateValue, period) {
  const date = dateValue instanceof Date ? dateValue : new Date(dateValue);
  const utc = new Date(
    Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate()),
  );
  if (period === 'weekly') {
    // getUTCDay(): Minggu = 0, Senin = 1, ..., Sabtu = 6 → geser ke Senin.
    const offsetFromMonday = (utc.getUTCDay() + 6) % 7;
    utc.setUTCDate(utc.getUTCDate() - offsetFromMonday);
  }
  return utc.toISOString().slice(0, 10);
}

// Mengelompokkan laba sesi per hari atau per minggu (terurut dari lama ke baru).
export function groupTrendPoints(sessions, period) {
  const totals = new Map();
  for (const session of sessions) {
    const key = toPeriodStart(session.openedAt, period);
    totals.set(key, (totals.get(key) ?? 0) + Number(session.profit));
  }
  return [...totals.entries()]
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([periodStart, profit]) => ({ periodStart, profit }));
}

export async function locationExistsForUser(userId, locationId) {
  const [rows] = await db.query(
    'SELECT id FROM locations WHERE user_id = ? AND id = ?',
    [userId, locationId],
  );
  return rows.length > 0;
}

export async function getTrend(
  userId,
  { locationId, period, from = null, to = null },
) {
  const filters = ['s.user_id = ?', 's.location_id = ?'];
  const params = [userId, locationId];

  if (from) {
    filters.push('s.opened_at >= ?');
    params.push(`${from} 00:00:00`);
  }
  if (to) {
    filters.push('s.opened_at < DATE_ADD(?, INTERVAL 1 DAY)');
    params.push(`${to} 00:00:00`);
  }

  const [rows] = await db.query(
    `SELECT
       s.opened_at AS openedAt,
       (COALESCE(sa.total_sales, 0) - COALESCE(ex.total_expense, 0)) AS profit
     FROM sales_sessions s
     LEFT JOIN (
       SELECT session_id, SUM(quantity * unit_price) AS total_sales
       FROM sales
       GROUP BY session_id
     ) sa ON sa.session_id = s.id
     LEFT JOIN (
       SELECT session_id, SUM(amount) AS total_expense
       FROM expenses
       GROUP BY session_id
     ) ex ON ex.session_id = s.id
     WHERE ${filters.join(' AND ')}
     ORDER BY s.opened_at ASC, s.id ASC`,
    params,
  );

  return groupTrendPoints(rows, period);
}
