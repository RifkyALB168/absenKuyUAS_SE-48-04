import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/account_identity.dart';
import '../../../event/presentation/widgets/geofence_map_preview.dart';
import '../../domain/recap.dart';
import '../../domain/recap_repository.dart';
import 'evidence_photo.dart';

/// Bukti presensi satu peserta: foto, waktu, titik lokasi, dan peta geofence.
Future<void> showEvidenceSheet(
  BuildContext context, {
  required String eventId,
  required RecapParticipant participant,
  required RecapRepository repository,
  RecapEvent? event,
  TileProvider? mapTileProvider,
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
      event: event,
      mapTileProvider: mapTileProvider,
    ),
  );
}

class _EvidenceSheet extends StatelessWidget {
  const _EvidenceSheet({
    required this.eventId,
    required this.participant,
    required this.repository,
    this.event,
    this.mapTileProvider,
  });

  final String eventId;
  final RecapParticipant participant;
  final RecapRepository repository;
  final RecapEvent? event;

  /// Penyedia tile peta untuk test (tanpa jaringan); null memakai bawaan.
  final TileProvider? mapTileProvider;

  @override
  Widget build(BuildContext context) {
    final recordedAt = participant.recordedAt;
    final location = participant.location;
    final event = this.event;
    final eventLat = event?.latitude;
    final eventLng = event?.longitude;
    final map =
        location != null &&
            event != null &&
            eventLat != null &&
            eventLng != null
        ? _buildMap(
            event: event,
            location: location,
            eventLat: eventLat,
            eventLng: eventLng,
          )
        : null;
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
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            participant.name,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: AppTypography.titleSize,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (accountIdentity(participant.username, participant.nim)
              case final identity?)
            Text(
              identity,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          const SizedBox(height: AppSpacing.lg),
          if (participant.hasPhoto)
            EvidencePhoto(
              load: () =>
                  repository.getPhoto(eventId, participant.attendanceId!),
              semanticLabel: 'Foto bukti presensi',
            ),
          if (map != null) ...[const SizedBox(height: AppSpacing.md), map],
          for (final (label, value) in rows)
            EvidenceRow(label: label, value: value),
        ],
      ),
    );
  }

  Widget _buildMap({
    required RecapEvent event,
    required RecapLocation location,
    required double eventLat,
    required double eventLng,
  }) => SizedBox(
    height: 200,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: GeofenceMapPreview(
        latitude: eventLat,
        longitude: eventLng,
        radiusMeter: event.radiusMeters ?? 50,
        centerLabel: _centerLabel(event),
        showTooltip: false,
        tileProvider: mapTileProvider,
        markers: [
          GeofenceMarker(
            latitude: location.latitude,
            longitude: location.longitude,
            color: AppColors.success,
            icon: Icons.person_pin_circle_outlined,
          ),
          if (location.latitude != eventLat || location.longitude != eventLng)
            GeofenceMarker(
              latitude: eventLat,
              longitude: eventLng,
              color: AppColors.primary,
              icon: Icons.location_on,
            ),
        ],
      ),
    ),
  );

  static String _centerLabel(RecapEvent event) {
    final address = event.address?.trim();
    return address != null && address.isNotEmpty ? address : event.title;
  }
}
