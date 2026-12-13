import {
  readPositiveInt,
  readRupiah,
  throwIfInvalid,
} from '../../../shared/validate.js';

export const MIN_TARGET_AMOUNT = 100000;
export const MAX_TARGET_AMOUNT = 2000000000;

function readTargetAmount(body, errors) {
  const amount = readRupiah(body, 'amount', errors, {
    label: 'Target laba',
    min: MIN_TARGET_AMOUNT,
  });
  if (amount !== null && !errors.amount && amount > MAX_TARGET_AMOUNT) {
    errors.amount = `Target laba maksimal Rp ${MAX_TARGET_AMOUNT.toLocaleString('id-ID')}`;
  }
  return amount;
}

// Memvalidasi body POST /profit-targets ({ locationId, amount }).
export function validateCreateTarget(body) {
  const errors = {};
  const locationId = readPositiveInt(body, 'locationId', errors, {
    label: 'Lokasi',
  });
  const amount = readTargetAmount(body, errors);
  throwIfInvalid(errors, 'Data target laba tidak valid');
  return { locationId, amount };
}

// Memvalidasi body PUT /profit-targets/:id ({ amount }).
export function validateUpdateTarget(body) {
  const errors = {};
  const amount = readTargetAmount(body, errors);
  throwIfInvalid(errors, 'Data target laba tidak valid');
  return { amount };
}
