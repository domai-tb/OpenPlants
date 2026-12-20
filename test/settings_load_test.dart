import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:openplants/core/exceptions.dart';
import 'package:openplants/core/settings.dart';

void main() {
  const key = 'app_settings_json_v1';

  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('malformed settings are reported and preserved', () async {
    const raw = 'not valid json{{';
    await prefs.setString(key, raw);

    final controller = await SettingsController.load(prefs: prefs);

    expect(controller.loadFailure, isA<CollectionDecodeFailure>());
    expect(controller.loadFailure!.collection, key);
    expect(controller.settings.didCompleteOnboarding, isFalse);
    expect(prefs.getString(key), raw);
  });

  test('wrong top-level shape is reported and preserved', () async {
    final raw = jsonEncode(['not', 'an', 'object']);
    await prefs.setString(key, raw);

    final controller = await SettingsController.load(prefs: prefs);

    expect(controller.loadFailure, isA<CollectionShapeFailure>());
    expect(prefs.getString(key), raw);
  });

  test('a missing field keeps every other stored field', () async {
    await prefs.setString(key, jsonEncode({'didCompleteOnboarding': true}));

    final controller = await SettingsController.load(prefs: prefs);

    expect(controller.loadFailure, isNull);
    expect(controller.settings.didCompleteOnboarding, isTrue);
    expect(controller.settings.localeCode, isNull);
    expect(controller.settings.temperatureUnit, TemperatureUnit.celsius);
    expect(controller.settings.notificationsEnabled, isTrue);
  });

  test('a wrong-typed field falls back without discarding the rest', () async {
    await prefs.setString(
      key,
      jsonEncode({'didCompleteOnboarding': 'yes', 'localeCode': 'de', 'useDarkmode': true}),
    );

    final controller = await SettingsController.load(prefs: prefs);

    expect(controller.loadFailure, isNull);
    expect(controller.settings.didCompleteOnboarding, isFalse);
    expect(controller.settings.localeCode, 'de');
    expect(controller.settings.useDarkmode, isTrue);
  });

  test('an update after a decode failure writes a value that loads cleanly', () async {
    await prefs.setString(key, 'not valid json{{');
    final failed = await SettingsController.load(prefs: prefs);
    expect(failed.loadFailure, isNotNull);

    await failed.update(failed.settings.copyWith(didCompleteOnboarding: true));

    final reloaded = await SettingsController.load(prefs: prefs);
    expect(reloaded.loadFailure, isNull);
    expect(reloaded.settings.didCompleteOnboarding, isTrue);
  });
}
