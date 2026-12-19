import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../group/presentation/bloc/groups_cubit.dart';
import 'reminder_sync.dart';

/// Menyinkronkan pengingat (M8) selama halaman awal sesi terbuka.
///
/// Dipasang sekali per sesi di bawah [GroupsCubit]: pada halaman utama untuk
/// Anggota dan Kelola UKM untuk login UKM.
class ReminderScope extends StatefulWidget {
  const ReminderScope({
    super.key,
    required this.reminders,
    required this.child,
  });

  final ReminderSync reminders;
  final Widget child;

  @override
  State<ReminderScope> createState() => _ReminderScopeState();
}

class _ReminderScopeState extends State<ReminderScope>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Jadwal atau akses UKM bisa berubah selama aplikasi di latar belakang.
  @override
  Future<void> didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state != AppLifecycleState.resumed) return;
    final groups = context.read<GroupsCubit>();
    await groups.refresh();
    if (mounted) _sync(groups.state);
  }

  void _sync(GroupsState state) {
    // Daftar UKM lama setelah gagal memuat tidak boleh dipakai.
    if (state.status != GroupLoadStatus.loaded) return;
    widget.reminders.sync([for (final group in state.groups) group.id]);
  }

  @override
  Widget build(BuildContext context) => BlocListener<GroupsCubit, GroupsState>(
    listenWhen: (previous, current) =>
        previous.status != current.status ||
        !listEquals(previous.groups, current.groups),
    listener: (_, state) => _sync(state),
    child: widget.child,
  );
}
