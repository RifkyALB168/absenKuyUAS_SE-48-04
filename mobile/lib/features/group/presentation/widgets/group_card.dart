import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_status_badge.dart';
import '../../domain/entities/ukm.dart';

/// Kartu dasar layar UKM.
class GroupCard extends StatelessWidget {
  const GroupCard({
    super.key,
    required this.child,
    this.onTap,
    this.highlighted = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) =>
      AppCard(onTap: onTap, selected: highlighted, child: child);
}

class RoleBadge extends StatelessWidget {
  const RoleBadge({super.key, required this.role});

  final UkmRole role;

  @override
  Widget build(BuildContext context) {
    final isPengurus = role == UkmRole.pengurus;
    return StatusBadge(
      label: role.label,
      icon: isPengurus ? Icons.manage_accounts_outlined : Icons.person_outline,
      color: isPengurus ? AppColors.primary : AppColors.textSecondary,
      background: isPengurus ? AppColors.primaryTint : AppColors.background,
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    required this.background,
    this.icon = Icons.info_outline,
  });

  final String label;
  final Color color;
  final Color background;
  final IconData icon;

  @override
  Widget build(BuildContext context) => AppStatusBadge(
    label: label,
    icon: icon,
    color: color,
    background: background,
  );
}
