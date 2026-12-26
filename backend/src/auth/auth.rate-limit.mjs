import { sendError } from './auth.access.mjs';

const limiters = [];

// Pembatas percobaan di memori. Cocok untuk satu instance server (pilot);
// pindahkan ke Redis/database jika server dijalankan lebih dari satu instance.
function createLimiter({ windowMs, max, keyFn, message }) {
  const hits = new Map();

  function middleware(req, res, next) {
    const key = keyFn(req);

    if (!key) return next();

    const now = Date.now();
    let entry = hits.get(key);

    if (!entry || entry.resetAt <= now) {
      entry = { count: 0, resetAt: now + windowMs };
      hits.set(key, entry);
    }

    entry.count += 1;

    if (entry.count > max) {
      res.set('Retry-After', String(Math.ceil((entry.resetAt - now) / 1000)));
      return sendError(res, 429, 'RATE_LIMITED', message);
    }

    return next();
  }

  // Bersihkan entri kedaluwarsa agar memori tidak terus bertambah.
  const timer = setInterval(() => {
    const now = Date.now();
    for (const [key, entry] of hits) {
      if (entry.resetAt <= now) hits.delete(key);
    }
  }, 60_000);
  timer.unref();

  limiters.push(hits);
  return middleware;
}

const byIp = (req) => req.ip;

const byEmail = (req) => {
  const email = req.body?.email;
  return typeof email === 'string' && email.trim()
    ? `email:${email.trim().toLowerCase()}`
    : null;
};

const byUsername = (req) => {
  const username = req.body?.username;
  return typeof username === 'string' && username.trim()
    ? `username:${username.trim().toLowerCase()}`
    : null;
};

const MINUTE = 60_000;
const HOUR = 60 * MINUTE;
const TOO_MANY = 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.';

export const registerIpLimit = createLimiter({
  windowMs: HOUR, max: 20, keyFn: byIp, message: TOO_MANY,
});

export const loginIpLimit = createLimiter({
  windowMs: 15 * MINUTE, max: 30, keyFn: byIp, message: TOO_MANY,
});

export const loginEmailLimit = createLimiter({
  windowMs: 15 * MINUTE, max: 10, keyFn: byEmail, message: TOO_MANY,
});

export const loginUsernameLimit = createLimiter({
  windowMs: 15 * MINUTE, max: 10, keyFn: byUsername, message: TOO_MANY,
});

export const resendIpLimit = createLimiter({
  windowMs: HOUR, max: 30, keyFn: byIp, message: TOO_MANY,
});

// Satu kiriman ulang per menit dan lima per jam untuk tiap email.
export const resendEmailBurstLimit = createLimiter({
  windowMs: MINUTE, max: 1, keyFn: byEmail,
  message: 'Tunggu satu menit sebelum meminta email lagi.',
});

export const resendEmailHourLimit = createLimiter({
  windowMs: HOUR, max: 5, keyFn: byEmail, message: TOO_MANY,
});

// Reset kata sandi dengan kode pemulihan (AFF-04).
export const recoveryIpLimit = createLimiter({
  windowMs: HOUR, max: 30, keyFn: byIp, message: TOO_MANY,
});

export const recoveryUsernameLimit = createLimiter({
  windowMs: HOUR, max: 5, keyFn: byUsername, message: TOO_MANY,
});

// Penggantian kode dari sesi aktif; membatasi tebakan kata sandi.
export const recoveryRotateLimit = createLimiter({
  windowMs: HOUR, max: 5, message: TOO_MANY,
  keyFn: (req) => (req.user ? `user:${req.user.id}` : null),
});

export const tokenIpLimit = createLimiter({
  windowMs: HOUR, max: 30, keyFn: byIp, message: TOO_MANY,
});

// Permintaan penghapusan akun (AFF-06).
export const deletionUserLimit = createLimiter({
  windowMs: HOUR, max: 5, message: TOO_MANY,
  keyFn: (req) => (req.user ? `user:${req.user.id}` : null),
});

export const deletionIpLimit = createLimiter({
  windowMs: HOUR, max: 30, keyFn: byIp, message: TOO_MANY,
});

export const deletionEmailLimit = createLimiter({
  windowMs: HOUR, max: 5, keyFn: byEmail, message: TOO_MANY,
});

// Untuk pengujian.
export function resetRateLimits() {
  limiters.forEach((hits) => hits.clear());
}
