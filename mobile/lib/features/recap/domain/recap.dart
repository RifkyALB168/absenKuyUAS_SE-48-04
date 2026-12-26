import 'package:equatable/equatable.dart';

/// Status peserta; urutan dan label sama dengan CSV dari server.
enum RecapStatus {
  hadir('hadir', 'Hadir'),
  izinDisetujui('izin_disetujui', 'Izin disetujui'),
  izinMenunggu('izin_pending', 'Izin menunggu'),
  izinDitolak('izin_ditolak', 'Izin ditolak'),
  ditolak('ditolak', 'Presensi ditolak'),
  belumPresensi('belum_presensi', 'Belum presensi'),
  tidakHadir('tidak_hadir', 'Tidak hadir');

  const RecapStatus(this.key, this.label);

  /// Nilai pada respons `GET /events/:id/attendances`.
  final String key;
  final String label;

  static RecapStatus fromKey(String key) => values.firstWhere(
    (status) => status.key == key,
    orElse: () => throw FormatException('Status rekap tidak dikenal: $key'),
  );
}

/// Kegiatan yang dapat dipilih untuk dilihat rekapnya.
class RecapEvent extends Equatable {
  const RecapEvent({
    required this.id,
    required this.title,
    required this.windowOpen,
    required this.windowClose,
    this.latitude,
    this.longitude,
    this.radiusMeters,
    this.address,
  });

  final String id;
  final String title;
  final DateTime windowOpen;
  final DateTime windowClose;

  /// Titik geofence kegiatan; null bila server tidak menyertakannya.
  final double? latitude;
  final double? longitude;
  final int? radiusMeters;
  final String? address;

  @override
  List<Object?> get props => [
    id,
    title,
    windowOpen,
    windowClose,
    latitude,
    longitude,
    radiusMeters,
    address,
  ];
}

/// Titik presensi yang dicatat server.
class RecapLocation extends Equatable {
  const RecapLocation({
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
    required this.accuracyMeters,
    required this.isMocked,
  });

  final double latitude;
  final double longitude;
  final double distanceMeters;
  final double accuracyMeters;
  final bool isMocked;

  @override
  List<Object?> get props => [
    latitude,
    longitude,
    distanceMeters,
    accuracyMeters,
    isMocked,
  ];
}

class RecapParticipant extends Equatable {
  const RecapParticipant({
    required this.userId,
    required this.name,
    required this.username,
    required this.nim,
    required this.status,
    this.attendanceId,
    this.recordedAt,
    this.location,
    this.hasPhoto = false,
  });

  final int userId;
  final String name;
  /// Null jika akun sudah dihapus.
  final String? username;

  /// Null jika akun lama belum melengkapi NIM.
  final String? nim;
  final RecapStatus status;
  final int? attendanceId;
  final DateTime? recordedAt;
  final RecapLocation? location;
  final bool hasPhoto;

  @override
  List<Object?> get props => [
    userId,
    name,
    username,
    nim,
    status,
    attendanceId,
    recordedAt,
    location,
    hasPhoto,
  ];
}

class Recap extends Equatable {
  const Recap({
    required this.event,
    required this.counts,
    required this.total,
    required this.participants,
  });

  final RecapEvent event;

  /// Jumlah dari server, sama dengan yang tertulis pada CSV.
  final Map<RecapStatus, int> counts;
  final int total;
  final List<RecapParticipant> participants;

  @override
  List<Object?> get props => [event, counts, total, participants];
}
