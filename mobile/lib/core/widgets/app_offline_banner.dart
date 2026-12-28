import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';

/// Banner offline non-blocking untuk ditempatkan di atas daftar/form
/// ketika konten lama masih ditampilkan tetapi jaringan terputus.
class AppOfflineBanner extends StatelessWidget {
  const AppOfflineBanner({
    super.key,
    this.message = 'Tidak ada koneksi internet',
    this.onRetry,
    this.retryLabel = 'Coba Lagi',
    this.margin = const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.md,
      AppSpacing.lg,
      AppSpacing.xs,
    ),
  });

  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final scaledFont = MediaQuery.textScalerOf(context).scale(13);

    Widget buildRetryButton() => TextButton(
      onPressed: onRetry,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.warningText,
        minimumSize: const Size(0, AppTheme.minTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      child: Text(
        retryLabel,
        style: const TextStyle(
          fontSize: AppTypography.bodySize,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final messageRow = Row(
      children: [
        const ExcludeSemantics(
          child: Icon(
            Icons.wifi_off_rounded,
            size: 20,
            color: AppColors.warningText,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(
              color: AppColors.warningText,
              fontSize: AppTypography.bodySize,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
        ),
      ],
    );

    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        margin: margin,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: AppColors.warningTint,
          borderRadius: BorderRadius.circular(AppTheme.controlRadius),
          border: Border.all(color: AppColors.warning.withValues(alpha: 0.45)),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stackAction =
                onRetry != null &&
                (constraints.maxWidth < 300 || scaledFont > 18);

            if (stackAction) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  messageRow,
                  Align(
                    alignment: Alignment.centerRight,
                    child: buildRetryButton(),
                  ),
                ],
              );
            }

            return Row(
              children: [
                Expanded(child: messageRow),
                if (onRetry != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  buildRetryButton(),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
