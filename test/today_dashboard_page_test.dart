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
import 'package:openplants/pages/home/widgets/page_navigation_animation.dart';
import 'package:openplants/pages/plant_collection/plant_collection_item_entity.dart';
import 'package:openplants/pages/plant_collection/plant_collection_repository.dart';
import 'package:openplants/pages/today_dashboard/today_dashboard_page.dart';
import 'package:openplants/widgets/app_search_bar.dart';

void main() {
  late Directory supportDirectory;
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUpAll(() async {
    supportDirectory = await Directory.systemTemp.createTemp('today_dashboard_page_test_');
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

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'plant_collection_v1': jsonEncode([
        {
          'id': 'plant-1',
          'name': 'Dashboard Plant',
          'careStatus': 'happy',
          'createdAt': DateTime(2026).toIso8601String(),
          'updatedAt': DateTime(2026).toIso8601String(),
          'photos': <Map<String, dynamic>>[],
        },
      ]),
    });
  });

  Widget buildPage() {
    return AppScope(
      settings: sl<SettingsController>(),
      services: sl(),
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TodayDashboardPage(
          mainNavigatorKey: GlobalKey<NavigatorState>(),
          pageEntryAnimationKey: GlobalKey<AnimatedEntryState>(),
          pageExitAnimationKey: GlobalKey<AnimatedExitState>(),
        ),
      ),
    );
  }

  group('TodayDashboardPage collection controls', () {
    testWidgets('shows collection title, search toggle, and filter chips', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();

      expect(find.text('Plant Collection'), findsOneWidget);
      expect(find.widgetWithIcon(IconButton, Icons.search), findsOneWidget);
      expect(find.byType(AppSearchBar), findsNothing);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Needs Water'), findsOneWidget);
      expect(find.text('Needs Fertilizer'), findsOneWidget);
    });

    testWidgets('Dead chip shows only dead plants and All returns to alive', (tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await sl<PlantCollectionRepository>().replaceAllPlants([
        PlantEntity(id: 'alive-1', name: 'Alive One', createdAt: DateTime(2026), updatedAt: DateTime(2026)),
        PlantEntity(
          id: 'dead-1',
          name: 'Dead One',
          deadAt: DateTime(2026, 2),
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      ]);

      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();
      expect(find.text('Alive One'), findsOneWidget);
      expect(find.text('Dead One'), findsNothing);

      await tester.tap(find.text('Dead'));
      await tester.pumpAndSettle();
      expect(find.text('Dead One'), findsOneWidget);
      expect(find.text('Alive One'), findsNothing);

      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('Alive One'), findsOneWidget);
      expect(find.text('Dead One'), findsNothing);
    });

    testWidgets('search toggle shows and closes AppSearchBar', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithIcon(IconButton, Icons.search));
      await tester.pump();

      expect(find.byType(AppSearchBar), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget);

      await tester.tap(find.widgetWithIcon(IconButton, Icons.close));
      await tester.pump();

      expect(find.byType(AppSearchBar), findsNothing);
      expect(find.widgetWithIcon(IconButton, Icons.search), findsOneWidget);
    });
  });
}
