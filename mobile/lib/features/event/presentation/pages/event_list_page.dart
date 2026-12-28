import 'package:flutter/material.dart';

import '../../../../core/error/error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../attendance/domain/repositories/attendance_repository.dart';
import '../../../group/domain/entities/ukm.dart';
import '../../data/datasources/event_remote_data_source.dart';
import '../../data/repositories/event_repository_impl.dart';
import '../../domain/entities/event.dart';
import '../../domain/repositories/event_repository.dart';
import '../widgets/event_card.dart';
import 'event_detail_page.dart';
import 'event_form_page.dart';
import 'kegiatan.dart';

/// Daftar kegiatan (M3).
///
/// Judul halaman mengikuti desain "Kegiatan: Kelola Kegiatan & Aktivitasmu".
/// Kartu membuka detail; tombol Buat Kegiatan membuka form M3.
class EventListPage extends StatefulWidget {
  const EventListPage({
    super.key,
    this.attendanceRepository,
    this.eventRepository,
    this.group,
    this.onReauthenticate,
    this.showBackButton = false,
  });

  final AttendanceRepository? attendanceRepository;
  final EventRepository? eventRepository;
  final Ukm? group;
  final VoidCallback? onReauthenticate;
  final bool showBackButton;

  @override
  State<EventListPage> createState() => _EventListPageState();
}

class _EventListPageState extends State<EventListPage> {
  late final _sessionRepository = EventRepositoryImpl.forSession();
  late Future<List<Event>>? _events;
  StatusKegiatan? _selectedStatus;

  EventRepository get _repository =>
      widget.eventRepository ?? _sessionRepository;

  Future<List<Event>>? _loadEvents() {
    final group = widget.group;
    return group == null
        ? null
        : _repository.getGroupEvents(group.id.toString());
  }

  @override
  void initState() {
    super.initState();
    _events = _loadEvents();
  }

  @override
  void didUpdateWidget(covariant EventListPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.group?.id != widget.group?.id) _selectedStatus = null;
    if (oldWidget.group?.id != widget.group?.id ||
        oldWidget.eventRepository != widget.eventRepository) {
      _events = _loadEvents();
    }
  }

  Future<void> _refresh() async {
    final events = _loadEvents();
    setState(() {
      _events = events;
    });
    try {
      await events;
    } catch (_) {
      // FutureBuilder menampilkan kegagalan, termasuk saat menarik untuk refresh.
    }
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        toolbarHeight: 66,
        automaticallyImplyLeading: widget.showBackButton,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Text(
              'Kegiatan',
              style: TextStyle(
                fontSize: AppTypography.titleSize,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              group?.name ?? 'Kelola Kegiatan & Aktivitasmu',
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: const TextStyle(
                fontSize: AppTypography.captionSize,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
      body: group == null
          ? const AppStateView.empty(
              title: 'Belum ada UKM aktif',
              message: 'Gabung ke UKM dari Beranda untuk melihat kegiatan.',
            )
          : FutureBuilder<List<Event>>(
              future: _events,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const AppLoadingView(message: 'Memuat kegiatan...');
                }
                if (snapshot.hasError) {
                  final error = snapshot.error!;
                  final failure = error is EventRemoteFailure
                      ? error.toAppFailure()
                      : ErrorMapper.fromException(error);
                  return AppErrorView(
                    failure: failure,
                    onRetry: _refresh,
                    onReauthenticate: widget.onReauthenticate,
                  );
                }
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: _buildList(context, [
                    for (final event in snapshot.data!)
                      Kegiatan.fromEvent(event, group.name),
                  ]),
                );
              },
            ),
    );
  }

  Widget _buildList(BuildContext context, List<Kegiatan> items) {
    final visible = items
        .where(
          (item) => _selectedStatus == null || item.status == _selectedStatus,
        )
        .toList();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        96,
      ),
      children: <Widget>[
        if (widget.group?.isManaged ?? false) ...[
          SizedBox(
            width: double.infinity,
            height: 46,
            child: FilledButton.icon(
              onPressed: () => _openForm(context),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.controlRadius),
                ),
              ),
              icon: const Icon(Icons.add, size: 18),
              label: const Text(
                'Buat Kegiatan',
                style: TextStyle(
                  fontSize: AppTypography.bodySize,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        _FilterRow(
          count: items.length,
          selected: _selectedStatus,
          onSelected: (status) => setState(() => _selectedStatus = status),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
            child: Center(
              child: Text(
                items.isEmpty
                    ? 'Belum ada kegiatan di UKM ini.'
                    : 'Tidak ada kegiatan dengan status yang dipilih.',
              ),
            ),
          ),
        for (final Kegiatan kegiatan in visible) ...<Widget>[
          EventCard(
            kegiatan: kegiatan,
            onTap: () => _openDetail(context, kegiatan),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }

  Future<void> _openDetail(BuildContext context, Kegiatan kegiatan) async {
    final group = widget.group!;
    final id = kegiatan.id;
    final repository = _repository;
    final closed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => EventDetailPage(
          kegiatan: kegiatan,
          eventRepository: repository,
          groupName: group.name,
          isManaged: group.isManaged,
          attendanceRepository: widget.attendanceRepository,
          onReauthenticate: widget.onReauthenticate,
          loadEvent: id == null
              ? null
              : () async {
                  final event = await repository.getEventById(id);
                  if (event.id != id || event.groupId != group.id.toString()) {
                    throw const EventRemoteFailure(
                      message: 'Detail kegiatan tidak sesuai dengan UKM aktif.',
                    );
                  }
                  return event;
                },
        ),
      ),
    );
    if (closed == true && mounted) await _refresh();
  }

  Future<void> _openForm(BuildContext context) async {
    final group = widget.group!;
    final created = await Navigator.of(context).push<Event>(
      MaterialPageRoute<Event>(
        builder: (_) => EventFormPage(
          repository: _repository,
          groupId: group.id.toString(),
          groupName: group.name,
        ),
      ),
    );
    if (mounted && created != null) await _refresh();
  }
}

/// Penyaring status menggunakan jendela presensi dari kegiatan server.
class _FilterRow extends StatelessWidget {
  const _FilterRow({
    required this.count,
    required this.selected,
    required this.onSelected,
  });

  final int count;
  final StatusKegiatan? selected;
  final ValueChanged<StatusKegiatan?> onSelected;

  @override
  Widget build(BuildContext context) {
    final labels = ['Semua ($count)', 'Dijadwalkan', 'Berlangsung', 'Ditutup'];
    const statuses = [
      null,
      StatusKegiatan.dijadwalkan,
      StatusKegiatan.berlangsung,
      StatusKegiatan.ditutup,
    ];
    return SizedBox(
      height: MediaQuery.textScalerOf(context).scale(11) + 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: labels.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (BuildContext context, int index) => ChoiceChip(
          selected: selected == statuses[index],
          onSelected: (_) => onSelected(statuses[index]),
          selectedColor: AppColors.primary,
          backgroundColor: AppColors.surface,
          showCheckmark: false,
          shape: const StadiumBorder(),
          side: BorderSide(
            color: selected == statuses[index]
                ? AppColors.primary
                : AppColors.border,
          ),
          label: Text(
            labels[index],
            style: TextStyle(
              fontSize: AppTypography.captionSize,
              fontWeight: FontWeight.w600,
              color: selected == statuses[index]
                  ? AppColors.surface
                  : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
