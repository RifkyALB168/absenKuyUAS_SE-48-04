import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'app_state_view.dart';

/// Tampilan keadaan kosong bersama untuk daftar kegiatan, riwayat, UKM,
/// atau hasil filter yang tidak memiliki data.
class AppEmptyView extends StatelessWidget {
  const AppEmptyView({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
    this.outlinedAction = true,
    this.physics = const AlwaysScrollableScrollPhysics(),
  });

  final String title;
  final String? message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool outlinedAction;
  final ScrollPhysics physics;

  @override
  Widget build(BuildContext context) {
    return AppStateView(
      icon: icon,
      iconColor: AppColors.textSecondary,
      title: title,
      message: message,
      actionLabel: actionLabel,
      onAction: onAction,
      outlinedAction: outlinedAction,
      physics: physics,
    );
  }
}
