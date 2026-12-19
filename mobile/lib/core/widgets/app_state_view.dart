import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Tata letak dasar bersama untuk state layar penuh atau bagian konten
/// (kosong, error, offline, sesi berakhir, dan akses ditolak).
///
/// Selalu scrollable agar ramah layar kecil, ukuran teks besar, dan
/// kompatibel langsung di dalam [RefreshIndicator].
class AppStateView extends StatelessWidget {
  const AppStateView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.iconColor = AppColors.textSecondary,
    this.iconBackgroundColor,
    this.actionLabel,
    this.onAction,
    this.outlinedAction = false,
    this.liveRegion = false,
    this.physics = const AlwaysScrollableScrollPhysics(),
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
  });

  /// Keadaan kosong bersama untuk daftar kegiatan, riwayat, UKM, atau filter.
  const AppStateView.empty({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
    this.outlinedAction = true,
    this.physics = const AlwaysScrollableScrollPhysics(),
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
  }) : iconColor = AppColors.textSecondary,
       iconBackgroundColor = null,
       liveRegion = false;

  final IconData icon;
  final String title;
  final String? message;
  final Color iconColor;
  final Color? iconBackgroundColor;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool outlinedAction;
  final bool liveRegion;
  final ScrollPhysics physics;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final resolvedPadding = padding.resolve(Directionality.of(context));

    return LayoutBuilder(
      builder: (context, constraints) {
        final minHeight = constraints.hasBoundedHeight
            ? (constraints.maxHeight - resolvedPadding.vertical).clamp(
                0.0,
                double.infinity,
              )
            : 0.0;

        return SingleChildScrollView(
          physics: physics,
          padding: resolvedPadding,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Semantics(
                  container: true,
                  liveRegion: liveRegion,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ExcludeSemantics(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: iconBackgroundColor ?? AppColors.surface,
                            shape: BoxShape.circle,
                            border: iconBackgroundColor == null
                                ? Border.all(color: AppColors.border)
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: Icon(icon, size: 30, color: iconColor),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                        ),
                      ),
                      if (message != null && message!.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          message!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                            height: 1.45,
                          ),
                        ),
                      ],
                      if (actionLabel != null && onAction != null) ...[
                        const SizedBox(height: 20),
                        _ActionButton(
                          label: actionLabel!,
                          onPressed: onAction!,
                          outlined: outlinedAction,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.onPressed,
    required this.outlined,
  });

  final String label;
  final VoidCallback onPressed;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTheme.controlRadius),
    );
    const padding = EdgeInsets.symmetric(horizontal: 20, vertical: 12);
    const minSize = Size(140, AppTheme.minTouchTarget);

    if (outlined) {
      return OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary),
          minimumSize: minSize,
          padding: padding,
          shape: shape,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      );
    }

    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.surface,
        elevation: 0,
        minimumSize: minSize,
        padding: padding,
        shape: shape,
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }
}
