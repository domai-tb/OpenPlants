import 'dart:async';
import 'dart:io';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openplants/core/settings.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_classifier.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory supportDirectory;
  late PlantModelStore store;
  late SettingsController settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await SettingsController.load();
    supportDirectory = await Directory.systemTemp.createTemp('plant_classifier_test_');
    store = PlantModelStore(supportDirectory: supportDirectory);
  });

  tearDown(() async {
    if (supportDirectory.existsSync()) {
      await supportDirectory.delete(recursive: true);
    }
  });

  test('blocks loading and inference until identification is enabled and a model is installed', () async {
    final classifier = PlantClassifier(store: store, settings: settings);

    await expectLater(classifier.session, throwsStateError);

    await settings.update(settings.settings.copyWith(plantIdentificationEnabled: true));

    await expectLater(classifier.session, throwsStateError);
  });

  test('awaits session closure when identification is disabled', () async {
    final sessions = <_FakeSession>[];
    final classifier = PlantClassifier(
      store: store,
      settings: settings,
      sessionFactory: (_) async {
        final session = _FakeSession();
        sessions.add(session);
        return session;
      },
    );
    await settings.update(settings.settings.copyWith(plantIdentificationEnabled: true));
    await store.importFiles(_modelFiles(1), validate: (_) async {});
    await classifier.session;

    await settings.update(settings.settings.copyWith(plantIdentificationEnabled: false));

    expect(sessions.single.closed, isTrue);
    await expectLater(classifier.session, throwsStateError);
    await classifier.dispose();
  });

  test('loads graph from active package and closes session before replacement', () async {
    final paths = <String>[];
    final sessions = <_FakeSession>[];
    final classifier = PlantClassifier(
      store: store,
      settings: settings,
      sessionFactory: (path) async {
        paths.add(path);
        final session = _FakeSession();
        sessions.add(session);
        return session;
      },
    );
    await settings.update(settings.settings.copyWith(plantIdentificationEnabled: true));
    final first = await store.importFiles(_modelFiles(1), validate: (_) async {});

    await classifier.session;
    await classifier.session;
    expect(paths, ['${first.directory.path}/model.onnx']);

    final second = await classifier.changeModel(() async {
      expect(sessions.single.closed, isTrue);
      return store.importFiles(_modelFiles(10), validate: (_) async {});
    });

    await classifier.session;
    expect(paths[1], '${second.directory.path}/model.onnx');
    await classifier.dispose();
    expect(sessions.last.closed, isTrue);
  });

  test('concurrent first requests create and close one session', () async {
    final creationGate = Completer<void>();
    final sessions = <_FakeSession>[];
    var factoryCalls = 0;
    final classifier = PlantClassifier(
      store: store,
      settings: settings,
      sessionFactory: (_) async {
        factoryCalls++;
        await creationGate.future;
        final session = _FakeSession();
        sessions.add(session);
        return session;
      },
    );
    await settings.update(settings.settings.copyWith(plantIdentificationEnabled: true));
    await store.importFiles(_modelFiles(1), validate: (_) async {});

    final first = classifier.session;
    final second = classifier.session;
    await pumpEventQueue();
    creationGate.complete();
    final resolved = await Future.wait([first, second]);

    expect(factoryCalls, 1);
    expect(sessions, hasLength(1));
    expect(resolved[0], same(resolved[1]));
    await classifier.dispose();
    expect(sessions.single.closed, isTrue);
  });
}

List<PlantModelFile> _modelFiles(int marker) => [
  PlantModelFile(name: 'model.onnx', size: 1, openRead: () => Stream.value([marker])),
  PlantModelFile(name: 'model.onnx.data', size: 1, openRead: () => Stream.value([marker + 1])),
  PlantModelFile(name: 'labels.json', size: 1, openRead: () => Stream.value([marker + 2])),
  PlantModelFile(name: 'onnx_export_info.json', size: 1, openRead: () => Stream.value([marker + 3])),
];

class _FakeSession implements OrtSession {
  bool closed = false;

  @override
  String get id => 'fake';

  @override
  List<String> get inputNames => const ['pixel_values'];

  @override
  List<String> get outputNames => const ['logits'];

  @override
  Future<void> close() async {
    closed = true;
  }

  @override
  Future<List<Map<String, dynamic>>> getInputInfo() async => const [];

  @override
  Future<OrtModelMetadata> getMetadata() async => throw UnimplementedError();

  @override
  Future<List<Map<String, dynamic>>> getOutputInfo() async => const [];

  @override
  Future<Map<String, OrtValue>> run(Map<String, OrtValue> inputs, {OrtRunOptions? options}) async => const {};
}
