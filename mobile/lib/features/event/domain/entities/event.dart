import 'package:equatable/equatable.dart';

import '../../../attendance/domain/attendance_check.dart';

/// Status kegiatan mengikuti kolom `status` pada backend events.
///
/// Nilai null atau di luar `published`/`cancelled` dipetakan ke
/// [EventStatus.unknown] supaya perubahan enum di server tidak membuat
/// daftar kegiatan gagal dimuat di aplikasi.
enum EventStatus {
  published,
  cancelled,
  unknown;

  static EventStatus fromName(String? name) {
    return switch (name?.trim().toLowerCase()) {
      'published' => EventStatus.published,
      'cancelled' => EventStatus.cancelled,
      _ => EventStatus.unknown,
    };
  }
}

/// Kegiatan (event) yang dijadwalkan panitia dan dihadiri anggota kelompok.
///
/// Bentuknya datar, sama seperti JSON yang dikirim backend events:
/// satu titik geofence (`latitude`, `longitude`, `radiusMeters`) dan satu
/// jendela presensi (`windowOpen` sampai `windowClose`).
class Event extends Equatable {
  const Event({
    required this.id,
    required this.groupId,
    required this.title,
    required this.schedule,
    required this.windowOpen,
    required this.windowClose,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
    required this.status,
    required this.creatorId,
    required this.createdAt,
    required this.updatedAt,
    this.description,
    this.address,
    this.endsAt,
  });

  /// ID kegiatan, dari `id` milik server.
  final String id;

  /// ID kelompok pemilik kegiatan, dari `group_id`.
  final String groupId;

  final String title;

  /// Uraian panjang kegiatan; boleh kosong.
  final String? description;

  /// Waktu kegiatan dimulai (jadwal acara), bukan batas presensi.
  final DateTime schedule;
  final DateTime? endsAt;

  /// Presensi mulai diterima.
  final DateTime windowOpen;

  /// Presensi berhenti diterima.
  final DateTime windowClose;

  /// Pusat lingkaran geofence.
  final double latitude;
  final double longitude;

  /// Alamat yang dibaca manusia; boleh kosong.
  final String? address;

  /// Radius geofence dalam meter, minimum 30 meter.
  final int radiusMeters;

  final EventStatus status;

  /// ID pengguna yang membuat kegiatan, dari `creator_id`.
  final String creatorId;

  final DateTime createdAt;
  final DateTime updatedAt;

  /// Bentuk kegiatan yang dipakai alur presensi (`attendance` feature).
  AttendanceEvent toAttendanceEvent() {
    return AttendanceEvent(
      id: id,
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
      opensAt: windowOpen,
      closesAt: windowClose,
    );
  }

  Event copyWith({
    String? id,
    String? groupId,
    String? title,
    String? description,
    DateTime? schedule,
    DateTime? endsAt,
    DateTime? windowOpen,
    DateTime? windowClose,
    double? latitude,
    double? longitude,
    String? address,
    int? radiusMeters,
    EventStatus? status,
    String? creatorId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Event(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      title: title ?? this.title,
      description: description ?? this.description,
      schedule: schedule ?? this.schedule,
      endsAt: endsAt ?? this.endsAt,
      windowOpen: windowOpen ?? this.windowOpen,
      windowClose: windowClose ?? this.windowClose,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      address: address ?? this.address,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      status: status ?? this.status,
      creatorId: creatorId ?? this.creatorId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    groupId,
    title,
    description,
    schedule,
    endsAt,
    windowOpen,
    windowClose,
    latitude,
    longitude,
    address,
    radiusMeters,
    status,
    creatorId,
    createdAt,
    updatedAt,
  ];
}
