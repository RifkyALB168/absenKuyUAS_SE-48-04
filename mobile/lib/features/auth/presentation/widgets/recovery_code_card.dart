import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';

/// Kode pemulihan yang baru terbit, tombol salin, dan konfirmasi sudah disimpan.
class RecoveryCodeCard extends StatelessWidget {
  const RecoveryCodeCard({
    super.key,
    required this.code,
    required this.isSaved,
    required this.onSavedChanged,
  });

  final String code;
  final bool isSaved;
  final ValueChanged<bool> onSavedChanged;

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: code));
    messenger.showSnackBar(
      const SnackBar(content: Text('Kode pemulihan disalin.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.xl),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppTheme.cardRadius),
            border: Border.all(color: AppColors.primary),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'KODE PEMULIHAN AKUN PRIBADI',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: AppTypography.captionSize,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: SelectableText(
                  code,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontFamily: 'monospace',
                    fontSize: AppTypography.headlineSize,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppTheme.minTouchTarget,
                ),
                child: OutlinedButton.icon(
                  onPressed: () => _copy(context),
                  icon: const Icon(Icons.copy_rounded, size: 20),
                  label: const Text('Salin Kode Pemulihan'),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              const Text(
                'Jangan bagikan ke siapa pun.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.successText,
                  fontSize: AppTypography.bodySize,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        CheckboxListTile(
          value: isSaved,
          onChanged: (value) => onSavedChanged(value ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Saya sudah mencatat atau menyimpan kode pemulihan ini di tempat '
            'yang aman.',
            style: TextStyle(fontSize: AppTypography.bodySize),
          ),
        ),
      ],
    );
  }
}

/// Peringatan berlatar kuning pada layar kode pemulihan.
class RecoveryNotice extends StatelessWidget {
  const RecoveryNotice({super.key, required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.lg),
    decoration: BoxDecoration(
      color: AppColors.warningTint,
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      border: Border.all(color: AppColors.warning),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.warning_rounded, color: AppColors.warningText),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.warningText,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                message,
                style: const TextStyle(
                  color: AppColors.warningText,
                  fontSize: AppTypography.bodySize,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
