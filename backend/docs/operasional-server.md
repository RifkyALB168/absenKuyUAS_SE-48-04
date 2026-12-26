# Operasional server (AFF-01)

PIC: Affan. Server: Ubuntu 24.04, MariaDB 10.11, nginx dengan sertifikat Certbot, dan layanan systemd `absenkuy-backend`. Alamat API: `https://api.absenkuy.site`. Contoh di bawah memakai folder `~/absenKuyUAS_SE-48-04/backend`.

## Memperbarui kode

```bash
sudo ~/absenKuyUAS_SE-48-04/backend/scripts/backup.sh
cd ~/absenKuyUAS_SE-48-04 && git pull --ff-only
cd backend && npm ci --omit=dev && npm run migrate
sudo systemctl restart absenkuy-backend
curl -s https://api.absenkuy.site/health/db
```

Jangan mengubah kode langsung di server. Bila salah satu langkah gagal, berhenti dan jangan menjalankan langkah berikutnya.

## Tugas berkala

Isi `/etc/cron.d/absenkuy` (jam server UTC, jadi 02.00 dan 03.00 WIB):

```
0 19 * * * root /home/azureuser/absenKuyUAS_SE-48-04/backend/scripts/backup.sh 2>&1 | logger -t absenkuy-backup
0 20 * * * azureuser cd /home/azureuser/absenKuyUAS_SE-48-04/backend && node scripts/run-retention.mjs 2>&1 | logger -t absenkuy-retensi
*/5 * * * * azureuser curl -fsS -m 10 -o /dev/null http://localhost:3000/health/db || logger -p user.err -t absenkuy-health "API atau database tidak merespons"
```

| Tugas | Fungsi |
| --- | --- |
| `absenkuy-backup` | Menyimpan database dan foto di `/var/backups/absenkuy` selama 14 hari |
| `absenkuy-retensi` | Menghapus akun yang jatuh tempo dan bukti presensi lama |
| `absenkuy-health` | Mencatat error bila API atau database tidak merespons |

Data akun yang sudah dihapus masih ada di backup paling lama sekitar 15 hari.

## Memeriksa error

```bash
journalctl -t absenkuy-backup -t absenkuy-retensi -t absenkuy-health --since "7 days ago" --no-pager
journalctl -u absenkuy-backend --since "1 day ago" --no-pager
```

Catatan ini hanya terlihat bila dibuka. Untuk pemberitahuan otomatis saat server mati, daftarkan `https://api.absenkuy.site/health/db` ke layanan pemantau dari luar.

## Salinan di luar server

Backup di server ikut hilang bila VM hilang. Salin ke tempat lain secara berkala, dan selalu sebelum perubahan besar. Isinya data pribadi, jadi jangan dibagikan atau di-commit. File `.env` tidak ikut dicadangkan; simpan salinannya di tempat rahasia.

## Memulihkan

Pulihkan ke database **baru**, periksa, baru alihkan. Database lama tidak dihapus.

```bash
mkdir ~/pulih && sudo tar -xzf /var/backups/absenkuy/<nama-file>.tar.gz -C ~/pulih
sudo mariadb -e "CREATE DATABASE absenkuy_pulih CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci; GRANT ALL PRIVILEGES ON absenkuy_pulih.* TO '<DB_USER>'@'localhost'"
sudo cat ~/pulih/database.sql | sudo mariadb absenkuy_pulih
```

Setelah jumlah akun dan presensinya sesuai:

1. Hentikan layanan dengan `sudo systemctl stop absenkuy-backend`.
2. Ubah `DB_NAME` di `.env` menjadi `absenkuy_pulih`.
3. Bila foto juga hilang, ekstrak ke folder `backend`: `sudo tar -xf ~/pulih/uploads.tar -C ~/absenKuyUAS_SE-48-04/backend`.
4. Jalankan `sudo systemctl start absenkuy-backend`, lalu periksa `/health/db`.
