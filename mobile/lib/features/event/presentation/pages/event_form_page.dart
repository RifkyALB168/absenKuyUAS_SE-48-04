import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/event.dart';
import '../../domain/event_input_rules.dart';
import '../../domain/repositories/event_repository.dart';
import 'geofence_picker_page.dart';
import 'kegiatan.dart';

/// Halaman "Buat Kegiatan Baru" (M3).
///
/// Mengikuti desain "Buat Kegiatan": kartu Informasi Kegiatan, kartu Jadwal &
/// Waktu Presensi, lalu tombol Simpan & Jadwalkan. Isian disimpan lewat
/// [EventRepository]; bila [initialEvent] diberikan, halaman menjadi mode
/// ubah dan menyimpan lewat `updateEvent`.
///
/// Validasi dilakukan di klien sebelum memanggil repository: judul tidak
/// kosong, jendela presensi tutup harus setelah jendela buka, dan radius
/// minimal 30 meter. Nilai tidak pernah di-clamp; masukan tidak valid ditolak.
///
/// Kartu "Titik Lokasi & Radius" membuka pemilih titik & radius geofence
/// ([GeofencePickerPage]), sesuai lingkup M3 "pilih lokasi di peta".
class EventFormPage extends StatefulWidget {
  const EventFormPage({
    super.key,
    this.repository,
    this.initialEvent,
    this.groupId,
  });

  final EventRepository? repository;
  final Event? initialEvent;
  final String? groupId;

  @override
  State<EventFormPage> createState() => _EventFormPageState();
}

class _EventFormPageState extends State<EventFormPage> {
  final TextEditingController _judul = TextEditingController();
  final TextEditingController _deskripsi = TextEditingController();
  final _titleAnchor = GlobalKey();
  final _descriptionAnchor = GlobalKey();
  final _endAnchor = GlobalKey();
  final _windowAnchor = GlobalKey();
  final _locationAnchor = GlobalKey();

  late DateTime _tanggal;
  late TimeOfDay _jamMulai;
  late TimeOfDay _jamSelesai;
  late TimeOfDay _windowBuka;
  late TimeOfDay _windowTutup;
  late ({double latitude, double longitude, int radiusMeters, String? address})
  _lokasi;

  String? _judulError;
  String? _deskripsiError;
  String? _endError;
  String? _windowError;
  String? _radiusError;
  bool _menyimpan = false;

  @override
  void initState() {
    super.initState();
    final event = widget.initialEvent;
    if (event != null) {
      _judul.text = event.title;
      _deskripsi.text = event.description ?? '';
      final schedule = event.schedule.toLocal();
      _tanggal = schedule;
      _jamMulai = TimeOfDay.fromDateTime(schedule);
      _jamSelesai = TimeOfDay.fromDateTime(
        event.endsAt?.toLocal() ?? schedule.add(const Duration(hours: 1)),
      );
      _windowBuka = TimeOfDay.fromDateTime(event.windowOpen.toLocal());
      _windowTutup = TimeOfDay.fromDateTime(event.windowClose.toLocal());
      _lokasi = (
        latitude: event.latitude,
        longitude: event.longitude,
        radiusMeters: event.radiusMeters,
        address: event.address,
      );
    } else {
      _judul.text = judulKegiatan;
      _deskripsi.text = deskripsiKegiatan;
      _tanggal = DateTime(2026, 10, 24);
      _jamMulai = const TimeOfDay(hour: 15, minute: 30);
      _jamSelesai = const TimeOfDay(hour: 17, minute: 30);
      _windowBuka = const TimeOfDay(hour: 15, minute: 0);
      _windowTutup = const TimeOfDay(hour: 17, minute: 0);
      _lokasi = (
        latitude: double.parse(koordinatLat),
        longitude: double.parse(koordinatLng),
        radiusMeters: radiusMeter,
        address: alamatGeocoding,
      );
    }
  }

  @override
  void dispose() {
    _judul.dispose();
    _deskripsi.dispose();
    super.dispose();
  }

  DateTime _padaTanggal(DateTime tanggal, TimeOfDay waktu) {
    return DateTime(
      tanggal.year,
      tanggal.month,
      tanggal.day,
      waktu.hour,
      waktu.minute,
    );
  }

  Future<void> _pilihTanggal() async {
    final hasil = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (hasil == null || !mounted) return;
    setState(() => _tanggal = hasil);
  }

  Future<void> _pilihJam({required bool mulai}) async {
    final hasil = await showTimePicker(
      context: context,
      initialTime: mulai ? _jamMulai : _jamSelesai,
    );
    if (hasil == null || !mounted) return;
    setState(() {
      if (mulai) {
        _jamMulai = hasil;
      } else {
        _jamSelesai = hasil;
      }
    });
  }

  Future<void> _pilihJendela({required bool buka}) async {
    final hasil = await showTimePicker(
      context: context,
      initialTime: buka ? _windowBuka : _windowTutup,
    );
    if (hasil == null || !mounted) return;
    setState(() {
      if (buka) {
        _windowBuka = hasil;
      } else {
        _windowTutup = hasil;
      }
      _windowError = null;
    });
  }

  Future<void> _pilihLokasi() async {
    final lokasi = _lokasi;
    final hasil = await Navigator.of(context).push<GeofenceSelection>(
      MaterialPageRoute<GeofenceSelection>(
        builder: (_) => GeofencePickerPage(
          initialLatitude: lokasi.latitude,
          initialLongitude: lokasi.longitude,
          initialRadiusMeters: lokasi.radiusMeters,
          initialAddress: lokasi.address,
        ),
      ),
    );
    if (hasil == null || !mounted) return;
    setState(() {
      _lokasi = hasil;
      _radiusError = null;
    });
  }

  Future<void> _simpan() async {
    if (_menyimpan) return;

    final judul = _judul.text.trim();
    final windowOpen = _padaTanggal(_tanggal, _windowBuka);
    final windowClose = _padaTanggal(_tanggal, _windowTutup);
    final schedule = _padaTanggal(_tanggal, _jamMulai);
    final endsAt = _padaTanggal(_tanggal, _jamSelesai);
    final deskripsi = _deskripsi.text.trim();
    final lokasi = _lokasi;

    final judulError = EventInputRules.titleError(judul);
    final deskripsiError = EventInputRules.descriptionError(deskripsi);
    final endError = endsAt.isAfter(schedule)
        ? null
        : 'Jam selesai harus setelah jam mulai kegiatan.';
    final windowError = windowClose.isAfter(windowOpen)
        ? null
        : 'Jendela presensi tutup harus setelah jendela buka.';
    final radiusError = EventInputRules.locationError(
      lokasi.radiusMeters,
      lokasi.address,
    );

    setState(() {
      _judulError = judulError;
      _deskripsiError = deskripsiError;
      _endError = endError;
      _windowError = windowError;
      _radiusError = radiusError;
    });
    final errorAnchor = judulError != null
        ? _titleAnchor
        : deskripsiError != null
        ? _descriptionAnchor
        : endError != null
        ? _endAnchor
        : windowError != null
        ? _windowAnchor
        : radiusError != null
        ? _locationAnchor
        : null;
    if (errorAnchor != null) {
      FocusScope.of(context).unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = errorAnchor.currentContext;
        if (!mounted || target == null) return;
        Scrollable.ensureVisible(
          target,
          alignment: 0.1,
          duration: const Duration(milliseconds: 300),
        );
      });
      return;
    }

    final repository = widget.repository;
    if (repository == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Repository belum tersedia')),
      );
      return;
    }

    final event = widget.initialEvent;
    final sekarang = DateTime.now();
    final Event kegiatan;
    if (event != null) {
      kegiatan = Event(
        id: event.id,
        groupId: event.groupId,
        title: judul,
        description: deskripsi.isEmpty ? null : deskripsi,
        schedule: schedule,
        endsAt: endsAt,
        windowOpen: windowOpen,
        windowClose: windowClose,
        latitude: lokasi.latitude,
        longitude: lokasi.longitude,
        address: lokasi.address,
        radiusMeters: lokasi.radiusMeters,
        status: event.status,
        creatorId: event.creatorId,
        createdAt: event.createdAt,
        updatedAt: sekarang,
      );
    } else {
      kegiatan = Event(
        id: '',
        groupId: widget.groupId ?? '',
        title: judul,
        description: deskripsi.isEmpty ? null : deskripsi,
        schedule: schedule,
        endsAt: endsAt,
        windowOpen: windowOpen,
        windowClose: windowClose,
        latitude: lokasi.latitude,
        longitude: lokasi.longitude,
        address: lokasi.address,
        radiusMeters: lokasi.radiusMeters,
        status: EventStatus.published,
        creatorId: '',
        createdAt: sekarang,
        updatedAt: sekarang,
      );
    }

    setState(() => _menyimpan = true);
    try {
      final tersimpan = event != null
          ? await repository.updateEvent(kegiatan)
          : await repository.createEvent(kegiatan);
      if (!mounted) return;
      Navigator.of(context).pop<Event>(tersimpan);
    } catch (error) {
      if (!mounted) return;
      setState(() => _menyimpan = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.initialEvent;
    final kelompok = widget.groupId ?? event?.groupId ?? 'UKM CCI';
    final tanggalTeks = DateFormat('dd/MM/yyyy').format(_tanggal);
    final alamat = _lokasi.address;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        toolbarHeight: 66,
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              event != null ? 'Ubah Kegiatan' : 'Buat Kegiatan Baru',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Kelola Jadwal & Geofence',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _SectionCard(
              icon: Icons.info_outline,
              title: 'Informasi Kegiatan',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const _LabelRow(
                    label: 'Pilih Kelompok / Organisasi',
                    trailing: _AdminBadge(),
                  ),
                  const SizedBox(height: 8),
                  _DropdownField(value: kelompok),
                  const SizedBox(height: 8),
                  const _HelperNote(
                    text: 'Hanya kelompok di mana Anda berstatus Pengurus',
                  ),
                  const SizedBox(height: 16),
                  const _LabelText('Judul Kegiatan'),
                  const SizedBox(height: 8),
                  _InputField(
                    key: const Key('event-title'),
                    controller: _judul,
                    fieldKey: _titleAnchor,
                    maxLength: EventInputRules.maxTitleLength,
                    errorText: _judulError,
                  ),
                  const SizedBox(height: 16),
                  const _LabelRow(
                    label: 'Deskripsi & Agenda',
                    muted: 'Optional',
                  ),
                  const SizedBox(height: 8),
                  _InputField(
                    key: const Key('event-description'),
                    controller: _deskripsi,
                    fieldKey: _descriptionAnchor,
                    errorText: _deskripsiError,
                    lines: 5,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              icon: Icons.schedule,
              title: 'Jadwal & Waktu Presensi',
              subtitle: 'Sinkronisasi server kampus',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const _SyncNote(),
                  const SizedBox(height: 16),
                  const _LabelText('Tanggal Kegiatan'),
                  const SizedBox(height: 8),
                  _DateField(
                    key: const Key('event-date'),
                    value: tanggalTeks,
                    onTap: _pilihTanggal,
                  ),
                  const SizedBox(height: 16),
                  const _LabelText('Jam Mulai'),
                  const SizedBox(height: 8),
                  _DateField(
                    key: const Key('event-start-time'),
                    value: _jamMulai.format(context),
                    onTap: () => _pilihJam(mulai: true),
                  ),
                  const SizedBox(height: 16),
                  const _LabelText('Jam Selesai'),
                  const SizedBox(height: 8),
                  _DateField(
                    key: const Key('event-end-time'),
                    anchorKey: _endAnchor,
                    value: _jamSelesai.format(context),
                    onTap: () => _pilihJam(mulai: false),
                  ),
                  if (event != null && event.endsAt == null) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Jam selesai kegiatan lama belum tersimpan. Periksa sebelum menyimpan.',
                    ),
                  ],
                  if (_endError != null) ...[
                    const SizedBox(height: 8),
                    _FieldError(text: _endError!),
                  ],
                  const SizedBox(height: 16),
                  const _LabelText('Jendela Presensi Buka'),
                  const SizedBox(height: 8),
                  _DateField(
                    key: const Key('event-window-open'),
                    value: _windowBuka.format(context),
                    onTap: () => _pilihJendela(buka: true),
                  ),
                  const SizedBox(height: 16),
                  const _LabelText('Jendela Presensi Tutup'),
                  const SizedBox(height: 8),
                  _DateField(
                    key: const Key('event-window-close'),
                    anchorKey: _windowAnchor,
                    value: _windowTutup.format(context),
                    onTap: () => _pilihJendela(buka: false),
                  ),
                  if (_windowError != null) ...<Widget>[
                    const SizedBox(height: 8),
                    _FieldError(text: _windowError!),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              key: _locationAnchor,
              icon: Icons.place_outlined,
              title: 'Titik Lokasi & Radius',
              subtitle: 'Peta geofence',
              child: _LocationSummary(
                latitude: _lokasi.latitude,
                longitude: _lokasi.longitude,
                radiusMeters: _lokasi.radiusMeters,
                address: alamat,
                errorText: _radiusError,
                onPick: _pilihLokasi,
              ),
            ),
            const SizedBox(height: 20),
            _SubmitButton(
              loading: _menyimpan,
              onPressed: _menyimpan ? null : _simpan,
            ),
            const SizedBox(height: 14),
            const _FooterNote(),
          ],
        ),
      ),
    );
  }
}

/// Kartu berjudul dengan ikon kecil di kiri.
class _SectionCard extends StatelessWidget {
  const _SectionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.child,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      border: Border.all(color: AppColors.border),
    ),
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        child,
      ],
    ),
  );
}

/// Label isian dengan tanda wajib dan/atau teks kanan.
class _LabelRow extends StatelessWidget {
  const _LabelRow({required this.label, this.trailing, this.muted});

  final String label;
  final Widget? trailing;
  final String? muted;

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      Expanded(
        child: Text.rich(
          TextSpan(
            text: label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
            children: <InlineSpan>[
              const TextSpan(
                text: ' *',
                style: TextStyle(color: AppColors.error),
              ),
            ],
          ),
        ),
      ),
      if (muted != null)
        Text(
          muted!,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ?trailing,
    ],
  );
}

/// Label isian tanpa tanda wajib (mis. teks di dalam daftar).
class _LabelText extends StatelessWidget {
  const _LabelText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
      children: const <InlineSpan>[
        TextSpan(
          text: ' *',
          style: TextStyle(color: AppColors.error),
        ),
      ],
    ),
  );
}

/// Pil biru "ADMIN MODE".
class _AdminBadge extends StatelessWidget {
  const _AdminBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: AppColors.primaryTint,
      borderRadius: BorderRadius.circular(100),
    ),
    child: const Text(
      'ADMIN MODE',
      style: TextStyle(
        fontSize: 9,
        letterSpacing: 0.5,
        fontWeight: FontWeight.w700,
        color: AppColors.primary,
      ),
    ),
  );
}

/// Catatan kecil berikon centang hijau.
class _HelperNote extends StatelessWidget {
  const _HelperNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      const Icon(Icons.check_circle, size: 13, color: AppColors.success),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
        ),
      ),
    ],
  );
}

/// Isian kelompok yang hanya bisa dibaca.
class _DropdownField extends StatelessWidget {
  const _DropdownField({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) => Container(
    height: 48,
    decoration: BoxDecoration(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(AppTheme.controlRadius),
      border: Border.all(color: AppColors.border),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Row(
      children: <Widget>[
        const Icon(
          Icons.account_balance_outlined,
          size: 17,
          color: AppColors.textSecondary,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Isian teks dengan pesan galat inline di bawahnya.
class _InputField extends StatelessWidget {
  const _InputField({
    super.key,
    required this.controller,
    this.lines = 1,
    this.errorText,
    this.fieldKey,
    this.maxLength,
  });

  final TextEditingController controller;
  final int lines;
  final String? errorText;
  final GlobalKey? fieldKey;
  final int? maxLength;

  @override
  Widget build(BuildContext context) => TextField(
    key: fieldKey,
    controller: controller,
    maxLines: lines,
    maxLength: maxLength,
    style: const TextStyle(
      fontSize: 13,
      height: 1.45,
      color: AppColors.textPrimary,
    ),
    decoration: InputDecoration(
      isDense: true,
      filled: true,
      fillColor: AppColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.controlRadius),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTheme.controlRadius),
        borderSide: const BorderSide(color: AppColors.primary),
      ),
      errorText: errorText,
      errorMaxLines: 3,
    ),
  );
}

/// Isian tanggal atau jam yang membuka pemilih saat ditekan.
class _DateField extends StatelessWidget {
  const _DateField({
    super.key,
    required this.value,
    required this.onTap,
    this.anchorKey,
  });

  final String value;
  final VoidCallback onTap;
  final GlobalKey? anchorKey;

  @override
  Widget build(BuildContext context) => InkWell(
    key: anchorKey,
    onTap: onTap,
    borderRadius: BorderRadius.circular(AppTheme.controlRadius),
    child: Container(
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppTheme.controlRadius),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const Icon(
            Icons.calendar_month_outlined,
            size: 18,
            color: AppColors.primary,
          ),
        ],
      ),
    ),
  );
}

/// Pesan galat inline berwarna merah.
class _FieldError extends StatelessWidget {
  const _FieldError({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: const TextStyle(fontSize: 11, color: AppColors.error));
}

/// Kotak biru berisi keterangan sinkronisasi waktu.
class _SyncNote extends StatelessWidget {
  const _SyncNote();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    decoration: BoxDecoration(
      color: AppColors.primaryTint,
      borderRadius: BorderRadius.circular(AppTheme.controlRadius),
    ),
    padding: const EdgeInsets.all(12),
    child: const Row(
      children: <Widget>[
        Icon(Icons.wifi, size: 16, color: AppColors.primary),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            'Waktu sinkronisasi otomatis'
            ' dengan server kampus (WIB)',
            style: TextStyle(
              fontSize: 11,
              height: 1.35,
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Ringkasan lokasi dan radius, dengan tombol menuju pemilih titik & radius.
class _LocationSummary extends StatelessWidget {
  const _LocationSummary({
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
    required this.address,
    required this.onPick,
    this.errorText,
  });

  final double latitude;
  final double longitude;
  final int radiusMeters;
  final String? address;
  final VoidCallback onPick;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final alamat = address?.trim().isNotEmpty == true
        ? address!
        : '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Icon(Icons.place, size: 16, color: AppColors.primary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                alamat,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primaryTint,
                borderRadius: BorderRadius.circular(100),
              ),
              child: Text(
                '$radiusMeters m',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}',
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
        if (errorText != null) ...<Widget>[
          const SizedBox(height: 8),
          _FieldError(text: errorText!),
        ],
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: onPick,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTheme.controlRadius),
              ),
              minimumSize: const Size(0, AppTheme.minTouchTarget),
            ),
            icon: const Icon(Icons.map_outlined, size: 17),
            label: const Text(
              'Pilih Titik & Radius di Peta',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

/// Tombol utama "Simpan & Jadwalkan Kegiatan".
class _SubmitButton extends StatelessWidget {
  const _SubmitButton({required this.onPressed, required this.loading});

  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 50,
    child: FilledButton.icon(
      key: const Key('event-save'),
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.controlRadius),
        ),
      ),
      icon: loading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.surface,
              ),
            )
          : const Icon(Icons.event_available_outlined, size: 19),
      label: Text(
        loading ? 'Menyimpan...' : 'Simpan & Jadwalkan Kegiatan',
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
    ),
  );
}

/// Catatan kaki di bawah tombol simpan.
class _FooterNote extends StatelessWidget {
  const _FooterNote();

  @override
  Widget build(BuildContext context) => const Row(
    children: <Widget>[
      Icon(Icons.info_outline, size: 13, color: AppColors.primary),
      SizedBox(width: 6),
      Expanded(
        child: Text(
          'Otomatis tersinkronisasi di Beranda anggota UKM CCI',
          style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
        ),
      ),
    ],
  );
}
