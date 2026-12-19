import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/widgets.dart';
import '../bloc/load_cubit.dart';

/// Keadaan memuat, gagal, dan data lama untuk sebuah [LoadCubit].
class LoadView<T> extends StatelessWidget {
  const LoadView({
    super.key,
    required this.loadingMessage,
    required this.builder,
    this.onReauthenticate,
  });

  final String loadingMessage;

  /// Harus mengembalikan widget yang bisa digulir untuk tarik-segarkan.
  final Widget Function(BuildContext context, T data) builder;
  final VoidCallback? onReauthenticate;

  @override
  Widget build(BuildContext context) => BlocBuilder<LoadCubit<T>, LoadState<T>>(
    builder: (context, state) {
      final cubit = context.read<LoadCubit<T>>();
      final data = state.data;
      final failure = state.failure;
      if (data == null) {
        return failure == null
            ? AppLoadingView(message: loadingMessage)
            : AppErrorView(
                failure: failure,
                onRetry: cubit.load,
                onReauthenticate: onReauthenticate,
                onAction: failure.isForbidden
                    ? () => Navigator.of(context).maybePop()
                    : null,
              );
      }
      return Column(
        children: [
          if (failure != null)
            AppOfflineBanner(message: failure.title, onRetry: cubit.refresh),
          Expanded(
            child: RefreshIndicator(
              onRefresh: cubit.refresh,
              child: builder(context, data),
            ),
          ),
        ],
      );
    },
  );
}
