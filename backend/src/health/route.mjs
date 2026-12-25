import express from 'express';

export function createHealthRouter({ pool }) {
  const router = express.Router();

  // Memeriksa apakah API aktif.
  router.get('/health', (req, res) => {
    res.status(200).json({
      status: 'success',
      message: 'absenKuy API is running',
    });
  });

  // Memeriksa koneksi database.
  router.get('/health/db', async (req, res) => {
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

  return router;
}