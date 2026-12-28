import readline from 'node:readline/promises';
import { stdin as input, stdout as output } from 'node:process';
import bcrypt from 'bcrypt';
import pool from '../config/database.mjs';
import { ensureJoinCode, formatJoinCode } from '../src/groups/join-code.mjs';
import { recordAccessChange } from '../src/groups/admin-access.mjs';
import { issueRecoveryCode } from '../src/auth/auth.recovery.service.mjs';

const rl = readline.createInterface({ input, output });

async function ask(question) {
  return (await rl.question(question)).trim();
}

async function provisionUkm() {
  let connection;
  let transactionStarted = false;
  let recoveryCode;

  try {
    console.log('\n=== Provisioning UKM dan Pengurus ===\n');

    const operator = await ask('Identitas Admin/operator: ');
    const groupName = await ask('Nama UKM: ');
    const description = await ask('Deskripsi UKM (boleh kosong): ');
    const managerName = await ask('Nama Pengurus: ');
    const usernameInput = await ask('Username Pengurus: ');
    const nimInput = await ask('NIM Pengurus: ');
    const password = await rl.question('Password awal Pengurus: ');

    const username = usernameInput.toLowerCase();
    const nim = nimInput;

    if (!operator || !groupName || !managerName || !username || !nim || !password) {
      throw new Error(
        'Identitas operator, nama UKM, nama Pengurus, username, NIM, dan password wajib diisi.',
      );
    }

    if (operator.length > 100) {
      throw new Error('Identitas Admin/operator maksimal 100 karakter.');
    }

    if (groupName.length > 100 || managerName.length > 100) {
      throw new Error('Nama UKM dan nama Pengurus maksimal 100 karakter.');
    }

    if (!/^[a-zA-Z0-9._-]{3,50}$/.test(username)) {
      throw new Error(
        'Username harus 3–50 karakter dan hanya boleh berisi huruf, angka, titik, garis bawah, atau tanda hubung.',
      );
    }

    if (!/^[A-Za-z0-9./-]{3,30}$/.test(nim)) {
      throw new Error('NIM wajib 3–30 karakter tanpa spasi; gunakan huruf, angka, titik, garis miring, atau tanda hubung.');
    }

    if (password.length < 6) {
      throw new Error('Password minimal 6 karakter.');
    }

    const passwordHash = await bcrypt.hash(password, 12);

    connection = await pool.getConnection();
    await connection.beginTransaction();
    transactionStarted = true;

    const [existingUsers] = await connection.execute(
      `SELECT id
       FROM users
       WHERE username = ?
       LIMIT 1`,
      [username],
    );

    if (existingUsers.length > 0) {
      throw new Error('Username sudah digunakan akun lain.');
    }

    const [groupResult] = await connection.execute(
      `INSERT INTO user_groups (name, description, status)
       VALUES (?, ?, 'active')`,
      [groupName, description || null],
    );

    const [userResult] = await connection.execute(
      `INSERT INTO users
         (name, username, nim, email, password_hash, status)
       VALUES (?, ?, ?, NULL, ?, 'active')`,
      [managerName, username, nim, passwordHash],
    );

    await connection.execute(
      `INSERT INTO memberships
         (user_id, group_id, role, status, joined_at)
       VALUES (?, ?, 'pengurus_ukm', 'active', ?)`,
      [userResult.insertId, groupResult.insertId, new Date()],
    );

    await recordAccessChange(connection, {
      userId: userResult.insertId,
      groupId: groupResult.insertId,
      operator,
      action: 'grant_pengurus',
      reason: 'Provisioning awal UKM dan Pengurus',
    });

    const joinCode = await ensureJoinCode(connection, groupResult.insertId);

    recoveryCode = await issueRecoveryCode(
      connection,
      userResult.insertId,
      {
        codeType: 'personal',
        actorType: 'admin',
        actorIdentifier: operator,
        action: 'issued',
        reason: 'Provisioning awal akun Pengurus UKM',
      },
    );

    await connection.commit();
    transactionStarted = false;

    console.log('\nProvisioning berhasil.');
    console.log(`ID UKM          : ${groupResult.insertId}`);
    console.log(`Nama UKM        : ${groupName}`);
    console.log(`Kode UKM        : ${formatJoinCode(joinCode)}`);
    console.log(`ID Pengurus     : ${userResult.insertId}`);
    console.log(`Nama Pengurus   : ${managerName}`);
    console.log(`Username        : ${username}`);
    console.log(`NIM             : ${nim}`);
    console.log('Role            : pengurus_ukm');
    console.log('\nKODE PEMULIHAN PRIBADI (TAMPILKAN DAN SIMPAN SEKALI):');
    console.log(recoveryCode);
    console.log('\nKode pemulihan tidak dapat ditampilkan kembali.');
    console.log('Simpan secara aman dan serahkan kepada Pengurus yang bersangkutan.');
    console.log('Password tidak ditampilkan kembali.');
  } catch (error) {
    if (connection && transactionStarted) {
      await connection.rollback();
      transactionStarted = false;
    }

    console.error('\nProvisioning gagal:', error.message);
    process.exitCode = 1;
  } finally {
    if (connection) {
      connection.release();
    }

    rl.close();
    await pool.end();
  }
}

provisionUkm();
