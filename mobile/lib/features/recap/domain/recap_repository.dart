import 'dart:typed_data';

import 'recap.dart';

abstract class RecapRepository {
  /// Kegiatan UKM yang tidak dibatalkan, terbaru lebih dulu.
  Future<List<RecapEvent>> getEvents(int groupId);

  Future<Recap> getRecap(String eventId);

  Future<({String name, Uint8List bytes})> getCsv(String eventId);

  Future<Uint8List> getPhoto(String eventId, int attendanceId);
}
