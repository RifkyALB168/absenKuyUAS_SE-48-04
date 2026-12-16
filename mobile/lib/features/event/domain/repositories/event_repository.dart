import '../entities/event.dart';

/// Kontrak akses data kegiatan (M3) untuk layer `presentation`.
///
/// Layer di atas kontrak ini tidak mengenal HTTP, sehingga sumber data
/// dapat diganti tanpa mengubah layar atau bloc.
abstract class EventRepository {
  /// Semua kegiatan publik milik kelompok [groupId].
  ///
  /// Kegiatan berstatus dibatalkan tidak ikut dikembalikan server.
  Future<List<Event>> getGroupEvents(String groupId);

  /// Satu kegiatan berdasarkan [id].
  Future<Event> getEventById(String id);

  /// Membuat kegiatan baru pada kelompok [event].groupId.
  Future<Event> createEvent(Event event);

  /// Menyimpan perubahan kegiatan [event]; tulis-terakhir menang.
  Future<Event> updateEvent(Event event);
}
