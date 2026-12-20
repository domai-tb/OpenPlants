import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_validator.dart';

void main() {
  const metadata = {
    'source_model': '.',
    'source_revision': null,
    'onnx_file': 'model.onnx',
    'input_name': 'pixel_values',
    'input_shape': [1, 3, 224, 224],
    'input_dtype': 'float32',
    'output_name': 'logits',
    'output_shape': [1, 14829],
    'output_semantics': 'raw logits; apply softmax if probabilities are needed',
  };
  final labels = jsonEncode({for (var i = 0; i < 14829; i++) '$i': 'Species $i'});
  const contract = PlantModelOnnxContract(
    inputs: [
      {
        'name': 'pixel_values',
        'shape': [1, 3, 224, 224],
        'type': 'float32',
      },
    ],
    outputs: [
      {
        'name': 'logits',
        'shape': [1, 14829],
        'type': 'float32',
      },
    ],
  );
  late Directory packageDirectory;

  setUp(() async {
    packageDirectory = await Directory.systemTemp.createTemp('plant_model_validator_test_');
    await File('${packageDirectory.path}/model.onnx').writeAsString('graph');
    await File('${packageDirectory.path}/model.onnx.data').writeAsString('weights');
    await File('${packageDirectory.path}/labels.json').writeAsString(labels);
    await File('${packageDirectory.path}/onnx_export_info.json').writeAsString(jsonEncode(metadata));
  });

  tearDown(() async {
    if (packageDirectory.existsSync()) {
      await packageDirectory.delete(recursive: true);
    }
  });

  test('accepts current repository metadata and contiguous labels', () async {
    final validator = PlantModelValidator(onnxInspector: (_) async => contract);

    final result = await validator.validate(packageDirectory);

    expect(result.metadata.sourceModel, '.');
    expect(result.metadata.sourceRevision, isNull);
    expect(result.labels.length, 14829);
  });

  test('rejects oversized metadata before decoding', () async {
    await File('${packageDirectory.path}/onnx_export_info.json')
        .writeAsString('${jsonEncode(metadata)}${' ' * (64 * 1024)}');
    final validator = PlantModelValidator(onnxInspector: (_) async => contract);

    await expectLater(
      validator.validate(packageDirectory),
      throwsA(isA<FormatException>().having((error) => error.message, 'message', contains('onnx_export_info.json'))),
    );
  });

  test('rejects oversized labels before decoding', () async {
    await File('${packageDirectory.path}/labels.json').writeAsString('$labels${' ' * (2 * 1024 * 1024)}');
    final validator = PlantModelValidator(onnxInspector: (_) async => contract);

    await expectLater(
      validator.validate(packageDirectory),
      throwsA(isA<FormatException>().having((error) => error.message, 'message', contains('labels.json'))),
    );
  });

  test('rejects incompatible export metadata', () async {
    final invalid = {
      ...metadata,
      'input_shape': [1, 3, 224, 225],
    };
    await File('${packageDirectory.path}/onnx_export_info.json').writeAsString(jsonEncode(invalid));
    final validator = PlantModelValidator(onnxInspector: (_) async => contract);

    await expectLater(validator.validate(packageDirectory), throwsFormatException);
  });

  test('rejects missing and empty species labels', () async {
    final missing = {for (var i = 0; i < 14828; i++) '$i': 'Species $i'};
    await File('${packageDirectory.path}/labels.json').writeAsString(jsonEncode(missing));
    final validator = PlantModelValidator(onnxInspector: (_) async => contract);
    await expectLater(validator.validate(packageDirectory), throwsFormatException);

    final empty = {for (var i = 0; i < 14829; i++) '$i': i == 7 ? '' : 'Species $i'};
    await File('${packageDirectory.path}/labels.json').writeAsString(jsonEncode(empty));
    await expectLater(validator.validate(packageDirectory), throwsFormatException);
  });

  test('rejects a corrupt ONNX graph when session creation fails', () async {
    final validator = PlantModelValidator(
      onnxInspector: (_) async => throw const FormatException('Corrupt ONNX graph'),
    );

    await expectLater(validator.validate(packageDirectory), throwsFormatException);
  });

  test('rejects an ONNX graph with the wrong actual tensor contract', () async {
    const invalidContract = PlantModelOnnxContract(
      inputs: [
        {
          'name': 'pixels',
          'shape': [1, 3, 224, 224],
          'type': 'float32',
        },
      ],
      outputs: [
        {
          'name': 'logits',
          'shape': [1, 14829],
          'type': 'float16',
        },
      ],
    );
    final validator = PlantModelValidator(onnxInspector: (_) async => invalidContract);

    await expectLater(validator.validate(packageDirectory), throwsFormatException);
  });
}
