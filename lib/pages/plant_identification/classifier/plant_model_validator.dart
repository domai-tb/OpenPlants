import 'dart:convert';
import 'dart:io';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

class PlantModelMetadata {
  const PlantModelMetadata({
    required this.sourceModel,
    required this.sourceRevision,
    required this.inputShape,
    required this.labelCount,
    required this.outputSemantics,
  });

  final String sourceModel;
  final String? sourceRevision;
  final List<int> inputShape;
  final int labelCount;
  final String outputSemantics;
}

class PlantModelValidationResult {
  const PlantModelValidationResult({required this.metadata, required this.labels});

  final PlantModelMetadata metadata;
  final Map<int, String> labels;
}

class PlantModelOnnxContract {
  const PlantModelOnnxContract({required this.inputs, required this.outputs});

  final List<Map<String, dynamic>> inputs;
  final List<Map<String, dynamic>> outputs;
}

typedef PlantModelOnnxInspector = Future<PlantModelOnnxContract> Function(String modelPath);

class PlantModelValidator {
  PlantModelValidator({PlantModelOnnxInspector? onnxInspector}) : _onnxInspector = onnxInspector ?? _inspectOnnx;

  static const int maxMetadataBytes = 64 * 1024;
  static const int maxLabelsBytes = 2 * 1024 * 1024;

  static Future<dynamic> readJsonFile(File file, {required int maxBytes}) async {
    if (file.lengthSync() > maxBytes) {
      throw FormatException('Model file exceeds supported size: ${file.uri.pathSegments.last}');
    }
    return jsonDecode(await file.readAsString());
  }

  static const inputShape = [1, 3, 224, 224];
  static const outputShape = [1, 14829];
  static const labelCount = 14829;

  final PlantModelOnnxInspector _onnxInspector;

  Future<PlantModelValidationResult> validate(Directory directory) async {
    for (final name in ['model.onnx', 'model.onnx.data', 'labels.json', 'onnx_export_info.json']) {
      final file = File('${directory.path}/$name');
      if (!file.existsSync() || file.lengthSync() == 0) {
        throw FormatException('Missing or empty model file: $name');
      }
    }

    final metadataFile = File('${directory.path}/onnx_export_info.json');
    final labelsFile = File('${directory.path}/labels.json');
    final metadata = _validateMetadata(await readJsonFile(metadataFile, maxBytes: maxMetadataBytes));
    final labels = _validateLabels(await readJsonFile(labelsFile, maxBytes: maxLabelsBytes));
    validateOnnxContract(await _onnxInspector('${directory.path}/model.onnx'));

    return PlantModelValidationResult(metadata: metadata, labels: labels);
  }

  static PlantModelMetadata _validateMetadata(dynamic value) {
    if (value is! Map<String, dynamic>) throw const FormatException('Invalid model metadata');

    void requireValue(String key, Object expected) {
      if (value[key] != expected) throw FormatException('Unsupported model metadata: $key');
    }

    requireValue('onnx_file', 'model.onnx');
    requireValue('input_name', 'pixel_values');
    requireValue('input_dtype', 'float32');
    requireValue('output_name', 'logits');
    if (!_matchesShape(value['input_shape'], inputShape)) {
      throw const FormatException('Unsupported model input shape');
    }
    if (!_matchesShape(value['output_shape'], outputShape)) {
      throw const FormatException('Unsupported model output shape');
    }
    if (value.containsKey('output_dtype') && value['output_dtype'] != 'float32') {
      throw const FormatException('Unsupported model output dtype');
    }
    const supportedSemantics = {
      'raw logits; apply softmax if probabilities are needed',
      'raw logits; apply softmax in app code if probabilities are needed',
    };
    final outputSemantics = value['output_semantics'];
    if (outputSemantics is! String || !supportedSemantics.contains(outputSemantics)) {
      throw const FormatException('Unsupported model output semantics');
    }

    final sourceModel = value['source_model'];
    final sourceRevision = value['source_revision'];
    if (sourceModel is! String || sourceModel.trim().isEmpty) {
      throw const FormatException('Missing model source');
    }
    if (sourceRevision != null && sourceRevision is! String) {
      throw const FormatException('Invalid model source revision');
    }

    return PlantModelMetadata(
      sourceModel: sourceModel,
      sourceRevision: sourceRevision is String && sourceRevision.trim().isNotEmpty ? sourceRevision : null,
      inputShape: inputShape,
      labelCount: labelCount,
      outputSemantics: outputSemantics,
    );
  }

  static Map<int, String> _validateLabels(dynamic value) {
    if (value is! Map<String, dynamic> || value.length != labelCount) {
      throw const FormatException('Expected exactly 14829 species labels');
    }
    final labels = <int, String>{};
    for (var index = 0; index < labelCount; index++) {
      final label = value['$index'];
      if (label is! String || label.trim().isEmpty) {
        throw FormatException('Invalid species label at index $index');
      }
      labels[index] = label;
    }
    return labels;
  }

  static void validateOnnxContract(PlantModelOnnxContract contract) {
    if (!_matchesTensor(contract.inputs, 'pixel_values', inputShape) ||
        !_matchesTensor(contract.outputs, 'logits', outputShape)) {
      throw const FormatException('ONNX graph does not match the supported tensor contract');
    }
  }

  static bool _matchesTensor(List<Map<String, dynamic>> tensors, String name, List<int> shape) {
    if (tensors.length != 1) return false;
    final tensor = tensors.single;
    return tensor['name'] == name && tensor['type'] == 'float32' && _matchesShape(tensor['shape'], shape);
  }

  static bool _matchesShape(dynamic actual, List<int> expected) {
    return actual is List &&
        actual.length == expected.length &&
        List.generate(expected.length, (index) => actual[index]).every((dimension) => dimension is int) &&
        List.generate(
          expected.length,
          (index) => actual[index],
        ).asMap().entries.every((entry) => entry.value == expected[entry.key]);
  }
}

Future<PlantModelOnnxContract> _inspectOnnx(String modelPath) async {
  final runtime = OnnxRuntime();
  OrtSession? session;
  try {
    session = await runtime.createSession(modelPath);
    return PlantModelOnnxContract(inputs: await session.getInputInfo(), outputs: await session.getOutputInfo());
  } finally {
    await session?.close();
  }
}
