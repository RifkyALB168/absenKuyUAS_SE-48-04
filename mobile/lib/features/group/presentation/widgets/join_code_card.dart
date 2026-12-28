import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/error/error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/join_request.dart';
import '../../domain/repositories/group_repository.dart';
import 'group_card.dart';

/// Badge status permintaan bergabung.
class JoinRequestStatusBadge extends StatelessWidget {
  const JoinRequestStatusBadge({super.key, required this.status});

  final JoinRequestStatus status;

  @override
  Widget build(BuildContext context) {
    final (color, background) = switch (status) {
      JoinRequestStatus.pending => (
        AppColors.warningText,
        AppColors.warningTint,
      ),
      JoinRequestStatus.approved => (
        AppColors.successText,
        AppColors.successTint,
      ),
      JoinRequestStatus.rejected => (AppColors.errorText, AppColors.errorTint),
    };
    return StatusBadge(
      label: status.label,
      color: color,
      background: background,
    );
  }
}

/// Kode UKM permanen dengan aksi Salin untuk Pengurus (KHA-02).
///
/// Kode dibaca sekali per UKM. Server tidak pernah menggantinya, jadi membuka
/// ulang halaman atau menyalin tidak menghasilkan kode baru.
class JoinCodeCard extends StatefulWidget {
  const JoinCodeCard({
    super.key,
    required this.groupId,
    required this.groupName,
    required this.repository,
  });

  final int groupId;
  final String groupName;
  final GroupRepository repository;

  @override
  State<JoinCodeCard> createState() => _JoinCodeCardState();
}

class _JoinCodeCardState extends State<JoinCodeCard> {
  late Future<JoinCode> _code;

  @override
  void initState() {
    super.initState();
    _code = widget.repository.getJoinCode(widget.groupId);
  }

  @override
  void didUpdateWidget(JoinCodeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.groupId != widget.groupId) {
      _code = widget.repository.getJoinCode(widget.groupId);
    }
  }

  void _retry() => setState(() {
    _code = widget.repository.getJoinCode(widget.groupId);
  });

  Future<void> _copy(JoinCode code) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: code.displayCode));
    if (!messenger.mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('Kode ${code.displayCode} disalin.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GroupCard(
      child: FutureBuilder<JoinCode>(
        future: _code,
        builder: (context, snapshot) {
          final code = snapshot.data;
          final failure = snapshot.hasError
              ? ErrorMapper.fromException(snapshot.error!)
              : null;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kode UKM',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: AppTypography.sectionSize,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Kode permanen untuk bergabung ke ${widget.groupName}. '
                'Calon anggota tetap memerlukan persetujuan Anda.',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: AppTypography.captionSize,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (code != null)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final value = SelectableText(
                      code.displayCode,
                      semanticsLabel:
                          'Kode UKM ' + code.code.split('').join(' '),
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: AppTypography.headlineSize,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                        fontFamily: 'monospace',
                      ),
                    );
                    final copy = TextButton.icon(
                      onPressed: () => _copy(code),
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Salin'),
                    );
                    if (constraints.maxWidth < 300 ||
                        MediaQuery.textScalerOf(context).scale(24) > 30) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          value,
                          Align(alignment: Alignment.centerRight, child: copy),
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: value),
                        const SizedBox(width: AppSpacing.sm),
                        copy,
                      ],
                    );
                  },
                )
              else if (failure != null)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        failure.message,
                        style: const TextStyle(color: AppColors.errorText),
                      ),
                    ),
                    TextButton(
                      onPressed: _retry,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, AppTheme.minTouchTarget),
                      ),
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                )
              else
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: LinearProgressIndicator(),
                ),
            ],
          );
        },
      ),
    );
  }
}
