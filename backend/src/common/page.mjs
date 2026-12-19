import express from 'express';
import { escapeHtml } from './html.mjs';

// Pembantu halaman web sederhana untuk tautan email dan halaman publik.
export const formBody = express.urlencoded({ extended: false });

export function pageHeaders(req, res, next) {
  res.set({
    'Cache-Control': 'no-store',
    'Referrer-Policy': 'no-referrer',
    'Content-Security-Policy':
      "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'",
  });
  next();
}

export function page(title, body) {
  return `<!doctype html>
<html lang="id">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${escapeHtml(title)} - absenKuy</title>
<style>
  body { font-family: system-ui, sans-serif; margin: 0; padding: 24px; background: #f7f9fb; color: #111827; line-height: 1.5; }
  main { max-width: 560px; margin: 24px auto; background: #fff; padding: 24px; border-radius: 12px; }
  h1 { font-size: 1.25rem; margin-top: 0; }
  h2 { font-size: 1rem; margin-top: 24px; }
  label { display: block; margin: 16px 0 6px; font-weight: 600; }
  input { width: 100%; box-sizing: border-box; padding: 12px; font-size: 1rem; border: 1px solid #d1d5db; border-radius: 8px; }
  button { width: 100%; margin-top: 20px; padding: 14px; font-size: 1rem; font-weight: 700; color: #fff; background: #b91c1c; border: 0; border-radius: 8px; }
  .error { color: #b91c1c; }
  .muted { color: #4b5563; font-size: 0.9rem; }
</style>
</head>
<body><main>
<h1>${escapeHtml(title)}</h1>
${body}
</main></body></html>`;
}
