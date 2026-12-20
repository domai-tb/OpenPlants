// Keep public named arguments and private dependency fields unchanged.
// ignore_for_file: prefer_initializing_formals
import 'dart:io';

import 'package:openplants/pages/plant_identification/classifier/plant_classifier.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_downloader.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_store.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_validator.dart';

/// Loads metadata for the active user-installed model package.
class ModelInfoDatasource {
  ModelInfoDatasource({
    required PlantModelStore store,
    required PlantClassifier classifier,
    PlantModelDownloader? downloader,
    PlantModelValidator? validator,
  }) : _store = store,
       _classifier = classifier,
       _downloader = downloader ?? PlantModelDownloader(),
       _validator = validator ?? PlantModelValidator();

  static const repositoryUrl = 'https://huggingface.co/domai-tb/OpenPlants-Identification-ViT-Base-Patch16-224-ONNX';
  static const _modelName = 'OpenPlants Identification ViT Base Patch16 224 ONNX';
  static const _license = 'apache-2.0';

  final PlantModelStore _store;
  final PlantClassifier _classifier;
  final PlantModelDownloader _downloader;
  final PlantModelValidator _validator;

  Future<Map<String, dynamic>> loadModelMeta() async {
    final installation = await _store.activeInstallation();
    if (installation == null) {
      return {
        'name': _modelName,
        'version': 'Not installed',
        'license': _license,
        'inputSize': '224x224',
        'labelCount': 14829,
        'confidenceDescription': 'Raw logits; OpenPlants applies softmax to display confidence.',
        'url': repositoryUrl,
        'isInstalled': false,
        'sourceRevision': null,
        'fingerprint': null,
      };
    }

    final metadata = (await PlantModelValidator.readJsonFile(
      File('${installation.directory.path}/onnx_export_info.json'),
      maxBytes: PlantModelValidator.maxMetadataBytes,
    )) as Map<String, dynamic>;
    final revisionValue = metadata['source_revision'];
    final sourceRevision = revisionValue is String && revisionValue.trim().isNotEmpty ? revisionValue : null;
    final semantics = metadata['output_semantics'];

    return {
      'name': _modelName,
      'version': sourceRevision ?? installation.fingerprint,
      'license': _license,
      'inputSize': _formatInputSize(metadata['input_shape']),
      'labelCount': _extractLabelCount(metadata['output_shape']),
      'confidenceDescription': semantics is String && semantics.contains('raw logits')
          ? 'Raw logits; OpenPlants applies softmax to display confidence.'
          : semantics as String? ?? '',
      'url': repositoryUrl,
      'isInstalled': true,
      'sourceRevision': sourceRevision,
      'fingerprint': installation.fingerprint,
    };
  }

  Future<PlantModelInstallation> downloadModel({
    required PlantModelDownloadCancellation cancellation,
    required void Function(PlantModelDownloadProgress) onProgress,
  }) {
    return _classifier.changeModel(
      () => _store.downloadAndInstall(
        download: (directory) => _downloader.downloadTo(directory, cancellation: cancellation, onProgress: onProgress),
        validate: _validator.validate,
        checkCancelled: cancellation.throwIfCancelled,
      ),
    );
  }

  Future<void> removeModel() => _classifier.changeModel(_store.remove);

  String _formatInputSize(dynamic shape) {
    if (shape is List && shape.length >= 4) return '${shape[2]}x${shape[3]}';
    return 'unknown';
  }

  int _extractLabelCount(dynamic shape) {
    if (shape is List && shape.length >= 2 && shape[1] is int) return shape[1] as int;
    return 0;
  }
}
