import express from 'express';

/**
 * Undangan email sudah diganti kode UKM permanen (KHA-02, PRD revisi tanpa
 * email). Router ini menggantikan `createInvitationsRouter` di server supaya
 * aplikasi lama mendapat jawaban yang jelas, bukan 404.
 *
 * Undangan yang belum diterima dicabut oleh migrasi 010. Keanggotaan yang
 * terbentuk dari undangan tetap berlaku.
 */
export const invitationsReplacedMessage =
  'Undangan email sudah tidak dipakai. Minta Kode UKM ke Pengurus, lalu ' +
  'masukkan di menu Gabung UKM.';

export function createRetiredInvitationsRouter({ authenticate }) {
  const router = express.Router();
  const replaced = (req, res) =>
    res.status(410).json({
      code: 'INVITATIONS_REPLACED',
      message: invitationsReplacedMessage,
    });

  router.all('/groups/:groupId/invitations', authenticate, replaced);
  router.all('/groups/:groupId/invitations/:invitationId', authenticate, replaced);
  router.post('/invitations/preview', authenticate, replaced);
  router.post('/invitations/accept', authenticate, replaced);

  return router;
}
