import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geocoding/geocoding.dart' as geo;
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../widgets/geofence_map_preview.dart';
import 'kegiatan.dart';

/// Pilihan titik & radius yang dikembalikan halaman ini ke pemanggil.
typedef GeofenceSelection = ({
  double latitude,
  double longitude,
  int radiusMeters,
  String? address,
});

/// Halaman "Pilih Titik & Radius Geofence".
///
/// Titik awal, radius, dan alamat awal diambil dari parameter `initial*`
/// bila diberikan (mis. nilai tersimpan saat mode ubah); bila tidak,
/// konstanta demo di [kegiatan.dart] dipakai. Peta memakai
/// [GeofenceMapPreview] (OpenStreetMap/flutter_map). Mengetuk peta
/// atau tombol lokasi memindahkan titik tengah lalu menjalankan reverse
/// geocoding; bila geocoding gagal, alamat kosong (`null`) dan koordinat
/// ditampilkan sebagai gantinya.
/// Nilai terpilih dikembalikan lewat `Navigator.pop` sebagai
/// [GeofenceSelection].
class GeofencePickerPage extends StatefulWidget {
  const GeofencePickerPage({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
    this.initialRadiusMeters,
    this.initialAddress,
    this.reverseGeocode,
    this.locate,
    this.tileProvider,
  });

  /// Titik awal opsional; konstanta demo dipakai bila tidak diberikan.
  final double? initialLatitude;
  final double? initialLongitude;

  /// Radius awal opsional (meter); konstanta demo dipakai bila tidak diberikan.
  final int? initialRadiusMeters;

  /// Alamat awal opsional. Bila koordinat awal diberikan tetapi alamat ini
  /// `null`, alamat tetap `null` (koordinat ditampilkan), bukan konstanta demo.
  final String? initialAddress;

  /// Pengganti reverse geocoding bawaan (geocoding platform) untuk test.
  final Future<String?> Function(double latitude, double longitude)?
  reverseGeocode;

  /// Pengganti penunjuk lokasi saat ini (geolocator) untuk test.
  final Future<({double latitude, double longitude})?> Function()? locate;

  /// Penyedia tile peta untuk test (tanpa jaringan); null memakai bawaan.
  final TileProvider? tileProvider;

  @override
  State<GeofencePickerPage> createState() => _GeofencePickerPageState();
}

class _GeofencePickerPageState extends State<GeofencePickerPage> {
  static const int _radiusMin = 30;
  static const int _radiusMax = 200;

  late double _latitude;
  late double _longitude;
  late int _radiusMeters;
  String? _address;
  bool _geocoding = false;
  int _geoRequest = 0;

  @override
  void initState() {
    super.initState();
    _latitude = widget.initialLatitude ?? double.parse(koordinatLat);
    _longitude = widget.initialLongitude ?? double.parse(koordinatLng);
    _radiusMeters = widget.initialRadiusMeters ?? radiusMeter;
    // Alamat awal hanya bermakna bersama titik awal: saat dibuka dari form
    // dengan lokasi tersimpan, pertahankan alamat tersimpan (bisa null)
    // sampai pengguna benar-benar memindahkan titik. Tanpa titik awal,
    // pakai konstanta demo.
    _address =
        (widget.initialLatitude != null || widget.initialLongitude != null)
        ? widget.initialAddress
        : alamatGeocoding;
  }

  GeofenceSelection get _selection => (
    latitude: _latitude,
    longitude: _longitude,
    radiusMeters: _radiusMeters,
    address: _address,
  );

  String get _coordinateText =>
      '${_latitude.toStringAsFixed(6)}, ${_longitude.toStringAsFixed(6)}';

  Future<String?> _defaultReverseGeocode(
    double latitude,
    double longitude,
  ) async {
    final List<geo.Placemark> placemarks = await geo.Geocoding()
        .placemarkFromCoordinates(latitude, longitude);
    if (placemarks.isEmpty) return null;
    final geo.Placemark p = placemarks.first;
    final List<String> parts = <String>[
      if (p.name?.trim().isNotEmpty == true) p.name!.trim(),
      if (p.street?.trim().isNotEmpty == true) p.street!.trim(),
      if (p.locality?.trim().isNotEmpty == true) p.locality!.trim(),
    ];
    return parts.isEmpty ? null : parts.join(', ');
  }

  Future<({double latitude, double longitude})?> _defaultLocate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return null;
      }
      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return (latitude: position.latitude, longitude: position.longitude);
    } catch (_) {
      return null;
    }
  }

  Future<void> _moveTo(double latitude, double longitude) async {
    setState(() {
      _latitude = latitude;
      _longitude = longitude;
      _geocoding = true;
    });
    final int request = ++_geoRequest;
    String? address;
    try {
      final geocode = widget.reverseGeocode ?? _defaultReverseGeocode;
      address = await geocode(latitude, longitude);
    } catch (_) {
      address = null;
    }
    if (!mounted || request != _geoRequest) return;
    setState(() {
      _geocoding = false;
      // Kegagalan/kekosongan geocoding tidak disimpan sebagai alamat:
      // null berarti pemanggil menyimpan NULL; tampilan memakai koordinat.
      _address = address?.trim().isNotEmpty == true ? address!.trim() : null;
    });
  }

  Future<void> _locate() async {
    final locate = widget.locate ?? _defaultLocate;
    final result = await locate();
    if (!mounted || result == null) return;
    await _moveTo(result.latitude, result.longitude);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        toolbarHeight: 62,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(_selection),
          icon: const Icon(Icons.arrow_back),
          color: AppColors.textPrimary,
        ),
        titleSpacing: 0,
        title: const _SearchField(),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(
              right: AppSpacing.md,
              left: AppSpacing.sm,
            ),
            child: _LocateButton(onPressed: _locate),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: GeofenceMapPreview(
              latitude: _latitude,
              longitude: _longitude,
              radiusMeter: _radiusMeters,
              centerLabel: _geocoding
                  ? 'Mencari alamat…'
                  : (_address ?? _coordinateText),
              onTap: (LatLng point) => _moveTo(point.latitude, point.longitude),
              tileProvider: widget.tileProvider,
            ),
          ),
          _LocationSheet(
            address: _address ?? _coordinateText,
            geocoding: _geocoding,
            latitude: _latitude,
            longitude: _longitude,
            radiusMeters: _radiusMeters,
            onRadiusChanged: (int value) => setState(
              () => _radiusMeters = value.clamp(_radiusMin, _radiusMax),
            ),
            onConfirm: () => Navigator.of(context).pop(_selection),
          ),
        ],
      ),
    );
  }
}

/// Kotak pencarian lokasi di app bar.
class _SearchField extends StatelessWidget {
  const _SearchField();

  @override
  Widget build(BuildContext context) => Container(
    height: 40,
    decoration: BoxDecoration(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(AppTheme.controlRadius),
      border: Border.all(color: AppColors.border),
    ),
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
    child: const Row(
      children: <Widget>[
        Icon(Icons.search, size: 17, color: AppColors.textSecondary),
        SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            'Gedung Student Center, Telkom',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTypography.captionSize,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        Icon(Icons.close, size: 15, color: AppColors.textSecondary),
      ],
    ),
  );
}

/// Tombol bulat biru untuk "kembali ke lokasi saya".
class _LocateButton extends StatelessWidget {
  const _LocateButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Lokasi saya',
    child: SizedBox(
      width: 38,
      height: 38,
      child: Material(
        color: AppColors.primary,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: IconButton(
          key: const Key('geofence-locate'),
          padding: EdgeInsets.zero,
          onPressed: onPressed,
          icon: const Icon(
            Icons.my_location,
            size: 19,
            color: AppColors.surface,
          ),
        ),
      ),
    ),
  );
}

/// Panel bawah: alamat hasil geocoding, koordinat, dan pemilih radius.
class _LocationSheet extends StatelessWidget {
  const _LocationSheet({
    required this.address,
    required this.geocoding,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
    required this.onRadiusChanged,
    required this.onConfirm,
  });

  final String address;
  final bool geocoding;
  final double latitude;
  final double longitude;
  final int radiusMeters;
  final ValueChanged<int> onRadiusChanged;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x140F172A),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Center(child: _DragHandle()),
              const SizedBox(height: AppSpacing.md),
              _AddressRow(address: address, geocoding: geocoding),
              const SizedBox(height: AppSpacing.md),
              _CoordinateRow(latitude: latitude, longitude: longitude),
              const Divider(height: 26, color: AppColors.border),
              _RadiusHeader(radiusMeters: radiusMeters),
              SliderTheme(
                data: SliderThemeData(
                  trackHeight: 4,
                  activeTrackColor: AppColors.primary,
                  inactiveTrackColor: AppColors.border,
                  thumbColor: AppColors.primary,
                  overlayShape: SliderComponentShape.noOverlay,
                ),
                child: Slider(
                  key: const Key('geofence-radius-slider'),
                  value: radiusMeters.toDouble().clamp(30, 200),
                  min: 30,
                  max: 200,
                  onChanged: (double value) => onRadiusChanged(value.round()),
                ),
              ),
              const _SliderScale(),
              const SizedBox(height: AppSpacing.md),
              _RadiusChips(
                radiusMeters: radiusMeters,
                onSelected: onRadiusChanged,
              ),
              const SizedBox(height: AppSpacing.lg),
              _PrimaryButton(onPressed: onConfirm),
            ],
          ),
        ),
      ),
    );
  }
}

class _DragHandle extends StatelessWidget {
  const _DragHandle();

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 4,
    decoration: BoxDecoration(
      color: AppColors.border,
      borderRadius: BorderRadius.circular(100),
    ),
  );
}

/// Baris alamat: ikon, label kecil, alamat, keterangan, dan badge HTTP.
class _AddressRow extends StatelessWidget {
  const _AddressRow({required this.address, required this.geocoding});

  final String address;
  final bool geocoding;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: AppColors.primaryTint,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.place, size: 18, color: AppColors.primary),
      ),
      const SizedBox(width: AppSpacing.md),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'ALAMAT LOKASI (REVERSE GEOCODING)',
              style: TextStyle(
                fontSize: AppTypography.captionSize,
                letterSpacing: 0.4,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              geocoding ? 'Mencari alamat…' : address,
              key: const Key('geofence-address'),
              style: const TextStyle(
                fontSize: AppTypography.bodySize,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            const Text(
              'Jika geocoding gagal, koordinat ditampilkan otomatis.',
              style: TextStyle(
                fontSize: AppTypography.captionSize,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: AppSpacing.sm),
      const _HttpBadge(),
    ],
  );
}

/// Badge "HTTP 200 OK" hijau.
class _HttpBadge extends StatelessWidget {
  const _HttpBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: AppSpacing.xs),
    decoration: BoxDecoration(
      color: AppColors.successTint,
      borderRadius: BorderRadius.circular(100),
      border: Border.all(color: AppColors.success.withValues(alpha: 0.4)),
    ),
    child: const Column(
      children: <Widget>[
        Text(
          'HTTP 200',
          style: TextStyle(
            fontSize: AppTypography.captionSize,
            fontWeight: FontWeight.w700,
            color: AppColors.success,
          ),
        ),
        Text(
          'OK',
          style: TextStyle(
            fontSize: AppTypography.captionSize,
            fontWeight: FontWeight.w700,
            color: AppColors.success,
          ),
        ),
      ],
    ),
  );
}

/// Baris koordinat: Lat, Lng, dan tombol Salin.
class _CoordinateRow extends StatelessWidget {
  const _CoordinateRow({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      Expanded(
        child: _CoordinateField(
          label: 'Lat',
          value: latitude.toStringAsFixed(6),
        ),
      ),
      const SizedBox(width: AppSpacing.md),
      Expanded(
        child: _CoordinateField(
          label: 'Lng',
          value: longitude.toStringAsFixed(6),
        ),
      ),
      const SizedBox(width: AppSpacing.sm),
      TextButton(
        onPressed: () async {
          final messenger = ScaffoldMessenger.of(context);
          await Clipboard.setData(
            ClipboardData(
              text:
                  '${latitude.toStringAsFixed(6)}, '
                  '${longitude.toStringAsFixed(6)}',
            ),
          );
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(const SnackBar(content: Text('Koordinat disalin.')));
        },
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(0, AppTheme.minTouchTarget),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        ),
        child: const Text(
          'Salin',
          style: TextStyle(
            fontSize: AppTypography.captionSize,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  );
}

class _CoordinateField extends StatelessWidget {
  const _CoordinateField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    height: 42,
    decoration: BoxDecoration(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(AppTheme.controlRadius),
      border: Border.all(color: AppColors.border),
    ),
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
    child: Row(
      children: <Widget>[
        Text(
          '$label: ',
          style: const TextStyle(
            fontSize: AppTypography.captionSize,
            color: AppColors.textSecondary,
          ),
        ),
        Expanded(
          child: Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: AppTypography.captionSize,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Judul bagian radius dan pil nilai radius.
class _RadiusHeader extends StatelessWidget {
  const _RadiusHeader({required this.radiusMeters});

  final int radiusMeters;

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      const Icon(Icons.adjust, size: 16, color: AppColors.primary),
      const SizedBox(width: AppSpacing.sm),
      const Expanded(
        child: Text(
          'Radius Area Presensi',
          style: TextStyle(
            fontSize: AppTypography.bodySize,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(
          '$radiusMeters Meter',
          style: const TextStyle(
            fontSize: AppTypography.captionSize,
            fontWeight: FontWeight.w700,
            color: AppColors.surface,
          ),
        ),
      ),
    ],
  );
}

/// Label skala slider: 30m (Min), 100m, 200m.
class _SliderScale extends StatelessWidget {
  const _SliderScale();

  static const TextStyle _style = TextStyle(
    fontSize: AppTypography.captionSize,
    color: AppColors.textSecondary,
  );

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(horizontal: AppSpacing.xs),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text('30m (Min)', style: _style),
        Text('100m', style: _style),
        Text('200m', style: _style),
      ],
    ),
  );
}

/// Baris tombol radius: 30m, 50m, 100m, 150m.
class _RadiusChips extends StatelessWidget {
  const _RadiusChips({required this.radiusMeters, required this.onSelected});

  final int radiusMeters;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      for (final int meter in radiusPilihan) ...<Widget>[
        Expanded(
          child: _RadiusChip(
            key: Key('geofence-radius-$meter'),
            meter: meter,
            active: meter == radiusMeters,
            onTap: () => onSelected(meter),
          ),
        ),
        if (meter != radiusPilihan.last) const SizedBox(width: AppSpacing.sm),
      ],
    ],
  );
}

class _RadiusChip extends StatelessWidget {
  const _RadiusChip({
    super.key,
    required this.meter,
    required this.active,
    required this.onTap,
  });

  final int meter;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: active ? AppColors.primary : AppColors.surface,
    borderRadius: BorderRadius.circular(AppTheme.controlRadius),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.controlRadius),
      child: Container(
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.controlRadius),
          border: Border.all(
            color: active ? AppColors.primary : AppColors.border,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Text(
          '${meter}m',
          style: TextStyle(
            fontSize: AppTypography.captionSize,
            fontWeight: FontWeight.w700,
            color: active ? AppColors.surface : AppColors.textPrimary,
          ),
        ),
      ),
    ),
  );
}

/// Tombol utama: "Gunakan Lokasi & Radius Ini".
class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: AppTheme.minTouchTarget,
    child: FilledButton.icon(
      key: const Key('geofence-confirm'),
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.controlRadius),
        ),
      ),
      icon: const Icon(Icons.check_circle_outline, size: 18),
      label: const Text(
        'Gunakan Lokasi & Radius Ini',
        style: TextStyle(
          fontSize: AppTypography.bodySize,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}
