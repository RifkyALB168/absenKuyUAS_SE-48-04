import 'package:equatable/equatable.dart';

/// Status akhir catatan kehadiran / pengajuan izin pada riwayat (M6 & S1).
enum AttendanceStatus {
  hadir,
  izinPending,
  izinDisetujui,
  izinDitolak,
  ditolak,
}

/// Filter kategori daftar riwayat.
enum HistoryFilter {
  semua,
  hadir,
  izin,
  ditolak;

  bool matches(AttendanceStatus status) => switch (this) {
    HistoryFilter.semua => true,
    HistoryFilter.hadir => status == AttendanceStatus.hadir,
    HistoryFilter.izin =>
      status == AttendanceStatus.izinPending ||
          status == AttendanceStatus.izinDisetujui ||
          status == AttendanceStatus.izinDitolak,
    HistoryFilter.ditolak => status == AttendanceStatus.ditolak,
  };
}

/// Tipe ikon/status kartu riwayat kehadiran.
enum ThumbnailType { selfie, document, alert }

/// Data ringkas detail sementara (masih dipakai AttendanceDetailPage sampai Step 5).
class AttendanceDetailData {
  final String title;
  final String date;
  final String location;

  const AttendanceDetailData({
    required this.title,
    required this.date,
    required this.location,
  });
}

// ponytail: shared entity for list & detail; split into a separate class only if GET /attendances/:id adds fields not present here.
typedef AttendanceHistoryDetail = AttendanceHistoryItem;

/// Entitas domain riwayat kehadiran & izin milik pengguna (M6).
class AttendanceHistoryItem extends Equatable {
  final String id;
  final String eventId;
  final String title;
  final String date;
  final String subtitle;
  final AttendanceStatus status;
  final DateTime recordedAt;
  final String? organization;
  final double? distanceMeters;
  final int? radiusMeters;
  final double? latitude;
  final double? longitude;
  final double? eventLat;
  final double? eventLng;
  final String? address;
  final String? photoUrl;
  final String? rejectionReason;
  final String? actionLink;
  final AttendanceDetailData? detailData;

  const AttendanceHistoryItem({
    required this.id,
    required this.eventId,
    required this.title,
    required this.date,
    required this.subtitle,
    required this.status,
    required this.recordedAt,
    this.organization,
    this.distanceMeters,
    this.radiusMeters,
    this.latitude,
    this.longitude,
    this.eventLat,
    this.eventLng,
    this.address,
    this.photoUrl,
    this.rejectionReason,
    this.actionLink,
    this.detailData,
  });

  ThumbnailType get thumbnailType => switch (status) {
    AttendanceStatus.hadir => ThumbnailType.selfie,
    AttendanceStatus.izinPending ||
    AttendanceStatus.izinDisetujui ||
    AttendanceStatus.izinDitolak => ThumbnailType.document,
    AttendanceStatus.ditolak => ThumbnailType.alert,
  };

  String get badgeText => switch (status) {
    AttendanceStatus.hadir => 'Hadir',
    AttendanceStatus.izinPending => 'Menunggu Izin',
    AttendanceStatus.izinDisetujui => 'Izin Disetujui',
    AttendanceStatus.izinDitolak => 'Izin Ditolak',
    AttendanceStatus.ditolak => 'Ditolak',
  };

  @override
  List<Object?> get props => [
    id,
    eventId,
    title,
    date,
    subtitle,
    status,
    recordedAt,
    organization,
    distanceMeters,
    radiusMeters,
    latitude,
    longitude,
    eventLat,
    eventLng,
    address,
    photoUrl,
    rejectionReason,
    actionLink,
    detailData,
  ];
}

/// Dummy data kartu riwayat kehadiran (dipakai sebelum integrasi API).
final List<AttendanceHistoryItem> dummyHistoryItems = [
  AttendanceHistoryItem(
    id: 'att-1',
    eventId: 'evt-1',
    organization: 'UKM Robotika',
    title: 'Rapat Pleno UKM Robotika',
    date: '23 Okt 2026, 14:04 WIB',
    subtitle: 'Jarak: 18m (Radius 50m)',
    status: AttendanceStatus.hadir,
    recordedAt: DateTime.utc(2026, 10, 23, 7, 4),
    distanceMeters: 18,
    radiusMeters: 50,
    latitude: -6.97321,
    longitude: 107.63034,
    eventLat: -6.97305,
    eventLng: 107.63030,
    address: 'Gedung Tokong Nanas (TULT) Lt. 3',
    actionLink: 'Lihat foto selfie & peta lokasi',
    detailData: const AttendanceDetailData(
      title: 'Rapat Pleno & Evaluasi Mingguan',
      date: 'Jumat, 24 Oktober 2026 • 15:30 - 17:30 WIB',
      location: 'Gedung Tokong Nanas (TULT) Lt. 3',
    ),
  ),
  AttendanceHistoryItem(
    id: 'att-2',
    eventId: 'evt-2',
    organization: 'Himpunan Mahasiswa (HIMA-SE)',
    title: 'Bakti Sosial Himpunan',
    date: '18 Okt 2026, 08:30 WIB',
    subtitle: 'Izin Sakit • Bukti foto terlampir',
    status: AttendanceStatus.izinDisetujui,
    recordedAt: DateTime.utc(2026, 10, 18, 1, 30),
    address: 'Student Center Telkom University',
    detailData: const AttendanceDetailData(
      title: 'Bakti Sosial Himpunan',
      date: 'Minggu, 18 Oktober 2026 • 08:30 - 12:00 WIB',
      location: 'Student Center Telkom University',
    ),
  ),
  AttendanceHistoryItem(
    id: 'att-3',
    eventId: 'evt-3',
    organization: 'UKM Basket',
    title: 'Latihan Gabungan',
    date: '10 Okt 2026, 16:20 WIB',
    subtitle: 'Ditolak: Di luar radius (Jarak 142m dari batas 50m)',
    status: AttendanceStatus.ditolak,
    recordedAt: DateTime.utc(2026, 10, 10, 9, 20),
    distanceMeters: 142,
    radiusMeters: 50,
    latitude: -6.97450,
    longitude: 107.63110,
    eventLat: -6.97330,
    eventLng: 107.63050,
    address: 'Gedung Serba Guna Tel-U',
    rejectionReason: 'Di luar radius (Jarak 142m dari batas 50m)',
    actionLink: 'Lihat Pelanggaran radius',
    detailData: const AttendanceDetailData(
      title: 'Latihan Gabungan UKM Basket',
      date: 'Sabtu, 10 Oktober 2026 • 16:00 - 18:00 WIB',
      location: 'Gedung Serba Guna Tel-U',
    ),
  ),
  AttendanceHistoryItem(
    id: 'att-4',
    eventId: 'evt-4',
    organization: 'UKM Robotika',
    title: 'Workshop IoT & Mikrokontroler',
    date: '07 Okt 2026, 13:15 WIB',
    subtitle: 'Jarak: 24m (Batas 40m TULT Lt.2)',
    status: AttendanceStatus.hadir,
    recordedAt: DateTime.utc(2026, 10, 7, 6, 15),
    distanceMeters: 24,
    radiusMeters: 40,
    latitude: -6.97318,
    longitude: 107.63022,
    eventLat: -6.97300,
    eventLng: 107.63020,
    address: 'Gedung Tokong Nanas (TULT) Lt. 2',
    actionLink: 'Lihat foto selfie & peta lokasi',
    detailData: const AttendanceDetailData(
      title: 'Workshop IoT & Mikrokontroler',
      date: 'Rabu, 07 Oktober 2026 • 13:00 - 15:30 WIB',
      location: 'Gedung Tokong Nanas (TULT) Lt. 2',
    ),
  ),
];
