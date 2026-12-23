import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/attendance_history_item.dart';

/// Thumbnail icon di kartu riwayat presensi
class ThumbnailIcon extends StatelessWidget {
  final ThumbnailType type;
  final String? photoUrl;
  final String? authToken;

  const ThumbnailIcon({
    super.key,
    required this.type,
    this.photoUrl,
    this.authToken,
  });

  @override
  Widget build(BuildContext context) {
    final trimmedPhoto = photoUrl?.trim();
    final token = authToken?.trim();
    const defaultSelfieIcon = Icon(
      Icons.person_rounded,
      size: 26,
      color: AppColors.textSecondary,
    );

    final (bgColor, borderColor, badgeIcon, badgeColor, content) = switch (type) {
      ThumbnailType.selfie => (
        AppColors.background,
        AppColors.border,
        Icons.check_circle_rounded,
        AppColors.success,
        trimmedPhoto != null && trimmedPhoto.isNotEmpty
            ? ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: Image.network(
                  trimmedPhoto,
                  headers: token != null && token.isNotEmpty
                      ? {'Authorization': 'Bearer $token'}
                      : null,
                  width: 46,
                  height: 46,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => defaultSelfieIcon,
                ),
              )
            : defaultSelfieIcon,
      ),
      ThumbnailType.document => (
        AppColors.warningTint,
        AppColors.warning.withValues(alpha: 0.4),
        Icons.check_circle_rounded,
        AppColors.warning,
        const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.description_outlined, size: 20, color: AppColors.warningText),
            Text(
              'SURAT',
              style: TextStyle(
                fontSize: 8,
                fontWeight: FontWeight.w800,
                color: AppColors.warningText,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
      ThumbnailType.alert => (
        AppColors.errorTint,
        AppColors.errorBorder,
        Icons.cancel_rounded,
        AppColors.error,
        const Icon(Icons.location_off_outlined, size: 24, color: AppColors.error),
      ),
    };

    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: content,
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
              ),
              child: Icon(badgeIcon, size: 14, color: badgeColor),
            ),
          ),
        ],
      ),
    );
  }
}
