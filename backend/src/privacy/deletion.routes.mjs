import express from 'express';
import { authenticate } from '../auth/auth.middleware.mjs';
import { sendError } from '../auth/auth.access.mjs';
import { mailerFor, isEmailConfigured } from '../auth/auth.account.mjs';
import {
  deletionUserLimit,
  deletionIpLimit,
  deletionEmailLimit,
  tokenIpLimit,
} from '../auth/auth.rate-limit.mjs';
import { escapeHtml } from '../common/html.mjs';
import { formBody, pageHeaders, page } from '../common/page.mjs';
import {
  DELETION_GRACE_DAYS,
  EVIDENCE_RETENTION_DAYS,
  requestDeletion,
  confirmDeletion,
  cancelDeletion,
  cancelDeletionWithToken,
  getDeletionStatus,
  formatDate,
} from './deletion.service.mjs';

const EMAIL_FORMAT = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const EMAIL_UNAVAILABLE = [
  503,
  'EMAIL_SERVICE_UNAVAILABLE',
  'Layanan email belum tersedia. Coba lagi nanti.',
];

// ---- API untuk aplikasi: dipasang di /me ----
export const deletionApiRouter = express.Router();

// POST /me/deletion-requests
// Meminta penghapusan akun. Pemilik akun harus mengonfirmasi lewat email.
deletionApiRouter.post(
  '/deletion-requests',
  authenticate,
  deletionUserLimit,
  async (req, res) => {
    try {
      if (!isEmailConfigured()) {
        return sendError(res, ...EMAIL_UNAVAILABLE);
      }

      const pool = req.app.locals.pool;

      const outcome = await requestDeletion(
        pool,
        mailerFor(req.app),
        { id: req.user.id, name: req.user.nama, email: req.user.email }
      );

      return res.status(outcome.status === 'scheduled' ? 200 : 201).json({
        status: 'success',
        message:
          outcome.status === 'scheduled'
            ? 'Penghapusan akun sudah dijadwalkan.'
            : 'Kami mengirim email konfirmasi. Buka tautan di email itu untuk melanjutkan.',
        data: outcome,
      });
    } catch (error) {
      console.error('Deletion request error:', error.message);

      return sendError(
        res, 500, 'SERVER_ERROR', 'Gagal memproses permintaan penghapusan akun.'
      );
    }
  }
);

// GET /me/deletion-requests
// Status permintaan: none | pending_confirmation | scheduled.
deletionApiRouter.get('/deletion-requests', authenticate, async (req, res) => {
  try {
    const data = await getDeletionStatus(req.app.locals.pool, req.user.id);

    return res.status(200).json({
      status: 'success',
      message: 'Status penghapusan akun berhasil diambil.',
      data,
    });
  } catch (error) {
    console.error('Deletion status error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR', 'Gagal mengambil status penghapusan akun.'
    );
  }
});

// DELETE /me/deletion-requests
// Membatalkan permintaan selama belum dilaksanakan.
deletionApiRouter.delete('/deletion-requests', authenticate, async (req, res) => {
  try {
    const cancelled = await cancelDeletion(req.app.locals.pool, req.user.id);

    if (!cancelled) {
      return sendError(
        res, 404, 'NOT_FOUND', 'Tidak ada permintaan penghapusan yang aktif.'
      );
    }

    return res.status(200).json({
      status: 'success',
      message: 'Permintaan penghapusan akun dibatalkan.',
    });
  } catch (error) {
    console.error('Deletion cancel error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR', 'Gagal membatalkan permintaan penghapusan akun.'
    );
  }
});

// ---- Halaman web publik: dipasang di root ----
export const deletionPagesRouter = express.Router();

const INVALID_LINK = page(
  'Tautan tidak valid',
  '<p>Tautan ini tidak valid, sudah digunakan, atau sudah kedaluwarsa. Ajukan permintaan baru dari aplikasi absenKuy atau dari halaman <a href="/hapus-akun">hapus akun</a>.</p>'
);

function serverError() {
  return page('Terjadi kesalahan', '<p>Silakan coba lagi nanti.</p>');
}

function readToken(source) {
  return typeof source?.token === 'string' ? source.token.trim() : '';
}

function requestForm(error) {
  return page(
    'Hapus akun absenKuy',
    `${error ? `<p class="error" role="alert">${escapeHtml(error)}</p>` : ''}
<p>Gunakan halaman ini untuk meminta penghapusan akun absenKuy dan data pribadi Anda, termasuk jika aplikasi sudah tidak terpasang. Anda juga bisa memintanya dari menu Profil di aplikasi.</p>

<h2>Cara kerjanya</h2>
<ol>
  <li>Masukkan email akun Anda. Kami mengirim tautan konfirmasi ke email itu untuk memastikan Anda pemilik akun.</li>
  <li>Setelah Anda mengonfirmasi, akun dihapus ${DELETION_GRACE_DAYS} hari kemudian. Sebelum itu Anda dapat membatalkannya.</li>
</ol>

<h2>Data yang dihapus</h2>
<ul>
  <li>Nama, alamat email, dan kata sandi.</li>
  <li>Foto selfie dan koordinat lokasi dari semua presensi Anda.</li>
  <li>Sesi login, undangan, permintaan bergabung UKM, dan keanggotaan UKM (dinonaktifkan).</li>
</ul>

<h2>Data yang tetap disimpan</h2>
<ul>
  <li>Catatan presensi (status kehadiran dan waktu) tanpa nama, email, foto, atau lokasi, supaya rekap kegiatan UKM tetap akurat. Catatan ini tidak dapat dikaitkan lagi dengan Anda.</li>
</ul>

<p class="muted">Foto selfie dan koordinat presensi semua pengguna dihapus otomatis ${EVIDENCE_RETENTION_DAYS} hari setelah presensi.</p>

<form method="post" action="/hapus-akun">
  <label for="email">Email akun</label>
  <input id="email" name="email" type="email" autocomplete="email" required>
  <button type="submit">Kirim email konfirmasi</button>
</form>

<h2>In English</h2>
<p class="muted">Request deletion of your absenKuy account and personal data. We email a confirmation link to the address you enter. After you confirm, the account is deleted ${DELETION_GRACE_DAYS} days later and you can cancel before then. Deleted: name, email, password, selfie photos and location coordinates of your attendance, sessions and UKM memberships. Kept: anonymous attendance records (status and time only) so event summaries stay accurate. Selfie photos and coordinates are automatically deleted ${EVIDENCE_RETENTION_DAYS} days after each attendance.</p>`
  );
}

// GET /hapus-akun
deletionPagesRouter.get('/hapus-akun', pageHeaders, (req, res) => {
  res.send(requestForm());
});

// POST /hapus-akun
// Jawaban selalu sama agar keberadaan akun tidak bocor.
deletionPagesRouter.post(
  '/hapus-akun',
  pageHeaders,
  deletionIpLimit,
  formBody,
  deletionEmailLimit,
  async (req, res) => {
    try {
      const email =
        typeof req.body?.email === 'string' ? req.body.email.trim().toLowerCase() : '';

      if (!EMAIL_FORMAT.test(email)) {
        return res.status(400).send(requestForm('Format email tidak valid.'));
      }

      if (!isEmailConfigured()) {
        return res.status(503).send(
          page('Layanan belum tersedia', '<p>Layanan email belum tersedia. Coba lagi nanti.</p>')
        );
      }

      const pool = req.app.locals.pool;

      const [users] = await pool.execute(
        `SELECT id, name, email, status
         FROM users
         WHERE email = ?
         LIMIT 1`,
        [email]
      );

      const user = users[0];

      if (user && user.status === 'active') {
        await requestDeletion(pool, mailerFor(req.app), user);
      }

      return res.send(
        page(
          'Periksa email Anda',
          '<p>Jika email itu terdaftar, kami telah mengirim tautan konfirmasi penghapusan akun. Tautan berlaku 60 menit.</p>'
        )
      );
    } catch (error) {
      console.error('Public deletion request error:', error.message);
      return res.status(500).send(serverError());
    }
  }
);

// GET /hapus-akun/konfirmasi?token=...
deletionPagesRouter.get('/hapus-akun/konfirmasi', pageHeaders, (req, res) => {
  const token = readToken(req.query);

  if (!token) return res.status(400).send(INVALID_LINK);

  return res.send(
    page(
      'Konfirmasi penghapusan akun',
      `<p>Akun Anda akan dihapus ${DELETION_GRACE_DAYS} hari setelah Anda menekan tombol di bawah. Sebelum itu Anda dapat membatalkannya.</p>
<form method="post" action="/hapus-akun/konfirmasi">
  <input type="hidden" name="token" value="${escapeHtml(token)}">
  <button type="submit">Ya, hapus akun saya</button>
</form>`
    )
  );
});

// POST /hapus-akun/konfirmasi
deletionPagesRouter.post(
  '/hapus-akun/konfirmasi',
  pageHeaders,
  tokenIpLimit,
  formBody,
  async (req, res) => {
    try {
      const token = readToken(req.body);

      const outcome = token
        ? await confirmDeletion(req.app.locals.pool, mailerFor(req.app), token)
        : null;

      if (!outcome) return res.status(400).send(INVALID_LINK);

      return res.send(
        page(
          'Penghapusan akun dijadwalkan',
          `<p>Akun Anda akan dihapus setelah ${escapeHtml(formatDate(outcome.executeAfter))}. Anda dapat membatalkannya sebelum itu lewat tautan di email yang baru kami kirim, atau dari menu Profil di aplikasi.</p>`
        )
      );
    } catch (error) {
      console.error('Confirm deletion page error:', error.message);
      return res.status(500).send(serverError());
    }
  }
);

// GET /hapus-akun/batal?token=...
deletionPagesRouter.get('/hapus-akun/batal', pageHeaders, (req, res) => {
  const token = readToken(req.query);

  if (!token) return res.status(400).send(INVALID_LINK);

  return res.send(
    page(
      'Batalkan penghapusan akun',
      `<p>Tekan tombol di bawah untuk membatalkan penghapusan akun Anda.</p>
<form method="post" action="/hapus-akun/batal">
  <input type="hidden" name="token" value="${escapeHtml(token)}">
  <button type="submit">Batalkan penghapusan</button>
</form>`
    )
  );
});

// POST /hapus-akun/batal
deletionPagesRouter.post(
  '/hapus-akun/batal',
  pageHeaders,
  tokenIpLimit,
  formBody,
  async (req, res) => {
    try {
      const token = readToken(req.body);

      const cancelled = token
        ? await cancelDeletionWithToken(req.app.locals.pool, token)
        : false;

      if (!cancelled) return res.status(400).send(INVALID_LINK);

      return res.send(
        page(
          'Penghapusan dibatalkan',
          '<p>Permintaan penghapusan akun dibatalkan. Akun Anda tetap aktif.</p>'
        )
      );
    } catch (error) {
      console.error('Cancel deletion page error:', error.message);
      return res.status(500).send(serverError());
    }
  }
);
