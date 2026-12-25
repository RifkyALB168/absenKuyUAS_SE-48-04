import 'package:intl/intl.dart';

import '../../../attendance/domain/attendance_check.dart';
import '../../domain/entities/event.dart';

/// Data kegiatan untuk layar M3 (manajemen kegiatan).
///
class Kegiatan {
  const Kegiatan({
    required this.judul,
    required this.kelompok,
    required this.tanggal,
    required this.jam,
    required this.lokasi,
    required this.radiusMeter,
    required this.status,
    this.hadir,
    this.total,
    this.id,
    this.deskripsi,
    this.presensi,
  });

  factory Kegiatan.fromEvent(Event event, String groupName) {
    final published = event.status == EventStatus.published;
    final now = DateTime.now();
    final status = switch (event.status) {
      EventStatus.cancelled => StatusKegiatan.dibatalkan,
      EventStatus.unknown => StatusKegiatan.ditutup,
      EventStatus.published when !now.isBefore(event.windowClose) =>
        StatusKegiatan.ditutup,
      EventStatus.published when now.isBefore(event.windowOpen) =>
        StatusKegiatan.dijadwalkan,
      EventStatus.published => StatusKegiatan.berlangsung,
    };
    final scheduled = event.schedule.toLocal();
    return Kegiatan(
      id: event.id,
      judul: event.title,
      kelompok: groupName,
      tanggal: DateFormat('dd/MM/yyyy').format(scheduled),
      jam: DateFormat('HH:mm').format(scheduled),
      lokasi: event.address?.trim().isNotEmpty == true
          ? event.address!
          : '${event.latitude.toStringAsFixed(5)}, ${event.longitude.toStringAsFixed(5)}',
      radiusMeter: event.radiusMeters,
      status: status,
      deskripsi: event.description,
      presensi: published ? event.toAttendanceEvent() : null,
    );
  }

  final String? id;
  final String judul;
  final String kelompok;
  final String tanggal;
  final String jam;
  final String lokasi;
  final int radiusMeter;
  final StatusKegiatan status;
  final int? hadir;
  final int? total;
  final String? deskripsi;
  final AttendanceEvent? presensi;
}

/// Status kegiatan pada daftar M3.
enum StatusKegiatan { berlangsung, dijadwalkan, ditutup, dibatalkan }

/// Isi awal untuk isian panjang di form.
const String deskripsiKegiatan =
    'Riset Pasar dan Analisis Kebutuhan: Mengamati tren industri, perilaku '
    'konsumen, serta menganalisis kelemahan produk kompetitor untuk mencari '
    'peluang baru.';

/// Isi awal untuk isian di form M3.
const String judulKegiatan = 'Weekly Riset & Development';
const String tanggalKegiatan = 'Jumat, 24 Okt 2026';

/// Isi awal untuk layar pilih titik & radius geofence.
const String alamatGeocoding = 'Gedung Student Center, Jl. Telekomunikasi';
const String koordinatLat = '-6.973210';
const String koordinatLng = '107.638400';
const int radiusMeter = 50;

/// Pilihan radius pada baris tombol 30m / 50m / 100m / 150m.
const List<int> radiusPilihan = <int>[30, 50, 100, 150];
