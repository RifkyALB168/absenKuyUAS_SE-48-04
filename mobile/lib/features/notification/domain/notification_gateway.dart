import 'reminder.dart';

/// Akses ke notifikasi lokal perangkat.
abstract class NotificationGateway {
  /// Pengingat yang masih terjadwal: ID dan [Reminder.payload].
  Future<Map<int, String?>> pending();

  /// Menjadwalkan, atau menimpa pengingat dengan ID yang sama.
  Future<void> schedule(Reminder reminder);

  Future<void> cancel(int id);

  Future<void> cancelAll();

  Future<void> requestPermission();

  /// Konfirmasi bahwa server sudah mencatat presensi.
  Future<void> showAttendanceRecorded(String eventId);
}
