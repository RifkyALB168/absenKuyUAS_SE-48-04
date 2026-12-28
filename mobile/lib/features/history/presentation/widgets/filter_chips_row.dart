import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/attendance_history_item.dart';

class FilterChipsRow extends StatelessWidget {
  const FilterChipsRow({
    super.key,
    required this.selectedFilter,
    required this.totalCount,
    required this.hadirCount,
    required this.izinCount,
    required this.ditolakCount,
    required this.onSelected,
  });

  final HistoryFilter selectedFilter;
  final int totalCount;
  final int hadirCount;
  final int izinCount;
  final int ditolakCount;
  final ValueChanged<HistoryFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    final chips = [
      (HistoryFilter.semua, 'Semua ($totalCount)'),
      (HistoryFilter.hadir, 'Hadir ($hadirCount)'),
      (HistoryFilter.izin, 'Izin ($izinCount)'),
      (HistoryFilter.ditolak, 'Ditolak ($ditolakCount)'),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          for (int i = 0; i < chips.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            _buildChip(
              filter: chips[i].$1,
              label: chips[i].$2,
              isSelected: selectedFilter == chips[i].$1,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChip({
    required HistoryFilter filter,
    required String label,
    required bool isSelected,
  }) {
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? AppColors.primary : AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () => onSelected(filter),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? AppColors.primary : AppColors.border,
                width: 1,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: isSelected ? AppColors.surface : AppColors.textSecondary,
                fontSize: AppTypography.captionSize,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
