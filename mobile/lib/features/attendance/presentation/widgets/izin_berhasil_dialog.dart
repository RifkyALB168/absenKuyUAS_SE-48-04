import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import 'izin_dialog.dart';

/// Tampil setelah server menyimpan pengajuan izin.
class IzinBerhasilDialog extends StatelessWidget {
  const IzinBerhasilDialog({super.key});

  @override
  Widget build(BuildContext context) => IzinDialog(
    children: [
      Center(
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: _surface,
            shape: BoxShape.circle,
            border: Border.all(color: _border),
          ),
          child: const Icon(
            Icons.assignment_turned_in_rounded,
            color: _green,
            size: 36,
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.xl),
      const Text(
        'Perizinan Terkirim!',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Color(0xFF17212D),
          fontSize: AppTypography.headlineSize,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      const Text(
        'Pengurus UKM akan meninjau pengajuan Anda. Statusnya tampil di Riwayat.',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: _green,
          fontSize: AppTypography.bodySize,
          height: 1.4,
        ),
      ),
      const SizedBox(height: AppSpacing.xl),
      Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _border),
        ),
        child: Row(
          children: [
            const Icon(Icons.schedule_rounded, color: _green, size: 22),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFD0E9DC),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Menunggu keputusan',
                  style: TextStyle(
                    color: _green,
                    fontWeight: FontWeight.w700,
                    fontSize: AppTypography.captionSize,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Tutup'),
      ),
    ],
  );
}

const _green = Color(0xFF24664E);
const _surface = Color(0xFFEEFBF5);
const _border = Color(0xFFC6E8D8);
