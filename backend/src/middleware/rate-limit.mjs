import { rateLimit } from 'express-rate-limit';

// Maksimal 5 percobaan login dalam 15 menit.
export const loginLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 5,
  standardHeaders: 'draft-8',
  legacyHeaders: false,
  message: {
    status: 'error',
    code: 'RATE_LIMIT_EXCEEDED',
    message: 'Terlalu banyak percobaan login. Coba lagi nanti.',
  },
});

// Maksimal 3 permintaan verifikasi ulang dalam 15 menit.
export const resendVerificationLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 3,
  standardHeaders: 'draft-8',
  legacyHeaders: false,
  message: {
    status: 'error',
    code: 'RATE_LIMIT_EXCEEDED',
    message: 'Terlalu banyak permintaan verifikasi. Coba lagi nanti.',
  },
});

// Maksimal 3 permintaan reset password dalam 15 menit.
export const passwordResetLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 3,
  standardHeaders: 'draft-8',
  legacyHeaders: false,
  message: {
    status: 'error',
    code: 'RATE_LIMIT_EXCEEDED',
    message: 'Terlalu banyak permintaan reset password. Coba lagi nanti.',
  },
});
