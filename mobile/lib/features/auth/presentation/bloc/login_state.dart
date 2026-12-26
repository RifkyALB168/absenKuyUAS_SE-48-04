import 'package:equatable/equatable.dart';

import '../../domain/entities/auth_user.dart';

enum LoginStatus {
  initial,
  loading,
  validationFailure,
  validationSuccess,
  authenticationFailure,
  authenticated,
}

class LoginState extends Equatable {
  final String username;
  final String password;

  // Pilihan masuk yang dipakai pada percobaan login ini.
  final LoginMode mode;

  final bool isPasswordVisible;
  final bool rememberMe;

  final String? usernameError;
  final String? passwordError;
  final String? loginError;

  final LoginStatus status;

  const LoginState({
    this.username = '',
    this.password = '',
    this.mode = LoginMode.anggota,
    this.isPasswordVisible = false,
    this.rememberMe = false,
    this.usernameError,
    this.passwordError,
    this.loginError,
    this.status = LoginStatus.initial,
  });

  LoginState copyWith({
    String? username,
    String? password,
    LoginMode? mode,
    bool? isPasswordVisible,
    bool? rememberMe,
    String? usernameError,
    String? passwordError,
    String? loginError,
    LoginStatus? status,
    bool clearUsernameError = false,
    bool clearPasswordError = false,
    bool clearLoginError = false,
  }) {
    return LoginState(
      username: username ?? this.username,
      password: password ?? this.password,
      mode: mode ?? this.mode,
      isPasswordVisible:
          isPasswordVisible ?? this.isPasswordVisible,
      rememberMe: rememberMe ?? this.rememberMe,
      usernameError:
          clearUsernameError ? null : usernameError ?? this.usernameError,
      passwordError:
          clearPasswordError ? null : passwordError ?? this.passwordError,
      loginError:
          clearLoginError ? null : loginError ?? this.loginError,
      status: status ?? this.status,
    );
  }

  @override
  List<Object?> get props => [
        username,
        password,
        mode,
        isPasswordVisible,
        rememberMe,
        usernameError,
        passwordError,
        loginError,
        status,
      ];
}
