import 'dotenv/config';
import express from 'express';

import pool from './config/database.mjs';
import { authenticate } from './src/auth/auth.middleware.mjs';
import authRouter from './src/auth/auth.routes.mjs';
import authPagesRouter from './src/auth/auth.pages.mjs';
import {
  photoStore,
  upload as multer,
} from './src/storage/index.mjs';

import { registerAttendanceRoute } from './src/attendance/route.mjs';
import { registerEventsRoutes } from './src/events/route.mjs';
import { registerHistoryRoutes } from './src/history/route.mjs';
import { createGroupsRouter } from './src/groups/route.mjs';
import { createJoinRequestsRouter } from './src/groups/join-requests.mjs';
import { createRetiredInvitationsRouter } from './src/invitations/retired.mjs';
import { createLeavesRouter } from './src/leaves/route.mjs';
import { createRecapRouter } from './src/recap/route.mjs';
import { deletionApiRouter, deletionPagesRouter } from './src/privacy/deletion.routes.mjs';
import { jsonErrorHandler } from './src/common/error-handler.mjs';

const app = express();
const PORT = process.env.PORT || 3000;

// Menyediakan koneksi database untuk seluruh route.
app.locals.pool = pool;

app.use(express.json());
app.set('trust proxy', Number(process.env.TRUST_PROXY ?? 0));

// Route autentikasi.
app.use('/auth', authRouter);
app.use(authPagesRouter);
app.use('/me', deletionApiRouter);
app.use(deletionPagesRouter);
// Router API utama.
const apiRouter = express.Router();

registerEventsRoutes(apiRouter, { authenticate, pool });

// Integrasi fitur attendance.
registerAttendanceRoute(apiRouter, {
  authenticate,
  multer,
  pool,
  photoStore,
});

// Integrasi fitur history.
registerHistoryRoutes(apiRouter, {
  authenticate,
  pool,
  photoStore,
  publicBaseUrl: process.env.PUBLIC_BASE_URL,
});

// Daftarkan seluruh endpoint API.
app.use(apiRouter);
// Route UKM dan keanggotaan.
// Kode UKM dan permintaan bergabung dipasang lebih dulu supaya
// `/groups/lookup-code` tidak tertangkap route `/groups/:groupId`.
app.use(createJoinRequestsRouter({ authenticate, pool }));
app.use('/groups', createGroupsRouter({ authenticate, pool }));
// Undangan email diganti kode UKM (KHA-02).
app.use(createRetiredInvitationsRouter({ authenticate }));

// Rekap kegiatan.
app.use(createRecapRouter({ authenticate, pool, photoStore }));

// Pengajuan izin dan sakit.
app.use(createLeavesRouter({ authenticate, multer, pool, photoStore }));

// Pemeriksaan server.
app.get('/health', (req, res) => {
  res.status(200).json({
    status: 'success',
    message: 'absenKuy API is running',
  });
});

// Pemeriksaan koneksi database.
app.get('/health/db', async (req, res) => {
  try {
    const [rows] = await pool.query(
      'SELECT DATABASE() AS database_name'
    );

    res.status(200).json({
      status: 'success',
      message: 'Database connection is healthy',
      database: rows[0].database_name,
    });
  } catch (error) {
    console.error('Database connection error:', error.message);

    res.status(503).json({
      status: 'error',
      message: 'Database connection failed',
    });
  }
});

// Penanganan error tak terduga dalam bentuk JSON.
app.use(jsonErrorHandler);

app.listen(PORT, () => {
  console.log(`absenKuy API berjalan di http://localhost:${PORT}`);
});
