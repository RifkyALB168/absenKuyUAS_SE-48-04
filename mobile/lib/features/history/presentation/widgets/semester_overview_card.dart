import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Statistik rekap presensi semester.
class SemesterOverviewCard extends StatelessWidget {
  const SemesterOverviewCard({
    super.key,
    required this.hadirCount,
    required this.izinCount,
    required this.ditolakCount,
    required this.attendanceRate,
  });

  final int hadirCount;
  final int izinCount;
  final int ditolakCount;
  final double attendanceRate;

  (String, Color, Color) get _ratingBadge {
    final total = hadirCount + izinCount + ditolakCount;
    if (total == 0) {
      return ('Belum Ada Data', AppColors.textSecondary, AppColors.background);
    }
    if (attendanceRate >= 80) {
      return ('Sangat Baik', AppColors.primary, AppColors.primaryTint);
    }
    if (attendanceRate >= 60) {
      return ('Cukup Baik', AppColors.warningText, AppColors.warningTint);
    }
    return ('Perlu Ditingkatkan', AppColors.errorText, AppColors.errorTint);
  }

  @override
  Widget build(BuildContext context) {
    final (badgeLabel, badgeFg, badgeBg) = _ratingBadge;
    final dotColor = (hadirCount + izinCount + ditolakCount) == 0
        ? AppColors.textSecondary
        : attendanceRate >= 80
        ? AppColors.success
        : attendanceRate >= 60
        ? AppColors.warning
        : AppColors.error;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primaryTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.4),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'TOTAL SEMESTER GANJIL 2026/2027',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              SizedBox(width: 8),
              Icon(
                Icons.calendar_month_outlined,
                color: AppColors.primary,
                size: 18,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _buildStatBox(
                icon: Icons.check_circle_rounded,
                iconColor: AppColors.success,
                count: '$hadirCount',
                label: 'HADIR',
              ),
              const SizedBox(width: 8),
              _buildStatBox(
                icon: Icons.assignment_outlined,
                iconColor: AppColors.warning,
                count: '$izinCount',
                label: 'IZIN',
              ),
              const SizedBox(width: 8),
              _buildStatBox(
                icon: Icons.cancel_rounded,
                iconColor: AppColors.error,
                count: '$ditolakCount',
                label: 'DITOLAK',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border, width: 1),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Tingkat Kehadiran: ${attendanceRate.toStringAsFixed(1)}%',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    badgeLabel,
                    style: TextStyle(
                      color: badgeFg,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatBox({
    required IconData icon,
    required Color iconColor,
    required String count,
    required String label,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border, width: 1),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: iconColor, size: 15),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    count,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
