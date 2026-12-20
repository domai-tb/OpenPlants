import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_store.dart';

void main() {
  late Directory supportDirectory;

  setUp(() async {
    supportDirectory = await Directory.systemTemp.createTemp('plant_model_store_test_');
  });

  tearDown(() async {
    if (supportDirectory.existsSync()) {
      await supportDirectory.delete(recursive: true);
    }
  });

  test('reports no installation when no active pointer exists', () async {
    final store = PlantModelStore(supportDirectory: supportDirectory);

    expect(await store.activeInstallation(), isNull);
  });

  test('does not activate an unverifiable legacy cache', () async {
    final legacyCache = Directory('${supportDirectory.path}/legacy-cache');
    await legacyCache.create(recursive: true);
    for (final name in ['model.onnx', 'model.onnx.data', 'labels.json', 'onnx_export_info.json']) {
      await File('${legacyCache.path}/$name').writeAsString('unverified');
    }
    final store = PlantModelStore(supportDirectory: supportDirectory);

    await store.recover();

    expect(await store.activeInstallation(), isNull);
    expect(File('${legacyCache.path}/model.onnx').existsSync(), isTrue);
  });

  test('reports the active fingerprint only when its package directory exists', () async {
    final store = PlantModelStore(supportDirectory: supportDirectory);
    final installed = await store.importFiles(_modelFiles(1), validate: (_) async {});

    final reopenedStore = PlantModelStore(supportDirectory: supportDirectory);
    final installation = await reopenedStore.activeInstallation();

    expect(installation?.fingerprint, installed.fingerprint);
    expect(installation?.directory.path, installed.directory.path);
  });

  test('recovers from a malformed active pointer without blocking startup', () async {
    await Directory('${supportDirectory.path}/plant-identification-model').create(recursive: true);
    await File('${supportDirectory.path}/plant-identification-model/active.txt').writeAsString('../outside');
    final store = PlantModelStore(supportDirectory: supportDirectory);

    await store.recover();

    expect(await store.activeInstallation(), isNull);
    expect(await File('${supportDirectory.path}/plant-identification-model/active.txt').readAsString(), 'none');
  });

  test('storage recovery failure does not block application startup', () async {
    final invalidSupportDirectory = File('${supportDirectory.path}/support-file');
    await invalidSupportDirectory.writeAsString('not a directory');
    final store = PlantModelStore(supportDirectory: Directory(invalidSupportDirectory.path));

    await expectLater(store.recover(), completes);
  });

  test('recovers from a non-UTF8 active pointer as no model', () async {
    final modelDirectory = Directory('${supportDirectory.path}/plant-identification-model');
    await modelDirectory.create(recursive: true);
    await File('${modelDirectory.path}/active.txt').writeAsBytes([0xff]);
    final store = PlantModelStore(supportDirectory: supportDirectory);

    await store.recover();

    expect(await store.activeInstallation(), isNull);
    expect(await File('${modelDirectory.path}/active.txt').readAsString(), 'none');
  });

  test('streams required files into staging under canonical names', () async {
    final store = PlantModelStore(supportDirectory: supportDirectory);
    final staged = await store.stageFiles([
      PlantModelFile(name: 'model.onnx', size: 2, openRead: () => Stream.value([1, 2])),
      PlantModelFile(name: 'model.onnx.data', size: 1, openRead: () => Stream.value([3])),
      PlantModelFile(name: 'labels.json', size: 1, openRead: () => Stream.value([4])),
      PlantModelFile(name: 'onnx_export_info.json', size: 1, openRead: () => Stream.value([5])),
    ]);

    expect(staged.fingerprint, hasLength(64));
    expect(await File('${staged.directory.path}/model.onnx').readAsBytes(), [1, 2]);
    expect(await File('${staged.directory.path}/model.onnx.data').readAsBytes(), [3]);
    expect(await File('${staged.directory.path}/labels.json').readAsBytes(), [4]);
    expect(await File('${staged.directory.path}/onnx_export_info.json').readAsBytes(), [5]);
  });

  test('fingerprints repeat identically and change when any file changes', () async {
    final store = PlantModelStore(supportDirectory: supportDirectory);
    final original = await store.stageFiles(_modelFiles(1));
    final repeated = await store.stageFiles(_modelFiles(1));

    expect(repeated.fingerprint, original.fingerprint);
    for (final name in PlantModelStore.requiredFiles) {
      final changed = _modelFiles(1)
          .map(
            (file) =>
                file.name == name ? PlantModelFile(name: name, size: 1, openRead: () => Stream.value([99])) : file,
          )
          .toList();
      expect((await store.stageFiles(changed)).fingerprint, isNot(original.fingerprint), reason: name);
    }
  });

  test('rejects a package larger than 1 GiB before reading files', () async {
    final store = PlantModelStore(supportDirectory: supportDirectory);
    final files = [
      PlantModelFile(name: 'model.onnx', size: PlantModelStore.maxPackageBytes + 1, openRead: () => Stream.value([1])),
      PlantModelFile(name: 'model.onnx.data', size: 1, openRead: () => Stream.value([1])),
      PlantModelFile(name: 'labels.json', size: 1, openRead: () => Stream.value([1])),
      PlantModelFile(name: 'onnx_export_info.json', size: 1, openRead: () => Stream.value([1])),
    ];

    await expectLater(store.stageFiles(files), throwsFormatException);
    expect(await supportDirectory.list().toList(), isEmpty);
  });

  test('rejects incomplete, duplicate, and unexpected selections before staging', () async {
    final store = PlantModelStore(supportDirectory: supportDirectory);
    final file = PlantModelFile(name: 'model.onnx', size: 1, openRead: () => Stream.value([1]));

    await expectLater(store.stageFiles([file]), throwsFormatException);
    await expectLater(store.stageFiles([file, file]), throwsFormatException);
    await expectLater(
      store.stageFiles([
        file,
        PlantModelFile(name: 'model.onnx.data', size: 1, openRead: () => Stream.value([1])),
        PlantModelFile(name: 'labels.json', size: 1, openRead: () => Stream.value([1])),
        PlantModelFile(name: 'unexpected.txt', size: 1, openRead: () => Stream.value([1])),
      ]),
      throwsFormatException,
    );
  });

  test('rejects an active package whose contents no longer match its fingerprint', () async {
    final store = PlantModelStore(supportDirectory: supportDirectory);
    final active = await store.importFiles(_modelFiles(1), validate: (_) async {});
    await File('${active.directory.path}/labels.json').writeAsBytes([99]);

    final reopenedStore = PlantModelStore(supportDirectory: supportDirectory);
    expect(await reopenedStore.activeInstallation(), isNull);
    expect(
      (await File('${supportDirectory.path}/plant-identification-model/active.txt').readAsString()).trim(),
      'none',
    );
  });

  test('validates a staged replacement before changing the active installation', () async {
    final store = PlantModelStore(supportDirectory: supportDirectory);
    final old = await store.importFiles(_modelFiles(1), validate: (_) async {});

    await expectLater(
      store.importFiles(_modelFiles(10), validate: (_) async => throw const FormatException('invalid model')),
      throwsFormatException,
    );

    expect((await store.activeInstallation())?.fingerprint, old.fingerprint);
    expect(await File('${old.directory.path}/model.onnx').readAsBytes(), [1]);
  });

  test('atomically replaces and removes only the model installation', () async {
    final store = PlantModelStore(supportDirectory: supportDirectory);
    final old = await store.importFiles(_modelFiles(1), validate: (_) async {});
    final userData = File('${supportDirectory.path}/plants.json');
    await userData.writeAsString('keep');

    final replacement = await store.importFiles(
      _modelFiles(10),
      validate: (_) async {
        expect((await store.activeInstallation())?.fingerprint, old.fingerprint);
        expect(old.directory.existsSync(), isTrue);
      },
    );

    expect((await store.activeInstallation())?.fingerprint, replacement.fingerprint);
    expect(old.directory.existsSync(), isFalse);

    await store.remove();

    expect(await store.activeInstallation(), isNull);
    expect(await userData.readAsString(), 'keep');
  });

  test('recovers the committed pointer and discards uncommitted package state', () async {
    final store = PlantModelStore(supportDirectory: supportDirectory);
    final active = await store.importFiles(_modelFiles(1), validate: (_) async {});
    final staging = Directory('${supportDirectory.path}/plant-identification-model/staging');
    final orphan = Directory('${supportDirectory.path}/plant-identification-model/packages/uncommitted');
    await Directory('${staging.path}/partial').create(recursive: true);
    await orphan.create(recursive: true);

    await store.recover();

    expect((await store.activeInstallation())?.fingerprint, active.fingerprint);
    expect(Directory('${staging.path}/partial').existsSync(), isFalse);
    expect(orphan.existsSync(), isFalse);
  });

  test('preserves active model when pointer commit fails', () async {
    final store = PlantModelStore(supportDirectory: supportDirectory);
    final active = await store.importFiles(_modelFiles(1), validate: (_) async {});
    final nextPointer = Directory('${supportDirectory.path}/plant-identification-model/active.txt.next');
    await nextPointer.create();

    await expectLater(store.importFiles(_modelFiles(10), validate: (_) async {}), throwsA(isA<FileSystemException>()));

    await nextPointer.delete();
    expect((await store.activeInstallation())?.fingerprint, active.fingerprint);

    await nextPointer.create();
    await expectLater(store.remove(), throwsA(isA<FileSystemException>()));
    await nextPointer.delete();
    expect((await store.activeInstallation())?.fingerprint, active.fingerprint);

    await store.recover();
    expect((await store.activeInstallation())?.fingerprint, active.fingerprint);
  });

  test('preserves the active package when a downloaded replacement fails validation', () async {
    final store = PlantModelStore(supportDirectory: supportDirectory);
    final active = await store.importFiles(_modelFiles(1), validate: (_) async {});

    await expectLater(
      store.downloadAndInstall(
        download: (directory) async {
          for (final file in _modelFiles(10)) {
            await File('${directory.path}/${file.name}')
                .writeAsBytes(await file.openRead().expand((chunk) => chunk).toList());
          }
        },
        validate: (_) async => throw const FormatException('invalid model'),
      ),
      throwsFormatException,
    );

    expect((await store.activeInstallation())?.fingerprint, active.fingerprint);
    expect(active.directory.existsSync(), isTrue);
    expect(await Directory('${supportDirectory.path}/plant-identification-model/staging').list().toList(), isEmpty);
  });

  // Regression: downloaded-package indexing must derive stable fingerprints from file contents.
  test('fingerprints identical downloaded packages identically', () async {
    final store = PlantModelStore(supportDirectory: supportDirectory);
    Future<void> downloadSamePackage(Directory directory) async {
      for (final file in _modelFiles(1)) {
        final bytes = await file.openRead().expand((chunk) => chunk).toList();
        await File('${directory.path}/${file.name}').writeAsBytes(bytes);
      }
    }

    final first = await store.downloadAndInstall(download: downloadSamePackage, validate: (_) async {});
    final second = await store.downloadAndInstall(download: downloadSamePackage, validate: (_) async {});

    expect(second.fingerprint, first.fingerprint);
  });

  test('cancellation during validation discards staging and preserves active installation', () async {
    final store = PlantModelStore(supportDirectory: supportDirectory);
    final active = await store.importFiles(_modelFiles(1), validate: (_) async {});
    var cancelled = false;

    await expectLater(
      store.downloadAndInstall(
        download: (directory) async {
          for (final file in _modelFiles(10)) {
            final bytes = await file.openRead().expand((chunk) => chunk).toList();
            await File('${directory.path}/${file.name}').writeAsBytes(bytes);
          }
        },
        validate: (_) async {
          cancelled = true;
        },
        checkCancelled: () {
          if (cancelled) throw StateError('download cancelled');
        },
      ),
      throwsStateError,
    );

    expect((await store.activeInstallation())?.fingerprint, active.fingerprint);
    expect(active.directory.existsSync(), isTrue);
    expect(await Directory('${supportDirectory.path}/plant-identification-model/staging').list().toList(), isEmpty);
  });

  test('cancellation before pointer commit preserves the active installation', () async {
    final store = PlantModelStore(supportDirectory: supportDirectory);
    final active = await store.importFiles(_modelFiles(1), validate: (_) async {});
    var cancellationChecks = 0;

    await expectLater(
      store.downloadAndInstall(
        download: (directory) async {
          for (final file in _modelFiles(10)) {
            await File('${directory.path}/${file.name}')
                .writeAsBytes(await file.openRead().expand((chunk) => chunk).toList());
          }
        },
        validate: (_) async {},
        checkCancelled: () {
          cancellationChecks++;
          if (cancellationChecks == 4) throw StateError('download cancelled');
        },
      ),
      throwsStateError,
    );

    expect((await store.activeInstallation())?.fingerprint, active.fingerprint);
    expect(active.directory.existsSync(), isTrue);
    expect(await Directory('${supportDirectory.path}/plant-identification-model/packages').list().length, 1);
  });

  test('removes partial staging when a selected document cannot be read', () async {
    final store = PlantModelStore(supportDirectory: supportDirectory);
    final files = [
      PlantModelFile(
        name: 'model.onnx',
        size: 1,
        openRead: () => Stream.error(const FileSystemException('unreadable')),
      ),
      PlantModelFile(name: 'model.onnx.data', size: 1, openRead: () => Stream.value([1])),
      PlantModelFile(name: 'labels.json', size: 1, openRead: () => Stream.value([1])),
      PlantModelFile(name: 'onnx_export_info.json', size: 1, openRead: () => Stream.value([1])),
    ];

    await expectLater(store.stageFiles(files), throwsA(isA<FileSystemException>()));

    final stagingDirectory = Directory('${supportDirectory.path}/plant-identification-model/staging');
    expect(await stagingDirectory.list().toList(), isEmpty);
  });
}

List<PlantModelFile> _modelFiles(int marker) => [
  PlantModelFile(name: 'model.onnx', size: 1, openRead: () => Stream.value([marker])),
  PlantModelFile(name: 'model.onnx.data', size: 1, openRead: () => Stream.value([marker + 1])),
  PlantModelFile(name: 'labels.json', size: 1, openRead: () => Stream.value([marker + 2])),
  PlantModelFile(name: 'onnx_export_info.json', size: 1, openRead: () => Stream.value([marker + 3])),
];
