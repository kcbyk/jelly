import 'dart:typed_data';

/// No-op on non-web platforms.
Future<bool> triggerWebDownload(Uint8List bytes, String fileName, String mimeType) async => false;
