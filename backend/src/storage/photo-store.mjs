import { randomUUID } from 'node:crypto';
import { mkdir, readFile, unlink, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const currentDirectory = path.dirname(fileURLToPath(import.meta.url));

// Lokasi penyimpanan berada di backend/uploads/attendance.
const storageDirectory = path.resolve(
  currentDirectory,
  '../../uploads/attendance',
);

const allowedMimeTypes = new Set([
  'image/jpeg',
  'image/png',
  'image/webp',
]);

const extensions = {
  'image/jpeg': '.jpg',
  'image/png': '.png',
  'image/webp': '.webp',
};

async function ensureStorageDirectory() {
  await mkdir(storageDirectory, { recursive: true });
}

function getSafeFilePath(key) {
  if (
    typeof key !== 'string' ||
    !/^[0-9a-f-]{36}\.(jpg|png|webp)$/.test(key)
  ) {
    throw new Error('ID file tidak valid');
  }

  return path.join(storageDirectory, key);
}

const photoStore = {
  async put(buffer, mimeType) {
    if (!Buffer.isBuffer(buffer) || buffer.length === 0) {
      throw new Error('File gambar tidak valid');
    }

    if (!allowedMimeTypes.has(mimeType)) {
      throw new Error('Format gambar tidak didukung');
    }

    await ensureStorageDirectory();

    const key = `${randomUUID()}${extensions[mimeType]}`;
    const filePath = getSafeFilePath(key);

    await writeFile(filePath, buffer, { flag: 'wx' });

    return key;
  },

  async get(key) {
    const filePath = getSafeFilePath(key);

    try {
      const buffer = await readFile(filePath);
      const extension = path.extname(key);

      const mimeType = {
        '.jpg': 'image/jpeg',
        '.png': 'image/png',
        '.webp': 'image/webp',
      }[extension];

      return { buffer, mimeType };
    } catch (error) {
      if (error.code === 'ENOENT') {
        return null;
      }

      throw error;
    }
  },

  async remove(key) {
    const filePath = getSafeFilePath(key);

    try {
      await unlink(filePath);
    } catch (error) {
      if (error.code !== 'ENOENT') {
        throw error;
      }
    }
  },
};

export default photoStore;
