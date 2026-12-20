import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:openplants/core/app_scope.dart';
import 'package:openplants/core/app_services.dart';
import 'package:openplants/core/locale_service.dart';
import 'package:openplants/core/settings.dart';
import 'package:openplants/l10n/l10n.dart';
import 'package:openplants/l10n/l10n_x.dart';
import 'package:openplants/pages/model_info/model_info_item_entity.dart';
import 'package:openplants/pages/model_info/model_info_usecases.dart';
import 'package:openplants/pages/more/more_settings_page.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'app_settings_json_v1': jsonEncode({'didCompleteOnboarding': true}),
    });
  });

  test('legacy and unset settings keep plant identification disabled', () async {
    final controller = await SettingsController.load();

    expect(controller.settings.plantIdentificationEnabled, isFalse);
  });

  test('persists an explicit plant identification setting', () async {
    final controller = await SettingsController.load();

    await controller.update(controller.settings.copyWith(plantIdentificationEnabled: true));

    expect((await SettingsController.load()).settings.plantIdentificationEnabled, isTrue);
  });

  // Regression: a confirmed installed model must allow the settings update.
  testWidgets('valid installed model allows plant identification setting to persist', (tester) async {
    final settings = await SettingsController.load();
    final localeService = LocaleService(settings);
    addTearDown(localeService.dispose);
    final modelInfo = _InstalledModelInfoUseCase();

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AppScope(
          settings: settings,
          services: _TestAppServices(modelInfo: modelInfo, localeService: localeService),
          child: const MoreSettingsPage(),
        ),
      ),
    );
    await tester.tap(find.text('Plant identification'));
    await tester.pumpAndSettle();

    expect(modelInfo.calls, 1);
    expect((await SettingsController.load()).settings.plantIdentificationEnabled, isTrue);
  });

  testWidgets('model availability check preserves concurrent setting changes', (tester) async {
    final settings = await SettingsController.load();
    final localeService = LocaleService(settings);
    addTearDown(localeService.dispose);
    final modelInfoCompleter = Completer<ModelInfoItem>();
    final modelInfo = _InstalledModelInfoUseCase(getModelInfoResult: () => modelInfoCompleter.future);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AppScope(
          settings: settings,
          services: _TestAppServices(modelInfo: modelInfo, localeService: localeService),
          child: const MoreSettingsPage(),
        ),
      ),
    );
    await tester.tap(find.text('Plant identification'));
    await tester.pump();

    final textScalingSwitch = find.text('Use system text scaling');
    await tester.ensureVisible(textScalingSwitch);
    await tester.pumpAndSettle();
    await tester.tap(textScalingSwitch);
    await tester.pumpAndSettle();
    expect(settings.settings.useSystemTextScaling, isFalse);

    modelInfoCompleter.complete(
      const ModelInfoItem(
        name: 'Installed test model',
        version: '1',
        license: 'Apache-2.0',
        inputSize: '224x224',
        labelCount: 1,
        confidenceDescription: '',
        url: 'https://example.test/model',
        isInstalled: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(settings.settings.plantIdentificationEnabled, isTrue);
    expect(settings.settings.useSystemTextScaling, isFalse);
  });
}

class _InstalledModelInfoUseCase implements ModelInfoUseCase {
  _InstalledModelInfoUseCase({this.getModelInfoResult});

  int calls = 0;
  final Future<ModelInfoItem> Function()? getModelInfoResult;

  @override
  Future<ModelInfoItem> getModelInfo() {
    calls++;
    return getModelInfoResult?.call() ??
        Future.value(
          const ModelInfoItem(
            name: 'Installed test model',
            version: '1',
            license: 'Apache-2.0',
            inputSize: '224x224',
            labelCount: 1,
            confidenceDescription: '',
            url: 'https://example.test/model',
            isInstalled: true,
          ),
        );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestAppServices implements AppServices {
  @override
  final ModelInfoUseCase modelInfo;

  @override
  final LocaleService localeService;

  const _TestAppServices({required this.modelInfo, required this.localeService});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
