import * as rankingRepository from '../ranking/ranking.repository.js';
import { validateDateRange } from '../ranking/ranking.validator.js';

// GET /evaluation/report?from=&to=
// Mengembalikan ringkasan data evaluasi sebagai bahan cetak PDF di aplikasi Flutter.
export async function show(req, res) {
  const range = validateDateRange(req.query);
  const ranking = await rankingRepository.getRanking(req.userId, range);

  const totalSales = ranking.reduce((sum, item) => sum + item.totalSales, 0);
  const totalExpense = ranking.reduce((sum, item) => sum + item.totalExpense, 0);
  const totalProfit = totalSales - totalExpense;

  res.json({
    from: range.from,
    to: range.to,
    ranking,
    totalSales,
    totalExpense,
    totalProfit,
  });
}
