import { randomBytes, createHash } from 'node:crypto';

export function generateToken() {
  return randomBytes(32).toString('hex');
}

export function hashToken(token) {
  return createHash('sha256')
    .update(token)
    .digest('hex');
}

export function getTokenExpiry(minutes) {
  if (!Number.isInteger(minutes) || minutes <= 0) {
    throw new Error('Masa berlaku token tidak valid.');
  }

  const expiry = new Date();
  expiry.setMinutes(expiry.getMinutes() + minutes);

  return expiry;
}
