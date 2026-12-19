import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../attendance/domain/attendance_check.dart';
import '../attendance/domain/repositories/attendance_repository.dart';
import 'domain/notification_gateway.dart';

/// Menampilkan notifikasi hanya setelah server menyatakan presensi berhasil.
class NotifyingAttendanceRepository implements AttendanceRepository {
  const NotifyingAttendanceRepository(this._inner, this._gateway);

  final AttendanceRepository _inner;
  final NotificationGateway _gateway;

  @override
  Future<void> submit({
    required AttendanceEvent event,
    required AttendancePosition position,
    required File photo,
    required String requestId,
  }) async {
    await _inner.submit(
      event: event,
      position: position,
      photo: photo,
      requestId: requestId,
    );
    // Tidak ditunggu supaya dialog izin tidak menahan layar sukses.
    unawaited(_confirm(event.id));
  }

  Future<void> _confirm(String eventId) async {
    try {
      // Anggota tanpa pengingat mendatang belum pernah dimintai izin.
      await _gateway.requestPermission();
      await _gateway.showAttendanceRecorded(eventId);
    } catch (error) {
      // Presensi sudah sah walaupun notifikasinya gagal tampil.
      debugPrint('[NOTIFICATION] Konfirmasi gagal: ${error.runtimeType}');
    }
  }
}
