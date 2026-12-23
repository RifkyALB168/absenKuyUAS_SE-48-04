import 'package:flutter/material.dart';

import '../../../../core/error/error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../event/presentation/widgets/geofence_map_preview.dart';
import '../../domain/entities/attendance_history_item.dart';
import '../../domain/repositories/history_repository.dart';

class AttendanceDetailPage extends StatefulWidget {
  final String? attendanceId;
  final AttendanceHistoryItem? item;
  final HistoryRepository? repository;
  final String? authToken;
  final VoidCallback? onReauthenticate;

  const AttendanceDetailPage({
    super.key,
    this.attendanceId,
    this.item,
    this.repository,
    this.authToken,
    this.onReauthenticate,
  });

  @override
  State<AttendanceDetailPage> createState() => _AttendanceDetailPageState();
}

class _AttendanceDetailPageState extends State<AttendanceDetailPage> {
  AttendanceHistoryItem? _record;
  bool _isLoading = false;
  AppFailure? _failure;

  String get _resolvedId =>
      (widget.attendanceId ?? widget.item?.id ?? '').trim();

  bool get _canFetch => widget.repository != null && _resolvedId.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _record = widget.item;
    if (_canFetch) {
      _loadDetail(showLoading: _record == null);
    }
  }

  @override
  void didUpdateWidget(covariant AttendanceDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldId = (oldWidget.attendanceId ?? oldWidget.item?.id ?? '').trim();
    if (oldId != _resolvedId || oldWidget.repository != widget.repository) {
      _record = widget.item;
      _failure = null;
      _isLoading = false;
      if (_canFetch) {
        _loadDetail(showLoading: _record == null);
      }
    }
  }

  Future<void> _loadDetail({required bool showLoading}) async {
    final repo = widget.repository;
    final id = _resolvedId;
    if (repo == null || id.isEmpty) return;

    if (showLoading) {
      setState(() {
        _isLoading = true;
        _failure = null;
      });
    }

    try {
      final fresh = await repo.getHistoryDetail(id);
      if (!mounted) return;
      setState(() {
        _record = fresh;
        _isLoading = false;
        _failure = null;
      });
    } catch (error) {
      if (!mounted) return;
      final failure = ErrorMapper.fromException(
        error,
        fallbackMessage: 'Gagal memuat detail riwayat kehadiran. Silakan coba lagi.',
      );
      final revokeVisibleRecord =
          failure.isUnauthorized ||
          failure.isForbidden ||
          failure.code == AppErrorCode.notFound;
      final hadRecord = _record != null;

      setState(() {
        _isLoading = false;
        _failure = failure;
        if (revokeVisibleRecord) _record = null;
      });

      if (hadRecord && !revokeVisibleRecord && !failure.isOffline) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(failure.message),
              action: failure.canRetry
                  ? SnackBarAction(
                      label: 'Coba Lagi',
                      onPressed: () => _loadDetail(showLoading: false),
                    )
                  : null,
            ),
          );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final record = _record;
    final status = record?.status ?? AttendanceStatus.hadir;
    final isIzin = HistoryFilter.izin.matches(status);
    final isDitolak = status == AttendanceStatus.ditolak;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        toolbarHeight: MediaQuery.textScalerOf(context)
            .scale(42)
            .clamp(kToolbarHeight, 96.0),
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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (record != null) ...[
              const SizedBox(height: 2),
              Text(
                record.title,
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
      body: SafeArea(
        child: _buildBody(
          context: context,
          record: record,
          isIzin: isIzin,
          isDitolak: isDitolak,
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required AttendanceHistoryItem? record,
    required bool isIzin,
    required bool isDitolak,
  }) {
    if (_isLoading && record == null) {
      return const AppLoadingView(message: 'Memuat detail riwayat...');
    }

    final failure = _failure;
    if (failure != null &&
        (record == null ||
            failure.isUnauthorized ||
            failure.isForbidden ||
            failure.code == AppErrorCode.notFound)) {
      final isTerminalAccessOrMissing =
          failure.isForbidden || failure.code == AppErrorCode.notFound;
      return AppErrorView(
        failure: failure,
        onRetry: _canFetch ? () => _loadDetail(showLoading: true) : null,
        onReauthenticate: widget.onReauthenticate,
        onAction: isTerminalAccessOrMissing
            ? () => Navigator.of(context).maybePop()
            : null,
      );
    }

    if (record == null) {
      return AppStateView.empty(
        icon: Icons.search_off_rounded,
        title: 'Data Riwayat Tidak Ditemukan',
        message:
            'Catatan presensi ini sudah tidak tersedia atau telah dihapus.',
        actionLabel: 'Kembali',
        onAction: () => Navigator.of(context).maybePop(),
      );
    }

    final content = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStatusBanner(record),
          const SizedBox(height: 16),
          if (!isIzin) ...[
            _HistoryMapCard(
              locationLabel: record.address ?? '-',
              radiusMeters: record.radiusMeters,
              distanceMeters: record.distanceMeters,
              userLat: record.latitude,
              userLng: record.longitude,
              eventLat: record.eventLat,
              eventLng: record.eventLng,
            ),
            const SizedBox(height: 16),
          ],
          _buildMetadataCard(
            record: record,
            isIzin: isIzin,
            isDitolak: isDitolak,
          ),
        ],
      ),
    );

    final showOfflineBanner = failure?.isOffline ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showOfflineBanner)
          AppOfflineBanner(
            onRetry: _canFetch ? () => _loadDetail(showLoading: false) : null,
          ),
        Expanded(
          child: _canFetch
              ? RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () => _loadDetail(showLoading: false),
                  child: content,
                )
              : content,
        ),
      ],
    );
  }

  Widget _buildStatusBanner(AttendanceHistoryItem record) {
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
    required AttendanceHistoryItem record,
    required bool isIzin,
    required bool isDitolak,
  }) {
    final showProofPhoto = !isDitolak || (record.photoUrl?.isNotEmpty ?? false);
    final hasCoords = record.latitude != null && record.longitude != null;
    final hasDistance =
        record.distanceMeters != null && record.radiusMeters != null;
    final reason = record.rejectionReason?.trim();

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
              child: _buildProofPhoto(record: record, isDocument: isIzin),
            ),
            const SizedBox(height: 8),
          ],
          if (record.organization != null)
            _buildInfoTile(
              icon: Icons.groups_rounded,
              title: 'ORGANISASI / UKM',
              subtitle: Text(
                record.organization!,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          _buildInfoTile(
            icon: Icons.access_time_rounded,
            title: isIzin ? 'WAKTU PENGAJUAN' : 'WAKTU TERCATAT',
            subtitle: Text(
              record.date,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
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
                    text: record.address ?? '-',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (hasDistance)
                    TextSpan(
                      text:
                          '\nJarak: ${record.distanceMeters!.toStringAsFixed(0)}m (Batas radius: ${record.radiusMeters}m)',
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
                'Lat: ${record.latitude!.toStringAsFixed(5)}, Lng: ${record.longitude!.toStringAsFixed(5)}',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (!isIzin && reason != null && reason.isNotEmpty)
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
          else if (isIzin)
            _buildInfoTile(
              icon: Icons.notes_rounded,
              iconColor: AppColors.warningText,
              iconBg: AppColors.warningTint,
              title: 'KETERANGAN IZIN',
              subtitle: Text(
                record.subtitle,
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

  Widget _buildProofPhoto({
    required AttendanceHistoryItem record,
    required bool isDocument,
  }) {
    final url = record.photoUrl?.trim();
    if (url != null && url.isNotEmpty) {
      final token = widget.authToken?.trim();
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
            child: const AppLoadingView(compact: true),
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
    final centerLat = eventLat ?? userLat;
    final centerLng = eventLng ?? userLng;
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
            // ponytail: GeofenceMapPreview._CenterPin punya tinggi Marker tetap 54px;
            // batasi skala teks hanya di dalam peta agar teks utama halaman tetap 1.6x+.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.25,
              child: GeofenceMapPreview(
                latitude: centerLat,
                longitude: centerLng,
                radiusMeter: radiusMeters ?? 50,
                centerLabel: locationLabel,
                showTooltip: false,
                showRadiusLabel: true,
                markers: [
                  if (hasCoords)
                    GeofenceMarker(
                      latitude: userLat!,
                      longitude: userLng!,
                      color: AppColors.success,
                      icon: Icons.person_pin_circle_outlined,
                    ),
                ],
              ),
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
