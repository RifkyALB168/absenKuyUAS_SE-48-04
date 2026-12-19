import 'package:equatable/equatable.dart';

import '../../data/models/user_model.dart';

enum LoginStatus {
  initial,
  loading,
  validationFailure,
  validationSuccess,
  authenticationFailure,
  authenticated,
}

class LoginState extends Equatable {
  final String email;
  final String password;

  // Pilihan masuk yang dipakai pada percobaan login ini.
  final LoginMode mode;

  // Hasil login terakhir: false berarti perlu layar Verifikasi Email.
  final bool emailVerified;

  final bool isPasswordVisible;
  final bool rememberMe;

  final String? emailError;
  final String? passwordError;
  final String? loginError;

  final LoginStatus status;

  const LoginState({
    this.email = '',
    this.password = '',
    this.mode = LoginMode.anggota,
    this.emailVerified = true,
    this.isPasswordVisible = false,
    this.rememberMe = false,
    this.emailError,
    this.passwordError,
    this.loginError,
    this.status = LoginStatus.initial,
  });

  LoginState copyWith({
    String? email,
    String? password,
    LoginMode? mode,
    bool? emailVerified,
    bool? isPasswordVisible,
    bool? rememberMe,
    String? emailError,
    String? passwordError,
    String? loginError,
    LoginStatus? status,
    bool clearEmailError = false,
    bool clearPasswordError = false,
    bool clearLoginError = false,
  }) {
    return LoginState(
      email: email ?? this.email,
      password: password ?? this.password,
      mode: mode ?? this.mode,
      emailVerified: emailVerified ?? this.emailVerified,
      isPasswordVisible:
          isPasswordVisible ?? this.isPasswordVisible,
      rememberMe: rememberMe ?? this.rememberMe,
      emailError:
          clearEmailError ? null : emailError ?? this.emailError,
      passwordError:
          clearPasswordError ? null : passwordError ?? this.passwordError,
      loginError:
          clearLoginError ? null : loginError ?? this.loginError,
      status: status ?? this.status,
    );
  }

  @override
  List<Object?> get props => [
        email,
        password,
        mode,
        emailVerified,
        isPasswordVisible,
        rememberMe,
        emailError,
        passwordError,
        loginError,
        status,
      ];
}
