# Komponen UI & Error Handling Bersama (M9)

Panduan penggunaan `core/error/` dan `core/widgets/` agar penanganan loading, error, offline, sesi kedaluwarsa (`401`), akses ditolak (`403`), validasi per kolom form, dan keadaan kosong konsisten di seluruh fitur **absenKuy** (M1–M10, S1–S4).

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
| HTTP `401` / `UNAUTHENTICATED` | `unauthorized` | Tidak | Tidak | **Sesi Berakhir** + CTA **Masuk Ulang** (`onReauthenticate`) |
| HTTP `403` | `forbidden` | Tidak | Tidak | **Akses Ditolak** + pesan server/penjelasan hak akses |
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

### M1 — Autentikasi, Verifikasi Email & Sesi (`401`, Inline Error, Loading Button)

```dart
TextFormField(
  decoration: InputDecoration(
    labelText: 'Email Pribadi',
    errorText: AppFieldError.textFor(state.failure, 'email'),
  ),
);

AppLoadingButton(
  label: 'Masuk',
  isLoading: state.isSubmitting,
  onPressed: _submitLogin,
);
```

### M2 — Pengajuan UKM & Undangan Anggota (Empty State & Validasi Form)

```dart
AppStateView.empty(
  icon: Icons.groups_outlined,
  title: 'Belum Bergabung ke UKM',
  message: 'Terima tautan undangan dari Pengurus atau ajukan UKM baru.',
  actionLabel: 'Ajukan UKM',
  onAction: _openGroupApplicationForm,
);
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

### M10 — Panel Tinjauan Admin (Akses Terbatas & Antrean Kosong)

```dart
AppErrorView.accessDenied(
  message: 'Halaman ini hanya tersedia untuk Admin platform.',
  onAction: () => Navigator.of(context).maybePop(),
);

const AppStateView.empty(
  icon: Icons.verified_outlined,
  title: 'Tidak Ada Pengajuan Tertunda',
  message: 'Semua pengajuan UKM telah ditinjau.',
);
```
