import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../widgets/recovery_code_card.dart';

/// Menampilkan kode pemulihan satu kali. Tidak dapat ditinggalkan sebelum
/// pengguna menyatakan kodenya sudah disimpan.
class SaveRecoveryCodePage extends StatefulWidget {
  const SaveRecoveryCodePage({
    super.key,
    required this.code,
    required this.onDone,
    this.doneLabel = 'Selesai',
  });

  final String code;
  final VoidCallback onDone;
  final String doneLabel;

  @override
  State<SaveRecoveryCodePage> createState() => _SaveRecoveryCodePageState();
}

class _SaveRecoveryCodePageState extends State<SaveRecoveryCodePage> {
  bool _isSaved = false;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _isSaved,
    child: Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Simpan Kode Pemulihan'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            const Text(
              'Simpan Kode Pemulihan Akun Anda',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: AppTypography.titleSize,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Kode ini hanya ditampilkan satu kali untuk mengatur ulang kata '
              'sandi jika lupa.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.xl),
            const RecoveryNotice(
              title: 'Berbeda dari Kode UKM',
              message:
                  'Kode ini milik akun pribadi Anda dan hanya dapat dipakai '
                  '1 kali untuk Lupa Kata Sandi. Gunakan Kode UKM dari '
                  'Pengurus saat ingin bergabung ke UKM.',
            ),
            const SizedBox(height: AppSpacing.lg),
            RecoveryCodeCard(
              code: widget.code,
              isSaved: _isSaved,
              onSavedChanged: (value) => setState(() => _isSaved = value),
            ),
            const SizedBox(height: AppSpacing.lg),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppTheme.minTouchTarget,
              ),
              child: FilledButton(
                onPressed: _isSaved ? widget.onDone : null,
                child: Text(widget.doneLabel),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
