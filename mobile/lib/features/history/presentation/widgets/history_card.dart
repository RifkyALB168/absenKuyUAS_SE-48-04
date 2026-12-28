import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_status_badge.dart';
import '../../domain/entities/attendance_history_item.dart';
import '../../domain/repositories/history_repository.dart';
import '../pages/attendance_detail_page.dart';
import 'thumbnail_icon.dart';

class HistoryCard extends StatelessWidget {
  final AttendanceHistoryItem data;
  final String? authToken;
  final Future<String?> Function()? authTokenLoader;
  final HistoryRepository? repository;
  final VoidCallback? onReauthenticate;

  const HistoryCard({
    super.key,
    required this.data,
    this.authToken,
    this.authTokenLoader,
    this.repository,
    this.onReauthenticate,
  });

  @override
  Widget build(BuildContext context) {
    final (
      badgeTextColor,
      badgeBgColor,
      borderColor,
    ) = switch (data.thumbnailType) {
      ThumbnailType.selfie => (
        AppColors.successText,
        AppColors.successTint,
        AppColors.border,
      ),
      ThumbnailType.document => (
        AppColors.warningText,
        AppColors.warningTint,
        AppColors.border,
      ),
      ThumbnailType.alert => (
        AppColors.errorText,
        AppColors.errorTint,
        AppColors.errorBorder,
      ),
    };

    return Semantics(
      hint: 'Buka detail presensi',
      child: AppCard(
        borderColor: borderColor,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => AttendanceDetailPage(
              attendanceId: data.id,
              item: data,
              repository: repository,
              authToken: authToken,
              authTokenLoader: authTokenLoader,
              onReauthenticate: onReauthenticate,
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: ThumbnailIcon(
                type: data.thumbnailType,
                photoUrl: data.photoUrl,
                authToken: authToken,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (data.organization != null) ...[
                    Text(
                      data.organization!,
                      style: AppTypography.badge.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  Text(data.title, style: AppTypography.sectionTitle),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    data.date,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppStatusBadge(
                    label: data.badgeText,
                    icon: switch (data.status) {
                      AttendanceStatus.hadir ||
                      AttendanceStatus.izinDisetujui =>
                        Icons.check_circle_outline,
                      AttendanceStatus.izinPending => Icons.schedule_outlined,
                      AttendanceStatus.izinDitolak ||
                      AttendanceStatus.ditolak => Icons.cancel_outlined,
                    },
                    color: badgeTextColor,
                    background: badgeBgColor,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _buildSubtitleContent(data),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubtitleContent(AttendanceHistoryItem item) {
    final isAlert = item.thumbnailType == ThumbnailType.alert;
    final isDoc = item.thumbnailType == ThumbnailType.document;
    final accentColor = isAlert ? AppColors.errorText : AppColors.primary;

    final subtitleRow = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!isDoc) ...[
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Icon(
              isAlert
                  ? Icons.error_outline_rounded
                  : Icons.location_on_outlined,
              size: 14,
              color: accentColor,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        Expanded(
          child: Text(
            item.subtitle,
            style: TextStyle(
              color: isAlert ? AppColors.errorText : AppColors.textSecondary,
              fontSize: AppTypography.captionSize,
              fontWeight: isDoc || isAlert ? FontWeight.w500 : FontWeight.w400,
              height: 1.35,
            ),
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isDoc || isAlert)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: isAlert ? AppColors.errorTint : AppColors.background,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isAlert ? AppColors.errorBorder : AppColors.border,
              ),
            ),
            child: subtitleRow,
          )
        else
          subtitleRow,
        if (item.actionLink != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  item.actionLink!,
                  style: TextStyle(
                    color: accentColor,
                    fontSize: AppTypography.captionSize,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(
                isAlert
                    ? Icons.chevron_right_rounded
                    : Icons.arrow_forward_rounded,
                size: 14,
                color: accentColor,
              ),
            ],
          ),
        ],
      ],
    );
  }
}
