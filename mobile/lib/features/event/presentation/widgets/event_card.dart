import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_status_badge.dart';
import '../pages/kegiatan.dart';

/// Kartu satu kegiatan pada daftar M3.
///
/// Hanya menampilkan data dari [Kegiatan]; tidak ada aksi selain
/// [onTap] opsional.
class EventCard extends StatelessWidget {
  const EventCard({super.key, required this.kegiatan, this.onTap});

  final Kegiatan kegiatan;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            _Chip(text: kegiatan.kelompok, tinted: true),
            _StatusChip(status: kegiatan.status),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text(kegiatan.judul, style: AppTypography.sectionTitle),
        const SizedBox(height: AppSpacing.md),
        _MetaRow(
          icon: Icons.event_outlined,
          text: '${kegiatan.tanggal} • ${kegiatan.jam}',
        ),
        const SizedBox(height: AppSpacing.sm),
        _MetaRow(
          icon: Icons.place_outlined,
          text: '${kegiatan.lokasi} • Radius ${kegiatan.radiusMeter} m',
        ),
        const Divider(height: AppSpacing.xl, color: AppColors.border),
        Row(
          children: <Widget>[
            if (kegiatan.hadir != null && kegiatan.total != null) ...[
              const Icon(
                Icons.groups_outlined,
                size: 15,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '${kegiatan.hadir}/${kegiatan.total} anggota hadir',
                  style: const TextStyle(
                    fontSize: AppTypography.captionSize,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ] else
              const Spacer(),
            const Icon(
              Icons.chevron_right,
              size: 18,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ],
    ),
  );
}

/// Baris ikon + teks untuk tanggal dan lokasi.
class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Icon(icon, size: 18, color: AppColors.textSecondary),
      const SizedBox(width: AppSpacing.sm),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(
            fontSize: AppTypography.bodySize,
            height: 1.5,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    ],
  );
}

/// Chip nama kelompok.
class _Chip extends StatelessWidget {
  const _Chip({required this.text, this.tinted = false});

  final String text;
  final bool tinted;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.xs,
    ),
    decoration: BoxDecoration(
      color: tinted ? AppColors.primaryTint : AppColors.background,
      borderRadius: BorderRadius.circular(100),
    ),
    child: Text(
      text,
      overflow: TextOverflow.ellipsis,
      maxLines: 2,
      style: TextStyle(
        fontSize: AppTypography.captionSize,
        fontWeight: FontWeight.w700,
        color: tinted ? AppColors.primary : AppColors.textSecondary,
      ),
    ),
  );
}

/// Chip status kegiatan dengan warna sesuai [StatusKegiatan].
class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final StatusKegiatan status;

  @override
  Widget build(BuildContext context) {
    final (String label, Color fg, Color bg) = switch (status) {
      StatusKegiatan.berlangsung => (
        'Berlangsung',
        AppColors.successText,
        AppColors.successTint,
      ),
      StatusKegiatan.dijadwalkan => (
        'Dijadwalkan',
        AppColors.primary,
        AppColors.primaryTint,
      ),
      StatusKegiatan.ditutup => (
        'Ditutup',
        AppColors.textSecondary,
        AppColors.background,
      ),
      StatusKegiatan.dibatalkan => (
        'Dibatalkan',
        AppColors.errorText,
        AppColors.errorTint,
      ),
    };

    return AppStatusBadge(
      label: label,
      color: fg,
      background: bg,
      icon: switch (status) {
        StatusKegiatan.berlangsung => Icons.play_circle_outline,
        StatusKegiatan.dijadwalkan => Icons.event_outlined,
        StatusKegiatan.ditutup => Icons.lock_outline,
        StatusKegiatan.dibatalkan => Icons.cancel_outlined,
      },
    );
  }
}
