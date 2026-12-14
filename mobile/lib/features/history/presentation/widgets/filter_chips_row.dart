import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

class FilterChipsRow extends StatelessWidget {
  const FilterChipsRow({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          _buildChip(label: 'Semua (16)', isSelected: true),
          const SizedBox(width: 8),
          _buildChip(label: 'Hadir (14)', isSelected: false),
          const SizedBox(width: 8),
          _buildChip(label: 'Izin (1)', isSelected: false),
          const SizedBox(width: 8),
          _buildChip(label: 'Ditolak (1)', isSelected: false),
        ],
      ),
    );
  }

  Widget _buildChip({required String label, required bool isSelected}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: isSelected ? AppColors.primary : AppColors.surface,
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
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
    );
  }
}
