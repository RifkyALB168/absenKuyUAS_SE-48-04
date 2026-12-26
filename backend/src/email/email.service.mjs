import 'dotenv/config';
import nodemailer from 'nodemailer';

// Hanya dipakai modul undangan lama (`src/invitations`), yang tidak lagi dipasang
// di server. Login, pemulihan, dan penghapusan akun tidak mengirim email.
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
