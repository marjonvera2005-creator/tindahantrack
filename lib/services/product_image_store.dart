import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Optional product photos, kept only on this phone in v1 (not uploaded,
/// not in backup files). Photos are shrunk before saving.
class ProductImageStore {
  ProductImageStore({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  static const String folderName = 'product_images';

  /// The owner's own photo (Home screen).
  static const String ownerFolder = 'owner_photo';

  /// Opens the camera or gallery. Returns the saved file path, or null if
  /// the owner cancelled.
  Future<String?> pick({
    required bool fromCamera,
    String folder = folderName,
  }) async {
    final picked = await _picker.pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 80,
    );
    if (picked == null) return null;

    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, folder));
    await dir.create(recursive: true);
    final ext = p.extension(picked.path).isEmpty
        ? '.jpg'
        : p.extension(picked.path).toLowerCase();
    final target = p.join(dir.path, '${const Uuid().v4()}$ext');
    await File(picked.path).copy(target);
    return target;
  }

  /// Deletes a photo file this store created. Never throws.
  Future<void> delete(String? path) async {
    if (path == null ||
        !(path.contains(folderName) || path.contains(ownerFolder))) {
      return;
    }
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } on FileSystemException {
      // A leftover file is harmless.
    }
  }
}
