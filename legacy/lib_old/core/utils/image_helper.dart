import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

class ImageHelper {
  static final ImagePicker _picker = ImagePicker();

  /// Picks an image from camera or gallery, then compresses it.
  static Future<File?> pickAndCompress({
    required ImageSource source,
    int quality = 80,
    int minWidth = 1024,
    int minHeight = 1024,
  }) async {
    final XFile? pickedFile = await _picker.pickImage(
      source: source,
      imageQuality: quality, // Basic quality compression directly via picker
    );

    if (pickedFile == null) return null;

    final File file = File(pickedFile.path);

    // Apply secondary compression for storage size savings
    return await compressImage(file, quality: quality, minWidth: minWidth, minHeight: minHeight);
  }

  /// Compresses a file using flutter_image_compress
  static Future<File?> compressImage(
    File file, {
    int quality = 70,
    int minWidth = 800,
    int minHeight = 800,
  }) async {
    // Return original if running on Windows desktop or Web to avoid native compilation errors
    if (kIsWeb || defaultTargetPlatform == TargetPlatform.windows) {
      return file;
    }

    final filePath = file.absolute.path;

    // Create target path
    final tempDir = await getTemporaryDirectory();
    final targetPath = p.join(
      tempDir.path,
      "${DateTime.now().millisecondsSinceEpoch}_compressed${p.extension(filePath)}",
    );

    final XFile? compressedFile = await FlutterImageCompress.compressAndGetFile(
      filePath,
      targetPath,
      quality: quality,
      minWidth: minWidth,
      minHeight: minHeight,
    );

    if (compressedFile == null) return file; // Fallback to original if compression failed
    return File(compressedFile.path);
  }
}
