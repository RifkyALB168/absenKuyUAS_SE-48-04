import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/widgets.dart';
import '../bloc/load_cubit.dart';

/// Foto bukti privat yang diambil dari server dengan sesi pengguna.
class EvidencePhoto extends StatelessWidget {
  const EvidencePhoto({
    super.key,
    required this.load,
    required this.semanticLabel,
  });

  final Future<Uint8List> Function() load;
  final String semanticLabel;

  static const _message = TextStyle(color: AppColors.textSecondary);

  @override
  Widget build(BuildContext context) => BlocProvider<LoadCubit<Uint8List>>(
    create: (_) => LoadCubit(load)..load(),
    child: BlocBuilder<LoadCubit<Uint8List>, LoadState<Uint8List>>(
      builder: (context, state) {
        final bytes = state.data;
        if (bytes != null) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              bytes,
              height: 280,
              fit: BoxFit.contain,
              semanticLabel: semanticLabel,
              errorBuilder: (_, _, _) => const Text(
                'Foto bukti tidak dapat ditampilkan.',
                style: _message,
              ),
            ),
          );
        }
        if (state.failure == null) {
          return const AppLoadingView(message: 'Memuat foto...', compact: true);
        }
        return Row(
          children: [
            const Expanded(
              child: Text('Foto bukti gagal dimuat.', style: _message),
            ),
            TextButton(
              onPressed: context.read<LoadCubit<Uint8List>>().load,
              child: const Text('Coba Lagi'),
            ),
          ],
        );
      },
    ),
  );
}

/// Satu baris label dan nilai di bawah foto bukti.
class EvidenceRow extends StatelessWidget {
  const EvidenceRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.sm),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          flex: 3,
          child: Text(
            value,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}
