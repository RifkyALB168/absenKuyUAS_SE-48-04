import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/error/error.dart';
import '../../../../core/files/csv_share_cache.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../group/presentation/widgets/group_card.dart';
import '../../domain/recap.dart';
import '../../domain/recap_repository.dart';
import '../bloc/load_cubit.dart';
import '../widgets/evidence_sheet.dart';
import '../widgets/load_view.dart';
import 'recap_events_page.dart' show formatWindow;

/// Rekap satu kegiatan: jumlah per status, peserta, dan ekspor CSV (M7).
class RecapPage extends StatelessWidget {
  const RecapPage({
    super.key,
    required this.eventId,
    required this.repository,
    this.onReauthenticate,
  });

  final String eventId;
  final RecapRepository repository;
  final VoidCallback? onReauthenticate;

  @override
  Widget build(BuildContext context) => BlocProvider<LoadCubit<Recap>>(
    create: (_) => LoadCubit(() => repository.getRecap(eventId))..load(),
    child: Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Rekap')),
      bottomNavigationBar: BlocBuilder<LoadCubit<Recap>, LoadState<Recap>>(
        builder: (context, state) => state.data == null
            ? const SizedBox.shrink()
            : SafeArea(
                minimum: const EdgeInsets.all(AppSpacing.lg),
                child: _ExportButton(eventId: eventId, repository: repository),
              ),
      ),
      body: SafeArea(
        child: LoadView<Recap>(
          loadingMessage: 'Memuat rekap...',
          onReauthenticate: onReauthenticate,
          builder: (context, recap) =>
              _RecapView(recap: recap, repository: repository),
        ),
      ),
    ),
  );
}

class _ExportButton extends StatefulWidget {
  const _ExportButton({required this.eventId, required this.repository});

  final String eventId;
  final RecapRepository repository;

  @override
  State<_ExportButton> createState() => _ExportButtonState();
}

class _ExportButtonState extends State<_ExportButton> {
  bool _exporting = false;

  Future<void> _export() async {
    final cubit = context.read<LoadCubit<Recap>>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _exporting = true);
    try {
      final file = await widget.repository.getCsv(widget.eventId);
      // CSV selalu berisi data terbaru, jadi layar ikut disegarkan.
      await cubit.refresh();
      if (!mounted) return;
      await _share(file.name, file.bytes);
    } catch (error) {
      if (!messenger.mounted) return;
      final failure = ErrorMapper.fromException(
        error,
        fallbackMessage: 'CSV gagal dibagikan. Silakan coba lagi.',
      );
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  // CSV memuat identitas anggota, jadi salinannya tidak ditinggalkan di cache.
  Future<void> _share(String name, Uint8List bytes) async {
    final directory = Directory.systemTemp.createTempSync('rekap');
    try {
      final file = File('${directory.path}/$name')..writeAsBytesSync(bytes);
      final result = await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: 'text/csv')]),
      );
      // Plugin menyalin CSV ke folder share_plus. Setelah dibatalkan, salinan
      // itu tidak lagi diperlukan. Saat penerima dipilih, biarkan URI tetap
      // dapat dibaca; salinan berikutnya dibersihkan saat sesi berakhir.
      if (result.status == ShareResultStatus.dismissed) {
        await CsvShareCache.instance.clear(name: name);
      }
    } finally {
      directory.deleteSync(recursive: true);
    }
  }

  @override
  Widget build(BuildContext context) => AppLoadingButton(
    label: 'Bagikan CSV',
    isLoading: _exporting,
    onPressed: _export,
  );
}

class _RecapView extends StatefulWidget {
  const _RecapView({required this.recap, required this.repository});

  final Recap recap;
  final RecapRepository repository;

  @override
  State<_RecapView> createState() => _RecapViewState();
}

class _RecapViewState extends State<_RecapView> {
  RecapStatus? _selected;

  @override
  Widget build(BuildContext context) {
    final recap = widget.recap;
    // Status terpilih bisa kosong setelah data disegarkan.
    final selected = (recap.counts[_selected] ?? 0) > 0 ? _selected : null;
    final participants = [
      for (final item in recap.participants)
        if (selected == null || item.status == selected) item,
    ];

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          sliver: SliverList.list(
            children: [
              Text(
                recap.event.title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: AppTypography.titleSize,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Presensi ${formatWindow(recap.event)}',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: 8,
                children: [
                  _filterChip(null, 'Semua', recap.total, selected),
                  for (final MapEntry(key: status, value: count)
                      in recap.counts.entries)
                    if (count > 0)
                      _filterChip(status, status.label, count, selected),
                ],
              ),
            ],
          ),
        ),
        if (participants.isEmpty)
          const SliverToBoxAdapter(
            child: AppStateView.empty(
              icon: Icons.groups_outlined,
              title: 'Belum Ada Peserta',
              message:
                  'Peserta adalah anggota yang aktif saat presensi dibuka.',
              physics: NeverScrollableScrollPhysics(),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            sliver: SliverList.builder(
              itemCount: participants.length,
              itemBuilder: (context, index) => _ParticipantTile(
                participant: participants[index],
                onTap: participants[index].location == null
                    ? null
                    : () => showEvidenceSheet(
                        context,
                        eventId: recap.event.id,
                        participant: participants[index],
                        repository: widget.repository,
                        event: recap.event,
                      ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _filterChip(
    RecapStatus? status,
    String label,
    int count,
    RecapStatus? selected,
  ) => ChoiceChip(
    label: Text('$label ($count)'),
    selected: status == selected,
    showCheckmark: false,
    backgroundColor: AppColors.surface,
    selectedColor: AppColors.primaryTint,
    labelStyle: TextStyle(
      color: status == selected ? AppColors.primary : AppColors.textPrimary,
      fontWeight: FontWeight.w600,
    ),
    side: BorderSide(
      color: status == selected ? AppColors.primary : AppColors.border,
    ),
    onSelected: (_) => setState(() => _selected = status),
  );
}

class _ParticipantTile extends StatelessWidget {
  const _ParticipantTile({required this.participant, this.onTap});

  final RecapParticipant participant;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final recordedAt = participant.recordedAt;
    final location = participant.location;
    final details = [
      if (recordedAt != null)
        DateFormat('dd/MM/yyyy HH:mm').format(recordedAt.toLocal()),
      if (location != null) '${location.distanceMeters.round()} m',
    ].join(' · ');
    final (color, background) = _statusColors(participant.status);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Semantics(
        button: onTap != null,
        child: GroupCard(
          onTap: onTap,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      participant.name,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        details,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: AppTypography.bodySize,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    StatusBadge(
                      label: participant.status.label,
                      color: color,
                      background: background,
                    ),
                  ],
                ),
              ),
              if (onTap != null)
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
}

(Color, Color) _statusColors(RecapStatus status) => switch (status) {
  RecapStatus.hadir => (AppColors.successText, AppColors.successTint),
  RecapStatus.izinDisetujui ||
  RecapStatus.izinMenunggu => (AppColors.warningText, AppColors.warningTint),
  RecapStatus.belumPresensi => (AppColors.textSecondary, AppColors.background),
  RecapStatus.izinDitolak ||
  RecapStatus.ditolak ||
  RecapStatus.tidakHadir => (AppColors.errorText, AppColors.errorTint),
};
