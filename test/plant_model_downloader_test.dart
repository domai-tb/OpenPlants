import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_downloader.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_store.dart';

void main() {
  const revision = '0123456789abcdef0123456789abcdef01234567';
  const repository = 'domai-tb/OpenPlants-Identification-ViT-Base-Patch16-224-ONNX';
  final files = {
    'model.onnx': [1, 2, 3],
    'model.onnx.data': [4, 5],
    'labels.json': [6],
    'onnx_export_info.json': [7],
  };

  late HttpServer server;
  late Directory downloadDirectory;
  final requests = <String>[];

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    downloadDirectory = await Directory.systemTemp.createTemp('plant_model_download_test_');
    requests.clear();
    server.listen((request) async {
      requests.add(request.uri.path);
      if (request.uri.path == '/api/models/$repository/revision/main') {
        final body = utf8.encode(jsonEncode({'sha': revision}));
        request.response.headers.contentType = ContentType.json;
        if (request.headers.value(HttpHeaders.acceptEncodingHeader)?.contains('gzip') ?? false) {
          request.response.headers.set(HttpHeaders.contentEncodingHeader, 'gzip');
          request.response.add(gzip.encode(body));
        } else {
          request.response.add(body);
        }
      } else {
        final name = request.uri.pathSegments.last;
        final bytes = files[name];
        if (bytes == null || !request.uri.path.contains('/resolve/$revision/')) {
          request.response.statusCode = HttpStatus.notFound;
        } else {
          request.response.add(bytes);
        }
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    if (downloadDirectory.existsSync()) await downloadDirectory.delete(recursive: true);
  });

  test('downloads all runtime files from one resolved repository revision', () async {
    final progress = <PlantModelDownloadProgress>[];
    final downloader = PlantModelDownloader(repositoryBaseUri: Uri.parse('http://127.0.0.1:${server.port}'));

    await downloader.downloadTo(
      downloadDirectory,
      cancellation: PlantModelDownloadCancellation(),
      onProgress: progress.add,
    );

    expect(requests.first, '/api/models/$repository/revision/main');
    expect(requests.skip(1), PlantModelStore.requiredFiles.map((name) => '/$repository/resolve/$revision/$name'));
    for (final name in PlantModelStore.requiredFiles) {
      expect(await File('${downloadDirectory.path}/$name').readAsBytes(), files[name]);
    }
    expect(progress, isNotEmpty);
    expect(progress.last.filesCompleted, 4);
    expect(progress.last.fileName, PlantModelStore.requiredFiles.last);
  });

  test('rejects a repository response without a commit revision', () async {
    final invalidServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => invalidServer.close(force: true));
    invalidServer.listen((request) async {
      request.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'sha': 'main'}));
      await request.response.close();
    });
    final downloader = PlantModelDownloader(repositoryBaseUri: Uri.parse('http://127.0.0.1:${invalidServer.port}'));

    await expectLater(
      downloader.downloadTo(downloadDirectory, cancellation: PlantModelDownloadCancellation(), onProgress: (_) {}),
      throwsFormatException,
    );
    expect(await downloadDirectory.list().toList(), isEmpty);
  });

  test('rejects a redirect to an insecure model host', () async {
    var redirectedRequests = 0;
    final destination = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => destination.close(force: true));
    destination.listen((request) async {
      redirectedRequests++;
      request.response.add([1]);
      await request.response.close();
    });

    final redirectingServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => redirectingServer.close(force: true));
    redirectingServer.listen((request) async {
      if (request.uri.path == '/api/models/$repository/revision/main') {
        request.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'sha': revision}));
      } else {
        request.response
          ..statusCode = HttpStatus.found
          ..headers.set(HttpHeaders.locationHeader, 'http://127.0.0.1:${destination.port}${request.uri.path}');
      }
      await request.response.close();
    });

    final downloader = PlantModelDownloader(repositoryBaseUri: Uri.parse('http://127.0.0.1:${redirectingServer.port}'));

    await expectLater(
      downloader.downloadTo(downloadDirectory, cancellation: PlantModelDownloadCancellation(), onProgress: (_) {}),
      throwsA(isA<HttpException>()),
    );
    expect(redirectedRequests, 0);
  });

  test('rejects files that report a different repository revision', () async {
    final mismatchedServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => mismatchedServer.close(force: true));
    mismatchedServer.listen((request) async {
      if (request.uri.path == '/api/models/$repository/revision/main') {
        request.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'sha': revision}));
      } else {
        request.response
          ..headers.set('x-repo-commit', 'abcdef0123456789abcdef0123456789abcdef01')
          ..add([1]);
      }
      await request.response.close();
    });
    final downloader = PlantModelDownloader(repositoryBaseUri: Uri.parse('http://127.0.0.1:${mismatchedServer.port}'));

    await expectLater(
      downloader.downloadTo(downloadDirectory, cancellation: PlantModelDownloadCancellation(), onProgress: (_) {}),
      throwsA(isA<FormatException>()),
    );
  });

  test('times out when a download response stalls', () async {
    final stalledServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => stalledServer.close(force: true));
    stalledServer.listen((request) async {
      if (request.uri.path == '/api/models/$repository/revision/main') {
        request.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'sha': revision}));
      } else {
        request.response.add([1]);
        await request.response.flush();
        await Future<void>.delayed(const Duration(seconds: 1));
      }
      await request.response.close();
    });
    final downloader = PlantModelDownloader(
      repositoryBaseUri: Uri.parse('http://127.0.0.1:${stalledServer.port}'),
      networkIdleTimeout: const Duration(milliseconds: 100),
    );

    await expectLater(
      downloader.downloadTo(downloadDirectory, cancellation: PlantModelDownloadCancellation(), onProgress: (_) {}),
      throwsA(isA<TimeoutException>()),
    );
  });

  test('network failure cleans staging and preserves the active installation', () async {
    final store = PlantModelStore(supportDirectory: downloadDirectory);
    final active = await store.importFiles([
      PlantModelFile(name: 'model.onnx', size: 1, openRead: () => Stream.value([1])),
      PlantModelFile(name: 'model.onnx.data', size: 1, openRead: () => Stream.value([2])),
      PlantModelFile(name: 'labels.json', size: 1, openRead: () => Stream.value([3])),
      PlantModelFile(name: 'onnx_export_info.json', size: 1, openRead: () => Stream.value([4])),
    ], validate: (_) async {});
    final failingServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => failingServer.close(force: true));
    failingServer.listen((request) async {
      if (request.uri.path == '/api/models/$repository/revision/main') {
        request.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'sha': revision}));
      } else if (request.uri.path.endsWith('/model.onnx')) {
        request.response.add([9]);
      } else {
        request.response.statusCode = HttpStatus.serviceUnavailable;
      }
      await request.response.close();
    });
    final downloader = PlantModelDownloader(repositoryBaseUri: Uri.parse('http://127.0.0.1:${failingServer.port}'));

    await expectLater(
      store.downloadAndInstall(
        download: (directory) =>
            downloader.downloadTo(directory, cancellation: PlantModelDownloadCancellation(), onProgress: (_) {}),
        validate: (_) async {},
      ),
      throwsA(isA<HttpException>()),
    );

    expect((await store.activeInstallation())?.fingerprint, active.fingerprint);
    expect(active.directory.existsSync(), isTrue);
    expect(await Directory('${downloadDirectory.path}/plant-identification-model/staging').list().toList(), isEmpty);
  });

  test('cancels the active download request', () async {
    final cancellation = PlantModelDownloadCancellation();
    final downloader = PlantModelDownloader(repositoryBaseUri: Uri.parse('http://127.0.0.1:${server.port}'));

    await expectLater(
      downloader.downloadTo(downloadDirectory, cancellation: cancellation, onProgress: (_) => cancellation.cancel()),
      throwsA(isA<PlantModelDownloadCancelled>()),
    );
  });
}
