import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:openplants/core/app_scope.dart';
import 'package:openplants/core/app_services.dart';
import 'package:openplants/core/settings.dart';
import 'package:openplants/l10n/l10n.dart';
import 'package:openplants/l10n/l10n_x.dart';
import 'package:openplants/pages/model_info/model_info_item_entity.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_downloader.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_store.dart';
import 'package:openplants/pages/model_info/model_info_page.dart';
import 'package:openplants/pages/model_info/model_info_usecases.dart';

void main() {
  testWidgets('wraps package fingerprint without overflow at narrow widths', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await SettingsController.load();
    final fingerprint = List.filled(64, 'a').join();
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AppScope(
          settings: settings,
          services: _FakeServices(_FakeModelInfoUseCase(fingerprint)),
          child: const ModelInfoPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(fingerprint), findsOneWidget);
  });

  testWidgets('shows download progress and supports cancellation', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await SettingsController.load();
    final completion = Completer<PlantModelInstallation>();
    late PlantModelDownloadCancellation cancellation;
    final modelInfo = _FakeModelInfoUseCase(
      'unused',
      installed: false,
      onDownload: ({required token, required onProgress}) {
        cancellation = token;
        onProgress(
          const PlantModelDownloadProgress(
            fileName: 'model.onnx',
            filesCompleted: 0,
            filesTotal: 4,
            fileBytesReceived: 10,
            fileBytesTotal: 100,
          ),
        );
        return completion.future;
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AppScope(settings: settings, services: _FakeServices(modelInfo), child: const ModelInfoPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Download model'));
    await tester.tap(find.text('Download model'));
    await tester.pump();

    expect(find.text('Downloading model files'), findsOneWidget);
    expect(find.text('model.onnx'), findsOneWidget);
    expect(find.byTooltip('Cancel download'), findsOneWidget);
    await tester.tap(find.byTooltip('Cancel download'));
    expect(cancellation.isCancelled, isTrue);

    completion.completeError(const PlantModelDownloadCancelled());
    await tester.pumpAndSettle();
    expect(find.text('Model download canceled. The installed model was kept.'), findsOneWidget);
  });

  testWidgets('keeps cancellation available while the downloaded package is validated', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await SettingsController.load();
    final completion = Completer<PlantModelInstallation>();
    late PlantModelDownloadCancellation cancellation;
    final modelInfo = _FakeModelInfoUseCase(
      'unused',
      installed: false,
      onDownload: ({required token, required onProgress}) {
        cancellation = token;
        onProgress(
          const PlantModelDownloadProgress(
            fileName: 'onnx_export_info.json',
            filesCompleted: 4,
            filesTotal: 4,
            fileBytesReceived: 100,
            fileBytesTotal: 100,
          ),
        );
        return completion.future;
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AppScope(settings: settings, services: _FakeServices(modelInfo), child: const ModelInfoPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Download model'));
    await tester.tap(find.text('Download model'));
    await tester.pump();

    expect(find.byTooltip('Cancel download'), findsOneWidget);
    await tester.tap(find.byTooltip('Cancel download'));
    expect(cancellation.isCancelled, isTrue);

    completion.completeError(const PlantModelDownloadCancelled());
    await tester.pumpAndSettle();
  });

  testWidgets('refreshes installed status after a successful download', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await SettingsController.load();
    late _FakeModelInfoUseCase modelInfo;
    modelInfo = _FakeModelInfoUseCase(
      'test-fingerprint',
      installed: false,
      onDownload: ({required token, required onProgress}) async {
        modelInfo.installed = true;
        return PlantModelInstallation(directory: Directory.systemTemp, fingerprint: 'test-fingerprint');
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AppScope(settings: settings, services: _FakeServices(modelInfo), child: const ModelInfoPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Download model'));
    await tester.tap(find.text('Download model'));
    await tester.pumpAndSettle();

    expect(find.text('Model installed'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('removes installed model and refreshes status', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await SettingsController.load();
    final modelInfo = _FakeModelInfoUseCase('test-fingerprint');

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AppScope(settings: settings, services: _FakeServices(modelInfo), child: const ModelInfoPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Remove model'), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove model'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Remove model'));
    await tester.pumpAndSettle();

    expect(find.text('Model not installed'), findsOneWidget);
    expect(find.text('Model removed.'), findsOneWidget);
    expect(find.text('Model removal failed. The installed model was kept.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows a direct download action when no model is installed', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await SettingsController.load();

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AppScope(
          settings: settings,
          services: _FakeServices(_FakeModelInfoUseCase('unused', installed: false)),
          child: const ModelInfoPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Download model'), findsOneWidget);
  });
}

class _FakeServices implements AppServices {
  _FakeServices(this.modelInfo);

  @override
  final ModelInfoUseCase modelInfo;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeModelInfoUseCase implements ModelInfoUseCase {
  _FakeModelInfoUseCase(String fingerprint, {this.installed = true, this.onDownload}) : _fingerprint = fingerprint;

  final String _fingerprint;
  bool installed;
  final Future<PlantModelInstallation> Function({
    required PlantModelDownloadCancellation token,
    required void Function(PlantModelDownloadProgress) onProgress,
  })?
  onDownload;

  @override
  Future<ModelInfoItem> getModelInfo() async => ModelInfoItem(
    name: 'OpenPlants Plant Identification',
    version: installed ? _fingerprint : 'Not installed',
    license: 'Apache-2.0',
    inputSize: '224x224',
    labelCount: 14829,
    confidenceDescription: '',
    url: 'https://huggingface.co/domai-tb/OpenPlants-Identification-ViT-Base-Patch16-224-ONNX',
    isInstalled: installed,
    fingerprint: installed ? _fingerprint : null,
  );

  @override
  Future<PlantModelInstallation> downloadModel({
    required PlantModelDownloadCancellation cancellation,
    required void Function(PlantModelDownloadProgress) onProgress,
  }) => onDownload!(token: cancellation, onProgress: onProgress);

  @override
  Future<void> removeModel() async {
    installed = false;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
