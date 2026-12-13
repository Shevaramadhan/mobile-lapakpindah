import { HttpError } from '../../../shared/http-error.js';
import { parseId } from '../../../shared/validate.js';
import * as repository from './target.repository.js';
import {
  validateCreateTarget,
  validateUpdateTarget,
} from './target.validator.js';

// GET /profit-targets
export async function list(req, res) {
  res.json(await repository.findAll(req.userId));
}

// POST /profit-targets
export async function create(req, res) {
  const payload = validateCreateTarget(req.body);
  const target = await repository.create(req.userId, payload);
  res.status(201).json(target);
}

// PUT /profit-targets/:id
export async function update(req, res) {
  const id = parseId(req.params.id);
  const payload = validateUpdateTarget(req.body);
  const target = await repository.update(req.userId, id, payload);
  if (!target) throw new HttpError(404, 'Target laba tidak ditemukan');
  res.json(target);
}

// DELETE /profit-targets/:id
export async function remove(req, res) {
  const deleted = await repository.remove(req.userId, parseId(req.params.id));
  if (!deleted) throw new HttpError(404, 'Target laba tidak ditemukan');
  res.status(204).end();
}
