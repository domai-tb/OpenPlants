import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:crypto/crypto.dart';

class PlantModelFile {
  const PlantModelFile({required this.name, this.size, required this.openRead});

  final String name;
  final int? size;
  final Stream<List<int>> Function() openRead;
}

class StagedPlantModel {
  const StagedPlantModel({
    required this.directory,
    required this.fingerprint,
    required this.fileDigests,
    required this.totalBytes,
  });

  final Directory directory;
  final String fingerprint;
  final Map<String, String> fileDigests;
  final int totalBytes;
}

class PlantModelInstallation {
  const PlantModelInstallation({required this.directory, required this.fingerprint});

  final Directory directory;
  final String fingerprint;
}

class PlantModelStore {
  PlantModelStore({required Directory supportDirectory})
    : _rootDirectory = Directory('${supportDirectory.path}/plant-identification-model');

  static const requiredFiles = ['model.onnx', 'model.onnx.data', 'labels.json', 'onnx_export_info.json'];
  static const maxPackageBytes = 1 << 30;

  final Directory _rootDirectory;
  String? _verifiedFingerprint;

  Future<PlantModelInstallation?> activeInstallation() async {
    final pointer = File('${_rootDirectory.path}/active.txt');
    if (!pointer.existsSync()) {
      _verifiedFingerprint = null;
      return null;
    }

    final fingerprint = (await pointer.readAsString()).trim();
    if (fingerprint == 'none') {
      _verifiedFingerprint = null;
      return null;
    }
    if (!_isFingerprint(fingerprint)) throw const FormatException('Invalid active model pointer');

    final directory = Directory('${_rootDirectory.path}/packages/$fingerprint');
    if (!_isCompletePackage(directory)) {
      _verifiedFingerprint = null;
      return null;
    }

    if (_verifiedFingerprint != fingerprint) {
      final staged = await _indexDownloadedPackage(directory);
      if (staged.fingerprint != fingerprint) {
        await _writePointer('none');
        await _cleanupAfterCommit(null);
        _verifiedFingerprint = null;
        return null;
      }
      _verifiedFingerprint = fingerprint;
    }

    return PlantModelInstallation(directory: directory, fingerprint: fingerprint);
  }

  Future<void> recover() async {
    try {
      await _rootDirectory.create(recursive: true);
      final staging = Directory('${_rootDirectory.path}/staging');
      if (staging.existsSync()) {
        await for (final entity in staging.list(followLinks: false)) {
          await entity.delete(recursive: true);
        }
      }

      final nextPath = '${_rootDirectory.path}/active.txt.next';
      final nextType = FileSystemEntity.typeSync(nextPath, followLinks: false);
      if (nextType == FileSystemEntityType.file) await File(nextPath).delete();
      if (nextType == FileSystemEntityType.directory) await Directory(nextPath).delete(recursive: true);
      if (nextType == FileSystemEntityType.link) await Link(nextPath).delete();

      final pointer = File('${_rootDirectory.path}/active.txt');
      if (!pointer.existsSync()) {
        await _cleanupPackagesExcept(null);
        return;
      }

      String fingerprint;
      try {
        fingerprint = (await pointer.readAsString()).trim();
      } on FileSystemException {
        _verifiedFingerprint = null;
        await _writePointer('none');
        await _cleanupPackagesExcept(null);
        return;
      }

      if (fingerprint == 'none') {
        _verifiedFingerprint = null;
        await _cleanupPackagesExcept(null);
        return;
      }
      if (!_isFingerprint(fingerprint)) {
        _verifiedFingerprint = null;
        await _writePointer('none');
        await _cleanupPackagesExcept(null);
        return;
      }
      if (!_isCompletePackage(Directory('${_rootDirectory.path}/packages/$fingerprint'))) return;
      await _cleanupPackagesExcept(fingerprint);
    } on FileSystemException catch (error, stackTrace) {
      developer.log('Plant model recovery failed', error: error, stackTrace: stackTrace);
    }
  }

  Future<PlantModelInstallation> importFiles(
    List<PlantModelFile> files, {
    required Future<void> Function(Directory) validate,
  }) async {
    final staged = await stageFiles(files);
    try {
      await validate(staged.directory);
      return await _activate(staged);
    } catch (_) {
      if (staged.directory.existsSync()) await staged.directory.delete(recursive: true);
      rethrow;
    }
  }

  Future<PlantModelInstallation> downloadAndInstall({
    required Future<void> Function(Directory) download,
    required Future<void> Function(Directory) validate,
    void Function()? checkCancelled,
  }) async {
    final stagingDirectory = Directory('${_rootDirectory.path}/staging');
    await stagingDirectory.create(recursive: true);
    final stageDirectory = await stagingDirectory.createTemp('download_');

    try {
      await download(stageDirectory);
      checkCancelled?.call();
      final staged = await _indexDownloadedPackage(stageDirectory);
      checkCancelled?.call();
      await validate(stageDirectory);
      checkCancelled?.call();
      return await _activate(staged, checkCancelled: checkCancelled);
    } catch (_) {
      if (stageDirectory.existsSync()) await stageDirectory.delete(recursive: true);
      rethrow;
    }
  }

  Future<void> remove() async {
    await _writePointer('none');
    _verifiedFingerprint = null;
    await _cleanupAfterCommit(null);
  }

  Future<StagedPlantModel> stageFiles(List<PlantModelFile> files) async {
    _validateSelection(files);
    final stagingDirectory = Directory('${_rootDirectory.path}/staging');
    await stagingDirectory.create(recursive: true);
    final stage = await stagingDirectory.createTemp('import_');
    final fileDigests = <String, String>{};
    var totalBytes = 0;

    try {
      for (final name in requiredFiles) {
        final source = files.singleWhere((file) => file.name == name);
        final target = File('${stage.path}/$name');
        final output = target.openWrite();
        late Digest digest;
        final digestInput = sha256.startChunkedConversion(
          ChunkedConversionSink<Digest>.withCallback((digests) => digest = digests.single),
        );
        var fileBytes = 0;

        try {
          await for (final chunk in source.openRead()) {
            fileBytes += chunk.length;
            totalBytes += chunk.length;
            if (fileBytes > maxPackageBytes || totalBytes > maxPackageBytes) {
              throw const FormatException('Model package exceeds 1 GiB');
            }
            output.add(chunk);
            digestInput.add(chunk);
          }
          await output.flush();
        } finally {
          await output.close();
        }

        digestInput.close();
        if (fileBytes == 0) throw FormatException('Empty model file: $name');
        if (source.size != null && fileBytes != source.size) {
          throw FormatException('Model file size changed while reading: $name');
        }
        fileDigests[name] = digest.toString();
      }

      final fingerprint = sha256
          .convert(utf8.encode(requiredFiles.map((name) => fileDigests[name]).join('\n')))
          .toString();
      return StagedPlantModel(
        directory: stage,
        fingerprint: fingerprint,
        fileDigests: fileDigests,
        totalBytes: totalBytes,
      );
    } catch (_) {
      await stage.delete(recursive: true);
      rethrow;
    }
  }

  Future<StagedPlantModel> _indexDownloadedPackage(Directory directory) async {
    final entities = await directory.list(followLinks: false).toList();
    if (entities.length != requiredFiles.length ||
        entities.any((entity) => entity is! File || !requiredFiles.contains(entity.uri.pathSegments.last))) {
      throw const FormatException('Downloaded model package must contain exactly four runtime files');
    }

    final fileDigests = <String, String>{};
    var totalBytes = 0;
    for (final name in requiredFiles) {
      final file = File('${directory.path}/$name');
      final fileBytes = file.lengthSync();
      if (fileBytes == 0) throw FormatException('Empty model file: $name');
      totalBytes += fileBytes;
      if (totalBytes > maxPackageBytes) throw const FormatException('Model package exceeds 1 GiB');
      fileDigests[name] = (await sha256.bind(file.openRead()).first).toString();
    }

    final fingerprint = sha256
        .convert(utf8.encode(requiredFiles.map((name) => fileDigests[name]).join('\n')))
        .toString();
    return StagedPlantModel(
      directory: directory,
      fingerprint: fingerprint,
      fileDigests: fileDigests,
      totalBytes: totalBytes,
    );
  }

  Future<PlantModelInstallation> _activate(StagedPlantModel staged, {void Function()? checkCancelled}) async {
    final packages = Directory('${_rootDirectory.path}/packages');
    await packages.create(recursive: true);
    final directory = Directory('${packages.path}/${staged.fingerprint}');
    var createdPackage = false;
    if (directory.existsSync()) {
      if (!await _matchesStagedFiles(directory, staged.fileDigests)) {
        throw const FormatException('Stored model package does not match its fingerprint');
      }
      await staged.directory.delete(recursive: true);
    } else {
      await staged.directory.rename(directory.path);
      createdPackage = true;
    }

    try {
      checkCancelled?.call();
      await _writePointer(staged.fingerprint);
      _verifiedFingerprint = staged.fingerprint;
    } catch (_) {
      if (createdPackage && directory.existsSync()) await directory.delete(recursive: true);
      rethrow;
    }
    await _cleanupAfterCommit(staged.fingerprint);
    return PlantModelInstallation(directory: directory, fingerprint: staged.fingerprint);
  }

  Future<void> _writePointer(String fingerprint) async {
    await _rootDirectory.create(recursive: true);
    final next = File('${_rootDirectory.path}/active.txt.next');
    await next.writeAsString(fingerprint, flush: true);
    await next.rename('${_rootDirectory.path}/active.txt');
  }

  Future<void> _cleanupAfterCommit(String? keepFingerprint) async {
    try {
      await _cleanupPackagesExcept(keepFingerprint);
    } on FileSystemException {
      // shortcut: inactive package cleanup retries at startup after transient storage errors.
    }
  }

  Future<void> _cleanupPackagesExcept(String? keepFingerprint) async {
    final packages = Directory('${_rootDirectory.path}/packages');
    if (!packages.existsSync()) return;
    final keepPath = keepFingerprint == null ? null : '${packages.path}/$keepFingerprint';
    await for (final entity in packages.list(followLinks: false)) {
      if (entity.path != keepPath) await entity.delete(recursive: true);
    }
  }

  bool _isCompletePackage(Directory directory) {
    if (!directory.existsSync()) return false;
    for (final name in requiredFiles) {
      final file = File('${directory.path}/$name');
      if (!file.existsSync() || file.lengthSync() == 0) return false;
    }
    return true;
  }

  Future<bool> _matchesStagedFiles(Directory directory, Map<String, String> digests) async {
    for (final name in requiredFiles) {
      final file = File('${directory.path}/$name');
      if (!file.existsSync() || file.lengthSync() == 0) return false;
      if ((await sha256.bind(file.openRead()).first).toString() != digests[name]) return false;
    }
    return true;
  }

  bool _isFingerprint(String value) => RegExp(r'^[a-f0-9]{64}$').hasMatch(value);

  void _validateSelection(List<PlantModelFile> files) {
    final names = <String>{};
    for (final file in files) {
      if (!requiredFiles.contains(file.name)) {
        throw FormatException('Unexpected model file: ${file.name}');
      }
      if (!names.add(file.name)) throw FormatException('Duplicate model file: ${file.name}');
      if (file.size == 0) throw FormatException('Empty model file: ${file.name}');
    }
    if (names.length != requiredFiles.length) {
      throw const FormatException('Select all four required model files together');
    }
    if (files.fold<int>(0, (total, file) => total + (file.size ?? 0)) > maxPackageBytes) {
      throw const FormatException('Model package exceeds 1 GiB');
    }
  }
}
