import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:openplants/core/settings.dart';

void main() {
  group('Settings notification defaults', () {
    test('fromJson defaults notifications to true', () {
      final settings = Settings.fromJson({});
      expect(settings.notificationsEnabled, true);
      expect(settings.notifyDueTasks, true);
      expect(settings.notifyOverdueTasks, true);
    });

    test('fromJson preserves explicit false values', () {
      final settings = Settings.fromJson({
        'notificationsEnabled': false,
        'notifyDueTasks': false,
        'notifyOverdueTasks': false,
      });
      expect(settings.notificationsEnabled, false);
      expect(settings.notifyDueTasks, false);
      expect(settings.notifyOverdueTasks, false);
    });

    test('toJson includes notification fields', () {
      const settings = Settings(
        notificationsEnabled: false,
        notifyOverdueTasks: false,
      );
      final json = settings.toJson();
      expect(json['notificationsEnabled'], false);
      expect(json['notifyDueTasks'], true);
      expect(json['notifyOverdueTasks'], false);
    });

    test('copyWith preserves notification fields', () {
      const settings = Settings(
        notificationsEnabled: false,
        notifyDueTasks: false,
      );
      final updated = settings.copyWith(notificationsEnabled: true);
      expect(updated.notificationsEnabled, true);
      expect(updated.notifyDueTasks, false);
      expect(updated.notifyOverdueTasks, true);
    });

    test('round trip preserves notification settings', () {
      const settings = Settings(
        notificationsEnabled: false,
        notifyOverdueTasks: false,
      );
      final json = settings.toJson();
      final restored = Settings.fromJson(json);
      expect(restored.notificationsEnabled, false);
      expect(restored.notifyDueTasks, true);
      expect(restored.notifyOverdueTasks, false);
    });
  });

  group('SettingsController persistence', () {
    test('loads with default notification settings when no stored data', () async {
      SharedPreferences.setMockInitialValues({});
      final controller = await SettingsController.load();
      expect(controller.settings.notificationsEnabled, true);
      expect(controller.settings.notifyDueTasks, true);
      expect(controller.settings.notifyOverdueTasks, true);
    });

    test('persists notification settings changes', () async {
      SharedPreferences.setMockInitialValues({});
      final controller = await SettingsController.load();

      await controller.update(
        controller.settings.copyWith(
          notificationsEnabled: false,
          notifyDueTasks: false,
          notifyOverdueTasks: false,
        ),
      );

      final reloaded = await SettingsController.load();
      expect(reloaded.settings.notificationsEnabled, false);
      expect(reloaded.settings.notifyDueTasks, false);
      expect(reloaded.settings.notifyOverdueTasks, false);
    });

    test('reports a rejected settings write without changing in-memory settings', () async {
      final controller = await SettingsController.load(prefs: _RejectingPreferences());

      await expectLater(
        controller.update(controller.settings.copyWith(notificationsEnabled: false)),
        throwsA(isA<StateError>()),
      );
      expect(controller.settings.notificationsEnabled, true);
    });

    test('does not notify async listeners when settings persistence fails', () async {
      final controller = await SettingsController.load(prefs: _RejectingPreferences());
      var listenerCalled = false;
      controller.addAsyncListener((_, _) async {
        listenerCalled = true;
      });

      await expectLater(
        controller.update(controller.settings.copyWith(plantIdentificationEnabled: true)),
        throwsA(isA<StateError>()),
      );
      expect(listenerCalled, isFalse);
      expect(controller.settings.plantIdentificationEnabled, isFalse);
    });

    test('async listeners observe the persisted setting', () async {
      SharedPreferences.setMockInitialValues({});
      final controller = await SettingsController.load();
      var listenerObservedEnabledSetting = false;
      controller.addAsyncListener((_, _) async {
        listenerObservedEnabledSetting = controller.settings.plantIdentificationEnabled;
      });

      await controller.update(controller.settings.copyWith(plantIdentificationEnabled: true));

      expect(listenerObservedEnabledSetting, isTrue);
    });
  });
}

class _RejectingPreferences implements SharedPreferences {
  @override
  String? getString(String key) => null;

  @override
  Future<bool> setString(String key, String value) async => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
