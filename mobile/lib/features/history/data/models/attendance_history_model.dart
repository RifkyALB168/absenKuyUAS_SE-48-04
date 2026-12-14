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
    super.detailData,
  });

  factory AttendanceHistoryModel.fromJson(Map<String, dynamic> json) {
    final status = _parseStatus(json['status']?.toString());
    final recordedAt = _parseUtcDate(
      json['recorded_at'] ?? json['created_at'],
    );
    final distanceMeters = _toDouble(json['distance_m'] ?? json['jarak_m']);
    final radiusMeters = _toInt(json['radius_m'] ?? json['radius_meters']);
    final address = (json['address'] ?? json['location'])?.toString();
    final title = (json['event_title'] ?? json['title'] ?? 'Kegiatan')
        .toString();
    final rejectionReason = (json['rejection_reason'] ?? json['reason'])
        ?.toString();
    final formattedDate = _formatWib(recordedAt);
    final scheduleLabel = json['event_schedule']?.toString() ?? formattedDate;

    return AttendanceHistoryModel(
      id: (json['id'] ?? '').toString(),
      eventId: (json['event_id'] ?? '').toString(),
      title: title,
      date: formattedDate,
      subtitle: _buildSubtitle(
        status: status,
        distanceMeters: distanceMeters,
        radiusMeters: radiusMeters,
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
      address: address,
      photoUrl: (json['photo_url'] ?? json['proof_url'])?.toString(),
      rejectionReason: rejectionReason,
      actionLink: _defaultActionLink(status),
      detailData: AttendanceDetailData(
        title: title,
        date: scheduleLabel,
        location: address ?? '-',
      ),
    );
  }

  static AttendanceStatus _parseStatus(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'hadir' || 'present' => AttendanceStatus.hadir,
      'izin_pending' || 'pending' || 'menunggu' => AttendanceStatus.izinPending,
      'izin_disetujui' || 'approved' || 'izin' =>
        AttendanceStatus.izinDisetujui,
      'izin_ditolak' || 'leave_rejected' => AttendanceStatus.izinDitolak,
      'ditolak' || 'rejected' => AttendanceStatus.ditolak,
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
      return rejectionReason != null && rejectionReason.trim().isNotEmpty
          ? rejectionReason.trim()
          : 'Pengajuan izin ketidakhadiran';
    }
    if (distanceMeters != null && radiusMeters != null) {
      return 'Jarak: ${distanceMeters.round()}m (Radius ${radiusMeters}m)';
    }
    return 'Presensi tercatat';
  }

  static String? _defaultActionLink(AttendanceStatus status) => switch (status) {
    AttendanceStatus.hadir => 'Lihat foto selfie & peta lokasi',
    AttendanceStatus.ditolak => 'Lihat detail penolakan',
    _ => null,
  };

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  // ponytail: format WIB (UTC+7) langsung tanpa setup locale intl; ganti ke timezone perangkat jika dukungan multi-zona waktu diperlukan.
  static String _formatWib(DateTime utc) {
    final wib = utc.toUtc().add(const Duration(hours: 7));
    final dd = wib.day.toString().padLeft(2, '0');
    final mon = _months[wib.month - 1];
    final hh = wib.hour.toString().padLeft(2, '0');
    final mm = wib.minute.toString().padLeft(2, '0');
    return '$dd $mon ${wib.year}, $hh:$mm WIB';
  }
}
