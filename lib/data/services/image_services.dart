import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ImageUploadService {
  static final _picker = ImagePicker();
  static final _supabase = Supabase.instance.client;

  static const int _maxBytes = 10 * 1024 * 1024; // 10 MB
  static const int _targetWidth = 450;

  /// Returns the public URL, or null if the user cancelled the picker.
  /// Throws [FormatException] for a too-large or unreadable file, or a Supabase
  /// exception if the upload fails. Call inside try/catch.
  static Future<String?> pickCompressAndUpload(String businessId) async {
    final XFile? file = await _picker.pickImage(source: ImageSource.gallery);
    if (file == null) return null;

    final Uint8List rawBytes = await file.readAsBytes();
    if (rawBytes.length > _maxBytes) {
      throw const FormatException('Image is too large (max 10 MB)');
    }

    final img.Image? decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      throw const FormatException('Selected file is not a valid image');
    }

    // Only shrink; never upscale small images.
    final img.Image resized = decoded.width > _targetWidth ? img.copyResize(decoded, width: _targetWidth) : decoded;
    final Uint8List compressedBytes = Uint8List.fromList(img.encodeJpg(resized, quality: 70));

    final path = '$businessId/${DateTime.now().millisecondsSinceEpoch}.jpg';
    await _supabase.storage
        .from('product-images')
        .uploadBinary(path, compressedBytes, fileOptions: const FileOptions(contentType: 'image/jpeg'));

    return _supabase.storage.from('product-images').getPublicUrl(path);
  }
}
