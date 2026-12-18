import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:openplants/core/app_scope.dart';
import 'package:openplants/core/injection.dart';
import 'package:openplants/core/settings.dart';
import 'package:openplants/l10n/l10n.dart';
import 'package:openplants/l10n/l10n_x.dart';
import 'package:openplants/pages/plant_collection/plant_collection_detail_page.dart';
import 'package:openplants/pages/plant_collection/plant_collection_form_page.dart';
import 'package:openplants/pages/plant_collection/plant_collection_item_entity.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await sl.reset();
    await init();
  });

  tearDown(() async {
    await sl.reset();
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
      ..writeAsBytesSync(base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII='));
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
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => PlantCollectionDetailPage(plant: plant)),
                ),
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
    final plant = PlantEntity(
      id: 'plant-1',
      name: 'Edit Me',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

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
    await tester.scrollUntilVisible(find.widgetWithText(OutlinedButton, 'Delete Plant'), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.text('Delete Plant'), findsOneWidget);

    await tester.pumpWidget(form(null));
    await tester.pumpAndSettle();
    expect(find.text('Delete Plant'), findsNothing);
  });
}
