import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:openplants/core/app_scope.dart';
import 'package:openplants/core/app_services.dart';
import 'package:openplants/core/injection.dart';
import 'package:openplants/core/settings.dart';
import 'package:openplants/l10n/l10n.dart';
import 'package:openplants/l10n/l10n_es.dart';
import 'package:openplants/l10n/l10n_x.dart';
import 'package:openplants/pages/home/onboarding.dart';
import 'package:openplants/pages/model_info/model_info_item_entity.dart';
import 'package:openplants/pages/model_info/model_info_usecases.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_downloader.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_store.dart';

AppServices _servicesWithModelInfo(ModelInfoUseCase modelInfo) {
  final services = sl<AppServices>();
  return AppServices(
    plantIdentification: services.plantIdentification,
    more: services.more,
    plantCollection: services.plantCollection,
    plantDeletion: services.plantDeletion,
    plantPhotoTimeline: services.plantPhotoTimeline,
    speciesLibrary: services.speciesLibrary,
    todayDashboard: services.todayDashboard,
    careSchedule: services.careSchedule,
    customCareRules: services.customCareRules,
    symptomLogger: services.symptomLogger,
    plantJournal: services.plantJournal,
    roomProfiles: services.roomProfiles,
    modelInfo: modelInfo,
    lightAssessment: services.lightAssessment,
    diagnosis: services.diagnosis,
    autoDiagnosis: services.autoDiagnosis,
    diagnosisHistory: services.diagnosisHistory,
    localeService: services.localeService,
    temperatureFormatter: services.temperatureFormatter,
    dateFormatter: services.dateFormatter,
    plantNames: services.plantNames,
    metric: services.metric,
    notification: services.notification,
    notificationReconciler: services.notificationReconciler,
  );
}

class _FakeModelInfoUseCase implements ModelInfoUseCase {
  const _FakeModelInfoUseCase();

  @override
  Future<ModelInfoItem> getModelInfo() async => const ModelInfoItem(
    name: 'OpenPlants Plant Identification',
    version: 'Not installed',
    license: 'Apache-2.0',
    inputSize: '224x224',
    labelCount: 14829,
    confidenceDescription: '',
    url: 'https://huggingface.co/domai-tb/OpenPlants-Identification-ViT-Base-Patch16-224-ONNX',
  );

  @override
  Future<PlantModelInstallation> downloadModel({
    required PlantModelDownloadCancellation cancellation,
    required void Function(PlantModelDownloadProgress) onProgress,
  }) => throw UnimplementedError();

  @override
  Future<void> removeModel() async {}
}

void main() {
  late Directory supportDirectory;
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUpAll(() async {
    supportDirectory = await Directory.systemTemp.createTemp('onboarding_model_setup_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      pathProviderChannel,
      (_) async => supportDirectory.path,
    );
    SharedPreferences.setMockInitialValues({});
    await init();
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      pathProviderChannel,
      null,
    );
    await supportDirectory.delete(recursive: true);
  });

  setUp(() async {
    await sl<SettingsController>().update(const Settings());
  });

  Widget buildPage({ModelInfoUseCase? modelInfo}) {
    return AppScope(
      settings: sl<SettingsController>(),
      services: modelInfo == null ? sl<AppServices>() : _servicesWithModelInfo(modelInfo),
      child: const MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OnboardingPage(),
      ),
    );
  }

  Future<void> openModelSetup(WidgetTester tester, {ModelInfoUseCase? modelInfo}) async {
    await tester.pumpWidget(buildPage(modelInfo: modelInfo));
    await tester.pumpAndSettle();
    for (var index = 0; index < 3; index++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Optional plant identification'), findsOneWidget);
  }

  test('Spanish model-management copy is localized', () {
    final localizations = AppLocalizationsEs();

    expect(localizations.modelDownload, 'Descargar modelo');
    expect(localizations.modelDownloadFailed, contains('No se pudo descargar'));
    expect(localizations.onboardingModelSetupTitle, 'Identificación de plantas opcional');
  });

  testWidgets('model download opens model management and stays opt-in', (tester) async {
    await openModelSetup(tester, modelInfo: const _FakeModelInfoUseCase());
    await tester.tap(find.text('Download model'));
    await tester.pumpAndSettle();

    expect(find.text('Model Information'), findsOneWidget);
    expect(find.text('Download model'), findsOneWidget);
    expect(sl<SettingsController>().settings.plantIdentificationEnabled, isFalse);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Optional plant identification'), findsOneWidget);
    await tester.tap(find.text('Skip model setup'));
    await tester.pumpAndSettle();
    expect(sl<SettingsController>().settings.plantIdentificationEnabled, isFalse);
  });

  testWidgets('model setup can be skipped without enabling identification', (tester) async {
    await openModelSetup(tester);
    await tester.tap(find.text('Skip model setup'));
    await tester.pumpAndSettle();

    expect(sl<SettingsController>().settings.didCompleteOnboarding, isTrue);
    expect(sl<SettingsController>().settings.plantIdentificationEnabled, isFalse);
  });
}
