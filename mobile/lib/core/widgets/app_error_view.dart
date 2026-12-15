import 'package:flutter/material.dart';

import '../error/app_error_code.dart';
import '../error/app_failure.dart';
import '../theme/app_colors.dart';
import 'app_state_view.dart';

/// Tampilan error bersama yang otomatis menyesuaikan ikon, warna, dan aksi
/// berdasarkan [AppFailure] (offline, sesi kedaluwarsa 401, akses ditolak 403,
/// timeout, atau error umum dengan tombol Coba Lagi).
class AppErrorView extends StatelessWidget {
  const AppErrorView({
    super.key,
    required this.failure,
    this.onRetry,
    this.onReauthenticate,
    this.onAction,
    this.actionLabel,
    this.physics = const AlwaysScrollableScrollPhysics(),
  });

  /// State penuh saat perangkat offline.
  AppErrorView.offline({
    super.key,
    String? message,
    this.onRetry,
    this.actionLabel,
    this.physics = const AlwaysScrollableScrollPhysics(),
  }) : failure = AppFailure(
         code: AppErrorCode.offline,
         title: 'Tidak Ada Koneksi Internet',
         message:
             message ??
             'Tidak ada koneksi internet. Periksa Wi-Fi atau data seluler Anda lalu coba lagi.',
         canRetry: true,
         retrySameRequest: true,
       ),
       onReauthenticate = null,
       onAction = null;

  /// State sesi kedaluwarsa (`401`) dengan CTA masuk ulang.
  AppErrorView.sessionExpired({
    super.key,
    String? message,
    this.onReauthenticate,
    this.actionLabel,
    this.physics = const AlwaysScrollableScrollPhysics(),
  }) : failure = AppFailure(
         code: AppErrorCode.unauthorized,
         title: 'Sesi Berakhir',
         message:
             message ??
             'Sesi Anda telah berakhir. Silakan masuk kembali untuk melanjutkan.',
         statusCode: 401,
         canRetry: false,
       ),
       onRetry = null,
       onAction = null;

  /// State akses ditolak (`403`) dengan penjelasan hak akses.
  AppErrorView.accessDenied({
    super.key,
    String? message,
    this.onAction,
    this.actionLabel,
    this.physics = const AlwaysScrollableScrollPhysics(),
  }) : failure = AppFailure(
         code: AppErrorCode.forbidden,
         title: 'Akses Ditolak',
         message:
             message ??
             'Anda tidak memiliki hak akses untuk membuka halaman atau data ini.',
         statusCode: 403,
         canRetry: false,
       ),
       onRetry = null,
       onReauthenticate = null;

  final AppFailure failure;
  final VoidCallback? onRetry;
  final VoidCallback? onReauthenticate;
  final VoidCallback? onAction;
  final String? actionLabel;
  final ScrollPhysics physics;

  @override
  Widget build(BuildContext context) {
    final (icon, iconColor, iconBg, resolvedLabel, resolvedAction) =
        switch (failure.code) {
          AppErrorCode.offline => (
            Icons.wifi_off_rounded,
            AppColors.warningText,
            AppColors.warningTint,
            actionLabel ?? 'Coba Lagi',
            onAction ?? onRetry,
          ),
          AppErrorCode.unauthorized => (
            Icons.lock_clock_rounded,
            AppColors.warningText,
            AppColors.warningTint,
            actionLabel ?? 'Masuk Ulang',
            onAction ?? onReauthenticate,
          ),
          AppErrorCode.forbidden => (
            Icons.block_rounded,
            AppColors.errorText,
            AppColors.errorTint,
            actionLabel ?? 'Kembali',
            onAction,
          ),
          AppErrorCode.notFound => (
            Icons.search_off_rounded,
            AppColors.textSecondary,
            null,
            actionLabel ?? (onAction != null ? 'Kembali' : 'Coba Lagi'),
            onAction ?? (failure.canRetry ? onRetry : null),
          ),
          AppErrorCode.timeout => (
            Icons.schedule_rounded,
            AppColors.warningText,
            AppColors.warningTint,
            actionLabel ?? 'Coba Lagi',
            onAction ?? onRetry,
          ),
          _ => (
            Icons.error_outline_rounded,
            AppColors.errorText,
            AppColors.errorTint,
            actionLabel ?? 'Coba Lagi',
            onAction ?? (failure.canRetry ? onRetry : null),
          ),
        };

    return AppStateView(
      icon: icon,
      iconColor: iconColor,
      iconBackgroundColor: iconBg,
      title: failure.title,
      message: failure.message,
      actionLabel: resolvedAction != null ? resolvedLabel : null,
      onAction: resolvedAction,
      liveRegion: true,
      physics: physics,
    );
  }
}
