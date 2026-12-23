# General Notes — Audit Error Handling (M9) & Aksesibilitas Lintas Fitur (DAN-03)

Hasil audit terotomatisasi pada branch `feat/DAN-03-a11y-error-audit` (re-run 23 Desember 2026 di atas `73fe1b0` pasca migrasi Google Maps PR #64, `flutter test test/core/` **38/38 lulus**) menggunakan skenario:
- Viewport layar kecil `320×568` (`devicePixelRatio: 1.0`)
- Skala teks diperbesar `TextScaler.linear(1.6)` dan `TextScaler.linear(1.8)`
- Pembaca layar (`Semantics` & `tooltip` pada `IconButton`)
- Kontras warna (WCAG AA ≥ 4.5:1 untuk teks normal)
- Konsistensi `ErrorMapper` & komponen bersama (`core/widgets/`) saat offline, timeout, `401`, `403`, dan validasi input.

---

## Ringkasan Status per Layar Utama

| Layar | PIC | 320×568 @ 1.6x–1.8x | Semantics / Kontras | Konsistensi M9 |
| --- | --- | --- | --- | --- |
| `AttendanceHistoryPage`, `AttendanceDetailPage`, `ProfilePage`, `PrivacyDeletionPage`, `core/widgets/` | **Daniartha** | Lulus (0 overflow) | Lulus (diperbaiki di branch ini) | Konsisten |
| `LoginPage`, `RegisterPage` | **Affan** | `LoginPage` overflow 64px | `IconButton` tanpa `tooltip` (1 di Login, 2 di Register) | Belum pakai `ErrorMapper` / `AppFieldError` / `AppLoadingButton` |
| `ForgotPasswordPage`, `VerifyEmailPage`, `SessionPage` | **Affan** / **Rifky** | Lulus (0 overflow) | Cukup baik | `SessionPage` belum memetakan offline via `ErrorMapper` |
| `MyGroupsPage` + `BerandaEventsSection` | **Khalifa** & **Ibnu** | **Overflow 461px** pada header/kartu Beranda | Cukup baik | Error `BerandaEventsSection` belum pakai `AppErrorView` / `onReauthenticate` |
| `EventListPage`, `EventDetailPage`, `GeofenceMapPreview`, `EventCard` | **Ibnu** | Lulus (0 overflow pasca PR #64 Google Maps) | Kontras chip `Berlangsung` di `EventCard` di bawah AA | Error batal kegiatan di `EventDetailPage` masih raw `'$error'` |
| `PresensiSelfiePage` | **Rifky** | Lulus (0 overflow) | Lulus (semua `IconButton` bertip + `Semantics` kamera) | Masih memakai konstanta warna lokal alih-alih `AppColors` |
| `RecapPage`, `LeavesPage` | **Khalifa** | Lulus (0 overflow) | Lulus (`Semantics(button: true)`) | Konsisten (`LoadView`, `AppErrorView`, `AppLoadingButton`); minor `401` di tombol CSV |

---

## Temuan & Rekomendasi Perbaikan Lintas PIC

### 1. Affan — Autentikasi & Sesi (`features/auth/`)

1. **[Tinggi · Overflow] `LoginPage` overflow 64px di layar kecil & teks besar (`320×568`, 1.6x)**
   - **Lokasi:** `mobile/lib/features/auth/presentation/pages/login_page.dart` (baris ~270–310 `Row` checkbox *"Tetap masuk di perangkat ini"* + *"Lupa kata sandi?"*) & `login_mode_selector.dart` (`SegmentedButton` Anggota/UKM).
   - **Saran perbaikan:** Ganti `Row` checkbox + lupa kata sandi menjadi `Wrap` (atau susun vertikal saat layar sempit), dan bungkus label `SegmentedButton` agar tidak memaksa lebar minimum melebihi 264px.
2. **[Sedang · Aksesibilitas] `IconButton` tanpa `tooltip` untuk pembaca layar**
   - **Lokasi:**
     - `login_page.dart:244-256` (tombol tampilkan/sembunyikan kata sandi)
     - `register_page.dart:131-134` (tombol kembali) & `register_page.dart:218-229` (tombol tampilkan/sembunyikan kata sandi)
   - **Saran perbaikan:** Tambahkan `tooltip: state.isPasswordVisible ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi'` dan `tooltip: 'Kembali'`.
3. **[Sedang · Konsistensi M9] Error & validasi masih memakai `SnackBar` manual**
   - **Lokasi:** `login_page.dart:45-49`, `register_page.dart:42-110`, `session_page.dart:174-183`.
   - **Saran perbaikan:**
     - Di `RegisterPage`, tampilkan error validasi nama/email/password secara inline (`errorText` / `AppFieldError`) agar pengguna langsung melihat kolom yang salah tanpa kehilangan input.
     - Di `LoginPage` & `RegisterPage`, gunakan `AppLoadingButton` dan `ErrorMapper.fromException` agar status offline/timeout tampil konsisten.
     - Di `SessionPage:174-183`, ganti `AppFailure(code: AppErrorCode.unknown, ...)` menjadi `ErrorMapper.fromException(error)` agar kondisi offline menampilkan judul & ikon offline yang tepat.
4. **[Rendah · Copy, Revisi Tanpa Email & Cleanup]**
   - Label `login_page.dart:166` masih bertuliskan `'Email Mahasiswa / Kampus'`; saat implementasi AFF-03/04 ubah ke **Username** dan pakai kode `ErrorMapper` baru (`USERNAME_TAKEN`, `RECOVERY_FAILED` non-leaking, `TOO_MANY_REQUESTS`, `SESSION_INVALID`).
   - `mobile/lib/features/auth/presentation/pages/profile_page.dart` sudah digantikan oleh `features/profile/presentation/pages/profile_page.dart` di `MainPage`; dapat dihapus setelah dikonfirmasi bersama Rifky.

---

### 2. Ibnu — Kegiatan, Beranda Events & Peta (`features/event/`, `features/group/presentation/widgets/beranda_events_section.dart`)

1. **[Tinggi · Overflow] `BerandaEventsSection` overflow 461px pada `320×568` @ 1.6x**
   - **Lokasi:** `mobile/lib/features/group/presentation/widgets/beranda_events_section.dart:212-241` (`_SectionHeader` memakai `Row` berisi `Text(title)` + badge `'1 Kegiatan Aktif'` tanpa `Flexible`/`Wrap`).
   - **Saran perbaikan:** Gunakan `Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center)` atau bungkus `Text(title)` dengan `Flexible`.
2. **[Selesai · Overflow] `GeofenceMapPreview._CenterPin` overflow 3px saat `textScaler >= 1.6`**
   - **Status (23 Des 2026):** Sudah terselesaikan setelah migrasi ke `google_maps_flutter` (PR #64); re-run audit `EventDetailPage` di `320×568` @ 1.6x kini **0 overflow**.
3. **[Sedang · Konsistensi M9] Error state di `BerandaEventsSection` & aksi batal di `EventDetailPage`**
   - **Lokasi:**
     - `beranda_events_section.dart:113-125`: masih memakai `Column` + `TextButton('Coba lagi')` polos dan belum meneruskan `onReauthenticate` saat `401`.
     - `event_detail_page.dart:142-144`: error pembatalan kegiatan masih menampilkan raw `SnackBar(content: Text('$error'))`.
   - **Saran perbaikan:** Gunakan `ErrorMapper.fromException(error)` di `EventDetailPage._batalkan` dan `AppErrorView` / `AppOfflineBanner` (termasuk `onReauthenticate` untuk `401`) di `BerandaEventsSection`.
4. **[Rendah · Kontras WCAG AA] Chip status `Berlangsung` di `EventCard`**
   - **Lokasi:** `mobile/lib/features/event/presentation/widgets/event_card.dart:156-159`.
   - **Masalah:** Memakai warna teks `AppColors.success` (`#16A34A`) di atas `AppColors.successTint` (`#F0FDF4`) dengan rasio kontras ~3.15:1 (di bawah batas AA 4.5:1).
   - **Saran perbaikan:** Ganti foreground ke `AppColors.successText` (`#15803D`, sudah tersedia di `AppColors`).

---

### 3. Khalifa — Kelompok, Rekap & Izin (`features/group/`, `features/recap/`, `features/leave/`)

1. **[Lulus Audit Utama]** `MyGroupsPage` (di luar `BerandaEventsSection`), `RecapPage`, dan `LeavesPage` lulus `320×568` @ 1.6x tanpa overflow, konsisten memakai komponen M9 (`AppLoadingView`, `AppErrorView`, `AppStateView.empty`, `AppLoadingButton`, `ErrorMapper`), dan sudah memakai `Semantics(button: true)`.
2. **[Rendah · Konsistensi M9] Penanganan `401` saat ekspor CSV di `RecapPage`**
   - **Lokasi:** `mobile/lib/features/recap/presentation/pages/recap_page.dart:69-89` (`_ExportButton`).
   - **Saran perbaikan:** Jika `failure.isUnauthorized` saat `getCsv`, panggil `onReauthenticate` (atau tampilkan aksi `Masuk Ulang`) alih-alih hanya `SnackBar`.
3. **[Koordinasi Revisi KHA-02] Pemetaan kode error Gabung UKM kode permanen**
   - Saat mengimplementasikan KHA-02, gunakan kode `ErrorMapper` yang sudah disiapkan di `core/error/`: `INVALID_JOIN_CODE`, `GROUP_INACTIVE`, `JOIN_REQUEST_PENDING`, `JOIN_REQUEST_REJECTED`, dan `TOO_MANY_REQUESTS` (`429`).

---

### 4. Rifky — Presensi Selfie & Navigasi (`features/attendance/`, `features/home/`)

1. **[Lulus Audit Utama]** `PresensiSelfiePage` lulus `320×568` @ 1.6x tanpa overflow, semua `IconButton` sudah memiliki `tooltip`, dan `_CameraPreview` sudah memiliki `Semantics`.
2. **[Rendah · Konsistensi Tema]**
   - **Lokasi:** `mobile/lib/features/attendance/presentation/pages/presensi_selfie_page.dart:396-406` & `mobile/lib/features/home/presentation/pages/main_page.dart:274-276`.
   - **Saran perbaikan:** Ganti konstanta warna lokal (`_blue`, `_ink`, `_muted`, `_pageBackground`, `_navBorder`) dengan token tema bersama `AppColors` agar konsisten bila tema diperbarui.
3. **[Koordinasi M9 Timeout/Idempotensi]**
   - Alur kirim ulang presensi memakai `Idempotency-Key` yang sama sudah lulus uji lokal RIF-03/RIF-04; tinggal verifikasi ulang di staging HTTPS agar dipastikan tidak terjadi duplikasi saat koneksi terputus setelah server menulis DB.

---

## Perbaikan yang Sudah Diterapkan di Wilayah Daniartha (`feat/DAN-03-a11y-error-audit`)

- `attendance_history_page.dart`: `toolbarHeight` adaptif terhadap `textScaler` + `maxLines: 1, overflow: TextOverflow.ellipsis` agar AppBar tidak overflow pada skala teks 1.8x.
- `filter_chips_row.dart`: tinggi target sentuh minimum dinaikkan ke `44dp` dengan `Semantics(button: true, selected: isSelected)`.
- `history_card.dart`: tambah `Semantics(button: true, hint: 'Buka detail presensi')`, `ExcludeSemantics` pada ikon dekoratif, dan batas lebar fleksibel pada badge status agar aman pada `320×568` @ 1.8x.
- `profile_page.dart` & `privacy_deletion_page.dart`: ganti `SizedBox(height: 48)` tetap pada tombol menjadi `ConstrainedBox(minHeight: 48)` + `toolbarHeight` adaptif dan teks tombol bisa wrap 2 baris sehingga tidak terpotong pada teks besar 1.8x.
- `core/error/` (`73fe1b0`) & `core/widgets/app_error_view.dart`: tambah pemetaan kode error revisi tanpa email (`USERNAME_TAKEN`, `INVALID_JOIN_CODE`, `GROUP_INACTIVE`, `JOIN_REQUEST_PENDING`, `JOIN_REQUEST_REJECTED`, `RECOVERY_FAILED` non-leaking) dan rate limit HTTP `429` (`TOO_MANY_REQUESTS`), serta migrasi `test/core/a11y_error_audit_test.dart` ke `google_maps_flutter` + uji offline mempertahankan input (`38/38` tes `test/core/` lulus).
