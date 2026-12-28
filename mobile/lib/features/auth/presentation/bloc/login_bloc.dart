import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../data/database/database_helper.dart';
import '../../data/repositories/http_auth_repository.dart';
import '../../domain/identity_rules.dart';
import '../../domain/auth_access_policy.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/services/session_service.dart';
import 'login_event.dart';
import 'login_state.dart';

class LoginBloc extends Bloc<LoginEvent, LoginState> {
  final AuthRepository authRepository;
  final SessionStorage storage;

  LoginBloc({AuthRepository? repository, SessionStorage? storage})
    : authRepository = repository ?? HttpAuthRepository(),
      storage = storage ?? DatabaseHelper.instance,
      super(const LoginState()) {
    // Ketika username berubah.
    on<LoginUsernameChanged>((event, emit) {
      emit(
        state.copyWith(
          username: event.username,
          clearUsernameError: true,
          clearLoginError: true,
          status: LoginStatus.initial,
        ),
      );
    });

    // Ketika password berubah.
    on<LoginPasswordChanged>((event, emit) {
      emit(
        state.copyWith(
          password: event.password,
          clearPasswordError: true,
          clearLoginError: true,
          status: LoginStatus.initial,
        ),
      );
    });

    // Ketika pilihan Anggota/UKM berubah.
    on<LoginModeChanged>((event, emit) {
      emit(
        state.copyWith(
          mode: event.mode,
          clearLoginError: true,
          status: LoginStatus.initial,
        ),
      );
    });

    // Ketika tombol mata password ditekan.
    on<LoginPasswordVisibilityToggled>((event, emit) {
      emit(state.copyWith(isPasswordVisible: !state.isPasswordVisible));
    });

    // Ketika checkbox tetap masuk berubah.
    on<LoginRememberMeToggled>((event, emit) {
      emit(state.copyWith(rememberMe: !state.rememberMe));
    });

    // Ketika tombol Masuk ditekan.
    on<LoginSubmitted>((event, emit) async {
      if (state.status == LoginStatus.loading) return;
      final currentState = state;

      String? usernameError;
      String? passwordError;

      // Validasi username.
      if (currentState.username.trim().isEmpty) {
        usernameError = 'Username tidak boleh kosong';
      } else if (!usernamePattern.hasMatch(currentState.username.trim())) {
        usernameError = 'Username 3-50 karakter tanpa spasi';
      }

      // Validasi password.
      if (currentState.password.isEmpty) {
        passwordError = 'Password tidak boleh kosong';
      } else if (currentState.password.length < 6) {
        passwordError = 'Password minimal 6 karakter';
      }

      // Jika terdapat kesalahan input.
      if (usernameError != null || passwordError != null) {
        emit(
          currentState.copyWith(
            usernameError: usernameError,
            passwordError: passwordError,
            clearLoginError: true,
            status: LoginStatus.validationFailure,
          ),
        );
        return;
      }

      // Memulai proses login.
      emit(
        currentState.copyWith(
          clearUsernameError: true,
          clearPasswordError: true,
          clearLoginError: true,
          status: LoginStatus.loading,
        ),
      );

      try {
        // Memeriksa akun melalui backend sesuai pilihan Anggota/UKM.
        final result = await authRepository.login(
          currentState.username.trim(),
          currentState.password,
          mode: currentState.mode,
        );

        final accessFailure = loginAccessFailure(
          currentState.mode,
          isPengurusAccount: result.isPengurusAccount,
          canManage: result.canManage,
        );
        if (accessFailure != null || result.loginAs != currentState.mode) {
          try {
            await authRepository.logout(result.token);
          } catch (_) {
            // Sesi yang salah jalur tidak disimpan meskipun pencabutan gagal.
          }
          throw accessFailure ??
              const AuthApiException(
                'Pilihan masuk tidak sesuai dengan respons server. Silakan masuk ulang.',
                code: 'LOGIN_MODE_MISMATCH',
                statusCode: 403,
              );
        }

        // Simpan lintas buka ulang hanya jika pengguna memilih Tetap masuk.
        await this.storage.saveSession(
          token: result.token,
          userId: result.user.id,
          nama: result.user.nama,
          username: result.user.username,
          nim: result.user.nim,
          expiresAt: result.expiresAt,
          loginMode: result.loginAs.apiValue,
          persistent: currentState.rememberMe,
        );

        // Login berhasil. `state.mode` menjadi dasar routing Beranda/Kelola UKM.
        emit(
          state.copyWith(
            clearUsernameError: true,
            clearPasswordError: true,
            clearLoginError: true,
            status: LoginStatus.authenticated,
          ),
        );
      } on AuthApiException catch (error) {
        // Error autentikasi dari backend.
        emit(
          state.copyWith(
            loginError: error.message,
            status: LoginStatus.authenticationFailure,
          ),
        );
      } catch (error) {
        // Error lainnya, termasuk kegagalan menyimpan sesi.
        emit(
          state.copyWith(
            loginError: 'Terjadi kesalahan. Silakan coba lagi.',
            status: LoginStatus.authenticationFailure,
          ),
        );
      }
    });
  }
}
