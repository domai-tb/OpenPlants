import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:openplants/core/app_scope.dart';
import 'package:openplants/core/injection.dart' as ic;
import 'package:openplants/core/settings.dart';
import 'package:openplants/l10n/l10n.dart';
import 'package:openplants/l10n/l10n_x.dart';
import 'package:openplants/pages/notifications/notification_settings_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SettingsController settings;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await ic.init();
    settings = ic.sl<SettingsController>();
  });

  group('NotificationSettingsPage', () {
    testWidgets('shows master toggle', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AppScope(
            settings: settings,
            services: ic.sl(),
            child: const NotificationSettingsPage(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Notifications disabled'), findsOneWidget);
      expect(find.text('Allow notifications'), findsOneWidget);
      expect(find.text('Open app settings'), findsOneWidget);
      expect(find.byType(SwitchListTile), findsWidgets);
    });
  });
}
