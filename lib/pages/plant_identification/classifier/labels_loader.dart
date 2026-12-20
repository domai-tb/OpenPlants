import 'dart:io';

import 'package:openplants/pages/plant_identification/classifier/plant_model_store.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_validator.dart';

/// Loads and caches the species label mapping from `labels.json`.
class LabelsLoader {
  LabelsLoader({required PlantModelStore store})
    // ignore: prefer_initializing_formals
    : _store = store;

  final PlantModelStore _store;
  Map<int, String>? _labels;
  String? _fingerprint;

  /// Returns the label map (index → Latin species name) for the active package.
  Future<Map<int, String>> load() async {
    final installation = await _store.activeInstallation();
    if (installation == null) throw StateError('No plant identification model is installed');
    if (_labels != null && _fingerprint == installation.fingerprint) return _labels!;

    final raw = (await PlantModelValidator.readJsonFile(
      File('${installation.directory.path}/labels.json'),
      maxBytes: PlantModelValidator.maxLabelsBytes,
    )) as Map<String, dynamic>;
    _labels = raw.map((key, value) => MapEntry(int.parse(key), value as String));
    _fingerprint = installation.fingerprint;
    return _labels!;
  }

  /// Invalidates cached labels after a model operation.
  void invalidate() {
    _labels = null;
    _fingerprint = null;
  }

  /// Returns the species name for a given index, or 'Unknown' if not found.
  Future<String> labelFor(int index) async {
    final labels = await load();
    return labels[index] ?? 'Unknown species';
  }
}
