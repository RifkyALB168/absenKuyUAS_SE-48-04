import 'package:flutter/material.dart';

import '../error/app_failure.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Pesan error inline di bawah kolom form (TextField, dropdown, picker foto,
/// atau pemilih lokasi). Tidak merender apa pun jika [message] kosong.
class AppFieldError extends StatelessWidget {
  const AppFieldError({
    super.key,
    required this.message,
    this.padding = const EdgeInsets.only(top: AppSpacing.sm),
  });

  /// Mengambil pesan error langsung dari [failure] untuk nama [field].
  AppFieldError.fromFailure({
    super.key,
    required AppFailure? failure,
    required String field,
    this.padding = const EdgeInsets.only(top: AppSpacing.sm),
  }) : message = failure?.fieldError(field);

  final String? message;
  final EdgeInsetsGeometry padding;

  /// Helper untuk dipasang langsung ke `InputDecoration(errorText: ...)`.
  static String? textFor(AppFailure? failure, String field) {
    final text = failure?.fieldError(field)?.trim();
    return (text == null || text.isEmpty) ? null : text;
  }

  @override
  Widget build(BuildContext context) {
    final text = message?.trim();
    if (text == null || text.isEmpty) return const SizedBox.shrink();

    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: padding,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ExcludeSemantics(
              child: Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.error_outline_rounded,
                  size: 15,
                  color: AppColors.errorText,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  color: AppColors.errorText,
                  fontSize: AppTypography.captionSize,
                  fontWeight: FontWeight.w500,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
