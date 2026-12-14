import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../event/presentation/widgets/geofence_map_preview.dart';
import '../../domain/entities/attendance_history_item.dart';
export '../../domain/entities/attendance_history_item.dart'
    show AttendanceDetailData;

class AttendanceDetailPage extends StatelessWidget {
  final AttendanceHistoryDetail? item;
  final AttendanceDetailData? detailData;
  final String? authToken;

  const AttendanceDetailPage({
    super.key,
    this.item,
    this.detailData,
    this.authToken,
  });

  AttendanceDetailData? get _resolvedDetail {
    if (detailData != null) return detailData;
    if (item == null) return null;
    return item!.detailData ??
        AttendanceDetailData(
          title: item!.title,
          date: item!.date,
          location: item!.address ?? '-',
        );
  }

  @override
  Widget build(BuildContext context) {
    final detail = _resolvedDetail;
    final status = item?.status ?? AttendanceStatus.hadir;
    final isIzin = HistoryFilter.izin.matches(status);
    final isDitolak = status == AttendanceStatus.ditolak;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: const BackButton(color: AppColors.textPrimary),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Detail Kegiatan & Presensi',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (detail != null) ...[
              const SizedBox(height: 2),
              Text(
                detail.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: AppColors.border),
        ),
      ),
      body: detail == null
          ? const Center(
              child: Text(
                'Data tidak ditemukan',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 16),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (item != null) ...[
                    _buildStatusBanner(item!),
                    const SizedBox(height: 16),
                  ],
                  if (!isIzin) ...[
                    _HistoryMapCard(
                      locationLabel: item?.address ?? detail.location,
                      radiusMeters: item?.radiusMeters,
                      distanceMeters: item?.distanceMeters,
                      userLat: item?.latitude,
                      userLng: item?.longitude,
                      eventLat: item?.eventLat,
                      eventLng: item?.eventLng,
                    ),
                    const SizedBox(height: 16),
                  ],
                  _buildMetadataCard(
                    detail: detail,
                    isIzin: isIzin,
                    isDitolak: isDitolak,
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildStatusBanner(AttendanceHistoryDetail record) {
    final (fg, bg, border, icon) = switch (record.thumbnailType) {
      ThumbnailType.selfie => (
        AppColors.successText,
        AppColors.successTint,
        AppColors.success.withValues(alpha: 0.35),
        Icons.check_circle_rounded,
      ),
      ThumbnailType.document => (
        AppColors.warningText,
        AppColors.warningTint,
        AppColors.warning.withValues(alpha: 0.4),
        Icons.assignment_turned_in_outlined,
      ),
      ThumbnailType.alert => (
        AppColors.errorText,
        AppColors.errorTint,
        AppColors.errorBorder,
        Icons.error_outline_rounded,
      ),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.badgeText,
                  style: TextStyle(
                    color: fg,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  record.rejectionReason ?? record.subtitle,
                  style: TextStyle(
                    color: fg,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetadataCard({
    required AttendanceDetailData detail,
    required bool isIzin,
    required bool isDitolak,
  }) {
    final showProofPhoto =
        !isDitolak || (item?.photoUrl?.isNotEmpty ?? false);
    final address = item?.address ?? detail.location;
    final hasCoords = item?.latitude != null && item?.longitude != null;
    final hasDistance =
        item?.distanceMeters != null && item?.radiusMeters != null;
    final reason = item?.rejectionReason?.trim();

    return Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showProofPhoto) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: _buildProofPhoto(isDocument: isIzin),
            ),
            const SizedBox(height: 8),
          ],
          if (item?.organization != null)
            _buildInfoTile(
              icon: Icons.groups_rounded,
              title: 'ORGANISASI / UKM',
              subtitle: Text(
                item!.organization!,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          _buildInfoTile(
            icon: Icons.access_time_rounded,
            title: isIzin ? 'JADWAL & WAKTU PENGAJUAN' : 'JADWAL KEGIATAN',
            subtitle: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: detail.date,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (item != null && item!.date != detail.date)
                    TextSpan(
                      text: '\nTercatat: ${item!.date}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                ],
              ),
            ),
          ),
          _buildInfoTile(
            icon: Icons.domain_rounded,
            title: isDitolak || isIzin
                ? 'LOKASI KEGIATAN'
                : 'LOKASI TERVERIFIKASI',
            subtitle: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: address,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (hasDistance)
                    TextSpan(
                      text:
                          '\nJarak: ${item!.distanceMeters!.toStringAsFixed(0)}m (Batas radius: ${item!.radiusMeters}m)',
                      style: TextStyle(
                        color: isDitolak
                            ? AppColors.errorText
                            : AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: isDitolak
                            ? FontWeight.w600
                            : FontWeight.w400,
                        height: 1.4,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (hasCoords)
            _buildInfoTile(
              icon: Icons.my_location_rounded,
              title: 'KOORDINAT PRESENSI',
              subtitle: Text(
                'Lat: ${item!.latitude!.toStringAsFixed(5)}, Lng: ${item!.longitude!.toStringAsFixed(5)}',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (reason != null && reason.isNotEmpty)
            _buildInfoTile(
              icon: Icons.report_problem_outlined,
              iconColor: AppColors.errorText,
              iconBg: AppColors.errorTint,
              title: 'ALASAN PENOLAKAN',
              subtitle: Text(
                reason,
                style: const TextStyle(
                  color: AppColors.errorText,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            )
          else if (isIzin && item != null)
            _buildInfoTile(
              icon: Icons.notes_rounded,
              iconColor: AppColors.warningText,
              iconBg: AppColors.warningTint,
              title: 'KETERANGAN IZIN',
              subtitle: Text(
                item!.subtitle,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildProofPhoto({required bool isDocument}) {
    final url = item?.photoUrl?.trim();
    if (url != null && url.isNotEmpty) {
      final token = authToken?.trim();
      return Image.network(
        url,
        headers: token != null && token.isNotEmpty
            ? {'Authorization': 'Bearer $token'}
            : null,
        width: double.infinity,
        height: 300,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            width: double.infinity,
            height: 300,
            color: AppColors.background,
            alignment: Alignment.center,
            child: const CircularProgressIndicator(color: AppColors.primary),
          );
        },
        errorBuilder: (context, error, stackTrace) =>
            _buildPhotoFallback(isDocument: isDocument, failed: true),
      );
    }

    if (isDocument) {
      return _buildPhotoFallback(isDocument: true, failed: false);
    }

    return Image.asset(
      'assets/images/selfie_proof.jpg',
      width: double.infinity,
      height: 300,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) =>
          _buildPhotoFallback(isDocument: false, failed: true),
    );
  }

  Widget _buildPhotoFallback({required bool isDocument, required bool failed}) {
    return Container(
      width: double.infinity,
      height: isDocument ? 180 : 300,
      padding: const EdgeInsets.all(16),
      color: isDocument ? AppColors.warningTint : AppColors.background,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isDocument
                ? Icons.description_outlined
                : failed
                ? Icons.broken_image_outlined
                : Icons.person,
            size: 56,
            color: isDocument ? AppColors.warningText : AppColors.textSecondary,
          ),
          const SizedBox(height: 8),
          Text(
            failed
                ? 'Foto bukti gagal dimuat'
                : 'Pratinjau foto surat izin belum tersedia',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDocument
                  ? AppColors.warningText
                  : AppColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTile({
    required IconData icon,
    required String title,
    required Widget subtitle,
    Color iconColor = AppColors.primary,
    Color iconBg = AppColors.primaryTint,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      minVerticalPadding: 8,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: iconBg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 10,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: subtitle,
      ),
    );
  }
}

/// Kartu peta detail riwayat memakai [GeofenceMapPreview] milik M5.
// ponytail: ganti GeofenceMapPreview dengan GoogleMap asli di sini saat M5 terhubung API key; parameter koordinat sudah disiapkan.
class _HistoryMapCard extends StatelessWidget {
  const _HistoryMapCard({
    required this.locationLabel,
    this.radiusMeters,
    this.distanceMeters,
    this.userLat,
    this.userLng,
    this.eventLat,
    this.eventLng,
  });

  final String locationLabel;
  final int? radiusMeters;
  final double? distanceMeters;
  final double? userLat;
  final double? userLng;
  final double? eventLat;
  final double? eventLng;

  @override
  Widget build(BuildContext context) {
    final hasCoords = userLat != null && userLng != null;
    final summary = [
      if (distanceMeters != null && radiusMeters != null)
        'Jarak ${distanceMeters!.toStringAsFixed(0)}m / Radius ${radiusMeters}m',
      if (hasCoords)
        '${userLat!.toStringAsFixed(5)}, ${userLng!.toStringAsFixed(5)}',
    ].join(' • ');

    return Container(
      height: 210,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: GeofenceMapPreview(
              radiusMeter: radiusMeters ?? 50,
              centerLabel: locationLabel,
              showTooltip: false,
              showRadiusLabel: true,
            ),
          ),
          if (summary.isNotEmpty)
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
