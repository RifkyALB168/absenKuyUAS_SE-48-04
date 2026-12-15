import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Indikator proses muat untuk halaman penuh atau bagian konten.
class AppLoadingView extends StatelessWidget {
  const AppLoadingView({super.key, this.message, this.compact = false});

  final String? message;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = message?.trim();
    final hasText = text != null && text.isNotEmpty;

    final content = Semantics(
      container: true,
      liveRegion: true,
      label: hasText ? text : 'Memuat data',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ExcludeSemantics(
            child: SizedBox(
              width: 32,
              height: 32,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: AppColors.primary,
              ),
            ),
          ),
          if (hasText) ...[
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );

    if (compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Center(child: content),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final minHeight = constraints.hasBoundedHeight
            ? (constraints.maxHeight - 48).clamp(0.0, double.infinity)
            : 0.0;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Center(child: content),
          ),
        );
      },
    );
  }
}

/// Tombol aksi dengan state loading bawaan.
///
/// Otomatis menonaktifkan klik saat [isLoading] aktif untuk mencegah
/// pengiriman ganda (M9) dan menjaga tinggi sentuh minimum 48dp.
class AppLoadingButton extends StatelessWidget {
  const AppLoadingButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.loadingLabel,
    this.icon,
    this.expanded = true,
    this.outlined = false,
    this.backgroundColor,
    this.foregroundColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final String? loadingLabel;
  final IconData? icon;
  final bool expanded;
  final bool outlined;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final effectiveOnPressed = isLoading ? null : onPressed;
    final fg = foregroundColor ??
        (outlined ? AppColors.primary : AppColors.surface);
    final bg = backgroundColor ?? AppColors.primary;
    final displayLabel = isLoading ? (loadingLabel ?? label) : label;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTheme.controlRadius),
    );
    final minSize = Size(
      expanded ? double.infinity : 0,
      AppTheme.minTouchTarget,
    );

    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading) ...[
          ExcludeSemantics(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: outlined ? fg : fg.withValues(alpha: 0.85),
              ),
            ),
          ),
          const SizedBox(width: 10),
        ] else if (icon != null) ...[
          ExcludeSemantics(child: Icon(icon, size: 20)),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            displayLabel,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );

    final button = outlined
        ? OutlinedButton(
            onPressed: effectiveOnPressed,
            style: OutlinedButton.styleFrom(
              foregroundColor: fg,
              disabledForegroundColor: fg.withValues(alpha: 0.55),
              side: BorderSide(
                color: effectiveOnPressed == null
                    ? AppColors.border
                    : fg,
              ),
              minimumSize: minSize,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: shape,
            ),
            child: child,
          )
        : ElevatedButton(
            onPressed: effectiveOnPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: bg,
              foregroundColor: fg,
              disabledBackgroundColor: bg.withValues(alpha: 0.55),
              disabledForegroundColor: fg.withValues(alpha: 0.9),
              elevation: 0,
              minimumSize: minSize,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: shape,
            ),
            child: child,
          );

    return Semantics(
      button: true,
      enabled: effectiveOnPressed != null,
      label: isLoading ? '$displayLabel, sedang diproses' : label,
      child: button,
    );
  }
}
