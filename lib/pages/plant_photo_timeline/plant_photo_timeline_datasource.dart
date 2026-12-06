import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Data source for plant growth photo file I/O.
///
/// Photo files are stored in the app's documents directory under
/// `plant_photos/{plantId}/{photoId}.jpg`. Metadata is stored within
/// the plant entity via PlantCollectionDataSource.
class PlantPhotoTimelineDataSource {
  static const String _photoSubdir = 'plant_photos';
  final Uuid _uuid;

  PlantPhotoTimelineDataSource() : _uuid = const Uuid();

  /// Save a photo file to disk, compressing to JPEG.
  ///
  /// Returns the absolute path to the saved file.
  Future<String> savePhotoFile(File image, String plantId) async {
    final dir = await getApplicationDocumentsDirectory();
    final plantPhotoDir = Directory('${dir.path}/$_photoSubdir/$plantId');

    if (!plantPhotoDir.existsSync()) {
      await plantPhotoDir.create(recursive: true);
    }

    final photoId = _uuid.v4();
    final targetPath = '${plantPhotoDir.path}/$photoId.jpg';

    // Compress the image to JPEG at 80% quality on a background isolate.
    final bytes = await image.readAsBytes();
    final compressed = await Isolate.run(() => encodeJpegBytes(bytes));
    if (compressed == null) {
      // Fallback: copy original file if decoding fails
      await image.copy(targetPath);
      return targetPath;
    }

    await File(targetPath).writeAsBytes(compressed);
    return targetPath;
  }

  /// Delete a photo file from disk.
  Future<void> deletePhotoFile(String filePath) async {
    final file = File(filePath);
    if (file.existsSync()) {
      await file.delete();
    }
  }

  /// Delete all photo files for a plant.
  Future<void> deleteAllPhotoFiles(String plantId) async {
    final dir = await getApplicationDocumentsDirectory();
    final plantPhotoDir = Directory('${dir.path}/$_photoSubdir/$plantId');
    if (plantPhotoDir.existsSync()) {
      await plantPhotoDir.delete(recursive: true);
    }
  }

  /// Check if a photo file exists on disk.
  bool photoFileExists(String filePath) {
    return File(filePath).existsSync();
  }
}

/// Encodes [bytes] as a JPEG at 80% quality, or null when decoding fails.
///
/// Top-level so it can run on a background isolate.
Uint8List? encodeJpegBytes(Uint8List bytes) {
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    // Some decoders throw instead of returning null on invalid input.
    return null;
  }
  if (decoded == null) return null;
  return img.encodeJpg(decoded, quality: 80);
}
