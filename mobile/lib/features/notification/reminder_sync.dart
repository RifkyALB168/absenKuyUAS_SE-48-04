import 'package:flutter/foundation.dart';

import '../../core/error/error.dart';
import '../recap/data/recap_remote_datasource.dart';
import '../recap/domain/recap.dart';
import 'data/local_notification_gateway.dart';
import 'domain/notification_gateway.dart';
import 'domain/reminder.dart';

/// Menyamakan pengingat di perangkat dengan jadwal kegiatan di server (M8).
///
/// Kegagalan tidak pernah dilempar: aplikasi dan presensi harus tetap dapat
/// dipakai tanpa notifikasi.
class ReminderSync {
  ReminderSync({required this.gateway, required this.getEvents});

  static final instance = ReminderSync(
    gateway: LocalNotificationGateway(),
    getEvents: const RecapRemoteDataSource().getEvents,
  );

  final NotificationGateway gateway;

  /// Kegiatan sebuah UKM yang tidak dibatalkan.
  final Future<List<RecapEvent>> Function(int groupId) getEvents;

  Future<void> _queue = Future.value();
  int _latest = 0;
  bool _permissionRequested = false;

  /// [groupIds] adalah seluruh UKM aktif pemilik sesi. Pengingat dari UKM lain
  /// dibatalkan.
  Future<void> sync(Iterable<int> groupIds) {
    final request = ++_latest;
    final ids = groupIds.toSet();
    return _enqueue(() => _sync(ids, () => request == _latest));
  }

  /// Membatalkan semua pengingat saat sesi berakhir.
  Future<void> clear() async {
    _latest++;
    await _ignoreErrors(gateway.cancelAll);
    // Sinkronisasi yang sedang berjalan bisa sempat menjadwalkan lagi.
    final request = _latest;
    await _enqueue(() async {
      if (request == _latest) await gateway.cancelAll();
    });
  }

  Future<void> _sync(Set<int> groupIds, bool Function() isCurrent) async {
    if (!isCurrent()) return;
    final events = <int, List<RecapEvent>>{};
    final unknown = <int>{};
    await Future.wait([
      for (final id in groupIds)
        getEvents(id).then<void>(
          (value) => events[id] = value,
          onError: (Object error) {
            // Akses yang dicabut menghapus pengingat. Saat server tidak
            // terjangkau, pengingat yang sudah ada dipertahankan.
            if (!ErrorMapper.fromException(error).isForbidden) unknown.add(id);
          },
        ),
    ]);

    final wanted = {
      for (final reminder in buildReminders(events, DateTime.now()))
        reminder.id: reminder,
    };
    final pending = await gateway.pending();

    for (final MapEntry(key: id, value: payload) in pending.entries) {
      if (!isCurrent()) return;
      if (wanted.containsKey(id)) continue;
      if (unknown.contains(Reminder.groupIdOf(payload))) continue;
      await gateway.cancel(id);
    }
    for (final reminder in wanted.values) {
      if (!isCurrent()) return;
      if (pending[reminder.id] == reminder.payload) continue;
      await gateway.schedule(reminder);
    }

    // Izin diminta setelah ada pengingat nyata, sekali selama aplikasi terbuka.
    if (wanted.isNotEmpty && !_permissionRequested && isCurrent()) {
      _permissionRequested = true;
      await gateway.requestPermission();
    }
  }

  Future<void> _enqueue(Future<void> Function() action) =>
      _queue = _queue.then((_) => _ignoreErrors(action));

  Future<void> _ignoreErrors(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      debugPrint('[REMINDER] Pengingat gagal diperbarui: ${error.runtimeType}');
    }
  }
}
