/// Offset yang benar-benar dipakai saat menampilkan atau memasukkan jadwal.
String deviceTimeZone(DateTime time) {
  final offset = time.timeZoneOffset;
  final minutes = offset.inMinutes.abs();
  final hours = (minutes ~/ 60).toString().padLeft(2, '0');
  final rest = (minutes % 60).toString().padLeft(2, '0');
  return 'UTC${offset.isNegative ? '-' : '+'}$hours:$rest';
}
