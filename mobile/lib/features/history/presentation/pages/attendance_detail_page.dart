import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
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
                    _buildMapGeofenceCard(detail),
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

  Widget _buildMapGeofenceCard(AttendanceDetailData detail) {
    final radiusLabel = item?.radiusMeters != null
        ? 'Radius ${item!.radiusMeters}m'
        : 'Area Presensi';
    final distanceLabel = item?.distanceMeters != null
        ? 'Jarak ${item!.distanceMeters!.toStringAsFixed(0)}m'
        : detail.location;

    return Container(
      height: 196,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.border,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border, width: 0.8),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 14,
            child: Container(
              width: 196,
              height: 122,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.domain_rounded,
                        size: 14,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          detail.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$distanceLabel • $radiusLabel',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 22,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
              color: AppColors.surface.withValues(alpha: 0.9),
              child: Text(
                item?.latitude != null && item?.longitude != null
                    ? 'KOORDINAT: ${item!.latitude!.toStringAsFixed(5)}, ${item!.longitude!.toStringAsFixed(5)}'
                    : 'JL. TELEKOMUNIKASI (KAMPUS TERPADU)',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ),
          Positioned(
            top: 6,
            right: 68,
            child: Container(
              width: 154,
              height: 154,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primaryTint.withValues(alpha: 0.4),
                border: Border.all(color: AppColors.primary, width: 1.5),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: 34,
                    right: 28,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.2),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.location_on,
                        color: AppColors.surface,
                        size: 16,
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 26,
                    left: 30,
                    child: Container(
                      width: 46,
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.primary.withValues(alpha: 0.15),
                      ),
                      child: Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primary,
                          border: Border.all(color: AppColors.surface, width: 2),
                        ),
                        child: const Icon(
                          Icons.location_on,
                          color: AppColors.surface,
                          size: 12,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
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
            title: isIzin ? 'WAKTU PENGAJUAN' : 'JADWAL ACARA',
            subtitle: Text(
              detail.date,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          _buildInfoTile(
            icon: Icons.domain_rounded,
            title: isDitolak
                ? 'LOKASI KEGIATAN'
                : isIzin
                ? 'LOKASI ACARA'
                : 'LOKASI TERVERIFIKASI',
            subtitle: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${detail.location}\n',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextSpan(
                    text:
                        item?.distanceMeters != null &&
                            item?.radiusMeters != null
                        ? 'Jarak tercatat: ${item!.distanceMeters!.toStringAsFixed(0)}m (Batas radius: ${item!.radiusMeters}m)'
                        : 'Jl. Telekomunikasi No. 1, Terusan Buahbatu',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      height: 1.4,
                    ),
                  ),
                ],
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
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      minVerticalPadding: 8,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.primaryTint,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.primary, size: 20),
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
