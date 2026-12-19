import 'dart:convert';

import 'package:absen_kuy/features/event/data/datasources/event_remote_data_source.dart';
import 'package:absen_kuy/features/event/domain/entities/event.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> eventJson({int id = 41}) {
  return {
    'id': id,
    'group_id': 7,
    'title': 'Rapat Pleno & Evaluasi Mingguan',
    'description': null,
    'schedule': '2026-12-18T08:00:00.000Z',
    'window_open': '2026-12-18T07:30:00.000Z',
    'window_close': '2026-12-18T09:00:00.000Z',
    'lat': -6.973210,
    'lng': 107.638400,
    'address': null,
    'radius_m': 50,
    'status': 'published',
    'creator_id': 3,
    'created_at': '2026-12-16T02:11:07.000Z',
    'updated_at': '2026-12-16T02:11:07.000Z',
  };
}

/// Kegiatan siap kirim: jadwal dan jendela presensi urut, radius 50 m.
Event draftEvent() {
  return Event(
    id: '41',
    groupId: '7',
    title: 'Rapat Pleno & Evaluasi Mingguan',
    description: 'Evaluasi progkerma.',
    schedule: DateTime.utc(2026, 12, 18, 8),
    windowOpen: DateTime.utc(2026, 12, 18, 7, 30),
    windowClose: DateTime.utc(2026, 12, 18, 9),
    latitude: -6.973210,
    longitude: 107.638400,
    address: 'Gedung TULT Lt. 3',
    radiusMeters: 50,
    status: EventStatus.published,
    creatorId: '3',
    createdAt: DateTime.utc(2026, 12, 16, 2, 11, 7),
    updatedAt: DateTime.utc(2026, 12, 16, 2, 11, 7),
  );
}

void main() {
  EventRemoteDataSource dataSource(
    http.Client client, {
    String? token = 'token-uuid',
  }) {
    return EventRemoteDataSource(
      baseUrl: Uri.parse('https://api.absenkuy.test'),
      accessToken: () async => token,
      client: client,
    );
  }

  group('EventRemoteDataSource', () {
    test('GET daftar kegiatan memakai path groups/7/events', () async {
      final paths = <String>[];
      final client = MockClient((request) async {
        paths.add(request.url.path);
        return http.Response(
          jsonEncode({
            'data': [eventJson(), eventJson(id: 42)],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final events = await dataSource(client).getGroupEvents('7');

      expect(paths, ['/groups/7/events']);
      expect(events.length, 2);
      expect(events.first.id, '41');
      expect(events.last.id, '42');
    });

    test('{"data":[]} menjadi daftar kosong, bukan kegagalan', () async {
      final client = MockClient((request) async {
        return http.Response('{"data":[]}', 200);
      });

      final events = await dataSource(client).getGroupEvents('7');

      expect(events, isEmpty);
    });

    test('GET detail satu kegiatan membaca data objek', () async {
      final paths = <String>[];
      String? authorization;
      final client = MockClient((request) async {
        paths.add(request.url.path);
        authorization = request.headers['authorization'];
        return http.Response(jsonEncode({'data': eventJson()}), 200);
      });

      final event = await dataSource(client).getEventById('41');

      expect(paths, ['/events/41']);
      expect(authorization, 'Bearer token-uuid');
      expect(event.id, '41');
      expect(event.status, EventStatus.published);
    });

    test('404 NOT_FOUND dilempar dengan kode NOT_FOUND', () async {
      final client = MockClient((request) async {
        return http.Response(jsonEncode({'code': 'NOT_FOUND'}), 404);
      });

      await expectLater(
        dataSource(client).getEventById('999'),
        throwsA(
          isA<EventRemoteFailure>()
              .having((e) => e.code, 'code', 'NOT_FOUND')
              .having((e) => e.statusCode, 'statusCode', 404)
              .having((e) => e.message, 'message', 'Kegiatan sudah tidak tersedia.'),
        ),
      );
    });

    test('400 RADIUS_TOO_SMALL menampilkan kode dari server', () async {
      final client = MockClient((request) async {
        return http.Response(jsonEncode({'code': 'RADIUS_TOO_SMALL'}), 400);
      });

      await expectLater(
        dataSource(client).createEvent(draftEvent()),
        throwsA(
          isA<EventRemoteFailure>()
              .having((e) => e.code, 'code', 'RADIUS_TOO_SMALL')
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.message, 'message', 'Radius kegiatan minimal 30 meter.'),
        ),
      );
    });

    test('401 UNAUTHENTICATED dan 403 FORBIDDEN dipetakan ke pesan Indonesia', () async {
      final unauthenticated = MockClient((request) async {
        return http.Response(jsonEncode({'code': 'UNAUTHENTICATED'}), 401);
      });
      final forbidden = MockClient((request) async {
        return http.Response(jsonEncode({'code': 'FORBIDDEN'}), 403);
      });

      await expectLater(
        dataSource(unauthenticated).getGroupEvents('7'),
        throwsA(
          isA<EventRemoteFailure>()
              .having((e) => e.code, 'code', 'UNAUTHENTICATED')
              .having((e) => e.message, 'message', contains('masuk kembali')),
        ),
      );
      await expectLater(
        dataSource(forbidden).getGroupEvents('7'),
        throwsA(
          isA<EventRemoteFailure>()
              .having((e) => e.code, 'code', 'FORBIDDEN')
              .having((e) => e.message, 'message', contains('akses')),
        ),
      );
    });

    test('token kosong gagal tanpa memanggil jaringan', () async {
      var requests = 0;
      final client = MockClient((request) async {
        requests++;
        return http.Response('{}', 200);
      });

      final source = dataSource(client, token: '   ');
      await expectLater(
        source.getGroupEvents('7'),
        throwsA(
          isA<EventRemoteFailure>()
              .having((e) => e.code, 'code', 'UNAUTHENTICATED')
              .having((e) => e.statusCode, 'statusCode', 401),
        ),
      );
      await expectLater(source.getEventById('41'), throwsA(isA<EventRemoteFailure>()));
      await expectLater(
        source.updateEvent(draftEvent()),
        throwsA(isA<EventRemoteFailure>()),
      );
      expect(requests, 0);
    });

    test('POST mengirim kunci datar ke groups/7/events', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode({'data': eventJson()}), 201);
      });

      final created = await dataSource(client).createEvent(draftEvent());

      expect(captured.method, 'POST');
      expect(captured.url.path, '/groups/7/events');
      expect(captured.headers['content-type'], 'application/json');
      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body.keys.toSet(), {
        'title',
        'description',
        'schedule',
        'window_open',
        'window_close',
        'lat',
        'lng',
        'address',
        'radius_m',
        'status',
      });
      expect(body['address'], 'Gedung TULT Lt. 3');
      expect(body['window_open'], '2026-12-18T07:30:00.000Z');
      expect(body['window_close'], '2026-12-18T09:00:00.000Z');
      expect(created.id, '41');
    });

    test('PATCH mengirim window_open dan window_close tanpa field versi', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'data': eventJson()
              ..['window_open'] = '2026-12-18T08:00:00.000Z'
              ..['window_close'] = '2026-12-18T10:00:00.000Z'
              ..['updated_at'] = '2026-12-16T04:00:00.000Z',
          }),
          200,
        );
      });

      final updated = await dataSource(client).updateEvent(draftEvent());

      expect(captured.method, 'PATCH');
      expect(captured.url.path, '/events/41');
      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['address'], 'Gedung TULT Lt. 3');
      expect(body['window_open'], '2026-12-18T07:30:00.000Z');
      expect(body['window_close'], '2026-12-18T09:00:00.000Z');
      expect(body.containsKey('version'), isFalse);
      expect(body.containsKey('updated_at'), isFalse);
      expect(body.containsKey('creator_id'), isFalse);
      // Respons carrying jendela yang baru berubah.
      expect(updated.windowOpen, DateTime.utc(2026, 12, 18, 8));
      expect(updated.windowClose, DateTime.utc(2026, 12, 18, 10));
      expect(updated.updatedAt, DateTime.utc(2026, 12, 16, 4));
    });
  });
}
