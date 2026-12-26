#!/usr/bin/env bash
# Backup database dan foto bukti. Dijalankan root lewat cron, lihat
# docs/operasional-server.md. Pemakaian: backup.sh [folder tujuan]
set -euo pipefail
umask 077

backend="$(cd "$(dirname "$0")/.." && pwd)"
target="${1:-/var/backups/absenkuy}"
keep_days=14
database="$(grep -m1 '^DB_NAME=' "$backend/.env" | cut -d= -f2- | tr -d "\"'\r ")"
name="absenkuy-$(date -u +%Y%m%d-%H%M%S)"

mkdir -p "$target"
work="$(mktemp -d "$target/.proses-XXXXXX")"
trap 'rm -rf "$work"' EXIT

mariadb-dump --single-transaction --routines --triggers "$database" > "$work/database.sql"
tail -1 "$work/database.sql" | grep -q 'Dump completed'

# Foto dicadangkan setelah database, jadi setiap foto yang tercatat ikut
# tersimpan. tar kode 1 berarti ada file yang berubah saat dibaca.
mkdir -p "$backend/uploads"
tar -cf "$work/uploads.tar" -C "$backend" uploads || [ $? -eq 1 ]

tar -czf "$work/$name.tar.gz" -C "$work" database.sql uploads.tar
mv "$work/$name.tar.gz" "$target/$name.tar.gz"

# Backup lama baru dihapus setelah yang baru berhasil dibuat.
find "$target" -maxdepth 1 -name 'absenkuy-*.tar.gz' -mtime +"$keep_days" -delete
echo "Backup selesai: $target/$name.tar.gz ($(du -h "$target/$name.tar.gz" | cut -f1))"
