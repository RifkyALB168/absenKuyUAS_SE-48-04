import express from 'express';

import { authenticate } from './auth.middleware.mjs';
import { sendError } from './auth.access.mjs';
import {
  recoveryIpLimit,
  recoveryUsernameLimit,
  recoveryRotateLimit,
} from './auth.rate-limit.mjs';
import {
  resetPasswordWithRecoveryCode,
  rotateRecoveryCode,
} from './auth.recovery.service.mjs';

const router = express.Router();

const MIN_PASSWORD_LENGTH = 6;

const isFilled = (value) => typeof value === 'string' && value.trim() !== '';

// POST /auth/reset-password
// Body: { username, code, password }.
router.post(
  '/reset-password',
  recoveryIpLimit,
  recoveryUsernameLimit,
  async (req, res) => {
    const { username, code, password } = req.body ?? {};

    if (!isFilled(username) || !isFilled(code) || typeof password !== 'string') {
      return sendError(
        res, 400, 'VALIDATION_ERROR',
        'Username, kode pemulihan, dan password baru wajib diisi.',
      );
    }

    // Divalidasi sebelum kode dipakai agar kode tidak hangus karena salah ketik.
    if (password.length < MIN_PASSWORD_LENGTH) {
      return sendError(
        res, 400, 'VALIDATION_ERROR',
        `Password minimal ${MIN_PASSWORD_LENGTH} karakter.`,
      );
    }

    try {
      const ok = await resetPasswordWithRecoveryCode(req.app.locals.pool, {
        username: username.trim().toLowerCase(),
        code,
        newPassword: password,
      });

      if (!ok) {
        return sendError(
          res, 400, 'RECOVERY_INVALID',
          'Username atau kode pemulihan tidak valid.',
        );
      }

      return res.status(200).json({
        status: 'success',
        message: 'Password berhasil diubah. Silakan masuk kembali.',
      });
    } catch (error) {
      console.error('Reset password error:', error.message);
      return sendError(
        res, 500, 'SERVER_ERROR', 'Gagal mengatur ulang password.',
      );
    }
  },
);

// POST /auth/recovery-code (kontrak PRD v1.2; /rotate adalah alias)
// Body: { password }. Membatalkan kode lama dan menampilkan kode baru sekali.
router.post(
  ['/recovery-code', '/recovery-code/rotate'],
  authenticate,
  recoveryRotateLimit,
  async (req, res) => {
    const password = req.body?.password;

    if (typeof password !== 'string' || !password) {
      return sendError(
        res, 400, 'VALIDATION_ERROR', 'Password saat ini wajib diisi.',
      );
    }

    try {
      const recoveryCode = await rotateRecoveryCode(
        req.app.locals.pool, req.user.id, password,
      );

      if (!recoveryCode) {
        return sendError(
          res, 401, 'INVALID_CREDENTIALS', 'Password saat ini salah.',
        );
      }

      res.set('Cache-Control', 'no-store');
      return res.status(200).json({
        status: 'success',
        message: 'Kode pemulihan baru dibuat. Kode lama tidak berlaku lagi.',
        data: { recoveryCode },
      });
    } catch (error) {
      console.error('Rotate recovery code error:', error.message);
      return sendError(
        res, 500, 'SERVER_ERROR', 'Gagal membuat kode pemulihan.',
      );
    }
  },
);

export default router;
