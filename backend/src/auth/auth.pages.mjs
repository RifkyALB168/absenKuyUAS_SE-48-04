import express from 'express';
import { escapeHtml } from '../common/html.mjs';
import {
  verifyEmailWithToken,
  resetPasswordWithToken,
  MIN_PASSWORD_LENGTH,
} from './auth.account.mjs';
import { tokenIpLimit } from './auth.rate-limit.mjs';

// Halaman web tujuan tautan di email. Tautan hanya membuka formulir; token baru
// dipakai setelah tombol ditekan, supaya pemindai tautan email tidak menghabiskannya.
const router = express.Router();

const formBody = express.urlencoded({ extended: false });

function pageHeaders(req, res, next) {
  res.set({
    'Cache-Control': 'no-store',
    'Referrer-Policy': 'no-referrer',
    'Content-Security-Policy':
      "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'",
  });
  next();
}

function page(title, body) {
  return `<!doctype html>
<html lang="id">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${escapeHtml(title)} - absenKuy</title>
<style>
  body { font-family: system-ui, sans-serif; margin: 0; padding: 24px; background: #f7f9fb; color: #111827; }
  main { max-width: 420px; margin: 40px auto; background: #fff; padding: 24px; border-radius: 12px; }
  h1 { font-size: 1.25rem; margin-top: 0; }
  label { display: block; margin: 16px 0 6px; font-weight: 600; }
  input { width: 100%; box-sizing: border-box; padding: 12px; font-size: 1rem; border: 1px solid #d1d5db; border-radius: 8px; }
  button { width: 100%; margin-top: 20px; padding: 14px; font-size: 1rem; font-weight: 700; color: #fff; background: #2563eb; border: 0; border-radius: 8px; }
  .error { color: #b91c1c; }
</style>
</head>
<body><main>
<h1>${escapeHtml(title)}</h1>
${body}
</main></body></html>`;
}

function readToken(source) {
  return typeof source?.token === 'string' ? source.token.trim() : '';
}

const INVALID_LINK = page(
  'Tautan tidak valid',
  '<p>Tautan ini tidak valid, sudah digunakan, atau sudah kedaluwarsa. Minta tautan baru dari aplikasi absenKuy.</p>'
);

function resetForm(token, error) {
  return page(
    'Atur ulang kata sandi',
    `${error ? `<p class="error" role="alert">${escapeHtml(error)}</p>` : ''}
<form method="post" action="/reset-password">
  <input type="hidden" name="token" value="${escapeHtml(token)}">
  <label for="password">Kata sandi baru</label>
  <input id="password" name="password" type="password" minlength="${MIN_PASSWORD_LENGTH}" autocomplete="new-password" required>
  <label for="confirm">Ulangi kata sandi baru</label>
  <input id="confirm" name="confirm" type="password" minlength="${MIN_PASSWORD_LENGTH}" autocomplete="new-password" required>
  <button type="submit">Simpan kata sandi</button>
</form>`
  );
}

// GET /verify-email?token=...
router.get('/verify-email', pageHeaders, (req, res) => {
  const token = readToken(req.query);

  if (!token) return res.status(400).send(INVALID_LINK);

  return res.send(
    page(
      'Verifikasi email',
      `<p>Tekan tombol di bawah untuk memverifikasi email Anda.</p>
<form method="post" action="/verify-email">
  <input type="hidden" name="token" value="${escapeHtml(token)}">
  <button type="submit">Verifikasi email saya</button>
</form>`
    )
  );
});

// POST /verify-email
router.post('/verify-email', pageHeaders, tokenIpLimit, formBody, async (req, res) => {
  try {
    const token = readToken(req.body);

    if (!token || !(await verifyEmailWithToken(req.app.locals.pool, token))) {
      return res.status(400).send(INVALID_LINK);
    }

    return res.send(
      page(
        'Email terverifikasi',
        '<p>Email Anda berhasil diverifikasi. Kembali ke aplikasi absenKuy lalu tekan "Saya sudah verifikasi".</p>'
      )
    );
  } catch (error) {
    console.error('Verify email page error:', error.message);
    return res.status(500).send(page('Terjadi kesalahan', '<p>Silakan coba lagi nanti.</p>'));
  }
});

// GET /reset-password?token=...
router.get('/reset-password', pageHeaders, (req, res) => {
  const token = readToken(req.query);

  if (!token) return res.status(400).send(INVALID_LINK);

  return res.send(resetForm(token));
});

// POST /reset-password
router.post('/reset-password', pageHeaders, tokenIpLimit, formBody, async (req, res) => {
  try {
    const token = readToken(req.body);
    const password = typeof req.body?.password === 'string' ? req.body.password : '';
    const confirm = typeof req.body?.confirm === 'string' ? req.body.confirm : '';

    if (!token) return res.status(400).send(INVALID_LINK);

    // Validasi sebelum token dipakai agar tautan tidak hangus karena salah ketik.
    if (password.length < MIN_PASSWORD_LENGTH) {
      return res.status(400).send(
        resetForm(token, `Kata sandi minimal ${MIN_PASSWORD_LENGTH} karakter.`)
      );
    }

    if (password !== confirm) {
      return res.status(400).send(resetForm(token, 'Kata sandi tidak sama.'));
    }

    if (!(await resetPasswordWithToken(req.app.locals.pool, token, password))) {
      return res.status(400).send(INVALID_LINK);
    }

    return res.send(
      page(
        'Kata sandi diperbarui',
        '<p>Kata sandi berhasil diubah. Semua perangkat akan keluar otomatis. Masuk kembali di aplikasi absenKuy dengan kata sandi baru.</p>'
      )
    );
  } catch (error) {
    console.error('Reset password page error:', error.message);
    return res.status(500).send(page('Terjadi kesalahan', '<p>Silakan coba lagi nanti.</p>'));
  }
});

export default router;
