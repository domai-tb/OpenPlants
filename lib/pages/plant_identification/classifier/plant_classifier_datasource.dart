import 'dart:async';
import 'dart:typed_data';

import 'package:openplants/core/settings.dart';

import 'package:openplants/pages/plant_identification/classifier/classification_result.dart';
import 'package:openplants/pages/plant_identification/classifier/image_preprocessor.dart';
import 'package:openplants/pages/plant_identification/classifier/labels_loader.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_classifier.dart';
import 'package:openplants/pages/plant_identification/classifier/softmax_postprocessor.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_store.dart';

/// Orchestrates the full classification pipeline: preprocess → infer → postprocess.
class PlantClassifierDatasource {
  PlantClassifierDatasource({
    required PlantModelStore store,
    required SettingsController settings,
    PlantClassifier? classifier,
    ImagePreprocessor? preprocessor,
    LabelsLoader? labelsLoader,
  }) : _preprocessor = preprocessor ?? ImagePreprocessor() {
    final packageLabels = labelsLoader ?? classifier?.labelsLoader ?? LabelsLoader(store: store);
    _classifier = classifier ?? PlantClassifier(store: store, settings: settings, labelsLoader: packageLabels);
    _postprocessor = SoftmaxPostprocessor(labelsLoader: packageLabels);
  }

  late final PlantClassifier _classifier;
  final ImagePreprocessor _preprocessor;
  late final SoftmaxPostprocessor _postprocessor;

  /// Classifies a plant image from raw bytes.
  Future<ClassificationResult> classifyImage(Uint8List imageBytes) async {
    final tensor = await _preprocessor.preprocess(imageBytes);
    return _classifier.runInferenceAndPostprocess(
      inputName: 'pixel_values',
      inputData: tensor,
      inputShape: [1, 3, 224, 224],
      postprocess: (logits) => _postprocessor.postprocess(logits: logits),
    );
  }

  /// Releases the ONNX session.
  void dispose() {
    unawaited(_classifier.dispose());
  }
}
