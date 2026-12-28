import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/error/error.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/account_identity.dart';
import '../../../core/widgets/widgets.dart';
import '../../group/domain/entities/ukm.dart';
import '../../group/presentation/widgets/group_card.dart';
import '../../recap/presentation/bloc/load_cubit.dart';
import '../../recap/presentation/widgets/evidence_photo.dart';
import '../../recap/presentation/widgets/load_view.dart';
import '../domain/leave.dart';

/// Antrean peninjauan izin dan sakit untuk Pengurus UKM (S1).
class LeavesPage extends StatelessWidget {
  const LeavesPage({
    super.key,
    required this.group,
    required this.repository,
    this.onReauthenticate,
  });

  final Ukm group;
  final LeaveRepository repository;
  final VoidCallback? onReauthenticate;

  Future<void> _open(BuildContext context, LeaveRequest leave) async {
    final cubit = context.read<LoadCubit<List<LeaveRequest>>>();
    final messenger = ScaffoldMessenger.of(context);
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (_) => _LeaveSheet(leave: leave, repository: repository),
    );
    if (message == null) return;
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
    if (!cubit.isClosed) await cubit.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<LoadCubit<List<LeaveRequest>>>(
      create: (_) => LoadCubit(() => repository.getLeaves(group.id))..load(),
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Pengajuan Izin')),
        body: SafeArea(
          child: LoadView<List<LeaveRequest>>(
            loadingMessage: 'Memuat pengajuan...',
            onReauthenticate: onReauthenticate,
            builder: (context, leaves) => leaves.isEmpty
                ? AppStateView.empty(
                    icon: Icons.assignment_outlined,
                    title: 'Belum Ada Pengajuan',
                    message:
                        'Izin dan sakit dari anggota ${group.name} akan tampil '
                        'di sini.',
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: leaves.length,
                    itemBuilder: (context, index) => _LeaveTile(
                      leave: leaves[index],
                      onTap: () => _open(context, leaves[index]),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _LeaveTile extends StatelessWidget {
  const _LeaveTile({required this.leave, required this.onTap});

  final LeaveRequest leave;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Semantics(
      button: true,
      child: GroupCard(
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    leave.name,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${leave.type.label} · ${leave.eventTitle}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: AppTypography.bodySize,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _LeaveBadge(leave.status),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    ),
  );
}

class _LeaveBadge extends StatelessWidget {
  const _LeaveBadge(this.status);

  final LeaveStatus status;

  @override
  Widget build(BuildContext context) {
    final (color, background) = switch (status) {
      LeaveStatus.pending => (AppColors.warningText, AppColors.warningTint),
      LeaveStatus.approved => (AppColors.successText, AppColors.successTint),
      LeaveStatus.rejected => (AppColors.errorText, AppColors.errorTint),
    };
    return StatusBadge(
      label: status.label,
      color: color,
      background: background,
    );
  }
}

/// Detail pengajuan. Ditutup dengan pesan hasil setelah ada keputusan.
class _LeaveSheet extends StatefulWidget {
  const _LeaveSheet({required this.leave, required this.repository});

  final LeaveRequest leave;
  final LeaveRepository repository;

  @override
  State<_LeaveSheet> createState() => _LeaveSheetState();
}

class _LeaveSheetState extends State<_LeaveSheet> {
  LeaveStatus? _sending;
  String? _error;

  Future<void> _decide(LeaveStatus status) async {
    final leave = widget.leave;
    final navigator = Navigator.of(context);
    setState(() {
      _sending = status;
      _error = null;
    });
    try {
      await widget.repository.decide(leave.id, status);
      if (!mounted) return;
      navigator.pop(
        status == LeaveStatus.approved
            ? 'Izin ${leave.name} disetujui.'
            : 'Izin ${leave.name} ditolak.',
      );
    } catch (error) {
      if (!mounted) return;
      final failure = ErrorMapper.fromException(error);
      // Sudah diputuskan Pengurus lain: tutup dan muat ulang antreannya.
      if (failure.statusCode == 409) return navigator.pop(failure.message);
      setState(() {
        _sending = null;
        _error = failure.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final leave = widget.leave;
    final time = DateFormat('dd/MM/yyyy HH:mm');
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            leave.name,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: AppTypography.titleSize,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (accountIdentity(leave.username, leave.nim) case final identity?)
            Text(
              identity,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          const SizedBox(height: AppSpacing.lg),
          EvidencePhoto(
            load: () => widget.repository.getEvidence(leave.id),
            semanticLabel: 'Foto bukti izin',
          ),
          for (final (label, value) in [
            ('Status', leave.status.label),
            ('Jenis', leave.type.label),
            ('Kegiatan', leave.eventTitle),
            ('Presensi dibuka', time.format(leave.windowOpen.toLocal())),
            ('Diajukan', time.format(leave.submittedAt.toLocal())),
            ('Alasan', leave.reason),
          ])
            EvidenceRow(label: label, value: value),
          if (leave.status == LeaveStatus.pending) ...[
            AppFieldError(
              message: _error,
              padding: const EdgeInsets.only(top: AppSpacing.lg),
            ),
            const SizedBox(height: AppSpacing.xl),
            AppLoadingButton(
              label: 'Setujui',
              isLoading: _sending == LeaveStatus.approved,
              onPressed: _sending == null
                  ? () => _decide(LeaveStatus.approved)
                  : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppLoadingButton(
              label: 'Tolak',
              outlined: true,
              isLoading: _sending == LeaveStatus.rejected,
              onPressed: _sending == null
                  ? () => _decide(LeaveStatus.rejected)
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}
