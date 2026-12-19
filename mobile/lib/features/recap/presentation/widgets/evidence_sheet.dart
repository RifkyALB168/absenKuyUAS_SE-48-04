import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/recap.dart';
import '../../domain/recap_repository.dart';
import '../bloc/load_cubit.dart';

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
            BlocProvider<LoadCubit<Uint8List>>(
              create: (_) => LoadCubit(
                () => repository.getPhoto(eventId, participant.attendanceId!),
              )..load(),
              child: const _Photo(),
            ),
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: Text(
                      label,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: Text(
                      value,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo();

  static const _message = TextStyle(color: AppColors.textSecondary);

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<LoadCubit<Uint8List>, LoadState<Uint8List>>(
        builder: (context, state) {
          final bytes = state.data;
          if (bytes != null) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                bytes,
                height: 280,
                fit: BoxFit.contain,
                semanticLabel: 'Foto bukti presensi',
                errorBuilder: (_, _, _) => const Text(
                  'Foto bukti tidak dapat ditampilkan.',
                  style: _message,
                ),
              ),
            );
          }
          if (state.failure == null) {
            return const AppLoadingView(
              message: 'Memuat foto...',
              compact: true,
            );
          }
          return Row(
            children: [
              const Expanded(
                child: Text('Foto bukti gagal dimuat.', style: _message),
              ),
              TextButton(
                onPressed: context.read<LoadCubit<Uint8List>>().load,
                child: const Text('Coba Lagi'),
              ),
            ],
          );
        },
      );
}
