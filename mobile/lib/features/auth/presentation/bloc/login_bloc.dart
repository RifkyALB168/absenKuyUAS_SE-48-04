import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../data/database/database_helper.dart';
import '../../domain/repositories/auth_repository.dart';
import 'login_event.dart';
import 'login_state.dart';

class LoginBloc extends Bloc<LoginEvent, LoginState> {
  final AuthRepository authRepository;
  final DatabaseHelper databaseHelper;

  LoginBloc({
    AuthRepository? repository,
    DatabaseHelper? database,
  })  : authRepository = repository ?? AuthRepository(),
        databaseHelper = database ?? DatabaseHelper.instance,
        super(const LoginState()) {
    // Ketika email berubah.
    on<LoginEmailChanged>((event, emit) {
      emit(
        state.copyWith(
          email: event.email,
          clearEmailError: true,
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
      emit(
        state.copyWith(
          isPasswordVisible: !state.isPasswordVisible,
        ),
      );
    });

    // Ketika checkbox tetap masuk berubah.
    on<LoginRememberMeToggled>((event, emit) {
      emit(
        state.copyWith(
          rememberMe: !state.rememberMe,
        ),
      );
    });

    // Ketika tombol Masuk ditekan.
    on<LoginSubmitted>((event, emit) async {
      final currentState = state;

      String? emailError;
      String? passwordError;

      // Validasi email.
      if (currentState.email.trim().isEmpty) {
        emailError = 'Email tidak boleh kosong';
      } else if (!RegExp(
        r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
      ).hasMatch(currentState.email.trim())) {
        emailError = 'Format email tidak valid';
      }

      // Validasi password.
      if (currentState.password.isEmpty) {
        passwordError = 'Password tidak boleh kosong';
      } else if (currentState.password.length < 6) {
        passwordError = 'Password minimal 6 karakter';
      }

      // Jika terdapat kesalahan input.
      if (emailError != null || passwordError != null) {
        emit(
          currentState.copyWith(
            emailError: emailError,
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
          clearEmailError: true,
          clearPasswordError: true,
          clearLoginError: true,
          status: LoginStatus.loading,
        ),
      );

      try {
        // Memeriksa akun melalui backend sesuai pilihan Anggota/UKM.
        final result = await authRepository.login(
          currentState.email.trim(),
          currentState.password,
          mode: currentState.mode,
        );

        // Menyimpan token dan data pengguna ke SQLite.
        await databaseHelper.saveSession(
          token: result.token,
          userId: result.user.id,
          nama: result.user.nama,
          email: result.user.email,
          expiresAt: result.expiresAt,
          loginMode: result.loginAs.apiValue,
          emailVerified: result.user.emailVerified,
        );

        // Login berhasil. `state.mode` menjadi dasar routing Beranda/Kelola UKM.
        emit(
          state.copyWith(
            emailVerified: result.user.emailVerified,
            clearEmailError: true,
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
