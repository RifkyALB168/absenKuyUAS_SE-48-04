import 'package:flutter/material.dart';

import '../../../../core/error/error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/entities/activity_score.dart';
import '../../domain/repositories/history_repository.dart';

/// Ringkasan skor keaktifan UKM aktif di Beranda (S3, DAN-04).
class ActivityScoreCard extends StatefulWidget {
  const ActivityScoreCard({
    super.key,
    required this.groupId,
    required this.groupName,
    required this.repository,
    this.onReauthenticate,
  });

  final int groupId;
  final String groupName;
  final HistoryRepository repository;
  final VoidCallback? onReauthenticate;

  @override
  State<ActivityScoreCard> createState() => _ActivityScoreCardState();
}

class _ActivityScoreCardState extends State<ActivityScoreCard> {
  late Future<ActivityScore> _scoreFuture;

  @override
  void initState() {
    super.initState();
    _scoreFuture = _load();
  }

  @override
  void didUpdateWidget(covariant ActivityScoreCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.groupId != widget.groupId ||
        oldWidget.repository != widget.repository) {
      _scoreFuture = _load();
    }
  }

  Future<ActivityScore> _load() =>
      widget.repository.getMyScore(groupId: widget.groupId);

  void _retry() {
    setState(() {
      _scoreFuture = _load();
    });
  }

  (String, Color, Color) _badgeFor(double percent) {
    if (percent >= 80) {
      return (
        'Status: Anggota Sangat Aktif',
        AppColors.successText,
        AppColors.successTint,
      );
    }
    if (percent >= 60) {
      return (
        'Status: Cukup Aktif',
        AppColors.warningText,
        AppColors.warningTint,
      );
    }
    return (
      'Status: Perlu Ditingkatkan',
      AppColors.errorText,
      AppColors.errorTint,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: AppCard(
        child: FutureBuilder<ActivityScore>(
          future: _scoreFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const AppLoadingView(
                message: 'Memuat skor keaktifan...',
                compact: true,
              );
            }
            if (snapshot.hasError) {
              final failure = ErrorMapper.fromException(
                snapshot.error!,
                fallbackMessage: 'Gagal memuat skor keaktifan.',
              );
              return _buildError(failure);
            }
            final score = snapshot.data;
            if (score == null || score.isEmpty) {
              return _buildEmpty(score?.izinDisetujui ?? 0);
            }
            return _buildScore(score);
          },
        ),
      ),
    );
  }

  void _showScoreInfo() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Cara menghitung skor'),
        content: const Text(
          'Skor adalah jumlah kegiatan yang Anda hadiri dibagi jumlah kegiatan '
          'yang terhitung di UKM ini. Kegiatan dengan izin disetujui tidak '
          'dihitung.\n\n'
          '80% ke atas: Sangat Aktif\n'
          '60–79%: Cukup Aktif\n'
          'Di bawah 60%: Perlu Ditingkatkan',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Skor Keaktifan • ${widget.groupName}',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: AppTypography.bodySize,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        // Kotak ikon terlihat seperti tombol, jadi harus punya aksi (Play
        // menolak elemen yang tampak bisa diketuk tetapi tidak merespons).
        IconButton.filledTonal(
          onPressed: _showScoreInfo,
          tooltip: 'Cara menghitung skor',
          style: IconButton.styleFrom(
            backgroundColor: AppColors.primaryTint,
            foregroundColor: AppColors.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          icon: const Icon(Icons.trending_up_rounded, size: 18),
        ),
      ],
    );
  }

  Widget _buildEmpty(int approvedLeaves) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(),
        const SizedBox(height: AppSpacing.md),
        const Text(
          'Belum ada kegiatan yang dapat dihitung',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: AppTypography.bodySize,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          approvedLeaves > 0
              ? 'Semua kegiatan tercatat berstatus izin disetujui ($approvedLeaves). Skor tampil setelah ada kegiatan terhitung.'
              : 'Skor keaktifan akan tampil otomatis setelah ada kegiatan UKM yang selesai atau tercatat.',
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: AppTypography.captionSize,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _buildScore(ActivityScore score) {
    final percent = score.scorePercent ?? 0;
    final (badgeText, badgeFg, badgeBg) = _badgeFor(percent);
    final barColor = percent >= 80
        ? AppColors.success
        : percent >= 60
        ? AppColors.warning
        : AppColors.error;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            Text(
              '${percent.toStringAsFixed(1)}%',
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 28,
                fontWeight: FontWeight.w800,
                height: 1.1,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                '${score.hadir} dari ${score.countedEvents} kegiatan dihadiri',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: AppTypography.bodySize,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        if (score.izinDisetujui > 0) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${score.izinDisetujui} izin disetujui dikecualikan dari penyebut',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: AppTypography.captionSize,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        ClipRRect(
          borderRadius: BorderRadius.circular(100),
          child: LinearProgressIndicator(
            value: (percent / 100).clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: AppColors.background,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: badgeBg,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            badgeText,
            style: TextStyle(
              color: badgeFg,
              fontSize: AppTypography.captionSize,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildError(AppFailure failure) {
    final isUnauthorized = failure.isUnauthorized;
    final onAction = isUnauthorized ? widget.onReauthenticate : _retry;
    final label = isUnauthorized ? 'Masuk Ulang' : 'Coba Lagi';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(),
        const SizedBox(height: AppSpacing.sm),
        Text(
          failure.title,
          style: const TextStyle(
            color: AppColors.errorText,
            fontSize: AppTypography.bodySize,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          failure.message,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: AppTypography.captionSize,
            height: 1.4,
          ),
        ),
        if (onAction != null && (isUnauthorized || failure.canRetry)) ...[
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              minimumSize: const Size(0, AppTheme.minTouchTarget),
            ),
            child: Text(label),
          ),
        ],
      ],
    );
  }
}
