import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/entities/invitation.dart';
import '../../domain/entities/ukm.dart';
import '../../domain/repositories/group_repository.dart';
import '../bloc/groups_cubit.dart';
import '../bloc/invitations_cubit.dart';
import '../widgets/group_card.dart';

/// Undangan anggota untuk UKM yang dikelola (M2).
class InvitationsPage extends StatelessWidget {
  const InvitationsPage({
    super.key,
    required this.group,
    required this.repository,
    this.onReauthenticate,
  });

  final Ukm group;
  final GroupRepository repository;
  final VoidCallback? onReauthenticate;

  @override
  Widget build(BuildContext context) => BlocProvider<InvitationsCubit>(
    create: (_) => InvitationsCubit(repository, group.id)..load(),
    child: _InvitationsView(group: group, onReauthenticate: onReauthenticate),
  );
}

class _InvitationsView extends StatelessWidget {
  const _InvitationsView({required this.group, this.onReauthenticate});

  final Ukm group;
  final VoidCallback? onReauthenticate;

  Future<void> _openInviteSheet(BuildContext context) async {
    final cubit = context.read<InvitationsCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final email = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      builder: (_) => _InviteSheet(group: group, cubit: cubit),
    );
    if (email == null || !messenger.mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('Undangan dikirim ke $email.')),
    );
  }

  Future<void> _confirmRevoke(
    BuildContext context,
    Invitation invitation,
  ) async {
    final cubit = context.read<InvitationsCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Cabut undangan?'),
        content: Text(
          'Tautan undangan untuk ${invitation.email} tidak bisa dipakai lagi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.errorText),
            child: const Text('Cabut Undangan'),
          ),
        ],
      ),
    );
    if (confirmed != true || cubit.isClosed) return;

    final failure = await cubit.revoke(invitation);
    if (!messenger.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          failure?.message ??
              'Undangan untuk ${invitation.email} sudah dicabut.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<InvitationsCubit>();
    return BlocBuilder<InvitationsCubit, InvitationsState>(
      builder: (context, state) {
        final failure = state.failure;
        final blocked = failure != null && state.invitations.isEmpty;
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(title: const Text('Undangan')),
          bottomNavigationBar:
              state.status == GroupLoadStatus.loading || blocked
              ? null
              : SafeArea(
                  minimum: const EdgeInsets.all(16),
                  child: AppLoadingButton(
                    label: 'Undang Anggota',
                    onPressed: () => _openInviteSheet(context),
                  ),
                ),
          body: SafeArea(
            child: state.status == GroupLoadStatus.loading
                ? const AppLoadingView(message: 'Memuat undangan...')
                : blocked
                ? AppErrorView(
                    failure: failure,
                    onRetry: cubit.load,
                    onReauthenticate: onReauthenticate,
                    onAction: failure.isForbidden
                        ? () => Navigator.of(context).maybePop()
                        : null,
                  )
                : Column(
                    children: [
                      if (failure != null)
                        AppOfflineBanner(
                          message: failure.title,
                          onRetry: cubit.refresh,
                        ),
                      Expanded(
                        child: RefreshIndicator(
                          onRefresh: cubit.refresh,
                          child: state.invitations.isEmpty
                              ? AppStateView.empty(
                                  icon: Icons.mail_outline_rounded,
                                  title: 'Belum Ada Undangan',
                                  message:
                                      'Undang anggota ${group.name} lewat '
                                      'email mereka.',
                                )
                              : ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.all(16),
                                  children: [
                                    for (final item in state.invitations)
                                      _InvitationTile(
                                        invitation: item,
                                        isRevoking: state.revokingId == item.id,
                                        onRevoke: state.revokingId == null
                                            ? () =>
                                                  _confirmRevoke(context, item)
                                            : null,
                                      ),
                                  ],
                                ),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

class _InvitationTile extends StatelessWidget {
  const _InvitationTile({
    required this.invitation,
    required this.isRevoking,
    this.onRevoke,
  });

  final Invitation invitation;
  final bool isRevoking;
  final VoidCallback? onRevoke;

  @override
  Widget build(BuildContext context) {
    final isPending = invitation.status == InvitationStatus.pending;
    final (color, background) = switch (invitation.status) {
      InvitationStatus.pending => (
        AppColors.warningText,
        AppColors.warningTint,
      ),
      InvitationStatus.accepted => (
        AppColors.successText,
        AppColors.successTint,
      ),
      _ => (AppColors.textSecondary, AppColors.background),
    };
    final expiry = DateFormat('dd/MM/yyyy HH:mm')
        .format(invitation.expiresAt.toLocal());

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GroupCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    invitation.email,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (isPending) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Berlaku sampai $expiry',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  StatusBadge(
                    label: invitation.status.label,
                    color: color,
                    background: background,
                  ),
                ],
              ),
            ),
            if (isPending) ...[
              const SizedBox(width: 8),
              TextButton(
                onPressed: onRevoke,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.errorText,
                  minimumSize: const Size(0, AppTheme.minTouchTarget),
                ),
                child: Text(
                  isRevoking ? 'Mencabut…' : 'Cabut',
                  semanticsLabel: isRevoking
                      ? 'Mencabut undangan ${invitation.email}'
                      : 'Cabut undangan ${invitation.email}',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Menutup diri dengan alamat email setelah server menyatakan email terkirim.
class _InviteSheet extends StatefulWidget {
  const _InviteSheet({required this.group, required this.cubit});

  final Ukm group;
  final InvitationsCubit cubit;

  @override
  State<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<_InviteSheet> {
  final _controller = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _controller.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _error = 'Masukkan alamat email yang valid.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final failure = await widget.cubit.invite(email);
    if (!mounted) return;
    if (failure == null) {
      Navigator.of(context).pop(email);
      return;
    }
    setState(() {
      _sending = false;
      _error =
          AppFieldError.textFor(failure, 'email') ??
          // Server menjawab 503 khusus saat email tidak dapat dikirim.
          (failure.statusCode == 503
              ? 'Email undangan gagal dikirim. Coba lagi nanti.'
              : failure.message);
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_sending,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          24,
          24,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Undang Anggota ${widget.group.name}',
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              enabled: !_sending,
              autofocus: true,
              autocorrect: false,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.send,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Email anggota',
                helperText: 'Tautan hanya bisa dipakai sekali oleh email ini.',
                helperMaxLines: 3,
                errorText: _error,
                errorMaxLines: 4,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            AppLoadingButton(
              label: 'Kirim Undangan',
              isLoading: _sending,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
