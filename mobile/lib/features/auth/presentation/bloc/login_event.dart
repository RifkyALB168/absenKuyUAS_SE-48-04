import 'package:equatable/equatable.dart';

import '../../domain/entities/auth_user.dart';

abstract class LoginEvent extends Equatable {
  const LoginEvent();

  @override
  List<Object?> get props => [];
}

// Dipanggil ketika pengguna mengetik username.
class LoginUsernameChanged extends LoginEvent {
  final String username;

  const LoginUsernameChanged(this.username);

  @override
  List<Object?> get props => [username];
}

// Dipanggil ketika pengguna mengetik password.
class LoginPasswordChanged extends LoginEvent {
  final String password;

  const LoginPasswordChanged(this.password);

  @override
  List<Object?> get props => [password];
}

// Dipanggil ketika pengguna memilih masuk sebagai Anggota atau UKM.
class LoginModeChanged extends LoginEvent {
  final LoginMode mode;

  const LoginModeChanged(this.mode);

  @override
  List<Object?> get props => [mode];
}

// Dipanggil ketika pengguna menekan ikon mata.
class LoginPasswordVisibilityToggled extends LoginEvent {
  const LoginPasswordVisibilityToggled();
}

// Dipanggil ketika checkbox tetap masuk berubah.
class LoginRememberMeToggled extends LoginEvent {
  const LoginRememberMeToggled();
}

// Dipanggil ketika tombol Masuk ditekan.
class LoginSubmitted extends LoginEvent {
  const LoginSubmitted();
}
