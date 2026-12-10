import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Raw GPX text loaded from `file_picker` or an Android `"Open with Ridge"` intent.
@immutable
class IncomingGpxFile {
  const IncomingGpxFile({required this.fileName, required this.content});

  final String fileName;
  final String content;
}

/// Platform-neutral adapter for picking, receiving, and sharing `.gpx` files.
abstract interface class GpxFileAdapter {
  Future<IncomingGpxFile?> pickGpxFile();

  Future<void> exportAndShareGpx({
    required String fileName,
    required String gpxXml,
  });

  Future<IncomingGpxFile?> consumeInitialIntent();

  Stream<IncomingGpxFile> watchIncomingIntents();
}

final gpxFileAdapterProvider = Provider<GpxFileAdapter>((ref) {
  final adapter = PlatformGpxFileAdapter();
  ref.onDispose(adapter.dispose);
  return adapter;
});

class PlatformGpxFileAdapter implements GpxFileAdapter {
  PlatformGpxFileAdapter({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(_channelName) {
    if (_isAndroid) {
      _channel.setMethodCallHandler(_handleNativeCall);
    }
  }

  static const String _channelName = 'org.ridge.mobile/field_platform';
  final MethodChannel _channel;
  final StreamController<IncomingGpxFile> _intentController =
      StreamController<IncomingGpxFile>.broadcast();

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onGpxIntentReceived') {
      final parsed = _decodeIntentMap(call.arguments);
      if (parsed != null && !_intentController.isClosed) {
        _intentController.add(parsed);
      }
    }
    return null;
  }

  void dispose() {
    if (_isAndroid) {
      _channel.setMethodCallHandler(null);
    }
    unawaited(_intentController.close());
  }

  @override
  Future<IncomingGpxFile?> pickGpxFile() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const <String>['gpx', 'xml'],
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    final content = utf8.decode(bytes, allowMalformed: true);
    if (content.trim().isEmpty) return null;
    return IncomingGpxFile(
      fileName: picked.name.isEmpty ? 'import.gpx' : picked.name,
      content: content,
    );
  }

  @override
  Future<void> exportAndShareGpx({
    required String fileName,
    required String gpxXml,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final exportDir = Directory('${tempDir.path}/gpx_exports');
    if (!await exportDir.exists()) {
      await exportDir.create(recursive: true);
    }
    final file = File('${exportDir.path}/$fileName');
    await file.writeAsString(gpxXml, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[
          XFile(file.path, name: fileName, mimeType: 'application/gpx+xml'),
        ],
      ),
    );
  }

  @override
  Future<IncomingGpxFile?> consumeInitialIntent() async {
    if (!_isAndroid) return null;
    try {
      final raw = await _channel.invokeMethod<Object?>(
        'consumeInitialGpxIntent',
      );
      return _decodeIntentMap(raw);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Stream<IncomingGpxFile> watchIncomingIntents() => _intentController.stream;

  IncomingGpxFile? _decodeIntentMap(Object? raw) {
    if (raw is! Map) return null;
    final fileName = raw['fileName']?.toString().trim();
    final content = raw['content']?.toString();
    if (content == null || content.trim().isEmpty) return null;
    return IncomingGpxFile(
      fileName: (fileName == null || fileName.isEmpty)
          ? 'import.gpx'
          : fileName,
      content: content,
    );
  }
}
