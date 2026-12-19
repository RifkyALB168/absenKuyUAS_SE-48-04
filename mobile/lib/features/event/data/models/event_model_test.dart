import 'package:absen_kuy/features/attendance/domain/attendance_check.dart';
import 'package:absen_kuy/features/event/data/models/event_model.dart';
import 'package:absen_kuy/features/event/domain/entities/event.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_test/flutter_test.dart';

/// Satu item `data` dari respons `GET /groups/:id/events`.
Map<String, dynamic> payload() {
  return {
    'id': 41,
    'group_id': 7,
    'title': 'Rapat Pleno & Evaluasi Mingguan',
    'description': 'Evaluasi progkerma satu minggu terakhir.',
    'schedule': '2026-12-18T08:00:00.000Z',
    'window_open': '2026-12-18T07:30:00.000Z',
    'window_close': '2026-12-18T09:00:00.000Z',
    'lat': -6.973210,
    'lng': 107.638400,
    'address': 'Gedung Student Center, Jl. Telekomunikasi',
    'radius_m': 50,
    'status': 'published',
    'creator_id': 3,
    'created_at': '2026-12-16T02:11:07.000Z',
    'updated_at': '2026-12-16T02:11:07.000Z',
  };
}

void main() {
  group('EventModel.fromJson', () {
    test('memuat seluruh kunci datar respons GET', () {
      final event = EventModel.fromJson(payload());

      expect(event.id, '41');
      expect(event.groupId, '7');
      expect(event.title, 'Rapat Pleno & Evaluasi Mingguan');
      expect(event.description, 'Evaluasi progkerma satu minggu terakhir.');
      expect(event.schedule, DateTime.utc(2026, 12, 18, 8));
      expect(event.windowOpen, DateTime.utc(2026, 12, 18, 7, 30));
      expect(event.windowClose, DateTime.utc(2026, 12, 18, 9));
      expect(event.latitude, -6.973210);
      expect(event.longitude, 107.638400);
      expect(event.address, 'Gedung Student Center, Jl. Telekomunikasi');
      expect(event.radiusMeters, 50);
      expect(event.status, EventStatus.published);
      expect(event.creatorId, '3');
      expect(event.createdAt, DateTime.utc(2026, 12, 16, 2, 11, 7));
      expect(event.updatedAt, DateTime.utc(2026, 12, 16, 2, 11, 7));
    });

    test('description dan address null menjadi null, bukan teks kosong', () {
      final raw = payload()
        ..['description'] = null
        ..['address'] = null;
      final event = EventModel.fromJson(raw);

      expect(event.description, isNull);
      expect(event.address, isNull);
    });

    test('status di luar published/cancelled menjadi unknown', () {
      expect(
        EventModel.fromJson(payload()..['status'] = 'draft').status,
        EventStatus.unknown,
      );
      expect(EventStatus.fromName(null), EventStatus.unknown);
    });

    test('kunci wajib yang hilang menyebutkan kunci itu sendiri', () {
      for (final key in [
        'id',
        'group_id',
        'title',
        'schedule',
        'window_open',
        'window_close',
        'lat',
        'lng',
        'radius_m',
        'status',
        'creator_id',
      ]) {
        final raw = payload()..remove(key);
        expect(
          () => EventModel.fromJson(raw),
          throwsA(
            isA<EventParseException>().having(
              (e) => e.key,
              'key',
              key,
            ),
          ),
          reason: 'kunci $key harus diminta, tidak diberi nilai default',
        );
      }
    });

    test('timestamp jam lokal dikonversi ke UTC', () {
      final event = EventModel.fromJson(
        payload()..['window_open'] = '2026-12-18T14:30:00+07:00',
      );

      expect(event.windowOpen, DateTime.utc(2026, 12, 18, 7, 30));
      expect(event.windowOpen.isUtc, isTrue);
    });
  });

  group('EventModel.toJson', () {
    test('kembali dengan kunci datar yang sama seperti saat dibaca', () {
      final json = EventModel.fromJson(payload()).toJson();

      expect(json.keys.toSet(), payload().keys.toSet());
      expect(json['id'], '41');
      expect(json['group_id'], '7');
      expect(json['schedule'], '2026-12-18T08:00:00.000Z');
      expect(json['window_open'], '2026-12-18T07:30:00.000Z');
      expect(json['window_close'], '2026-12-18T09:00:00.000Z');
      expect(json['lat'], -6.973210);
      expect(json['lng'], 107.638400);
      expect(json['radius_m'], 50);
      expect(json['status'], 'published');
      expect(json['creator_id'], '3');
      expect(json['address'], 'Gedung Student Center, Jl. Telekomunikasi');
      expect(json['description'], 'Evaluasi progkerma satu minggu terakhir.');
    });

    test('toJson lalu fromJson menghasilkan Event yang sama', () {
      final first = EventModel.fromJson(payload());

      expect(EventModel.fromJson(first.toJson()), first);
    });

    test('address null tetap hilang nilainya saat round-trip', () {
      final raw = payload()
        ..['address'] = null
        ..['description'] = null;
      final event = EventModel.fromJson(raw);

      expect(event.toJson()['address'], isNull);
      expect(EventModel.fromJson(event.toJson()), event);
    });
  });

  group('Event.toAttendanceEvent', () {
    test('memetakan jendela presensi dan radius ke AttendanceEvent', () {
      final event = EventModel.fromJson(payload());
      final attendance = event.toAttendanceEvent();

      expect(attendance.id, event.id);
      expect(attendance.opensAt, event.windowOpen);
      expect(attendance.closesAt, event.windowClose);
      expect(attendance.radiusMeters, event.radiusMeters);
      expect(attendance.latitude, event.latitude);
      expect(attendance.longitude, event.longitude);
      expect(attendance, isA<AttendanceEvent>());
      // Kegiatan dari server bukan demo, jadi jendela presensi berlaku.
      expect(attendance.isDemo, isFalse);
      expect(() => attendance.checkWindow(event.windowOpen), returnsNormally);
    });
  });
}
