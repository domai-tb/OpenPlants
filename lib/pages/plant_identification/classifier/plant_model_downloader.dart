import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:openplants/pages/plant_identification/classifier/plant_model_store.dart';

const _repositoryId = 'domai-tb/OpenPlants-Identification-ViT-Base-Patch16-224-ONNX';
const _maxRevisionResponseBytes = 1024 * 1024;
final _validRevision = RegExp(r'^[a-f0-9]{40,64}$');

class PlantModelDownloadProgress {
  const PlantModelDownloadProgress({
    required this.fileName,
    required this.filesCompleted,
    required this.filesTotal,
    required this.fileBytesReceived,
    required this.fileBytesTotal,
  });

  final String fileName;
  final int filesCompleted;
  final int filesTotal;
  final int fileBytesReceived;
  final int? fileBytesTotal;
}

class PlantModelDownloadCancelled implements Exception {
  const PlantModelDownloadCancelled();
}

class PlantModelDownloadCancellation {
  bool _cancelled = false;
  HttpClient? _client;

  bool get isCancelled => _cancelled;

  void cancel() {
    _cancelled = true;
    _client?.close(force: true);
  }

  void _attach(HttpClient client) {
    _client = client;
    if (_cancelled) client.close(force: true);
  }

  void _detach(HttpClient client) {
    if (identical(_client, client)) _client = null;
  }

  void throwIfCancelled() {
    if (_cancelled) throw const PlantModelDownloadCancelled();
  }
}

class PlantModelDownloader {
  PlantModelDownloader({
    Uri? repositoryBaseUri,
    HttpClient Function()? httpClientFactory,
    this.networkIdleTimeout = const Duration(seconds: 30),
  }) : _repositoryBaseUri = repositoryBaseUri ?? Uri.parse('https://huggingface.co'),
       _httpClientFactory = httpClientFactory ?? HttpClient.new {
    final isLoopback =
        _repositoryBaseUri.host == 'localhost' ||
        _repositoryBaseUri.host == '127.0.0.1' ||
        _repositoryBaseUri.host == '::1';
    if (_repositoryBaseUri.scheme != 'https' && !isLoopback) {
      throw ArgumentError.value(repositoryBaseUri, 'repositoryBaseUri', 'Must use HTTPS');
    }
  }

  final Uri _repositoryBaseUri;
  final HttpClient Function() _httpClientFactory;
  final Duration networkIdleTimeout;

  Future<void> downloadTo(
    Directory directory, {
    required PlantModelDownloadCancellation cancellation,
    required void Function(PlantModelDownloadProgress) onProgress,
  }) async {
    await directory.create(recursive: true);
    final client = _httpClientFactory()
      ..connectionTimeout = const Duration(seconds: 30)
      ..autoUncompress = false;
    cancellation._attach(client);

    try {
      final revision = await _resolveRevision(client, cancellation);
      var totalBytesReceived = 0;
      const requiredFiles = PlantModelStore.requiredFiles;

      for (var index = 0; index < requiredFiles.length; index++) {
        cancellation.throwIfCancelled();
        final name = requiredFiles[index];
        final response = await _get(client, _fileUri(revision, name), cancellation, expectedRevision: revision);
        if (response.statusCode != HttpStatus.ok) {
          throw HttpException('Model download failed with HTTP ${response.statusCode}');
        }

        final expectedBytes = response.contentLength >= 0 ? response.contentLength : null;
        if (expectedBytes != null && expectedBytes + totalBytesReceived > PlantModelStore.maxPackageBytes) {
          throw const FormatException('Model package exceeds 1 GiB');
        }

        final output = File('${directory.path}/$name').openWrite();
        var fileBytesReceived = 0;
        try {
          await for (final chunk in response.timeout(networkIdleTimeout)) {
            cancellation.throwIfCancelled();
            fileBytesReceived += chunk.length;
            totalBytesReceived += chunk.length;
            if (totalBytesReceived > PlantModelStore.maxPackageBytes) {
              throw const FormatException('Model package exceeds 1 GiB');
            }
            output.add(chunk);
            onProgress(
              PlantModelDownloadProgress(
                fileName: name,
                filesCompleted: index,
                filesTotal: requiredFiles.length,
                fileBytesReceived: fileBytesReceived,
                fileBytesTotal: expectedBytes,
              ),
            );
          }
          await output.flush();
        } finally {
          await output.close();
        }

        cancellation.throwIfCancelled();
        if (fileBytesReceived == 0) throw FormatException('Empty model file: $name');
        if (expectedBytes != null && fileBytesReceived != expectedBytes) {
          throw HttpException('Incomplete model download: $name');
        }
        onProgress(
          PlantModelDownloadProgress(
            fileName: name,
            filesCompleted: index + 1,
            filesTotal: requiredFiles.length,
            fileBytesReceived: fileBytesReceived,
            fileBytesTotal: expectedBytes,
          ),
        );
      }
    } catch (error) {
      if (cancellation.isCancelled) throw const PlantModelDownloadCancelled();
      rethrow;
    } finally {
      cancellation._detach(client);
      client.close(force: true);
    }
  }

  Future<String> _resolveRevision(HttpClient client, PlantModelDownloadCancellation cancellation) async {
    final response = await _get(client, _uri('/api/models/$_repositoryId/revision/main'), cancellation);
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('Could not resolve model revision: HTTP ${response.statusCode}');
    }

    final body = BytesBuilder(copy: false);
    var receivedBytes = 0;
    await for (final chunk in response.timeout(networkIdleTimeout)) {
      cancellation.throwIfCancelled();
      receivedBytes += chunk.length;
      if (receivedBytes > _maxRevisionResponseBytes) {
        throw const FormatException('Model revision response is too large');
      }
      body.add(chunk);
    }

    final json = jsonDecode(utf8.decode(body.takeBytes()));
    final revision = json is Map<String, dynamic> ? json['sha'] : null;
    if (revision is! String || !_validRevision.hasMatch(revision)) {
      throw const FormatException('Invalid model repository revision');
    }
    return revision;
  }

  Future<HttpClientResponse> _get(
    HttpClient client,
    Uri uri,
    PlantModelDownloadCancellation cancellation, {
    String? expectedRevision,
  }) async {
    var currentUri = uri;
    const maxRedirects = 5;

    for (var redirects = 0; ; redirects++) {
      cancellation.throwIfCancelled();
      final request = await client.getUrl(currentUri);
      cancellation.throwIfCancelled();
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      request.followRedirects = false;
      final response = await request.close().timeout(networkIdleTimeout);
      if (expectedRevision != null && redirects == 0) {
        final responseRevision = response.headers.value('x-repo-commit');
        if (responseRevision != null && responseRevision != expectedRevision ||
            uri.host == 'huggingface.co' && responseRevision != expectedRevision) {
          await response.timeout(networkIdleTimeout).drain<void>();
          throw const FormatException('Downloaded file does not match the resolved repository revision');
        }
      }
      if (!response.isRedirect) return response;

      final location = response.headers.value(HttpHeaders.locationHeader);
      if (location == null || redirects >= maxRedirects) {
        await response.timeout(networkIdleTimeout).drain<void>();
        throw const HttpException('Model download returned an invalid redirect');
      }

      final target = currentUri.resolve(location);
      final host = target.host.toLowerCase();
      final trustedHost = host == 'huggingface.co' || host.endsWith('.huggingface.co') || host.endsWith('.hf.co');
      if (target.scheme != 'https' || !trustedHost) {
        await response.timeout(networkIdleTimeout).drain<void>();
        throw const HttpException('Model download redirected to an untrusted host');
      }

      await response.timeout(networkIdleTimeout).drain<void>();
      currentUri = target;
    }
  }

  Uri _fileUri(String revision, String name) => _uri('/$_repositoryId/resolve/$revision/$name');

  Uri _uri(String path) => _repositoryBaseUri.replace(path: path);
}
