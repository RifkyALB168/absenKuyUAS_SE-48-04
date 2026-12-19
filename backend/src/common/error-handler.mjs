/** Menjawab error tak terduga sebagai JSON tanpa membocorkan detailnya. */
export function jsonErrorHandler(error, req, res, next) {
  if (res.headersSent) return next(error);
  console.error(`${req.method} ${req.baseUrl}${req.path}:`, error.message);
  return res.status(500).json({
    code: 'SERVER_ERROR',
    message: 'Terjadi kesalahan pada server.',
  });
}
