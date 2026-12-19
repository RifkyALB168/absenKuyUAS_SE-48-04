import 'dotenv/config';
import nodemailer from 'nodemailer';
import { escapeHtml } from '../common/html.mjs';

function getTransporter() {
  const {
    SMTP_HOST,
    SMTP_PORT,
    SMTP_SECURE,
    SMTP_USER,
    SMTP_PASS,
  } = process.env;

  if (!SMTP_HOST || !SMTP_PORT || !SMTP_USER || !SMTP_PASS) {
    throw new Error('Konfigurasi SMTP belum lengkap.');
  }

  return nodemailer.createTransport({
    host: SMTP_HOST,
    port: Number(SMTP_PORT),
    secure: SMTP_SECURE === 'true',
    auth: {
      user: SMTP_USER,
      pass: SMTP_PASS,
    },
  });
}

// True jika semua konfigurasi email yang dibutuhkan tersedia.
export function isEmailConfigured() {
  return Boolean(
    process.env.SMTP_HOST &&
      process.env.SMTP_PORT &&
      process.env.SMTP_USER &&
      process.env.SMTP_PASS &&
      process.env.APP_URL
  );
}

export async function sendEmail({ to, subject, html }) {
  if (!to || !subject || !html) {
    throw new Error('Penerima, subjek, dan isi email wajib diisi.');
  }

  const transporter = getTransporter();

  const info = await transporter.sendMail({
    from: process.env.SMTP_FROM || process.env.SMTP_USER,
    to,
    subject,
    html,
  });

  // Hanya ada untuk akun uji Ethereal; untuk SMTP lain nilainya false.
  const previewUrl = nodemailer.getTestMessageUrl(info);
  if (previewUrl) console.log('Pratinjau email:', previewUrl);

  return info;
}

export async function verifyEmailConnection() {
  const transporter = getTransporter();
  return transporter.verify();
}

function emailLayout({ title, nama, intro, url, label, outro }) {
  return `
    <div>
      <h2>${escapeHtml(title)}</h2>
      <p>Halo ${escapeHtml(nama)},</p>
      <p>${escapeHtml(intro)}</p>
      <p>
        <a href="${escapeHtml(url)}">
          ${escapeHtml(label)}
        </a>
      </p>
      <p>Tautan ini hanya dapat digunakan satu kali dan memiliki masa berlaku terbatas.</p>
      <p>${escapeHtml(outro)}</p>
      <p>Tim absenKuy</p>
    </div>
  `;
}

export function createVerificationEmailHtml({ nama, token }) {
  if (!nama || !token) {
    throw new Error('Nama dan token verifikasi wajib diisi.');
  }

  return emailLayout({
    title: 'Verifikasi Email absenKuy',
    nama,
    intro: 'Silakan klik tautan berikut untuk memverifikasi alamat email Anda:',
    url: `${process.env.APP_URL}/verify-email?token=${encodeURIComponent(token)}`,
    label: 'Verifikasi Email',
    outro: 'Jika Anda tidak merasa melakukan pendaftaran, abaikan email ini.',
  });
}

export function createPasswordResetEmailHtml({ nama, token }) {
  if (!nama || !token) {
    throw new Error('Nama dan token reset wajib diisi.');
  }

  return emailLayout({
    title: 'Atur Ulang Kata Sandi absenKuy',
    nama,
    intro: 'Kami menerima permintaan untuk mengatur ulang kata sandi akun Anda. Klik tautan berikut untuk memilih kata sandi baru:',
    url: `${process.env.APP_URL}/reset-password?token=${encodeURIComponent(token)}`,
    label: 'Atur Ulang Kata Sandi',
    outro: 'Jika Anda tidak meminta ini, abaikan email ini. Kata sandi Anda tidak berubah.',
  });
}
