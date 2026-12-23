import 'package:intl/intl.dart';

import '../../domain/entities/attendance_history_item.dart';

class AttendanceHistoryModel extends AttendanceHistoryItem {
  const AttendanceHistoryModel({
    required super.id,
    required super.eventId,
    required super.title,
    required super.date,
    required super.subtitle,
    required super.status,
    required super.recordedAt,
    super.organization,
    super.distanceMeters,
    super.radiusMeters,
    super.latitude,
    super.longitude,
    super.eventLat,
    super.eventLng,
    super.address,
    super.photoUrl,
    super.rejectionReason,
    super.actionLink,
  });

  static final DateFormat _wibFormat = DateFormat('dd/MM/yyyy, HH:mm');

  factory AttendanceHistoryModel.fromJson(Map<String, dynamic> json) {
    final status = _parseStatus(json['status']?.toString());
    final recordedAt = _parseUtcDate(
      json['recorded_at'] ?? json['created_at'],
    );
    final distanceMeters = _toDouble(json['distance_m'] ?? json['jarak_m']);
    final radiusMeters = _toInt(json['radius_m'] ?? json['radius_meters']);
    final leaveType = json['leave_type']?.toString().trim();
    final rawReason = json['reason']?.toString().trim();
    final explicitRejection = json['rejection_reason']?.toString().trim();
    final rejectionReason =
        (explicitRejection != null && explicitRejection.isNotEmpty)
        ? explicitRejection
        : (status == AttendanceStatus.ditolak &&
              rawReason != null &&
              rawReason.isNotEmpty)
        ? rawReason
        : null;
    final wib = recordedAt.toUtc().add(const Duration(hours: 7));

    return AttendanceHistoryModel(
      id: (json['id'] ?? '').toString(),
      eventId: (json['event_id'] ?? '').toString(),
      title: (json['event_title'] ?? json['title'] ?? 'Kegiatan').toString(),
      date: '${_wibFormat.format(wib)} WIB',
      subtitle: _buildSubtitle(
        status: status,
        distanceMeters: distanceMeters,
        radiusMeters: radiusMeters,
        leaveType: leaveType,
        reason: rawReason,
        rejectionReason: rejectionReason,
        rawSubtitle: json['subtitle']?.toString(),
      ),
      status: status,
      recordedAt: recordedAt,
      organization: (json['group_name'] ?? json['organization'])?.toString(),
      distanceMeters: distanceMeters,
      radiusMeters: radiusMeters,
      latitude: _toDouble(json['lat'] ?? json['latitude']),
      longitude: _toDouble(json['lng'] ?? json['longitude']),
      eventLat: _toDouble(json['event_lat']),
      eventLng: _toDouble(json['event_lng']),
      address: (json['address'] ?? json['location'])?.toString(),
      photoUrl: (json['photo_url'] ?? json['proof_url'])?.toString(),
      rejectionReason: rejectionReason,
      actionLink: switch (status) {
        AttendanceStatus.hadir => 'Lihat foto selfie & peta lokasi',
        AttendanceStatus.ditolak => 'Lihat detail penolakan',
        _ => null,
      },
    );
  }

  static AttendanceStatus _parseStatus(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'hadir' || 'present' => AttendanceStatus.hadir,
      'izin_pending' || 'pending' || 'menunggu' => AttendanceStatus.izinPending,
      'izin_disetujui' || 'approved' || 'izin' =>
        AttendanceStatus.izinDisetujui,
      'izin_ditolak' || 'leave_rejected' => AttendanceStatus.izinDitolak,
      _ => AttendanceStatus.ditolak,
    };
  }

  static DateTime _parseUtcDate(Object? value) {
    if (value is String && value.trim().isNotEmpty) {
      final parsed = DateTime.tryParse(value.trim());
      if (parsed != null) return parsed.toUtc();
    }
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  static double? _toDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static int? _toInt(Object? value) {
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static String _buildSubtitle({
    required AttendanceStatus status,
    required double? distanceMeters,
    required int? radiusMeters,
    required String? leaveType,
    required String? reason,
    required String? rejectionReason,
    required String? rawSubtitle,
  }) {
    if (rawSubtitle != null && rawSubtitle.trim().isNotEmpty) {
      return rawSubtitle.trim();
    }
    if (status == AttendanceStatus.ditolak) {
      if (rejectionReason != null && rejectionReason.trim().isNotEmpty) {
        return 'Ditolak: ${rejectionReason.trim()}';
      }
      if (distanceMeters != null && radiusMeters != null) {
        return 'Ditolak: Di luar radius (Jarak ${distanceMeters.round()}m dari batas ${radiusMeters}m)';
      }
      return 'Presensi ditolak';
    }
    if (HistoryFilter.izin.matches(status)) {
      final label = switch (leaveType?.toLowerCase()) {
        'sakit' => 'Izin Sakit',
        'izin' => 'Izin',
        _ => null,
      };
      final detail = (reason != null && reason.isNotEmpty) ? reason : null;
      if (label != null && detail != null) return '$label: $detail';
      if (detail != null) return detail;
      if (label != null) return label;
      return 'Pengajuan izin ketidakhadiran';
    }
    if (distanceMeters != null && radiusMeters != null) {
      return 'Jarak: ${distanceMeters.round()}m (Radius ${radiusMeters}m)';
    }
    return 'Presensi tercatat';
  }
}
