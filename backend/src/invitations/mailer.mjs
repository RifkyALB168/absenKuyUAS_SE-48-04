/**
 * Pengirim undangan sementara sampai layanan email tersedia (Affan, M1).
 *
 * Ganti isi fungsi ini dengan pengiriman email. Lempar error jika gagal supaya
 * undangan dibatalkan dan Pengurus tahu email tidak terkirim.
 *
 * Untuk pengembangan lokal, `INVITATION_DEV_LOG=true` mencetak token ke konsol.
 */
export async function sendInvitation({ to, groupName, token }) {
  if (
    process.env.INVITATION_DEV_LOG === 'true' &&
    process.env.NODE_ENV !== 'production'
  ) {
    console.log(`[DEV] Undangan ${groupName} untuk ${to}, token: ${token}`);
    return;
  }
  throw new Error('Layanan email belum dikonfigurasi.');
}
