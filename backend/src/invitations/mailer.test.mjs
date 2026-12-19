import assert from 'node:assert/strict';
import { test } from 'node:test';

import { createInvitationEmailHtml } from './mailer.mjs';

test('email undangan memuat tautan utuh dan aman dari HTML pengguna', () => {
  const html = createInvitationEmailHtml({
    to: 'budi@contoh.test',
    groupName: 'UKM <b>Robotika</b>',
    inviterName: '<script>x</script>',
    token: 'abc_-123',
    expiresAt: new Date('2026-12-25T18:00:00Z'),
    appUrl: 'https://absenkuy.test/',
  });
  assert.ok(html.includes('https://absenkuy.test/invitations?token=abc_-123<'));
  assert.ok(html.includes('26 Desember 2026'));
  assert.equal(/<script|<b>/.test(html), false);
});
