import 'dart:async';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../../core/config/app_config.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'firebase_common.dart';

/// Picks, compresses and uploads media to Firebase Storage (MD-01 to MD-04).
class FirebaseMediaRepository implements MediaRepository {
  final ImagePicker _picker = ImagePicker();
  FirebaseStorage get _storage => FirebaseStorage.instance;

  @override
  Future<XFile?> pickImage({bool camera = false}) => guard(
        () => _picker.pickImage(source: camera ? ImageSource.camera : ImageSource.gallery),
        messages: const {'unknown': 'Could not open the photo picker'},
      );

  @override
  Future<XFile?> pickVideo({bool camera = false}) => guard(
        () => _picker.pickVideo(source: camera ? ImageSource.camera : ImageSource.gallery),
        messages: const {'unknown': 'Could not open the video picker'},
      );

  /// Lower-case file extension without the dot, from the name or path.
  static String extensionOf(XFile file) {
    var ext = p.extension(file.name);
    if (ext.isEmpty) ext = p.extension(file.path);
    ext = ext.replaceFirst('.', '').toLowerCase();
    if (ext.isEmpty || ext.length > 5) {
      final mime = file.mimeType ?? '';
      if (mime.contains('/')) return mime.split('/').last.toLowerCase().replaceAll('jpeg', 'jpg');
      return '';
    }
    return ext;
  }

  /// Builds a storage file name `{random}.{ext}` for [file].
  static String fileNameFor(XFile file, MediaType type) {
    var ext = extensionOf(file);
    if (ext.isEmpty) ext = type == MediaType.video ? 'mp4' : 'jpg';
    return '${DateTime.now().microsecondsSinceEpoch}.$ext';
  }

  static String contentTypeFor(String ext, MediaType type) {
    switch (ext) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'webp':
        return 'image/webp';
      case 'heic':
        return 'image/heic';
      case 'heif':
        return 'image/heif';
      case 'mp4':
      case 'm4v':
        return 'video/mp4';
      case 'mov':
        return 'video/quicktime';
      case 'webm':
        return 'video/webm';
      case 'mkv':
        return 'video/x-matroska';
      case '3gp':
        return 'video/3gpp';
      case 'avi':
        return 'video/x-msvideo';
    }
    return type == MediaType.video ? 'video/mp4' : 'image/jpeg';
  }

  bool get _canCompress => !kIsWeb && !isDesktopUnsupported;

  Future<Uint8List> _compress(Uint8List bytes, String ext) async {
    if (!_canCompress || ext == 'gif') return bytes;
    final format = switch (ext) {
      'png' => CompressFormat.png,
      'webp' => CompressFormat.webp,
      'heic' || 'heif' => CompressFormat.heic,
      _ => CompressFormat.jpeg,
    };
    try {
      final out = await FlutterImageCompress.compressWithList(bytes, quality: 80, minWidth: 1600, minHeight: 1600, format: format);
      if (out.isEmpty || out.length >= bytes.length) return bytes;
      return out;
    } catch (_) {
      return bytes;
    }
  }

  @override
  Future<UploadResult> upload(XFile file, String path,
      {required MediaType type, ProgressCallback? onProgress, CancelToken? cancel}) async {
    if (cancel?.isCancelled ?? false) throw const AppException('Upload cancelled', code: 'cancelled');
    final ext = p.extension(path).replaceFirst('.', '').toLowerCase().isNotEmpty
        ? p.extension(path).replaceFirst('.', '').toLowerCase()
        : extensionOf(file);
    final isVideo = type == MediaType.video;
    final limit = isVideo ? AppConfig.maxVideoBytes : AppConfig.maxImageBytes;
    final tooBig = isVideo ? 'Videos must be 100 MB or smaller' : 'Images must be 10 MB or smaller';

    Uint8List bytes;
    try {
      // Reject huge videos before reading them into memory.
      if (isVideo && await file.length() > limit) throw AppException(tooBig, code: 'too-large');
      bytes = await file.readAsBytes();
    } on AppException {
      rethrow;
    } catch (_) {
      throw const AppException('Could not read that file', code: 'read-failed');
    }
    if (!isVideo) bytes = await _compress(bytes, ext);
    if (bytes.length > limit) throw AppException(tooBig, code: 'too-large');

    final ref = _storage.ref(path);
    final task = ref.putData(bytes, SettableMetadata(contentType: contentTypeFor(ext, type)));
    cancel?.onCancel(() {
      task.cancel().ignore();
    });
    StreamSubscription<TaskSnapshot>? sub;
    if (onProgress != null) {
      sub = task.snapshotEvents.listen((s) {
        if (s.totalBytes > 0) onProgress(s.bytesTransferred / s.totalBytes);
      }, onError: (_) {});
    }
    try {
      await task;
      onProgress?.call(1);
      final url = await ref.getDownloadURL();
      return UploadResult(url, path);
    } catch (e) {
      if (cancel?.isCancelled ?? false) throw const AppException('Upload cancelled', code: 'cancelled');
      final mapped = mapError(e, messages: const {
        'canceled': 'Upload cancelled',
        'unauthorized': 'You do not have permission to upload here',
        'unknown': 'Upload failed. Try again.',
      });
      if (mapped.code == 'canceled') throw const AppException('Upload cancelled', code: 'cancelled');
      throw mapped.message == genericError ? AppException('Upload failed. Try again.', code: mapped.code) : mapped;
    } finally {
      await sub?.cancel();
    }
  }

  @override
  Future<void> deleteByPath(String path) async {
    if (path.isEmpty) return;
    try {
      await _storage.ref(path).delete();
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found') return;
      throw mapError(e);
    }
  }
}
