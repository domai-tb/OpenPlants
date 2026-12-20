import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:openplants/core/app_scope.dart';
import 'package:openplants/core/app_services.dart';
import 'package:openplants/core/injection.dart';
import 'package:openplants/core/settings.dart';
import 'package:openplants/l10n/l10n.dart';
import 'package:openplants/l10n/l10n_x.dart';
import 'package:openplants/pages/plant_identification/plant_identification_page.dart';
import 'package:openplants/widgets/inline_camera_preview.dart';

void main() {
  late Directory supportDirectory;
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUpAll(() async {
    supportDirectory = await Directory.systemTemp.createTemp('identification_modal_test_');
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

  /// Builds a page with a button that opens the identification modal.
  ///
  /// Uses [Builder] so the button's [BuildContext] has [AppScope] in its
  /// ancestor chain — required for [AppScope.of] inside the modal.
  Widget buildPage() {
    return AppScope(
      settings: sl<SettingsController>(),
      services: sl(),
      child: MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => PlantIdentificationPage.showAsModal(context),
              child: const Text('Open ID'),
            ),
          ),
        ),
      ),
    );
  }

  setUp(() async {
    final settings = sl<SettingsController>();
    await settings.update(settings.settings.copyWith(plantIdentificationEnabled: false));
  });

  group('PlantIdentificationPage modal', () {
    test('model status loads through the configured service', () async {
      final info = await sl<AppServices>().modelInfo.getModelInfo();
      expect(info.isInstalled, isFalse);
    });
    testWidgets('showAsModal opens a bottom sheet', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();

      // Button is visible; modal content is not.
      expect(find.text('Open ID'), findsOneWidget);
      expect(find.text('Plant ID'), findsNothing);

      // Tap the button to trigger showAsModal.
      await tester.tap(find.text('Open ID'));
      await tester.pump(const Duration(seconds: 1));

      // Modal title should now be on screen.
      expect(find.text('Plant ID'), findsOneWidget);
    });

    testWidgets('does not initialize camera when identification is disabled', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open ID'));
      await tester.pumpAndSettle();

      expect(find.text('Plant identification is off'), findsOneWidget);
      expect(find.byType(InlineCameraPreview), findsNothing);
    });

    testWidgets('blocks enabling identification when no model is installed', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open ID'));
      await tester.pumpAndSettle();
      expect(find.text('Plant identification is off'), findsOneWidget);

      await tester.tap(find.text('Open Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Plant identification'));
      await tester.pumpAndSettle();

      expect(sl<SettingsController>().settings.plantIdentificationEnabled, isFalse);
      expect(find.text('Download model'), findsAtLeastNWidgets(1));

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Plant identification is off'), findsOneWidget);
      expect(find.byType(InlineCameraPreview), findsNothing);
    });

    testWidgets('shows model setup instead of camera when no model is installed', (tester) async {
      final settings = sl<SettingsController>();
      await settings.update(settings.settings.copyWith(plantIdentificationEnabled: true));

      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open ID'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      await tester.runAsync(() => sl<AppServices>().modelInfo.getModelInfo());
      await tester.pump();

      expect(find.byType(InlineCameraPreview), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Model files are needed'), findsOneWidget);
      expect(find.byType(InlineCameraPreview), findsNothing);
    });

    testWidgets('Modal can be dismissed via Navigator.pop', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open ID'));
      await tester.pump(const Duration(seconds: 1));

      // Confirm modal is open.
      expect(find.text('Plant ID'), findsOneWidget);

      // Pop the modal route from the root navigator.
      final navState = tester.state<NavigatorState>(find.byType(Navigator).first);
      await navState.maybePop();
      await tester.pumpAndSettle();

      // Modal content should no longer be visible.
      expect(find.text('Plant ID'), findsNothing);

      // The trigger button should still be present.
      expect(find.text('Open ID'), findsOneWidget);
    });
  });
}
