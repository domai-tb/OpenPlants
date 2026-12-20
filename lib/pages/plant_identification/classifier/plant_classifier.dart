import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:openplants/core/settings.dart';
import 'package:openplants/pages/plant_identification/classifier/labels_loader.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_session_gate.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_store.dart';

/// Manages the ONNX Runtime session for plant classification.
///
/// Loads a user-installed model package and reuses its ONNX Runtime session.
class PlantClassifier {
  PlantClassifier({
    required PlantModelStore store,
    required SettingsController settings,
    LabelsLoader? labelsLoader,
    PlantClassifierSessionFactory? sessionFactory,
  }) : _store = store,
       // ignore: prefer_initializing_formals
       _settings = settings,
       _labelsLoader = labelsLoader ?? LabelsLoader(store: store),
       _sessionFactory = sessionFactory ?? _createSession {
    _settings.addAsyncListener(_onSettingsChanged);
  }

  final PlantModelStore _store;
  final SettingsController _settings;
  final LabelsLoader _labelsLoader;
  final PlantClassifierSessionFactory _sessionFactory;
  final PlantModelSessionGate _sessionGate = PlantModelSessionGate();
  OrtSession? _session;
  String? _sessionFingerprint;
  Future<OrtSession>? _sessionCreation;

  LabelsLoader get labelsLoader => _labelsLoader;

  Future<OrtSession> get session => _sessionGate.inference(_ensureSession);

  Future<OrtSession> _ensureSession() async {
    if (!_settings.settings.plantIdentificationEnabled) {
      throw StateError('Plant identification is disabled');
    }

    final pending = _sessionCreation;
    if (pending != null) return pending;

    final creation = _loadSession();
    _sessionCreation = creation;
    try {
      return await creation;
    } finally {
      if (identical(_sessionCreation, creation)) _sessionCreation = null;
    }
  }

  Future<OrtSession> _loadSession() async {
    final installation = await _store.activeInstallation();
    if (installation == null) throw StateError('No plant identification model is installed');
    if (_session != null && _sessionFingerprint == installation.fingerprint) return _session!;

    await _closeSession();
    final session = await _sessionFactory('${installation.directory.path}/model.onnx');
    _session = session;
    _sessionFingerprint = installation.fingerprint;
    return session;
  }

  Future<List<double>> runInference({
    required String inputName,
    required List<double> inputData,
    required List<int> inputShape,
  }) {
    return _sessionGate.inference(() => _runInference(inputName, inputData, inputShape));
  }

  Future<T> runInferenceAndPostprocess<T>({
    required String inputName,
    required List<double> inputData,
    required List<int> inputShape,
    required Future<T> Function(List<double> logits) postprocess,
  }) {
    return _sessionGate.inference(() async {
      final logits = await _runInference(inputName, inputData, inputShape);
      return postprocess(logits);
    });
  }

  Future<List<double>> _runInference(String inputName, List<double> inputData, List<int> inputShape) async {
    final sess = await _ensureSession();
    final inputTensor = await OrtValue.fromList(inputData, inputShape);
    Map<String, OrtValue>? outputs;

    try {
      outputs = await sess.run({inputName: inputTensor});
      if (outputs.isEmpty) throw Exception('Model returned empty output');

      final output = outputs.values.first;
      final flat = await output.asFlattenedList();
      return flat.map((value) => (value as num).toDouble()).toList();
    } finally {
      final tensors = [inputTensor, ...?outputs?.values];
      await Future.wait(tensors.map((tensor) => tensor.dispose()));
    }
  }

  Future<T> changeModel<T>(Future<T> Function() change) {
    return _sessionGate.change(
      closeSession: _closeSession,
      changeModel: () async {
        _labelsLoader.invalidate();
        return change();
      },
    );
  }

  Future<void> _onSettingsChanged(Settings previous, Settings next) async {
    if (!previous.plantIdentificationEnabled || next.plantIdentificationEnabled) return;
    await _sessionGate.change(closeSession: _closeSession, changeModel: () async => _labelsLoader.invalidate());
  }

  Future<void> _closeSession() async {
    final session = _session;
    _session = null;
    _sessionFingerprint = null;
    try {
      await session?.close();
    } finally {
      _labelsLoader.invalidate();
    }
  }

  Future<void> dispose() async {
    _settings.removeAsyncListener(_onSettingsChanged);
    await _sessionGate.change(closeSession: _closeSession, changeModel: () async => _labelsLoader.invalidate());
  }
}

typedef PlantClassifierSessionFactory = Future<OrtSession> Function(String modelPath);

Future<OrtSession> _createSession(String modelPath) => OnnxRuntime().createSession(modelPath);
