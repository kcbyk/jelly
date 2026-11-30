import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

/// Thin wrapper around image_picker for album covers and screenshots.
class MediaPickerService {
  MediaPickerService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// Square-ish album cover, downscaled to keep memory sane but still sharp.
  Future<Uint8List?> pickAlbumCover() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 95,
    );
    return file?.readAsBytes();
  }

  /// Full-resolution screenshot for the AI converter.
  Future<Uint8List?> pickScreenshot() async {
    final file = await _picker.pickImage(source: ImageSource.gallery);
    return file?.readAsBytes();
  }
}
