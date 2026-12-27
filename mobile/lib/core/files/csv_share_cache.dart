import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

/// Salinan rekap yang dibuat plugin berbagi di cache privat aplikasi.
class CsvShareCache {
  CsvShareCache({Future<Directory> Function()? temporaryDirectory})
    : _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory;

  static final instance = CsvShareCache();
  static final _fileName = RegExp(r'^rekap-[A-Za-z0-9_-]+\.csv$');
  final Future<Directory> Function() _temporaryDirectory;

  /// Tanpa [name], hapus seluruh CSV rekap ketika sesi dibersihkan.
  /// Berkas lain dan symbolic link tidak diikuti atau dihapus.
  Future<void> clear({String? name}) async {
    if (name != null && !_fileName.hasMatch(name)) return;
    try {
      final cache = Directory(
        path.join((await _temporaryDirectory()).path, 'share_plus'),
      );
      if (!await cache.exists()) return;
      await for (final entry in cache.list(followLinks: false)) {
        if (entry is! File) continue;
        final fileName = path.basename(entry.path);
        if (_fileName.hasMatch(fileName) &&
            (name == null || fileName == name)) {
          await entry.delete();
        }
      }
    } catch (error) {
      // Kegagalan cache tidak boleh menggagalkan logout atau hasil presensi.
      debugPrint('[CSV] Cache belum dapat dibersihkan: ${error.runtimeType}');
    }
  }
}
