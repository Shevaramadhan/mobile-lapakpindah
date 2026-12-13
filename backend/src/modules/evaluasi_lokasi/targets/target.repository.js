import { db } from '../../../config/db.js';
import { HttpError } from '../../../shared/http-error.js';

const TARGET_SELECT = `
  SELECT
    pt.id,
    pt.location_id AS locationId,
    l.name AS locationName,
    pt.amount,
    ls.session_id AS lastSessionId,
    COALESCE(ls.last_profit, 0) AS lastSessionProfit
  FROM profit_targets pt
  JOIN locations l ON l.id = pt.location_id
  LEFT JOIN (
    SELECT
      session_id,
      location_id,
      last_profit
    FROM (
      SELECT
        s.id AS session_id,
        s.location_id,
        (COALESCE(sa.total_sales, 0) - COALESCE(ex.total_expense, 0)) AS last_profit,
        ROW_NUMBER() OVER (PARTITION BY s.location_id ORDER BY s.opened_at DESC, s.id DESC) AS rn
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
      WHERE s.user_id = ?
    ) ranked
    WHERE ranked.rn = 1
  ) ls ON ls.location_id = pt.location_id
`;

function mapTarget(row) {
  const amount = Number(row.amount);
  const hasSession = row.lastSessionId !== null;
  const lastSessionProfit = Number(row.lastSessionProfit);
  return {
    id: Number(row.id),
    locationId: Number(row.locationId),
    locationName: row.locationName,
    amount,
    lastSessionProfit,
    achieved: hasSession && lastSessionProfit >= amount,
  };
}

export async function findAll(userId) {
  const [rows] = await db.query(
    `${TARGET_SELECT} WHERE l.user_id = ? ORDER BY l.name ASC`,
    [userId, userId],
  );
  return rows.map(mapTarget);
}

export async function findById(userId, id) {
  const [rows] = await db.query(
    `${TARGET_SELECT} WHERE l.user_id = ? AND pt.id = ?`,
    [userId, userId, id],
  );
  return rows[0] ? mapTarget(rows[0]) : null;
}

export async function create(userId, { locationId, amount }) {
  const [locRows] = await db.query(
    'SELECT id FROM locations WHERE user_id = ? AND id = ?',
    [userId, locationId],
  );
  if (locRows.length === 0) {
    throw new HttpError(404, 'Lokasi tidak ditemukan');
  }

  const [existing] = await db.query(
    'SELECT id FROM profit_targets WHERE location_id = ?',
    [locationId],
  );
  if (existing.length > 0) {
    throw new HttpError(409, 'Lokasi ini sudah memiliki target laba');
  }

  const [result] = await db.query(
    'INSERT INTO profit_targets (location_id, amount) VALUES (?, ?)',
    [locationId, amount],
  );
  return findById(userId, result.insertId);
}

export async function update(userId, id, { amount }) {
  const existing = await findById(userId, id);
  if (!existing) return null;

  await db.query(
    `UPDATE profit_targets pt
     JOIN locations l ON l.id = pt.location_id
     SET pt.amount = ?
     WHERE l.user_id = ? AND pt.id = ?`,
    [amount, userId, id],
  );
  return findById(userId, id);
}

export async function remove(userId, id) {
  const [result] = await db.query(
    `DELETE pt FROM profit_targets pt
     JOIN locations l ON l.id = pt.location_id
     WHERE l.user_id = ? AND pt.id = ?`,
    [userId, id],
  );
  return result.affectedRows > 0;
}
