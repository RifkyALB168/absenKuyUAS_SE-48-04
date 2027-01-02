/// Alamat backend. Ganti dengan
/// `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:3000`.
const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  // Build rilis tanpa --dart-define tetap memakai server produksi, bukan
  // localhost emulator yang tidak bisa dijangkau HP reviewer Play.
  defaultValue: bool.fromEnvironment('dart.vm.product')
      ? 'https://api.absenkuy.site'
      : 'http://10.0.2.2:3000',
);
