import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/recap.dart';
import '../../domain/recap_repository.dart';
import 'evidence_photo.dart';

/// Bukti presensi satu peserta: foto, waktu, dan titik lokasi.
Future<void> showEvidenceSheet(
  BuildContext context, {
  required String eventId,
  required RecapParticipant participant,
  required RecapRepository repository,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (_) => _EvidenceSheet(
      eventId: eventId,
      participant: participant,
      repository: repository,
    ),
  );
}

class _EvidenceSheet extends StatelessWidget {
  const _EvidenceSheet({
    required this.eventId,
    required this.participant,
    required this.repository,
  });

  final String eventId;
  final RecapParticipant participant;
  final RecapRepository repository;

  @override
  Widget build(BuildContext context) {
    final recordedAt = participant.recordedAt;
    final location = participant.location;
    final rows = [
      ('Status', participant.status.label),
      if (recordedAt != null)
        (
          'Waktu',
          DateFormat('dd/MM/yyyy HH:mm:ss').format(recordedAt.toLocal()),
        ),
      if (location != null) ...[
        ('Jarak dari titik', '${location.distanceMeters.round()} m'),
        ('Akurasi GPS', '${location.accuracyMeters.round()} m'),
        (
          'Koordinat',
          '${location.latitude.toStringAsFixed(6)}, '
              '${location.longitude.toStringAsFixed(6)}',
        ),
        if (location.isMocked) ('Peringatan', 'Lokasi palsu terdeteksi'),
      ],
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            participant.name,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            participant.email,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          if (participant.hasPhoto)
            EvidencePhoto(
              load: () =>
                  repository.getPhoto(eventId, participant.attendanceId!),
              semanticLabel: 'Foto bukti presensi',
            ),
          for (final (label, value) in rows)
            EvidenceRow(label: label, value: value),
        ],
      ),
    );
  }
}
