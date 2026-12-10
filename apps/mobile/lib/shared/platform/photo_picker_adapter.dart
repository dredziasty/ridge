import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Persisted local photo file copied into app-owned storage for crash-safe offline upload.
@immutable
class PickedPhotoFile {
  const PickedPhotoFile({required this.localPath, required this.filename});

  final String localPath;
  final String filename;
}

/// Platform-neutral photo capture/gallery picker (overridable in unit & widget tests).
abstract class PhotoPickerAdapter {
  Future<PickedPhotoFile?> captureFromCamera();
  Future<List<PickedPhotoFile>> pickFromGallery();
  Future<void> deleteLocalFile(String path);
}

final photoPickerAdapterProvider = Provider<PhotoPickerAdapter>((ref) {
  return DevicePhotoPickerAdapter();
});

class DevicePhotoPickerAdapter implements PhotoPickerAdapter {
  DevicePhotoPickerAdapter([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;
  final Random _random = Random.secure();

  @override
  Future<PickedPhotoFile?> captureFromCamera() async {
    final xfile = await _picker.pickImage(
      source: ImageSource.camera,
      requestFullMetadata: true,
    );
    if (xfile == null) return null;
    return _copyToPersistentStore(xfile);
  }

  @override
  Future<List<PickedPhotoFile>> pickFromGallery() async {
    final xfiles = await _picker.pickMultiImage(requestFullMetadata: true);
    if (xfiles.isEmpty) return const <PickedPhotoFile>[];
    final out = <PickedPhotoFile>[];
    for (final xfile in xfiles) {
      out.add(await _copyToPersistentStore(xfile));
    }
    return out;
  }

  @override
  Future<void> deleteLocalFile(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  Future<PickedPhotoFile> _copyToPersistentStore(XFile xfile) async {
    final baseDir = await getApplicationSupportDirectory();
    final photosDir = Directory('${baseDir.path}/pending_photos');
    if (!await photosDir.exists()) {
      await photosDir.create(recursive: true);
    }

    final originalName = _sanitizeFilename(xfile.name);
    final ext = _extractExtension(originalName);
    final ts = DateTime.now().toUtc().millisecondsSinceEpoch;
    final rand = _random.nextInt(1 << 20).toRadixString(16).padLeft(5, '0');
    final destPath = '${photosDir.path}/ph_${ts}_$rand$ext';

    final bytes = await xfile.readAsBytes();
    final destFile = File(destPath);
    await destFile.writeAsBytes(bytes, flush: true);

    return PickedPhotoFile(localPath: destPath, filename: originalName);
  }

  static String _sanitizeFilename(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'photo_${DateTime.now().toUtc().millisecondsSinceEpoch}.jpg';
    }
    return trimmed.replaceAll(RegExp(r'[/\\]'), '_');
  }

  static String _extractExtension(String filename) {
    final dot = filename.lastIndexOf('.');
    if (dot < 0 || dot == filename.length - 1) return '.jpg';
    final ext = filename.substring(dot).toLowerCase();
    if (ext.length > 6 || !RegExp(r'^\.[a-z0-9]+$').hasMatch(ext)) {
      return '.jpg';
    }
    return ext;
  }
}
