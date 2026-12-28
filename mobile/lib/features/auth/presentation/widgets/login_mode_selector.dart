import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/auth_user.dart';
import '../bloc/login_bloc.dart';
import '../bloc/login_event.dart';
import '../bloc/login_state.dart';

/// Identitas peran di login; nilai mode tetap mengikuti kontrak API.
class LoginModeSelector extends StatelessWidget {
  const LoginModeSelector({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<LoginBloc, LoginState>(
    buildWhen: (previous, current) =>
        previous.mode != current.mode ||
        (previous.status == LoginStatus.loading) !=
            (current.status == LoginStatus.loading),
    builder: (context, state) {
      final isLoading = state.status == LoginStatus.loading;
      final options = [
        for (final mode in LoginMode.values)
          _RoleOption(
            key: ValueKey('login-role-${mode.apiValue}'),
            mode: mode,
            selected: state.mode == mode,
            onPressed: isLoading
                ? null
                : () => context.read<LoginBloc>().add(LoginModeChanged(mode)),
          ),
      ];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Masuk sebagai', style: AppTypography.sectionTitle),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final useRow =
                  constraints.maxWidth >= 300 &&
                  MediaQuery.textScalerOf(context)
                          .scale(AppTypography.bodySize) <=
                      20;
              if (useRow) {
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: options[0]),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(child: options[1]),
                    ],
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  options[0],
                  const SizedBox(height: AppSpacing.md),
                  options[1],
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          Semantics(
            liveRegion: true,
            child: AppCard(
              color: AppColors.background,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ExcludeSemantics(
                    child: Icon(
                      Icons.info_outline,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Akun Anggota dan Pengurus UKM terpisah.',
                          style: AppTypography.badge,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          state.mode == LoginMode.ukm
                              ? 'Gunakan akun Pengurus yang disiapkan oleh tim absenKuy.'
                              : 'Gunakan akun Anggota Anda. Pendaftaran baru khusus untuk Anggota.',
                          style: AppTypography.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _RoleOption extends StatelessWidget {
  const _RoleOption({
    super.key,
    required this.mode,
    required this.selected,
    required this.onPressed,
  });

  final LoginMode mode;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final isPengurus = mode == LoginMode.ukm;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          padding: AppSpacing.cardPadding,
          alignment: Alignment.centerLeft,
          backgroundColor: selected ? AppColors.primaryTint : AppColors.surface,
          foregroundColor: selected ? AppColors.primary : AppColors.textPrimary,
          side: BorderSide(
            color: selected ? AppColors.primary : AppColors.textSecondary,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(
                    isPengurus ? Icons.groups_outlined : Icons.person_outline,
                    size: 24,
                  ),
                  if (selected)
                    const Icon(Icons.check_circle_rounded, size: 20),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(isPengurus ? 'Pengurus UKM' : 'Anggota'),
            const SizedBox(height: AppSpacing.xs),
            Text(
              isPengurus ? 'Kelola kegiatan UKM' : 'Presensi dan riwayat',
              style: AppTypography.caption.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
