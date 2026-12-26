import express from 'express';
import { authenticate } from '../auth/auth.middleware.mjs';
import { sendError } from '../auth/auth.access.mjs';
import {
  deletionUserLimit,
  deletionIpLimit,
  recoveryUsernameLimit,
} from '../auth/auth.rate-limit.mjs';
import { escapeHtml } from '../common/html.mjs';
import { formBody, pageHeaders, page } from '../common/page.mjs';
import {
  DELETION_GRACE_DAYS,
  EVIDENCE_RETENTION_DAYS,
  scheduleDeletionWithRecoveryCode,
  cancelDeletion,
  getDeletionStatus,
  formatDate,
} from './deletion.service.mjs';

const INVALID_CREDENTIALS =
  'Username atau kode pemulihan tidak valid, sudah digunakan, atau akun tidak aktif.';

function serverError() {
  return page('Terjadi kesalahan', '<p>Silakan coba lagi nanti.</p>');
}

function readCredential(source, key) {
  return typeof source?.[key] === 'string' ? source[key].trim() : '';
}

// ---- API untuk aplikasi: dipasang di /me ----
export const deletionApiRouter = express.Router();

// POST /me/deletion-requests
// Pengguna yang login membuktikan kepemilikan dengan kode pemulihan.
deletionApiRouter.post(
  '/deletion-requests',
  authenticate,
  deletionUserLimit,
  async (req, res) => {
    try {
      const code = readCredential(req.body, 'code');

      const outcome = await scheduleDeletionWithRecoveryCode(
        req.app.locals.pool,
        { username: req.user.username, code },
      );

      if (!outcome) {
        return sendError(
          res, 400, 'INVALID_RECOVERY_CODE', INVALID_CREDENTIALS,
        );
      }

      return res.status(201).json({
        status: 'success',
        message: 'Penghapusan akun dijadwalkan. Anda masih dapat membatalkannya selama masa tunggu.',
        data: {
          status: 'scheduled',
          executeAfter: outcome.executeAfter,
        },
      });
    } catch (error) {
      console.error('Deletion request error:', error.message);

      return sendError(
        res, 500, 'SERVER_ERROR', 'Gagal memproses permintaan penghapusan akun.',
      );
    }
  },
);

// GET /me/deletion-requests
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
      res, 500, 'SERVER_ERROR', 'Gagal mengambil status penghapusan akun.',
    );
  }
});

// DELETE /me/deletion-requests
deletionApiRouter.delete('/deletion-requests', authenticate, async (req, res) => {
  try {
    const cancelled = await cancelDeletion(req.app.locals.pool, req.user.id);

    if (!cancelled) {
      return sendError(
        res, 404, 'NOT_FOUND', 'Tidak ada permintaan penghapusan yang aktif.',
      );
    }

    return res.status(200).json({
      status: 'success',
      message: 'Permintaan penghapusan akun dibatalkan.',
    });
  } catch (error) {
    console.error('Deletion cancel error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR', 'Gagal membatalkan permintaan penghapusan akun.',
    );
  }
});

// ---- Halaman web publik: dipasang di root ----
export const deletionPagesRouter = express.Router();

function requestForm(error = '') {
  return page(
    'Hapus akun absenKuy',
    `${error ? `<p class="error" role="alert">${escapeHtml(error)}</p>` : ''}
<p>Gunakan halaman ini untuk meminta penghapusan akun dan data pribadi absenKuy, termasuk jika aplikasi sudah tidak terpasang. Anda juga dapat mengajukannya dari menu Profil di aplikasi.</p>

<h2>Verifikasi kepemilikan akun</h2>
<p>Masukkan username dan kode pemulihan pribadi yang diberikan saat registrasi atau saat kode pemulihan dirotasi. Kode hanya dapat digunakan satu kali.</p>

<h2>Proses penghapusan</h2>
<ol>
  <li>Setelah kode pemulihan berhasil diverifikasi, penghapusan akun dijadwalkan ${DELETION_GRACE_DAYS} hari kemudian.</li>
  <li>Selama masa tunggu, Anda dapat membatalkan permintaan dari menu Profil di aplikasi.</li>
  <li>Setelah masa tunggu berakhir, data pribadi akun akan dianonimkan dan akses UKM dinonaktifkan.</li>
</ol>

<h2>Data yang dihapus atau dianonimkan</h2>
<ul>
  <li>Nama, username, NIM, email, dan kata sandi.</li>
  <li>Foto selfie dan koordinat lokasi dari presensi.</li>
  <li>Sesi login, kode pemulihan, undangan, permintaan bergabung UKM, dan keanggotaan UKM (dinonaktifkan).</li>
</ul>

<h2>Data yang tetap disimpan</h2>
<ul>
  <li>Catatan presensi berupa status kehadiran dan waktu tanpa identitas, foto, atau lokasi, untuk menjaga rekap kegiatan UKM.</li>
</ul>

<p class="muted">Foto selfie dan koordinat presensi dihapus otomatis ${EVIDENCE_RETENTION_DAYS} hari setelah presensi.</p>

<form method="post" action="/hapus-akun">
  <label for="username">Username</label>
  <input id="username" name="username" type="text" autocomplete="username" required maxlength="50">
  <label for="code">Kode pemulihan pribadi</label>
  <input id="code" name="code" type="password" autocomplete="off" required>
  <button type="submit">Verifikasi dan jadwalkan penghapusan</button>
</form>

<h2>In English</h2>
<p class="muted">Enter your username and personal recovery code to verify account ownership. The code can only be used once. After successful verification, account deletion is scheduled ${DELETION_GRACE_DAYS} days later. You can cancel it from the app's Profile menu during this period. Deleted or anonymized: name, username, student ID, email, password, recovery codes, selfie photos, location coordinates and UKM access. Kept: anonymous attendance status and timestamps for event summaries. Selfie photos and coordinates are automatically deleted ${EVIDENCE_RETENTION_DAYS} days after each attendance.</p>`,
  );
}


// GET /hapus-akun
deletionPagesRouter.get('/hapus-akun', pageHeaders, (req, res) => {
  res.send(requestForm());
});

// POST /hapus-akun
deletionPagesRouter.post(
  '/hapus-akun',
  pageHeaders,
  deletionIpLimit,
  formBody,
  recoveryUsernameLimit,
  async (req, res) => {
    try {
      const username = readCredential(req.body, 'username');
      const code = readCredential(req.body, 'code');

      const outcome = await scheduleDeletionWithRecoveryCode(
        req.app.locals.pool,
        { username, code },
      );

      if (!outcome) {
        return res.status(400).send(requestForm(INVALID_CREDENTIALS));
      }

      return res.send(
        page(
          'Penghapusan akun dijadwalkan',
          `<p>Penghapusan akun Anda dijadwalkan setelah ${escapeHtml(formatDate(outcome.executeAfter))}.</p>
<p>Anda masih dapat membatalkannya melalui menu Profil di aplikasi absenKuy sebelum tanggal tersebut.</p>`,
        ),
      );
    } catch (error) {
      console.error('Public deletion request error:', error.message);
      return res.status(500).send(serverError());
    }
  },
);
