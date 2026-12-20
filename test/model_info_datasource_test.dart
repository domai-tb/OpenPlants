import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:openplants/core/settings.dart';
import 'package:openplants/pages/model_info/model_info_datasource.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_classifier.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_downloader.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_store.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_validator.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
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
  final labels = jsonEncode({for (var index = 0; index < 14829; index++) '$index': 'Species $index'});

  late Directory supportDirectory;
  late PlantModelStore store;
  late SettingsController settings;
  late PlantClassifier classifier;
  late ModelInfoDatasource datasource;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await SettingsController.load();
    supportDirectory = await Directory.systemTemp.createTemp('model_info_test_');
    store = PlantModelStore(supportDirectory: supportDirectory);
    classifier = PlantClassifier(store: store, settings: settings);
    datasource = ModelInfoDatasource(
      store: store,
      classifier: classifier,
      validator: PlantModelValidator(onnxInspector: (_) async => contract),
    );
  });

  tearDown(() async {
    await classifier.dispose();
    if (supportDirectory.existsSync()) {
      await supportDirectory.delete(recursive: true);
    }
  });

  test('downloads the runtime package from one revision and leaves identification disabled', () async {
    const repository = 'domai-tb/OpenPlants-Identification-ViT-Base-Patch16-224-ONNX';
    const revision = '0123456789abcdef0123456789abcdef01234567';
    final files = {
      'model.onnx': [1],
      'model.onnx.data': [2],
      'labels.json': utf8.encode(labels),
      'onnx_export_info.json': utf8.encode(jsonEncode(metadata)),
    };
    final requestPaths = <String>[];
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      requestPaths.add(request.uri.path);
      if (request.uri.path == '/api/models/$repository/revision/main') {
        request.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'sha': revision}));
      } else {
        final fileName = request.uri.pathSegments.last;
        final contents = files[fileName];
        if (contents == null || !request.uri.path.contains('/resolve/$revision/')) {
          request.response.statusCode = HttpStatus.notFound;
        } else {
          request.response.add(contents);
        }
      }
      await request.response.close();
    });
    final downloadingDatasource = ModelInfoDatasource(
      store: store,
      classifier: classifier,
      validator: PlantModelValidator(onnxInspector: (_) async => contract),
      downloader: PlantModelDownloader(repositoryBaseUri: Uri.parse('http://127.0.0.1:${server.port}')),
    );
    final progress = <PlantModelDownloadProgress>[];

    try {
      final installed = await downloadingDatasource.downloadModel(
        cancellation: PlantModelDownloadCancellation(),
        onProgress: progress.add,
      );

      expect((await store.activeInstallation())?.fingerprint, installed.fingerprint);
      expect(settings.settings.plantIdentificationEnabled, isFalse);
      expect(requestPaths.first, '/api/models/$repository/revision/main');
      expect(
        requestPaths.skip(1),
        [
          'model.onnx',
          'model.onnx.data',
          'labels.json',
          'onnx_export_info.json',
        ].map((name) => '/$repository/resolve/$revision/$name'),
      );
      expect(progress, isNotEmpty);
      expect(progress.last.filesTotal, 4);
    } finally {
      await server.close(force: true);
    }
  });

  test('failed replacement preserves the active model and identification setting', () async {
    final active = await store.importFiles([
      _file('model.onnx', [1]),
      _file('model.onnx.data', [2]),
      _file('labels.json', utf8.encode(labels)),
      _file('onnx_export_info.json', utf8.encode(jsonEncode(metadata))),
    ], validate: (_) async {});
    await settings.update(settings.settings.copyWith(plantIdentificationEnabled: true));

    const repository = 'domai-tb/OpenPlants-Identification-ViT-Base-Patch16-224-ONNX';
    const revision = '0123456789abcdef0123456789abcdef01234567';
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      if (request.uri.path == '/api/models/$repository/revision/main') {
        request.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'sha': revision}));
      } else {
        request.response.statusCode = HttpStatus.serviceUnavailable;
      }
      await request.response.close();
    });
    final failingDatasource = ModelInfoDatasource(
      store: store,
      classifier: classifier,
      validator: PlantModelValidator(onnxInspector: (_) async => contract),
      downloader: PlantModelDownloader(repositoryBaseUri: Uri.parse('http://127.0.0.1:${server.port}')),
    );

    try {
      await expectLater(
        failingDatasource.downloadModel(cancellation: PlantModelDownloadCancellation(), onProgress: (_) {}),
        throwsA(isA<HttpException>()),
      );
      expect((await store.activeInstallation())?.fingerprint, active.fingerprint);
      expect(settings.settings.plantIdentificationEnabled, isTrue);
    } finally {
      await server.close(force: true);
    }
  });

  test('shows static model source and license when no model is installed', () async {
    final info = await datasource.loadModelMeta();

    expect(info['isInstalled'], isFalse);
    expect(info['license'], 'apache-2.0');
    expect(info['url'], ModelInfoDatasource.repositoryUrl);
  });

  test('rejects oversized metadata from an existing installation', () async {
    final oversizedMetadata = '${jsonEncode(metadata)}${' ' * (64 * 1024)}';
    await store.importFiles([
      _file('model.onnx', [1]),
      _file('model.onnx.data', [2]),
      _file('labels.json', utf8.encode(labels)),
      _file('onnx_export_info.json', utf8.encode(oversizedMetadata)),
    ], validate: (_) async {});

    await expectLater(
      datasource.loadModelMeta(),
      throwsA(isA<FormatException>().having((error) => error.message, 'message', contains('onnx_export_info.json'))),
    );
  });
}

PlantModelFile _file(String name, List<int> bytes) {
  return PlantModelFile(name: name, size: bytes.length, openRead: () => Stream.value(bytes));
}
