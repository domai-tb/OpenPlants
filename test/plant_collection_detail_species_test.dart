import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:openplants/core/app_scope.dart';
import 'package:openplants/core/injection.dart';
import 'package:openplants/core/settings.dart';
import 'package:openplants/l10n/l10n.dart';
import 'package:openplants/l10n/l10n_x.dart';
import 'package:openplants/pages/plant_collection/plant_collection_detail_page.dart';
import 'package:openplants/pages/plant_collection/plant_collection_form_page.dart';
import 'package:openplants/widgets/inline_camera_preview.dart';
import 'package:openplants/pages/plant_collection/plant_collection_item_entity.dart';

void main() {
  late Directory supportDirectory;
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUpAll(() async {
    supportDirectory = await Directory.systemTemp.createTemp('plant_collection_detail_species_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      pathProviderChannel,
      (_) async => supportDirectory.path,
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await sl.reset();
    await init();
  });

  tearDown(() async {
    await sl.reset();
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      pathProviderChannel,
      null,
    );
    await supportDirectory.delete(recursive: true);
  });

  testWidgets('localizes the species display while keeping the plant name unchanged', (tester) async {
    final plant = PlantEntity(
      id: 'plant-1',
      name: 'My Plant Name',
      speciesId: 'monstera_deliciosa',
      speciesName: 'Monstera deliciosa',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

    Widget buildPage(Locale locale) {
      return AppScope(
        settings: sl<SettingsController>(),
        services: sl(),
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PlantCollectionDetailPage(plant: plant),
        ),
      );
    }

    await tester.pumpWidget(buildPage(const Locale('en')));
    await tester.pumpAndSettle();

    expect(find.text('My Plant Name'), findsOneWidget);
    expect(find.text('Swiss Cheese Plant'), findsOneWidget);

    await tester.pumpWidget(buildPage(const Locale('de')));
    await tester.pumpAndSettle();

    expect(find.text('My Plant Name'), findsOneWidget);
    expect(find.text('Monstera'), findsOneWidget);
    expect(find.text('Swiss Cheese Plant'), findsNothing);
  });

  testWidgets('dead plant shows banner, hides care buttons, offers mark-alive', (tester) async {
    final photo = File('${Directory.systemTemp.path}/dead_plant_test.png')
      ..writeAsBytesSync(
        base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII='),
      );
    final plant = PlantEntity(
      id: 'plant-1',
      name: 'Dead Plant',
      photoPath: photo.path,
      deadAt: DateTime(2026, 2, 3),
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

    await tester.pumpWidget(
      AppScope(
        settings: sl<SettingsController>(),
        services: sl(),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PlantCollectionDetailPage(plant: plant),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dead'), findsOneWidget);
    expect(find.textContaining('Dead since'), findsOneWidget);
    expect(find.text('Care Status'), findsNothing);
    expect(find.text('💀'), findsOneWidget);

    await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
    await tester.pumpAndSettle();

    expect(find.text('Mark as Watered'), findsNothing);
    expect(find.text('Mark as Fertilized'), findsNothing);
    expect(find.text('Log Symptom'), findsNothing);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Alive?!'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Metrics'), findsWidgets);
    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('marking a plant dead redirects back to the previous page', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'plant_collection_v1',
      jsonEncode([
        {
          'id': 'plant-1',
          'name': 'Doomed Plant',
          'careStatus': 'happy',
          'createdAt': DateTime(2026).toIso8601String(),
          'updatedAt': DateTime(2026).toIso8601String(),
          'photos': <Map<String, dynamic>>[],
        },
      ]),
    );
    final plant = PlantEntity(
      id: 'plant-1',
      name: 'Doomed Plant',
      lastWateredAt: DateTime(2026),
      lastFertilizedAt: DateTime(2026),
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

    await tester.pumpWidget(
      AppScope(
        settings: sl<SettingsController>(),
        services: sl(),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => PlantCollectionDetailPage(plant: plant))),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Doomed Plant'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dead'));
    await tester.pumpAndSettle();
    expect(find.textContaining('mark Doomed Plant as dead'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Dead'));
    await tester.pumpAndSettle();

    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Doomed Plant'), findsNothing);
  });

  testWidgets('delete action is on the edit page only', (tester) async {
    final plant = PlantEntity(id: 'plant-1', name: 'Edit Me', createdAt: DateTime(2026), updatedAt: DateTime(2026));

    Widget form(PlantEntity? p) {
      return AppScope(
        settings: sl<SettingsController>(),
        services: sl(),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PlantCollectionFormPage(plant: p),
        ),
      );
    }

    await tester.pumpWidget(form(plant));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.widgetWithText(OutlinedButton, 'Delete Plant'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Delete Plant'), findsOneWidget);

    await tester.pumpWidget(form(null));
    await tester.pumpAndSettle();
    expect(find.text('Delete Plant'), findsNothing);
  });

  testWidgets('missing model offers manual entry without losing the plant form', (tester) async {
    final settings = sl<SettingsController>();
    await settings.update(settings.settings.copyWith(plantIdentificationEnabled: true));
    final photo = File('${supportDirectory.path}/manual_plant.png')
      ..writeAsBytesSync(
        base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII='),
      );
    await tester.pumpWidget(formPageForModelPreflight());
    await tester.pumpAndSettle();
    final nameField = find.byType(TextFormField).first;
    await tester.enterText(nameField, 'My plant');

    await _selectGalleryPhoto(tester, photo);
    expect(find.text('Identification model is not installed'), findsOneWidget);
    await tester.tap(find.text('Enter species manually'));
    await tester.pumpAndSettle();

    expect(tester.widget<TextFormField>(nameField).controller?.text, 'My plant');
    expect(find.byType(TextFormField), findsNWidgets(3));
    expect(find.byType(InlineCameraPreview), findsNothing);
  });

  testWidgets('adding a photo while identification is disabled does not prompt for a model', (tester) async {
    final photo = File('${supportDirectory.path}/photo_while_identification_disabled.png')
      ..writeAsBytesSync(
        base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII='),
      );
    await tester.pumpWidget(formPageForModelPreflight());
    await tester.pumpAndSettle();

    await _selectGalleryPhoto(tester, photo);

    expect(find.text('Identification model is not installed'), findsNothing);
  });

  testWidgets('checks model availability before launching add-plant camera', (tester) async {
    final settings = sl<SettingsController>();
    await settings.update(settings.settings.copyWith(plantIdentificationEnabled: true));
    final photo = File('${supportDirectory.path}/camera_plant.png')
      ..writeAsBytesSync(
        base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII='),
      );
    const channel = MethodChannel('plugins.flutter.io/image_picker');
    var pickerCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async {
      pickerCalls++;
      return photo.path;
    });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
    );

    await tester.pumpWidget(formPageForModelPreflight());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Camera'));
    await tester.pumpAndSettle();

    expect(find.text('Identification model is not installed'), findsOneWidget);
    expect(pickerCalls, 0);
  });

  testWidgets('missing model can open download flow without losing the plant form', (tester) async {
    final settings = sl<SettingsController>();
    await settings.update(settings.settings.copyWith(plantIdentificationEnabled: true));
    final photo = File('${supportDirectory.path}/download_plant.png')
      ..writeAsBytesSync(
        base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII='),
      );
    await tester.pumpWidget(formPageForModelPreflight());
    await tester.pumpAndSettle();
    final nameField = find.byType(TextFormField).first;
    await tester.enterText(nameField, 'My other plant');

    await _selectGalleryPhoto(tester, photo);
    expect(find.text('Identification model is not installed'), findsOneWidget);
    await tester.tap(find.text('Download model'));
    await tester.pumpAndSettle();

    expect(find.text('Model Information'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Download model'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(tester.widget<TextFormField>(nameField).controller?.text, 'My other plant');
    expect(find.byType(InlineCameraPreview), findsNothing);
  });
}

Widget formPageForModelPreflight() {
  return AppScope(
    settings: sl<SettingsController>(),
    services: sl(),
    child: const MaterialApp(
      locale: Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: PlantCollectionFormPage(),
    ),
  );
}

Future<void> _selectGalleryPhoto(WidgetTester tester, File photo) async {
  const channel = MethodChannel('plugins.flutter.io/image_picker');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    channel,
    (_) async => photo.path,
  );
  addTearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
  );

  await tester.tap(find.text('Add Photo'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Gallery'));
  await tester.pumpAndSettle();
}
