import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/error.dart';

/// `data` dan `failure` sama-sama terisi jika pembaruan gagal tetapi data
/// sebelumnya masih boleh ditampilkan.
class LoadState<T> extends Equatable {
  const LoadState({this.data, this.failure});

  final T? data;
  final AppFailure? failure;

  @override
  List<Object?> get props => [data, failure];
}

/// Memuat satu data dari server, dengan muat ulang yang menjaga data lama.
class LoadCubit<T> extends Cubit<LoadState<T>> {
  LoadCubit(this._fetch) : super(LoadState<T>());

  final Future<T> Function() _fetch;

  Future<void> load() {
    emit(LoadState<T>());
    return refresh();
  }

  Future<void> refresh() async {
    try {
      final data = await _fetch();
      if (!isClosed) emit(LoadState<T>(data: data));
    } catch (error) {
      if (isClosed) return;
      final failure = ErrorMapper.fromException(error);
      emit(
        LoadState<T>(
          // Data peserta tidak boleh tertinggal setelah hak akses hilang.
          data: failure.isForbidden || failure.isUnauthorized
              ? null
              : state.data,
          failure: failure,
        ),
      );
    }
  }
}
