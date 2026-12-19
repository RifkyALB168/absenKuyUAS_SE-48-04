import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../domain/notification_gateway.dart';
import '../domain/reminder.dart';

class LocalNotificationGateway implements NotificationGateway {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const _reminderDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'event_reminder',
      'Pengingat kegiatan',
      channelDescription: 'Pengingat sebelum presensi kegiatan dibuka.',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  static const _attendanceDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'attendance_recorded',
      'Konfirmasi presensi',
      channelDescription: 'Konfirmasi setelah server mencatat presensi.',
    ),
  );

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation();

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      ),
    );
    _initialized = true;
  }

  @override
  Future<Map<int, String?>> pending() async {
    await _ensureInitialized();
    return {
      for (final request in await _plugin.pendingNotificationRequests())
        request.id: request.payload,
    };
  }

  @override
  Future<void> schedule(Reminder reminder) async {
    await _ensureInitialized();
    // Android 12 ke atas membutuhkan izin khusus untuk alarm tepat waktu.
    // Aplikasi tidak memintanya, jadi pengingat di sana bisa tertunda.
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    await _plugin.zonedSchedule(
      id: reminder.id,
      title: reminder.title,
      body: reminder.body,
      payload: reminder.payload,
      scheduledDate: tz.TZDateTime.from(reminder.at, tz.UTC),
      notificationDetails: _reminderDetails,
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancel(int id) async {
    await _ensureInitialized();
    await _plugin.cancel(id: id);
  }

  @override
  Future<void> cancelAll() async {
    await _ensureInitialized();
    await _plugin.cancelAll();
  }

  @override
  Future<void> requestPermission() async {
    await _ensureInitialized();
    await _android?.requestNotificationsPermission();
  }

  @override
  Future<void> showAttendanceRecorded(String eventId) async {
    await _ensureInitialized();
    await _plugin.show(
      // Negatif supaya tidak bertabrakan dengan ID pengingat.
      id: -(int.tryParse(eventId) ?? 0),
      title: 'Presensi tercatat',
      body: 'Server sudah mencatat kehadiran Anda. Lihat buktinya di Riwayat.',
      notificationDetails: _attendanceDetails,
    );
  }
}
