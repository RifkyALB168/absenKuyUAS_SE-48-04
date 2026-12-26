import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/auth_user.dart';
import '../bloc/login_bloc.dart';
import '../bloc/login_event.dart';
import '../bloc/login_state.dart';

// Pilihan masuk sebagai Anggota atau UKM (Pengurus) di layar Login.
class LoginModeSelector extends StatelessWidget {
  const LoginModeSelector({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LoginBloc, LoginState>(
      buildWhen: (previous, current) =>
          previous.mode != current.mode ||
          (previous.status == LoginStatus.loading) !=
              (current.status == LoginStatus.loading),
      builder: (context, state) {
        final isLoading = state.status == LoginStatus.loading;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Masuk sebagai',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 10),
            SegmentedButton<LoginMode>(
              segments: const [
                ButtonSegment(
                  value: LoginMode.anggota,
                  label: Text('Anggota'),
                  icon: Icon(Icons.person_outline),
                ),
                ButtonSegment(
                  value: LoginMode.ukm,
                  label: Text('UKM'),
                  icon: Icon(Icons.groups_outlined),
                ),
              ],
              selected: {state.mode},
              showSelectedIcon: false,
              onSelectionChanged: isLoading
                  ? null
                  : (selection) {
                      context
                          .read<LoginBloc>()
                          .add(LoginModeChanged(selection.first));
                    },
            ),
            if (state.mode == LoginMode.ukm) ...[
              const SizedBox(height: 8),
              Text(
                'Khusus Pengurus UKM yang akunnya disiapkan oleh tim absenKuy.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
