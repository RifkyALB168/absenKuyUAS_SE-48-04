import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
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

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Semantics(
        button: true,
        hint: 'Buka detail presensi',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Navigator.push(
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
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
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
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (data.organization != null) ...[
                        Text(
                          data.organization!,
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                      ],
                      Text(
                        data.title,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        data.date,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildSubtitleContent(data),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBgColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: badgeTextColor.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: badgeTextColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            data.badgeText,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: badgeTextColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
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
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              isAlert
                  ? Icons.error_outline_rounded
                  : Icons.location_on_outlined,
              size: 14,
              color: accentColor,
            ),
          ),
          const SizedBox(width: 4),
        ],
        Expanded(
          child: Text(
            item.subtitle,
            style: TextStyle(
              color: isAlert ? AppColors.errorText : AppColors.textSecondary,
              fontSize: 12,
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
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
          const SizedBox(height: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  item.actionLink!,
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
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
