import '../../domain/entities/event.dart';

/// Data kegiatan tidak lengkap: kunci wajib [key] hilang atau bukan tipe
/// yang diharapkan. Tidak ada nilai diam-diam sebagai pengganti.
class EventParseException implements Exception {
  const EventParseException(this.key);

  final String key;

  @override
  String toString() => 'Kunci "$key" tidak ada pada data kegiatan.';
}

/// Bentuk JSON events (datar, semua kunci tingkat atas) menjadi [Event].
class EventModel extends Event {
  const EventModel({
    required super.id,
    required super.groupId,
    required super.title,
    required super.schedule,
    required super.windowOpen,
    required super.windowClose,
    required super.latitude,
    required super.longitude,
    required super.radiusMeters,
    required super.status,
    required super.creatorId,
    required super.createdAt,
    required super.updatedAt,
    super.description,
    super.address,
    super.endsAt,
  });

  factory EventModel.fromJson(Map<String, dynamic> json) {
    return EventModel(
      id: _id(json, 'id'),
      groupId: _id(json, 'group_id'),
      title: _string(json, 'title'),
      description: _optionalString(json, 'description'),
      schedule: _utc(json, 'schedule'),
      endsAt: json['ends_at'] == null ? null : _utc(json, 'ends_at'),
      windowOpen: _utc(json, 'window_open'),
      windowClose: _utc(json, 'window_close'),
      latitude: _double(json, 'lat'),
      longitude: _double(json, 'lng'),
      address: _optionalString(json, 'address'),
      radiusMeters: _int(json, 'radius_m'),
      status: EventStatus.fromName(_string(json, 'status')),
      creatorId: _id(json, 'creator_id'),
      createdAt: _utc(json, 'created_at'),
      updatedAt: _utc(json, 'updated_at'),
    );
  }

  /// Kunci yang sama seperti saat dibaca, siap dikirim ke POST atau PATCH.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'group_id': groupId,
      'title': title,
      'description': description,
      'schedule': schedule.toUtc().toIso8601String(),
      if (endsAt != null) 'ends_at': endsAt!.toUtc().toIso8601String(),
      'window_open': windowOpen.toUtc().toIso8601String(),
      'window_close': windowClose.toUtc().toIso8601String(),
      'lat': latitude,
      'lng': longitude,
      'address': address,
      'radius_m': radiusMeters,
      'status': status.name,
      'creator_id': creatorId,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
  }

  static Object? _value(Map<String, dynamic> json, String key) {
    if (!json.containsKey(key) || json[key] == null) {
      throw EventParseException(key);
    }
    return json[key];
  }

  static String _id(Map<String, dynamic> json, String key) =>
      _value(json, key).toString();

  static String _string(Map<String, dynamic> json, String key) {
    final value = _value(json, key);
    return value is String ? value : value.toString();
  }

  static String? _optionalString(Map<String, dynamic> json, String key) {
    final value = json[key];
    return value is String ? value : null;
  }

  static double _double(Map<String, dynamic> json, String key) {
    final value = _value(json, key);
    if (value is! num) throw EventParseException(key);
    return value.toDouble();
  }

  static int _int(Map<String, dynamic> json, String key) {
    final value = _value(json, key);
    if (value is! num) throw EventParseException(key);
    return value.round();
  }

  static DateTime _utc(Map<String, dynamic> json, String key) {
    final value = _value(json, key);
    final parsed = value is String ? DateTime.tryParse(value.trim()) : null;
    if (parsed == null) throw EventParseException(key);
    return parsed.toUtc();
  }
}
