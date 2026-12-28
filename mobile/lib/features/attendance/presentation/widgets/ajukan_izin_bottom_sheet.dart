import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;

import '../../../../core/error/error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../leave/domain/leave.dart';
import '../../domain/attendance_check.dart';
import 'izin_berhasil_dialog.dart';

class AjukanIzinBottomSheet extends StatefulWidget {
  const AjukanIzinBottomSheet({
    super.key,
    required this.event,
    required this.repository,
    this.pickEvidence = _pickEvidence,
  });

  final AttendanceEvent event;
  final LeaveRepository repository;
  final Future<File?> Function(ImageSource source) pickEvidence;

  /// Batas ukuran bukti di server.
  static const maxEvidenceBytes = 2 * 1024 * 1024;

  // Cukup besar supaya tulisan pada surat tetap terbaca.
  static Future<File?> _pickEvidence(ImageSource source) async {
    final photo = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 80,
      requestFullMetadata: false,
    );
    if (photo == null) return null;
    final evidence = File(photo.path);
    await _deleteOriginalCopy(evidence);
    return evidence;
  }

  // Di Android, image_picker menaruh foto galeri di cache/<uuid>/<nama>, lalu
  // mengembalikan cache/scaled_<nama> tanpa menghapus salinan pertama.
  static Future<void> _deleteOriginalCopy(File scaled) async {
    const prefix = 'scaled_';
    final name = path.basename(scaled.path);
    if (!name.startsWith(prefix)) return;
    try {
      await for (final entry in scaled.parent.list()) {
        if (entry is! Directory) continue;
        final copy = File(path.join(entry.path, name.substring(prefix.length)));
        if (await copy.exists()) await copy.delete();
      }
    } on FileSystemException {
      // Foto yang diperkecil tetap bisa dikirim.
    }
  }

  @override
  State<AjukanIzinBottomSheet> createState() => _AjukanIzinBottomSheetState();
}

class _AjukanIzinBottomSheetState extends State<AjukanIzinBottomSheet> {
  LeaveType _selectedType = LeaveType.sakit;
  File? _evidence;
  String? _reasonError;
  String? _evidenceError;
  String? _submitError;
  bool _sending = false;

  /// Dipakai ulang selama isinya sama, supaya kiriman ulang tidak ganda.
  String? _requestId;
  final TextEditingController _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    _deleteEvidence();
    super.dispose();
  }

  // Foto surat dokter tidak ditinggalkan di cache aplikasi.
  Future<void> _deleteEvidence() async {
    final photo = _evidence;
    _evidence = null;
    try {
      await photo?.delete();
    } on FileSystemException {
      // Cache bisa lebih dulu dibersihkan oleh sistem.
    }
  }

  void _edit(VoidCallback change) => setState(() {
    change();
    _requestId = null;
    _submitError = null;
  });

  Future<void> _attach() async {
    final source = await showDialog<ImageSource>(
      context: context,
      builder: (context) => SimpleDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Lampirkan bukti'),
        children: [
          for (final (source, icon, label) in const [
            (ImageSource.camera, Icons.photo_camera_outlined, 'Ambil foto'),
            (ImageSource.gallery, Icons.photo_outlined, 'Pilih dari galeri'),
          ])
            ListTile(
              leading: Icon(icon, color: AppColors.primary),
              title: Text(label),
              onTap: () => Navigator.of(context).pop(source),
            ),
        ],
      ),
    );
    if (source == null) return;

    final File? photo;
    final int size;
    try {
      photo = await widget.pickEvidence(source);
      if (photo == null) return;
      size = await photo.length();
    } catch (_) {
      if (mounted) {
        setState(
          () => _evidenceError =
              'Foto tidak dapat dibuka. Periksa izin kamera atau pilih foto '
              'lain.',
        );
      }
      return;
    }
    if (!mounted) return;
    _edit(() {
      _deleteEvidence();
      _evidence = photo;
      _evidenceError = null;
      if (size > AjukanIzinBottomSheet.maxEvidenceBytes) {
        _deleteEvidence();
        _evidenceError = 'Ukuran foto melebihi 2 MB. Pilih foto lain.';
      }
    });
  }

  Future<void> _submit() async {
    final reason = _reasonController.text.trim();
    final evidence = _evidence;
    setState(() {
      _reasonError = reason.isEmpty ? 'Alasan wajib diisi.' : null;
      _evidenceError = evidence == null
          ? _evidenceError ?? 'Foto bukti wajib dilampirkan.'
          : null;
      _submitError = widget.event.isDemo
          ? 'Kegiatan demo. Pengajuan izin tidak dikirim.'
          : null;
    });
    if (reason.isEmpty || evidence == null || widget.event.isDemo) return;

    final random = Random.secure();
    final requestId = _requestId ??= List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    setState(() => _sending = true);
    try {
      await widget.repository.submit(
        eventId: widget.event.id,
        type: _selectedType,
        reason: reason,
        evidence: evidence,
        requestId: requestId,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _submitError = ErrorMapper.fromException(error).message;
      });
      return;
    }
    if (!mounted) return;
    setState(() => _sending = false);
    await showDialog<void>(
      context: context,
      builder: (_) => const IzinBerhasilDialog(),
    );

    // Setelah dialog ditutup, tutup juga bottom sheet-nya.
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Ajukan Izin Ketidakhadiran',
                style: TextStyle(
                  fontSize: AppTypography.titleSize,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              const Text(
                'Jenis Permohonan *',
                style: TextStyle(
                  fontSize: AppTypography.bodySize,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              Row(
                children: [
                  Expanded(
                    child: _buildTypeCard(
                      type: LeaveType.sakit,
                      subtitle: 'Perlu istirahat atau rawat medis',
                      icon: Icons.local_hospital,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: _buildTypeCard(
                      type: LeaveType.izin,
                      subtitle: 'Akademik atau kedaruratan',
                      icon: Icons.assignment_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Alasan Lengkap Ketidakhadiran *',
                      style: TextStyle(
                        fontSize: AppTypography.bodySize,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    '${_reasonController.text.length}/200',
                    style: const TextStyle(
                      fontSize: AppTypography.captionSize,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              TextField(
                controller: _reasonController,
                maxLines: 4,
                maxLength: 200,
                enabled: !_sending,
                decoration: InputDecoration(
                  counterText: '',
                  errorText: _reasonError,
                  hintText: 'Jelaskan alasan ketidakhadiran secara objektif kepada pengurus.',
                  hintStyle: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: AppTypography.bodySize,
                  ),
                  filled: true,
                  fillColor: AppColors.background,
                  contentPadding: const EdgeInsets.all(AppSpacing.md),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.primary),
                  ),
                ),
                onChanged: (_) => _edit(() => _reasonError = null),
              ),
              const SizedBox(height: AppSpacing.xl),

              const Text(
                'Lampirkan Bukti Foto (Surat Dokter / Dokumen) *',
                style: TextStyle(
                  fontSize: AppTypography.bodySize,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              Semantics(
                button: true,
                child: InkWell(
                  onTap: _sending ? null : _attach,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xl,
                      horizontal: AppSpacing.lg,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        if (_evidence case final photo?)
                          Image.file(
                            photo,
                            height: 160,
                            fit: BoxFit.contain,
                            semanticLabel: 'Foto bukti terpilih',
                            errorBuilder: (_, _, _) =>
                                const Text('Pratinjau tidak tersedia.'),
                          )
                        else
                          const Icon(
                            Icons.attach_file,
                            color: AppColors.primary,
                            size: 28,
                          ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          _evidence == null ? 'Sisipkan File' : 'Ganti Foto',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: AppTypography.bodySize,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        const Text(
                          'Lampirkan foto surat dokter, surat dispensasi, atau bukti pendukung fisik.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: AppTypography.captionSize,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              AppFieldError(message: _evidenceError),
              const SizedBox(height: AppSpacing.xl),

              const Divider(height: 1),
              AppFieldError(
                message: _submitError,
                padding: const EdgeInsets.only(top: AppSpacing.md),
              ),
              const SizedBox(height: AppSpacing.lg),

              AppLoadingButton(
                label: _sending ? 'Mengirim…' : 'Kirim Pengajuan Izin',
                isLoading: _sending,
                onPressed: _submit,
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypeCard({
    required LeaveType type,
    required String subtitle,
    required IconData icon,
  }) {
    final isSelected = _selectedType == type;

    return InkWell(
      onTap: _sending ? null : () => _edit(() => _selectedType = type),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryTint : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.background,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    icon,
                    color: isSelected ? Colors.white : AppColors.textSecondary,
                    size: 20,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  type.label,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.textPrimary,
                    fontSize: AppTypography.bodySize,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: AppTypography.captionSize,
                    color: AppColors.textSecondary,
                    height: 1.2,
                  ),
                ),
              ],
            ),
            Positioned(
              top: 0,
              right: 0,
              child: isSelected
                  ? const Icon(
                      Icons.check_circle,
                      color: AppColors.primary,
                      size: 20,
                    )
                  : const Icon(
                      Icons.circle_outlined,
                      color: AppColors.border,
                      size: 20,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
