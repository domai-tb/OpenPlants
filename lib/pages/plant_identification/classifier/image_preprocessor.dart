import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Preprocesses raw image bytes into an NCHW float32 tensor for the ONNX model.
///
/// Contract (from preprocessor_config.json):
/// - Resize to 224×224
/// - Rescale by 1/255
/// - Normalize: (x - 0.5) / 0.5
/// - Layout: NCHW [1, 3, 224, 224]
class ImagePreprocessor {
  static const int _size = 224;

  /// Converts raw image bytes into a [Float32List] shaped [1, 3, 224, 224].
  ///
  /// Runs on a background isolate so decoding and resizing do not block the UI.
  Future<Float32List> preprocess(Uint8List imageBytes) {
    return Isolate.run(() => preprocessImageBytes(imageBytes));
  }
}

/// Decodes and converts [imageBytes] into the model input tensor.
///
/// Top-level so it can be sent to a background isolate.
Float32List preprocessImageBytes(Uint8List imageBytes) {
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(imageBytes);
  } catch (_) {
    // Some decoders throw instead of returning null on invalid input.
    throw Exception('Failed to decode image');
  }
  if (decoded == null) {
    throw Exception('Failed to decode image');
  }

  // Apply EXIF orientation correction
  final oriented = img.bakeOrientation(decoded);

  // Resize to 224×224
  final resized = img.copyResize(
    oriented,
    width: ImagePreprocessor._size,
    height: ImagePreprocessor._size,
    interpolation: img.Interpolation.linear,
  );

  // Build NCHW float32 tensor: [1, 3, 224, 224]
  const size = ImagePreprocessor._size;
  final tensor = Float32List(1 * 3 * size * size);
  var offset = 0;

  for (var c = 0; c < 3; c++) {
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final pixel = resized.getPixel(x, y);

        // Extract channel value (0-255) then rescale and normalize
        final raw = switch (c) {
          0 => pixel.r,
          1 => pixel.g,
          _ => pixel.b,
        };

        // Rescale ×(1/255) then normalize (x - 0.5) / 0.5
        final value = (raw / 255.0 - 0.5) / 0.5;
        tensor[offset++] = value;
      }
    }
  }

  return tensor;
}
