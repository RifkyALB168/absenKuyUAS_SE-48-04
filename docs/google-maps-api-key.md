# Google Maps API key: syarat prepayment IDR 500.000

## Bukti

Pesan yang ditampilkan di konsol Google Cloud pada 2026-12-24:

> One-time prepayment required — Your payment method requires you to make a one-time, IDR 500,000 prepayment... this prepayment is refundable if you choose to close your Cloud billing account.

Metode pembayaran akun ini mewajibkan prepayment satu kali sebesar IDR 500.000. Dana itu kembali jika akun billing Cloud ditutup. Selama prepayment belum dilakukan, pembuatan API key Google Maps dari akun yang bersangkutan tidak bisa dilanjutkan.

## Free quota tidak berarti bebas billing

Google Maps Platform tetap mensyaratkan akun billing aktif, termasuk untuk kuota gratis. Panggilan API dihitung per load dan per request. Kuota gratis menampung pemakaian sampai batas tertentu tanpa biaya, tetapi billing tetap wajib terhubung sebagai gerbang pembayaran dan anti-abuse. Akun billing yang terhubung bukan berarti ada tagihan: selama pemakaian berada di bawah kuota gratis, biaya tetap nol. Yang dituntut pada kasus ini bukan tarif per panggilan, melainkan jaminan pembayaran di muka untuk jenis metode pembayaran yang dipakai.

## Kontras dengan Gmail API

Gmail API tidak mensyaratkan akun billing. Aksesnya melalui OAuth ke mailbox milik sendiri dan dibatasi kuota request, bukan meteran berbayar. Karena itu Gmail MCP berjalan tanpa prepayment apa pun: tidak ada layanan ter-meter yang perlu dijamin pembayarannya. Google Maps Platform berbeda. Setiap load peta adalah panggilan API yang kuotanya gratis sampai batas tertentu, sehingga Google menuntut akun billing sebelum key diterbitkan.

## Keadaan proyek

- `MAPS_API_KEY` dibaca dari `mobile/android/local.properties` (gitignored) atau dari environment. Placeholder diset di `mobile/android/app/build.gradle.kts`, lalu masuk sebagai meta-data `com.google.android.geo.API_KEY` di `AndroidManifest.xml`.
- App id: `com.absenkuy.app`.
- Kunci tidak pernah di-commit; file konfigurasi yang berisi kunci bersifat lokal.

## Dampak

Tanpa key yang bisa dipakai, bukti IBN-04 tidak bisa dilengkapi: pemilihan titik, simpan dan baca ulang lokasi di server, serta pengujian di perangkat dan staging semuanya menunggu key. bl-050 ikut terhambat sampai key staging tersedia.

## Pilihan yang terbuka

Keputusan ini milik Rifky atau pemilik proyek. Tiga pilihan yang tercatat:

1. **Key milik pemilik proyek/staging.** Koordinasikan `MAPS_API_KEY` staging bersama Affan/Rifky (lihat `docs/tiket/ibnu.md`, IBN-04). Pemilik akun billing memegang key; key dibatasi ke app id `com.absenkuy.app` dan SHA-1 sertifikat signing.
2. **Prepayment pada akun Google sendiri.** Bayar prepayment refundable IDR 500.000, lalu pasang budget alert agar tidak ada lonjakan biaya. Dana kembali bila akun billing ditutup.
3. **Ganti provider ke OpenStreetMap/`flutter_map`.** Tidak perlu API key dan tidak ada billing. Pilihan ini membalik keputusan Google Maps sebelumnya, jadi perlu keputusan Rifky.
