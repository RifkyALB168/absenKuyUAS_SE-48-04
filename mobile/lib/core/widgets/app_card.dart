import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';

/// Kartu bersama dengan garis tepi dan umpan balik ketuk yang konsisten.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.selected = false,
    this.color = AppColors.surface,
    this.borderColor,
    this.padding = AppSpacing.cardPadding,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool selected;
  final Color color;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      side: BorderSide(
        color: borderColor ?? (selected ? AppColors.primary : AppColors.border),
        width: selected ? 1.5 : 1,
      ),
    );
    final content = Padding(padding: padding, child: child);

    return Semantics(
      selected: selected ? true : null,
      button: onTap != null ? true : null,
      child: Material(
        color: color,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? content
            : InkWell(onTap: onTap, customBorder: shape, child: content),
      ),
    );
  }
}
