import 'dart:convert';

class EventInputRules {
  static const maxTitleLength = 150;
  static const maxAddressLength = 255;
  static const maxDescriptionBytes = 65535;
  static const minRadiusMeters = 30;
  static const maxRadiusMeters = 4294967295;

  static String? titleError(String title) {
    if (title.isEmpty) return 'Judul kegiatan wajib diisi.';
    if (title.runes.length > maxTitleLength) {
      return 'Judul kegiatan maksimal $maxTitleLength karakter.';
    }
    return null;
  }

  static String? descriptionError(String description) =>
      utf8.encode(description).length > maxDescriptionBytes
      ? 'Deskripsi kegiatan terlalu panjang. Ringkas deskripsi lalu coba lagi.'
      : null;

  static String? locationError(int radius, String? address) {
    if (radius < minRadiusMeters)
      return 'Radius minimal $minRadiusMeters meter.';
    if (radius > maxRadiusMeters) return 'Radius kegiatan terlalu besar.';
    if ((address?.runes.length ?? 0) > maxAddressLength) {
      return 'Alamat kegiatan maksimal $maxAddressLength karakter. Pilih titik dengan alamat yang lebih singkat.';
    }
    return null;
  }
}
