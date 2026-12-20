import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:openplants/pages/light_assessment/camera_estimation_service.dart';
import 'package:openplants/pages/plant_identification/classifier/image_preprocessor.dart';
import 'package:openplants/pages/plant_photo_timeline/plant_photo_timeline_datasource.dart';

void main() {
  late Uint8List imageBytes;

  setUp(() {
    final source = img.Image(width: 40, height: 30);
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        source.setPixelRgb(x, y, (x * 6) % 256, (y * 8) % 256, ((x + y) * 3) % 256);
      }
    }
    imageBytes = Uint8List.fromList(img.encodePng(source));
  });

  group('background preprocessing', () {
    test('isolate tensor matches the same computation on the UI isolate', () async {
      final onIsolate = await ImagePreprocessor().preprocess(imageBytes);
      final inline = preprocessImageBytes(imageBytes);

      expect(onIsolate, inline);
      expect(onIsolate, hasLength(1 * 3 * 224 * 224));
    });

    test('decode failure reaches the caller with its message', () async {
      final garbage = Uint8List.fromList([1, 2, 3, 4]);

      await expectLater(
        ImagePreprocessor().preprocess(garbage),
        throwsA(
          isA<Exception>().having((error) => error.toString(), 'message', contains('Failed to decode image')),
        ),
      );
    });
  });

  group('background JPEG encoding', () {
    test('isolate bytes match the same encoding on the UI isolate', () async {
      final onIsolate = await Isolate.run(() => encodeJpegBytes(imageBytes));
      final decoded = img.decodeImage(imageBytes)!;
      final inline = img.encodeJpg(decoded, quality: 80);

      expect(onIsolate, inline);
    });

    test('undecodable bytes report null instead of throwing', () {
      expect(encodeJpegBytes(Uint8List.fromList([1, 2, 3, 4])), isNull);
    });
  });

  group('background brightness', () {
    test('isolate brightness matches the same computation on the UI isolate', () async {
      final onIsolate = await Isolate.run(() => imageBrightness(imageBytes));
      final inline = imageBrightness(imageBytes);

      expect(onIsolate, isNotNull);
      expect(onIsolate, inline);

      final decoded = img.decodeImage(imageBytes)!;
      final step = (decoded.width < decoded.height ? decoded.width : decoded.height) ~/ 100;
      final safeStep = step < 1 ? 1 : step;
      var total = 0.0;
      var count = 0;
      for (var y = 0; y < decoded.height; y += safeStep) {
        for (var x = 0; x < decoded.width; x += safeStep) {
          final pixel = decoded.getPixel(x, y);
          total += 0.299 * pixel.r + 0.587 * pixel.g + 0.114 * pixel.b;
          count++;
        }
      }
      expect(onIsolate, closeTo((total / count) / 255.0, 1e-9));
    });

    test('Y plane luminance honours row stride', () async {
      const width = 4;
      const height = 3;
      const rowStride = 6; // 2 padding bytes per row
      final yBytes = Uint8List(rowStride * height);
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          yBytes[y * rowStride + x] = 100;
        }
        // Padding must not be sampled.
        yBytes[y * rowStride + width] = 255;
        yBytes[y * rowStride + width + 1] = 255;
      }

      final onIsolate = await Isolate.run(() => yuvLuminance(yBytes, width, height, rowStride));

      expect(onIsolate, closeTo(100 / 255.0, 1e-9));
    });

    test('an undecodable photo reports the existing decode error', () async {
      final tempDir = await Directory.systemTemp.createTemp('brightness_test');
      addTearDown(() => tempDir.delete(recursive: true));
      final file = File('${tempDir.path}/not-an-image.jpg')..writeAsBytesSync([1, 2, 3, 4]);

      await expectLater(
        CameraEstimationService().estimateFromFile(file),
        throwsA(
          isA<CameraEstimationException>().having((error) => error.message, 'message', 'Failed to decode photo'),
        ),
      );
    });
  });
}
