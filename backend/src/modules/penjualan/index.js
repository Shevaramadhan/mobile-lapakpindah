import { Router } from 'express';
import { db } from '../../config/db.js';
import { requireActiveSession } from '../../shared/active-session.js';
import { HttpError } from '../../shared/http-error.js';

export const penjualanRoutes = Router();
const positiveInt = (value) => Number.isSafeInteger(Number(value)) && Number(value) > 0;
const idParam = (value) => {
  if (!positiveInt(value)) throw new HttpError(400, 'ID tidak valid');
  return Number(value);
};
const productShape = (row) => ({ id: Number(row.id), name: row.name, sellingPrice: Number(row.sellingPrice), isActive: Boolean(row.isActive) });
const priceShape = (row) => ({ id: Number(row.id), productId: Number(row.productId), locationId: Number(row.locationId), price: Number(row.price) });
const saleShape = (row) => ({ id: Number(row.id), sessionId: Number(row.sessionId), productId: Number(row.productId), productName: row.productName, quantity: Number(row.quantity), unitPrice: Number(row.unitPrice), total: Number(row.quantity) * Number(row.unitPrice), recordedAt: new Date(row.recordedAt).toISOString() });
function validateProduct(body, partial = false) {
  const errors = {};
  if (!partial || body.name !== undefined) {
    if (typeof body.name !== 'string' || !body.name.trim() || body.name.trim().length > 100) errors.name = 'Nama produk wajib diisi (maksimal 100 karakter)';
  }
  if (!partial || body.sellingPrice !== undefined) {
    if (!positiveInt(body.sellingPrice)) errors.sellingPrice = 'Harga jual harus berupa bilangan bulat lebih dari 0';
  }
  if (body.isActive !== undefined && typeof body.isActive !== 'boolean') errors.isActive = 'Status aktif harus berupa boolean';
  if (Object.keys(errors).length) throw new HttpError(422, 'Data produk tidak valid', errors);
}

// FR-11: CRUD katalog produk.
penjualanRoutes.get('/products', async (req, res) => {
  const [rows] = await db.query('SELECT id, name, selling_price AS sellingPrice, is_active AS isActive FROM products WHERE user_id = ? ORDER BY name', [req.userId]);
  res.json(rows.map(productShape));
});
penjualanRoutes.post('/products', async (req, res) => {
  validateProduct(req.body);
  const [result] = await db.query('INSERT INTO products (user_id, name, selling_price, is_active) VALUES (?, ?, ?, 1)', [req.userId, req.body.name.trim(), Number(req.body.sellingPrice)]);
  const [rows] = await db.query('SELECT id, name, selling_price AS sellingPrice, is_active AS isActive FROM products WHERE id = ? AND user_id = ?', [result.insertId, req.userId]);
  res.status(201).json(productShape(rows[0]));
});
penjualanRoutes.put('/products/:id', async (req, res) => {
  const id = idParam(req.params.id); validateProduct(req.body);
  const [result] = await db.query('UPDATE products SET name = ?, selling_price = ?, is_active = ? WHERE id = ? AND user_id = ?', [req.body.name.trim(), Number(req.body.sellingPrice), req.body.isActive === false ? 0 : 1, id, req.userId]);
  if (!result.affectedRows) throw new HttpError(404, 'Produk tidak ditemukan');
  const [rows] = await db.query('SELECT id, name, selling_price AS sellingPrice, is_active AS isActive FROM products WHERE id = ? AND user_id = ?', [id, req.userId]);
  res.json(productShape(rows[0]));
});
penjualanRoutes.delete('/products/:id', async (req, res) => {
  const id = idParam(req.params.id);
  const [owned] = await db.query('SELECT id FROM products WHERE id = ? AND user_id = ?', [id, req.userId]);
  if (!owned.length) throw new HttpError(404, 'Produk tidak ditemukan');
  const [sales] = await db.query('SELECT id FROM sales WHERE product_id = ? LIMIT 1', [id]);
  if (sales.length) throw new HttpError(409, 'Produk sudah memiliki riwayat penjualan. Nonaktifkan produk sebagai gantinya.');
  await db.query('DELETE FROM products WHERE id = ? AND user_id = ?', [id, req.userId]);
  res.status(204).end();
});

// FR-13: harga khusus per lokasi.
penjualanRoutes.get('/location-prices', async (req, res) => {
  const locationId = req.query.locationId;
  if (!positiveInt(locationId)) throw new HttpError(422, 'locationId wajib berupa bilangan bulat positif', { locationId: 'Pilih lokasi yang valid' });
  const [rows] = await db.query(`SELECT lp.id, lp.product_id AS productId, lp.location_id AS locationId, lp.price FROM location_prices lp JOIN products p ON p.id = lp.product_id JOIN locations l ON l.id = lp.location_id WHERE p.user_id = ? AND l.user_id = ? AND lp.location_id = ? ORDER BY p.name`, [req.userId, req.userId, Number(locationId)]);
  res.json(rows.map(priceShape));
});
penjualanRoutes.put('/location-prices', async (req, res) => {
  const { productId, locationId, price } = req.body ?? {};
  const errors = {};
  if (!positiveInt(productId)) errors.productId = 'Produk tidak valid';
  if (!positiveInt(locationId)) errors.locationId = 'Lokasi tidak valid';
  if (!positiveInt(price)) errors.price = 'Harga harus lebih dari 0';
  if (Object.keys(errors).length) throw new HttpError(422, 'Harga khusus tidak valid', errors);
  const [owned] = await db.query('SELECT p.id FROM products p JOIN locations l ON l.id = ? AND l.user_id = p.user_id WHERE p.id = ? AND p.user_id = ?', [Number(locationId), Number(productId), req.userId]);
  if (!owned.length) throw new HttpError(404, 'Produk atau lokasi tidak ditemukan');
  await db.query('INSERT INTO location_prices (product_id, location_id, price) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE price = VALUES(price)', [Number(productId), Number(locationId), Number(price)]);
  const [rows] = await db.query('SELECT id, product_id AS productId, location_id AS locationId, price FROM location_prices WHERE product_id = ? AND location_id = ?', [Number(productId), Number(locationId)]);
  res.json(priceShape(rows[0]));
});
penjualanRoutes.delete('/location-prices/:id', async (req, res) => {
  const id = idParam(req.params.id);
  const [result] = await db.query('DELETE lp FROM location_prices lp JOIN products p ON p.id = lp.product_id JOIN locations l ON l.id = lp.location_id WHERE lp.id = ? AND p.user_id = ? AND l.user_id = ?', [id, req.userId, req.userId]);
  if (!result.affectedRows) throw new HttpError(404, 'Harga khusus tidak ditemukan');
  res.status(204).end();
});

// FR-12: riwayat dan pencatatan transaksi sesi aktif.
penjualanRoutes.get('/sales', async (req, res) => {
  const session = await requireActiveSession(req.userId);
  const sessionId = req.query.sessionId === undefined ? session.id : idParam(req.query.sessionId);
  const [rows] = await db.query(`SELECT s.id, s.session_id AS sessionId, s.product_id AS productId, p.name AS productName, s.quantity, s.unit_price AS unitPrice, s.recorded_at AS recordedAt FROM sales s JOIN products p ON p.id = s.product_id JOIN sales_sessions ss ON ss.id = s.session_id WHERE ss.user_id = ? AND s.session_id = ? ORDER BY s.recorded_at DESC, s.id DESC`, [req.userId, sessionId]);
  res.json(rows.map(saleShape));
});
penjualanRoutes.post('/sales', async (req, res) => {
  const { productId, quantity } = req.body ?? {};
  const errors = {};
  if (!positiveInt(productId)) errors.productId = 'Pilih produk yang valid';
  if (!positiveInt(quantity)) errors.quantity = 'Jumlah harus berupa bilangan bulat lebih dari 0';
  if (Object.keys(errors).length) throw new HttpError(422, 'Data penjualan tidak valid', errors);
  const session = await requireActiveSession(req.userId);
  const [products] = await db.query('SELECT id, name, selling_price FROM products WHERE id = ? AND user_id = ? AND is_active = 1', [Number(productId), req.userId]);
  if (!products.length) throw new HttpError(404, 'Produk tidak ditemukan atau sedang nonaktif');
  const [prices] = await db.query('SELECT price FROM location_prices WHERE product_id = ? AND location_id = ?', [Number(productId), session.locationId]);
  const unitPrice = Number(prices[0]?.price ?? products[0].selling_price);
  const [result] = await db.query('INSERT INTO sales (session_id, product_id, quantity, unit_price, recorded_at) VALUES (?, ?, ?, ?, UTC_TIMESTAMP())', [session.id, Number(productId), Number(quantity), unitPrice]);
  const [rows] = await db.query(`SELECT s.id, s.session_id AS sessionId, s.product_id AS productId, p.name AS productName, s.quantity, s.unit_price AS unitPrice, s.recorded_at AS recordedAt FROM sales s JOIN products p ON p.id = s.product_id WHERE s.id = ?`, [result.insertId]);
  res.status(201).json(saleShape(rows[0]));
});

// Mengubah jumlah transaksi pada sesi aktif.
penjualanRoutes.put('/sales/:id', async (req, res) => {
  const id = idParam(req.params.id);
  const { quantity } = req.body ?? {};

  if (!positiveInt(quantity)) {
    throw new HttpError(
      422,
      'Jumlah harus berupa bilangan bulat lebih dari 0',
      { quantity: 'Masukkan jumlah yang valid' }
    );
  }

  const session = await requireActiveSession(req.userId);

  await db.query(
    `UPDATE sales s
     JOIN sales_sessions ss ON ss.id = s.session_id
     SET s.quantity = ?
     WHERE s.id = ?
       AND s.session_id = ?
       AND ss.user_id = ?`,
    [Number(quantity), id, session.id, req.userId]
  );

  const [rows] = await db.query(
    `SELECT
       s.id,
       s.session_id AS sessionId,
       s.product_id AS productId,
       p.name AS productName,
       s.quantity,
       s.unit_price AS unitPrice,
       s.recorded_at AS recordedAt
     FROM sales s
     JOIN products p ON p.id = s.product_id
     JOIN sales_sessions ss ON ss.id = s.session_id
     WHERE s.id = ?
       AND s.session_id = ?
       AND ss.user_id = ?`,
    [id, session.id, req.userId]
  );

  if (!rows.length) {
    throw new HttpError(
      404,
      'Catatan penjualan tidak ditemukan pada sesi aktif'
    );
  }

  res.json(saleShape(rows[0]));
});

penjualanRoutes.delete('/sales/:id', async (req, res) => {
  const id = idParam(req.params.id);
  const session = await requireActiveSession(req.userId);
  const [result] = await db.query('DELETE s FROM sales s JOIN sales_sessions ss ON ss.id = s.session_id WHERE s.id = ? AND s.session_id = ? AND ss.user_id = ?', [id, session.id, req.userId]);
  if (!result.affectedRows) throw new HttpError(404, 'Catatan penjualan tidak ditemukan pada sesi aktif');
  res.status(204).end();
});

// FR-14: total penjualan dibandingkan total pengeluaran sesi aktif.
penjualanRoutes.get('/sales/break-even', async (req, res) => {
  const session = await requireActiveSession(req.userId);
  const [[sales]] = await db.query('SELECT COALESCE(SUM(quantity * unit_price), 0) AS totalSales FROM sales WHERE session_id = ?', [session.id]);
  const [[expenses]] = await db.query('SELECT COALESCE(SUM(amount), 0) AS totalExpense FROM expenses WHERE session_id = ?', [session.id]);
  const [[status]] = await db.query('SELECT break_even_notified AS notified FROM sales_sessions WHERE id = ?', [session.id]);
  const totalSales = Number(sales.totalSales); const totalExpense = Number(expenses.totalExpense);
  res.json({ sessionId: Number(session.id), totalSales, totalExpense, difference: totalSales - totalExpense, isBreakEven: totalExpense > 0 && totalSales >= totalExpense, notified: Boolean(status.notified) });
});
penjualanRoutes.post('/sales/break-even/notified', async (req, res) => {
  const session = await requireActiveSession(req.userId);
  await db.query('UPDATE sales_sessions SET break_even_notified = 1 WHERE id = ?', [session.id]);
  res.status(204).end();
});
