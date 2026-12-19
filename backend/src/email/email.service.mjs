import 'dotenv/config';
import nodemailer from 'nodemailer';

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

export async function sendEmail({ to, subject, html }) {
  if (!to || !subject || !html) {
    throw new Error('Penerima, subjek, dan isi email wajib diisi.');
  }

  const transporter = getTransporter();

  return transporter.sendMail({
    from: process.env.SMTP_FROM || process.env.SMTP_USER,
    to,
    subject,
    html,
  });
}

export async function verifyEmailConnection() {
  const transporter = getTransporter();
  return transporter.verify();
}

// Nama berasal dari input pengguna, jadi harus di-escape sebelum masuk HTML.
function escapeHtml(value) {
  return String(value)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');
}

export function createVerificationEmailHtml({ nama, token }) {
  if (!nama || !token) {
    throw new Error('Nama dan token verifikasi wajib diisi.');
  }

  const verificationUrl =
    `${process.env.APP_URL}/verify-email?token=${encodeURIComponent(token)}`;

  return `
    <div>
      <h2>Verifikasi Email absenKuy</h2>
      <p>Halo ${escapeHtml(nama)},</p>
      <p>Silakan klik tautan berikut untuk memverifikasi alamat email Anda:</p>
      <p>
        <a href="${escapeHtml(verificationUrl)}">
          Verifikasi Email
        </a>
      </p>
      <p>Tautan ini hanya dapat digunakan satu kali dan memiliki masa berlaku terbatas.</p>
      <p>Jika Anda tidak merasa melakukan pendaftaran, abaikan email ini.</p>
      <p>Tim absenKuy</p>
    </div>
  `;
}


export function createPasswordResetEmailHtml({ nama, token }) {
  if (!nama || !token) {
    throw new Error('Nama dan token reset password wajib diisi.');
  }

  const resetUrl =
    `${process.env.APP_URL}/reset-password?token=${encodeURIComponent(token)}`;

  return `
    <div>
      <h2>Reset Password absenKuy</h2>
      <p>Halo ${nama},</p>
      <p>Kami menerima permintaan untuk mengatur ulang password akun Anda.</p>
      <p>
        <a href="${resetUrl}">
          Atur Ulang Password
        </a>
      </p>
      <p>Tautan ini hanya dapat digunakan satu kali dan memiliki masa berlaku terbatas.</p>
      <p>Jika Anda tidak meminta reset password, abaikan email ini.</p>
      <p>Tim absenKuy</p>
    </div>
  `;
}
