
import express from 'express';

const app = express();
const PORT = process.env.PORT || 3000;

// Middleware untuk membaca request JSON
app.use(express.json());

// Endpoint pemeriksaan server
app.get('/health', (req, res) => {
  res.status(200).json({
    status: 'success',
    message: 'absenKuy API is running',
  });
});

// Menjalankan server
app.listen(PORT, () => {
  console.log(`absenKuy API berjalan di http://localhost:${PORT}`);
});
