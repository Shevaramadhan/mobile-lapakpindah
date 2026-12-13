import { HttpError } from '../../../shared/http-error.js';
import * as repository from './trend.repository.js';
import { validateTrendQuery } from './trend.validator.js';

// GET /evaluation/trend?locationId=&period=daily|weekly
export async function show(req, res) {
  const params = validateTrendQuery(req.query);
  const exists = await repository.locationExistsForUser(
    req.userId,
    params.locationId,
  );
  if (!exists) throw new HttpError(404, 'Lokasi tidak ditemukan');

  const points = await repository.getTrend(req.userId, params);
  res.json(points);
}
