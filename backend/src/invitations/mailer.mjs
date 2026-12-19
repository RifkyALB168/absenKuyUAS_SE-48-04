import { sendEmail } from '../email/email.service.mjs';

/**
 * Mengirim undangan lewat layanan email. Melempar error jika gagal, supaya
 * undangan dibatalkan dan Pengurus tahu email tidak terkirim.
 *
 * Untuk pengembangan lokal, `INVITATION_DEV_LOG=true` mencetak token ke konsol
 * tanpa mengirim email.
 */
export async function sendInvitation(invitation) {
  const { to, groupName, token } = invitation;
  if (
    process.env.INVITATION_DEV_LOG === 'true' &&
    process.env.NODE_ENV !== 'production'
  ) {
    console.log(`[DEV] Undangan ${groupName} untuk ${to}, token: ${token}`);
    return;
  }
  if (!process.env.APP_URL) throw new Error('APP_URL belum dikonfigurasi.');
  await sendEmail({
    to,
    subject: `Undangan bergabung ke ${groupName} di absenKuy`,
    html: createInvitationEmailHtml({
      ...invitation,
      appUrl: process.env.APP_URL,
    }),
  });
}

export function createInvitationEmailHtml({
  to,
  groupName,
  inviterName,
  token,
  expiresAt,
  appUrl,
}) {
  const url = `${appUrl.replace(/\/+$/, '')}/invitations?token=${encodeURIComponent(token)}`;
  const expires = new Intl.DateTimeFormat('id-ID', {
    dateStyle: 'long',
    timeZone: 'Asia/Jakarta',
  }).format(expiresAt);

  // Tautan ditulis utuh karena penerima menempelkannya di aplikasi.
  return `
    <div>
      <h2>Undangan ${escapeHtml(groupName)}</h2>
      <p>${escapeHtml(inviterName)} mengundang Anda bergabung ke
        ${escapeHtml(groupName)} di absenKuy.</p>
      <ol>
        <li>Masuk ke aplikasi absenKuy dengan email ${escapeHtml(to)}.</li>
        <li>Di Beranda, ketuk ikon undangan.</li>
        <li>Tempel tautan ini: ${escapeHtml(url)}</li>
      </ol>
      <p>Undangan berlaku sampai ${expires}. Jika Anda tidak mengenal
        pengundangnya, abaikan email ini.</p>
      <p>Tim absenKuy</p>
    </div>
  `;
}

// Nama berasal dari input pengguna.
function escapeHtml(value) {
  return String(value).replace(/[&<>"']/g, (char) => `&#${char.charCodeAt(0)};`);
}
