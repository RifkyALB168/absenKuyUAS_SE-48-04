import 'dotenv/config';
import express from 'express';
import pool from './config/database.mjs';
import { authenticate } from './src/auth/auth.middleware.mjs';
import authRouter from './src/auth/auth.routes.mjs';
import { createGroupsRouter } from './src/groups/route.mjs';
import { sendInvitation } from './src/invitations/mailer.mjs';
import { createInvitationsRouter } from './src/invitations/route.mjs';
import { createRecapRouter } from './src/recap/route.mjs';

const app = express();
const PORT = process.env.PORT || 3000;

// Menyediakan koneksi database untuk seluruh route.
app.locals.pool = pool;

app.use(express.json());

// Route autentikasi.
app.use('/auth', authRouter);

// Route UKM dan keanggotaan.
app.use('/groups', createGroupsRouter({ authenticate, pool }));
app.use(createInvitationsRouter({ authenticate, pool, sendInvitation }));

// Rekap kegiatan. Tambahkan photoStore setelah penyimpanan foto tersedia.
app.use(createRecapRouter({ authenticate, pool }));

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

app.listen(PORT, () => {
  console.log(`absenKuy API berjalan di http://localhost:${PORT}`);
});
