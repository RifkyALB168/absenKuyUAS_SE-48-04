import readline from 'node:readline';
import { stdin as input, stdout as output } from 'node:process';
import bcrypt from 'bcrypt';
import pool from '../config/database.mjs';

function ask(question) {
  return new Promise((resolve) => {
    output.write(question);
    input.once('data', (data) => resolve(data.toString().trim()));
  });
}

function askHidden(question) {
  return new Promise((resolve) => {
    output.write(question);

    const stdin = process.stdin;
    stdin.setRawMode(true);
    stdin.resume();

    let value = '';

    function onData(char) {
      const key = char.toString();

      if (key === '\r' || key === '\n') {
        stdin.setRawMode(false);
        stdin.pause();
        stdin.removeListener('data', onData);
        output.write('\n');
        resolve(value);
      } else if (key === '\u0003') {
        process.exit(1);
      } else if (key === '\u007f') {
        value = value.slice(0, -1);
      } else {
        value += key;
      }
    }

    stdin.on('data', onData);
  });
}

async function resetPassword() {
  try {
    const email = (await ask('Email Pengurus: ')).toLowerCase();
    const password = await askHidden('Password baru (tidak terlihat): ');

    if (!email || password.length < 6) {
      throw new Error('Email wajib diisi dan password minimal 6 karakter.');
    }

    const passwordHash = await bcrypt.hash(password, 12);

    const [result] = await pool.execute(
      `UPDATE users
       SET password_hash = ?, password_changed_at = NOW()
       WHERE email = ? AND status = 'active'`,
      [passwordHash, email],
    );

    if (result.affectedRows === 0) {
      throw new Error('Akun tidak ditemukan atau tidak aktif.');
    }

    console.log('Password berhasil diperbarui.');
  } catch (error) {
    console.error('Reset password gagal:', error.message);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
}

resetPassword();
