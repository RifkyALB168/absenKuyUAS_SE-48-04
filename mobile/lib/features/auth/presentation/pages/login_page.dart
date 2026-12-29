import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_links.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/open_external_link.dart';
import '../../../../core/widgets/app_loading_view.dart';
import '../../domain/entities/auth_user.dart';
import '../bloc/login_bloc.dart';
import '../bloc/login_event.dart';
import '../bloc/login_state.dart';
import '../widgets/login_mode_selector.dart';
import 'forgot_password_page.dart';
import 'register_page.dart';
import 'session_page.dart';

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocProvider(create: (_) => LoginBloc(), child: const LoginView());
}

class LoginView extends StatelessWidget {
  const LoginView({super.key});

  void _submit(BuildContext context) {
    FocusScope.of(context).unfocus();
    context.read<LoginBloc>().add(const LoginSubmitted());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.surface,
    body: SafeArea(
      child: BlocConsumer<LoginBloc, LoginState>(
        listener: (context, state) {
          if (state.status == LoginStatus.authenticated) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const SessionPage()),
            );
          }
          if (state.status == LoginStatus.authenticationFailure) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.loginError ?? 'Login gagal!')),
            );
          }
        },
        builder: (context, state) {
          final isLoading = state.status == LoginStatus.loading;
          final isPengurus = state.mode == LoginMode.ukm;
          return AutofillGroup(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: AppSpacing.sm),
                      Center(
                        child: Image.asset(
                          'assets/images/logo.webp',
                          semanticLabel: 'Logo absenKuy',
                          width: 64,
                          height: 64,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      const Text(
                        'Masuk ke absenKuy',
                        textAlign: TextAlign.center,
                        style: AppTypography.headline,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Pilih jenis akun untuk melanjutkan.',
                        textAlign: TextAlign.center,
                        style: AppTypography.body.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      const LoginModeSelector(),
                      const SizedBox(height: AppSpacing.xl),
                      const Text('Username', style: AppTypography.label),
                      const SizedBox(height: AppSpacing.sm),
                      TextField(
                        key: const Key('login-username'),
                        enabled: !isLoading,
                        autocorrect: false,
                        enableSuggestions: false,
                        autofillHints: const [AutofillHints.username],
                        textInputAction: TextInputAction.next,
                        onChanged: (value) => context.read<LoginBloc>().add(
                          LoginUsernameChanged(value),
                        ),
                        decoration: InputDecoration(
                          hintText: isPengurus
                              ? 'Username akun Pengurus'
                              : 'Username akun Anggota',
                          prefixIcon: const Icon(Icons.person_outline),
                          errorText: state.usernameError,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      const Text('Kata sandi', style: AppTypography.label),
                      const SizedBox(height: AppSpacing.sm),
                      TextField(
                        key: const Key('login-password'),
                        enabled: !isLoading,
                        obscureText: !state.isPasswordVisible,
                        autocorrect: false,
                        enableSuggestions: false,
                        autofillHints: const [AutofillHints.password],
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) {
                          if (!isLoading) _submit(context);
                        },
                        onChanged: (value) => context.read<LoginBloc>().add(
                          LoginPasswordChanged(value),
                        ),
                        decoration: InputDecoration(
                          hintText: 'Masukkan kata sandi',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: state.isPasswordVisible
                                ? 'Sembunyikan kata sandi'
                                : 'Tampilkan kata sandi',
                            onPressed: isLoading
                                ? null
                                : () => context.read<LoginBloc>().add(
                                    const LoginPasswordVisibilityToggled(),
                                  ),
                            icon: Icon(
                              state.isPasswordVisible
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                          errorText: state.passwordError,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      CheckboxListTile(
                        value: state.rememberMe,
                        onChanged: isLoading
                            ? null
                            : (_) => context.read<LoginBloc>().add(
                                const LoginRememberMeToggled(),
                              ),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Tetap masuk di perangkat ini',
                          style: AppTypography.body,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: isLoading
                              ? null
                              : () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const ForgotPasswordPage(),
                                  ),
                                ),
                          child: const Text('Lupa kata sandi?'),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppLoadingButton(
                        key: const Key('login-submit'),
                        label: isPengurus
                            ? 'Masuk sebagai Pengurus UKM'
                            : 'Masuk sebagai Anggota',
                        isLoading: isLoading,
                        onPressed: () => _submit(context),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Text(
                        'Belum punya akun Anggota?',
                        textAlign: TextAlign.center,
                        style: AppTypography.body.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      TextButton(
                        onPressed: isLoading
                            ? null
                            : () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const RegisterPage(),
                                ),
                              ),
                        child: const Text('Daftar akun Anggota'),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextButton.icon(
                        onPressed: isLoading
                            ? null
                            : () => openExternalLink(
                                context,
                                AppLinks.organizationRegistration,
                              ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: const Text('Daftarkan organisasi Anda'),
                        style: TextButton.styleFrom(
                          textStyle: AppTypography.caption,
                        ),
                      ),
                      Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          TextButton(
                            onPressed: isLoading
                                ? null
                                : () => openExternalLink(
                                    context,
                                    AppLinks.privacyPolicy,
                                  ),
                            style: TextButton.styleFrom(
                              textStyle: AppTypography.caption,
                            ),
                            child: const Text('Kebijakan Privasi'),
                          ),
                          TextButton(
                            onPressed: isLoading
                                ? null
                                : () => openExternalLink(
                                    context,
                                    AppLinks.accountDeletion,
                                  ),
                            style: TextButton.styleFrom(
                              textStyle: AppTypography.caption,
                            ),
                            child: const Text('Hapus Akun'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}
