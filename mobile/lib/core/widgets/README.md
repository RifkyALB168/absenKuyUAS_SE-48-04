# Komponen UI & Error Handling Bersama (M9)

Panduan penggunaan `core/error/` dan `core/widgets/` agar penanganan loading, error, offline, sesi kedaluwarsa (`401`), akses ditolak (`403`), validasi per kolom form, dan keadaan kosong konsisten di seluruh fitur **absenKuy** (M1–M10, S1–S4).

## Fondasi tampilan

- `AppTypography`: judul halaman 24sp, judul 20sp, judul bagian 16sp,
  isi dan label tombol 14sp, serta keterangan/badge minimal 12sp.
  Gunakan `Theme.of(context).textTheme` atau gaya bersama ini. Biarkan ukuran
  teks mengikuti pengaturan perangkat.
- `AppSpacing`: `xs` 4dp, `sm` 8dp, `md` 12dp, `lg` 16dp, `xl` 24dp,
  `xxl` 32dp. Padding halaman dan kartu 16dp; jarak antarbagian 24dp.
- Tombol Material mengikuti `AppTheme`: radius 12dp, tinggi minimum 48dp,
  serta gaya aktif/nonaktif bersama. Gunakan tinggi minimum, bukan tinggi tetap,
  agar label panjang dan teks besar dapat menambah tinggi tombol.
- `AppCard`: kartu putih, radius 16dp, garis tepi, dan padding 16dp.
  Isi `onTap` hanya untuk kartu yang interaktif; `selected` menandai kartu aktif.
  `GroupCard` memakai komponen ini agar kartu UKM mengikuti gaya yang sama.
- `AppStatusBadge`: label dan ikon status dengan warna semantik. Gunakan untuk
  status kegiatan, riwayat, peran, dan langkah presensi agar informasi tetap
  terbaca tanpa bergantung pada warna. Label boleh membungkus saat teks besar.
- Warna berasal dari `AppColors`. Gaya lokal tombol hanya diperlukan untuk
  makna khusus, misalnya tindakan berbahaya; ukuran dan padding mengikuti tema.

Contoh integrasi lengkap tersedia di `lib/features/history/`.

---

## 1. Import Tunggal

```dart
import 'package:absen_kuy/core/error/error.dart';
import 'package:absen_kuy/core/widgets/widgets.dart';
```

> **Aturan Clean Architecture:** `core/error/` hanya bergantung pada Dart & `equatable` (tanpa import Flutter atau `http`), sehingga aman dipakai di layer `domain/`, `data/`, maupun `presentation/`. `AppFailure` mengimplementasikan `Exception` sehingga bisa langsung dilempar dari DataSource sekaligus disimpan di state BLoC/Cubit.

---

## 2. Daftar Komponen UI (`core/widgets/`)

| Widget | Kegunaan | Catatan Aksesibilitas & UX |
| --- | --- | --- |
| `AppLoadingView` | Indikator muat layar penuh atau bagian konten (`compact: true`) dengan teks proses opsional. | `Semantics(liveRegion: true)`, scrollable saat non-compact. |
| `AppLoadingButton` | Tombol utama/outlined (`outlined: true`) dengan spinner bawaan. | Otomatis menonaktifkan klik saat `isLoading: true` (mencegah double-submit M9), tinggi `≥ 48dp`. |
| `AppFieldError` | Pesan error inline di bawah field form (dropdown, picker foto, map picker, atau input teks). Juga menyediakan `AppFieldError.fromFailure` dan `AppFieldError.textFor` untuk `InputDecoration.errorText`. | Tidak merender apa pun saat pesan kosong; menampilkan ikon + teks `AppColors.errorText` (`liveRegion`). |
| `AppOfflineBanner` | Banner non-blocking (`"Tidak ada koneksi internet"`) di atas daftar/form saat data lama masih tampil, dengan tombol `Coba Lagi` opsional. | Otomatis menumpuk tombol ke baris kedua pada layar sempit / teks besar agar tidak overflow. |
| `AppErrorView` | Tampilan error penuh yang otomatis menyesuaikan ikon, warna, dan CTA dari `AppFailure` (offline, `401` Masuk Ulang, `403` Akses Ditolak, `404`, timeout, `5xx`). Tersedia konstruktor `.offline`, `.sessionExpired`, `.accessDenied`. | Scrollable, kompatibel di dalam `RefreshIndicator`, `liveRegion: true`, tombol `≥ 48dp`. |
| `AppStateView` / `AppStateView.empty` | Tata letak dasar untuk state layar/bagian sekaligus konstruktor `.empty(...)` untuk keadaan kosong reusable (+ CTA opsional). | `maxWidth: 360`, scrollable, target sentuh `≥ 48dp`. |

---

## 3. Pemetaan Kode Error (`core/error/ErrorMapper`)

| Sumber / Kode API | `AppErrorCode` | `canRetry` | `retrySameRequest` | Tampilan Default di `AppErrorView` |
| --- | --- | :---: | :---: | --- |
| `OUT_OF_RANGE` (+ opsional `distance_m`, `radius_m`) | `outOfRange` | Ya | Tidak | Error + info jarak & radius + **Coba Lagi** |
| `WINDOW_CLOSED` | `windowClosed` | Tidak | Tidak | Error + jadwal presensi tidak terbuka |
| `MOCKED_LOCATION` | `mockedLocation` | Ya | Tidak | Error + instruksi matikan Fake GPS + **Coba Lagi** |
| `ALREADY_ATTENDED` | `alreadyAttended` | Tidak | Tidak | Info sudah tercatat & arahkan ke menu Riwayat |
| `USERNAME_TAKEN` / `USERNAME_EXISTS` | `usernameTaken` | Tidak | Tidak | Error + isi `fieldErrors['username']` otomatis |
| `INVALID_JOIN_CODE` / `JOIN_CODE_NOT_FOUND` | `invalidJoinCode` | Tidak | Tidak | Error + isi `fieldErrors['code']` & tegaskan bukan Kode Pemulihan |
| `GROUP_INACTIVE` / `GROUP_SUSPENDED` | `groupInactive` | Tidak | Tidak | Error UKM nonaktif/ditangguhkan |
| `JOIN_REQUEST_PENDING` / `JOIN_REQUEST_EXISTS` | `joinRequestPending` | Tidak | Tidak | Status menunggu persetujuan Pengurus (amber) |
| `JOIN_REQUEST_REJECTED` | `joinRequestRejected` | Tidak | Tidak | Status permintaan ditolak & arahkan ajukan ulang |
| `RECOVERY_FAILED` / `INVALID_RECOVERY_CODE` / `RECOVERY_CODE_USED` / `RECOVERY_CODE_EXPIRED` | `recoveryFailed` | Tidak | Tidak | **Pesan generik non-leaking** (tidak bocorkan akun & bukan Kode UKM) |
| HTTP `429` / `TOO_MANY_REQUESTS` / `RATE_LIMITED` | `tooManyRequests` | Ya | Tidak | Peringatan batas percobaan + **Coba Lagi** |
| HTTP `401` / `UNAUTHENTICATED` / `AUTH_REQUIRED` / `SESSION_INVALID` | `unauthorized` | Tidak | Tidak | **Sesi Berakhir** + CTA **Masuk Ulang** (`onReauthenticate`) |
| HTTP `403` / `ACCOUNT_INACTIVE` / `GROUP_ACCESS_DENIED` / `PENGURUS_REQUIRED` / `ATTENDANCE_FORBIDDEN` | `forbidden` | Tidak | Tidak | **Akses Ditolak** + pesan server/penjelasan hak akses |
| HTTP `404` | `notFound` | Tidak | Tidak | **Data Tidak Ditemukan** + tombol kembali opsional |
| HTTP `400` / `422` (`errors` map) | `validation` | Tidak | Tidak | Mengisi `failure.fieldErrors` untuk `AppFieldError` |
| HTTP `408` / `504` / `TimeoutException` | `timeout` | Ya | **Ya** | **Waktu Koneksi Habis** + **Coba Lagi** |
| `SocketException` / `ClientException` | `offline` | Ya | **Ya** | **Tidak Ada Koneksi Internet** + **Coba Lagi** |
| HTTP `5xx` | `serverError` | Ya | **Ya** | **Gangguan Server** + **Coba Lagi** |

---

## 4. Pola Pemakaian Singkat per Fitur

### Pola DataSource & Cubit/BLoC (Semua Fitur)

```dart
// Layer data: lempar AppFailure langsung dari respons non-2xx
if (response.statusCode != 200) {
  throw ErrorMapper.fromHttpResponse(response.statusCode, decodedBody);
}

// Layer presentation (Cubit/BLoC): simpan AppFailure? di state
try {
  final result = await _repository.fetch();
  emit(state.copyWith(status: LoadStatus.loaded, data: result, clearError: true));
} catch (error) {
  emit(state.copyWith(
    status: LoadStatus.error,
    failure: ErrorMapper.fromException(error),
  ));
}
```

### M1 — Autentikasi Username, Pemulihan Pribadi & Sesi (`401`, Inline Error, Non-Leaking Reset)

```dart
TextFormField(
  decoration: InputDecoration(
    labelText: 'Username',
    errorText: AppFieldError.textFor(state.failure, 'username'),
  ),
);

// Untuk Lupa Kata Sandi, ErrorMapper memetakan RECOVERY_FAILED / INVALID_RECOVERY_CODE /
// RECOVERY_CODE_USED ke pesan generik non-leaking yang membedakan Kode Pemulihan dari Kode UKM.
AppLoadingButton(
  label: 'Masuk',
  isLoading: state.isSubmitting,
  onPressed: _submitLogin,
);
```

### M2 — Gabung UKM Kode Permanen & Kelola UKM (Empty State & Error Kode UKM)

```dart
AppStateView.empty(
  icon: Icons.groups_outlined,
  title: 'Belum Bergabung ke UKM',
  message: 'Masukkan Kode UKM permanen dari Pengurus untuk mengajukan bergabung.',
  actionLabel: 'Gabung UKM dengan Kode',
  onAction: _openJoinUkmByCode,
);

// Inline error kode UKM (INVALID_JOIN_CODE otomatis mengisi fieldErrors['code']):
AppFieldError.fromFailure(failure: state.failure, field: 'code');
```

### M3 — Form Kegiatan Pengurus (Inline Field Error untuk Non-TextField)

```dart
AppFieldError.fromFailure(failure: state.failure, field: 'radius_m');
```

### M4 — Presensi Geofence & Selfie (Idempotensi Timeout & Kode PRD)

```dart
// Cek `failure.retrySameRequest` untuk memakai ulang `Idempotency-Key` (M4.6)
final failure = ErrorMapper.fromException(error);
final keepSameRequestId = failure.retrySameRequest;

AppLoadingButton(
  label: 'Kirim Presensi',
  isLoading: state.isSubmitting,
  onPressed: _submitAttendance,
);
```

### M7 — Rekap Kehadiran & Export CSV (Offline Banner & 403 Akses Ditolak)

```dart
if (state.failure?.isOffline ?? false) {
  AppOfflineBanner(onRetry: cubit.refresh);
}

AppErrorView(
  failure: state.failure!,
  onRetry: cubit.loadRecap,
  onReauthenticate: _redirectToLogin,
  onAction: () => Navigator.of(context).maybePop(),
);
```

### Akses Terbatas Pengurus UKM (`403`)

```dart
AppErrorView.accessDenied(
  message: 'Halaman ini hanya tersedia untuk Pengurus UKM yang berwenang.',
  onAction: () => Navigator.of(context).maybePop(),
);
```
