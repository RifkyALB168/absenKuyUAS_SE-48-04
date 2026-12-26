import readline from 'node:readline/promises';
import { stdin as input, stdout as output } from 'node:process';
import bcrypt from 'bcrypt';
import pool from '../config/database.mjs';
import { ensureJoinCode, formatJoinCode } from '../src/groups/join-code.mjs';

const rl = readline.createInterface({ input, output });

async function ask(question) {
  return (await rl.question(question)).trim();
}

async function provisionUkm() {
  let connection;

  try {
    console.log('\n=== Provisioning UKM dan Pengurus ===\n');

    const groupName = await ask('Nama UKM: ');
    const description = await ask('Deskripsi UKM (boleh kosong): ');
    const managerName = await ask('Nama Pengurus: ');
    const email = (await ask('Email Pengurus: ')).toLowerCase();
    const password = await ask('Password awal Pengurus: ');

    if (!groupName || !managerName || !email || !password) {
      throw new Error('Nama UKM, nama Pengurus, email, dan password wajib diisi.');
    }

    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      throw new Error('Format email tidak valid.');
    }

    if (password.length < 6) {
      throw new Error('Password minimal 6 karakter.');
    }

    const passwordHash = await bcrypt.hash(password, 12);

    connection = await pool.getConnection();
    await connection.beginTransaction();

    // Cegah pembuatan akun dengan email yang sudah terdaftar.
    const [existingUsers] = await connection.execute(
      'SELECT id FROM users WHERE email = ? LIMIT 1',
      [email],
    );

    if (existingUsers.length > 0) {
      throw new Error('Email sudah terdaftar. Gunakan email lain.');
    }

    // Buat data UKM.
    const [groupResult] = await connection.execute(
      `INSERT INTO user_groups (name, description, status)
       VALUES (?, ?, 'active')`,
      [groupName, description || null],
    );

    // Buat akun Pengurus.
    const [userResult] = await connection.execute(
      `INSERT INTO users (name, email, password_hash, status, email_verified_at)
       VALUES (?, ?, ?, 'active', NOW())`,
      [managerName, email, passwordHash],
    );

    // Hubungkan akun dengan UKM sebagai Pengurus.
    await connection.execute(
      `INSERT INTO memberships
       (user_id, group_id, role, status, joined_at)
       VALUES (?, ?, 'pengurus_ukm', 'active', NOW())`,
      [userResult.insertId, groupResult.insertId],
    );

    // Kode UKM permanen dibuat sekali bersama UKM-nya.
    const joinCode = await ensureJoinCode(connection, groupResult.insertId);

    await connection.commit();

    console.log('\nProvisioning berhasil.');
    console.log(`ID UKM       : ${groupResult.insertId}`);
    console.log(`Kode UKM     : ${formatJoinCode(joinCode)}`);
    console.log(`ID Pengurus  : ${userResult.insertId}`);
    console.log(`Nama UKM     : ${groupName}`);
    console.log(`Email        : ${email}`);
    console.log('Role         : pengurus_ukm');
    console.log('\nPassword tidak ditampilkan kembali.');
  } catch (error) {
    if (connection) {
      await connection.rollback();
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
