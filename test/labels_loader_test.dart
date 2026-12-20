import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:openplants/pages/plant_identification/classifier/labels_loader.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_store.dart';

void main() {
  late Directory supportDirectory;
  late PlantModelStore store;

  setUp(() async {
    supportDirectory = await Directory.systemTemp.createTemp('labels_loader_test_');
    store = PlantModelStore(supportDirectory: supportDirectory);
  });

  tearDown(() async {
    if (supportDirectory.existsSync()) {
      await supportDirectory.delete(recursive: true);
    }
  });

  test('loads and refreshes labels from the active model package', () async {
    await _installLabels(store, '{"0":"First"}', 1);
    final loader = LabelsLoader(store: store);

    expect(await loader.load(), {0: 'First'});

    await _installLabels(store, '{"0":"Second"}', 10);
    loader.invalidate();

    expect(await loader.load(), {0: 'Second'});
  });

  test('rejects oversized labels from an existing installation', () async {
    final oversizedLabels = '{"0":"First"}${' ' * (2 * 1024 * 1024)}';
    await _installLabels(store, oversizedLabels, 1);
    final loader = LabelsLoader(store: store);

    await expectLater(
      loader.load(),
      throwsA(isA<FormatException>().having((error) => error.message, 'message', contains('labels.json'))),
    );
  });

  test('does not load labels when no model is installed', () async {
    final loader = LabelsLoader(store: store);

    await expectLater(loader.load(), throwsStateError);
  });
}

Future<void> _installLabels(PlantModelStore store, String labels, int marker) async {
  await store.importFiles([
    _file('model.onnx', [marker]),
    _file('model.onnx.data', [marker + 1]),
    _file('labels.json', utf8.encode(labels)),
    _file('onnx_export_info.json', [marker + 3]),
  ], validate: (_) async {});
}

PlantModelFile _file(String name, List<int> bytes) {
  return PlantModelFile(name: name, size: bytes.length, openRead: () => Stream.value(bytes));
}
