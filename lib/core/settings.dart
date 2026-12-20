import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:openplants/core/exceptions.dart';

enum TemperatureUnit { celsius, fahrenheit }

typedef SettingsChangeListener = Future<void> Function(Settings previous, Settings next);

class SettingsController with ChangeNotifier {
  static const String _prefsKey = 'app_settings_json_v1';

  final SharedPreferences _prefs;
  final List<SettingsChangeListener> _asyncListeners = [];
  Settings _settings;

  /// Classified failure from the last [load], or null when settings decoded.
  ///
  /// The stored raw value is left untouched when this is set; the next explicit
  /// [update] replaces it with a complete valid value.
  final CollectionPersistenceFailure? loadFailure;

  SettingsController._(this._prefs, this._settings, {this.loadFailure});

  static Future<SettingsController> load({SharedPreferences? prefs}) async {
    final preferences = prefs ?? await SharedPreferences.getInstance();

    final raw = preferences.getString(_prefsKey);
    var settings = const Settings();
    CollectionPersistenceFailure? failure;

    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map) {
          failure = CollectionShapeFailure(collection: _prefsKey);
        } else {
          settings = Settings.fromJson(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {
        failure = CollectionDecodeFailure(collection: _prefsKey);
      }
    }

    if (failure != null) {
      debugPrint('Failed to decode "$_prefsKey": ${failure.collection}');
    }

    return SettingsController._(preferences, settings, loadFailure: failure);
  }

  Settings get settings => _settings;

  void addAsyncListener(SettingsChangeListener listener) => _asyncListeners.add(listener);

  void removeAsyncListener(SettingsChangeListener listener) => _asyncListeners.remove(listener);

  Future<void> update(Settings newSettings) async {
    final previous = _settings;
    final raw = jsonEncode(newSettings.toJson());
    final saved = await _prefs.setString(_prefsKey, raw);
    if (!saved) throw StateError('Failed to persist "$_prefsKey" to SharedPreferences.');

    _settings = newSettings;
    notifyListeners();

    if (previous.plantIdentificationEnabled != newSettings.plantIdentificationEnabled) {
      final pending = <Future<void>>[];
      for (final listener in List<SettingsChangeListener>.of(_asyncListeners)) {
        pending.add(listener(previous, newSettings));
      }
      await Future.wait(pending);
    }
  }
}

class Settings {
  static const Object _noChange = Object();

  final bool useSystemDarkmode;
  final bool useDarkmode;
  final bool useSystemTextScaling;
  final bool didCompleteOnboarding;
  final bool plantIdentificationEnabled;
  final String? localeCode;
  final TemperatureUnit temperatureUnit;
  final bool notificationsEnabled;
  final bool notifyDueTasks;
  final bool notifyOverdueTasks;

  const Settings({
    this.useSystemDarkmode = true,
    this.useDarkmode = false,
    this.useSystemTextScaling = true,
    this.didCompleteOnboarding = false,
    this.plantIdentificationEnabled = false,
    this.localeCode,
    this.temperatureUnit = TemperatureUnit.celsius,
    this.notificationsEnabled = true,
    this.notifyDueTasks = true,
    this.notifyOverdueTasks = true,
  });

  Settings copyWith({
    bool? useSystemDarkmode,
    bool? useDarkmode,
    bool? useSystemTextScaling,
    bool? didCompleteOnboarding,
    bool? plantIdentificationEnabled,
    Object? localeCode = _noChange,
    TemperatureUnit? temperatureUnit,
    bool? notificationsEnabled,
    bool? notifyDueTasks,
    bool? notifyOverdueTasks,
  }) {
    return Settings(
      useSystemDarkmode: useSystemDarkmode ?? this.useSystemDarkmode,
      useDarkmode: useDarkmode ?? this.useDarkmode,
      useSystemTextScaling: useSystemTextScaling ?? this.useSystemTextScaling,
      didCompleteOnboarding: didCompleteOnboarding ?? this.didCompleteOnboarding,
      plantIdentificationEnabled: plantIdentificationEnabled ?? this.plantIdentificationEnabled,
      localeCode: identical(localeCode, _noChange) ? this.localeCode : localeCode as String?,
      temperatureUnit: temperatureUnit ?? this.temperatureUnit,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      notifyDueTasks: notifyDueTasks ?? this.notifyDueTasks,
      notifyOverdueTasks: notifyOverdueTasks ?? this.notifyOverdueTasks,
    );
  }

  factory Settings.fromJson(Map<String, dynamic> json) {
    const defaults = Settings();
    final localeCode = json['localeCode'];
    final temperatureUnit = json['temperatureUnit'];

    bool boolOr(String key, {required bool fallback}) {
      final value = json[key];
      return value is bool ? value : fallback;
    }

    return Settings(
      useSystemDarkmode: boolOr('useSystemDarkmode', fallback: defaults.useSystemDarkmode),
      useDarkmode: boolOr('useDarkmode', fallback: defaults.useDarkmode),
      useSystemTextScaling: boolOr('useSystemTextScaling', fallback: defaults.useSystemTextScaling),
      didCompleteOnboarding: boolOr('didCompleteOnboarding', fallback: defaults.didCompleteOnboarding),
      plantIdentificationEnabled: boolOr('plantIdentificationEnabled', fallback: defaults.plantIdentificationEnabled),
      localeCode: localeCode is String ? localeCode : defaults.localeCode,
      temperatureUnit: temperatureUnit == 'fahrenheit' ? TemperatureUnit.fahrenheit : defaults.temperatureUnit,
      notificationsEnabled: boolOr('notificationsEnabled', fallback: defaults.notificationsEnabled),
      notifyDueTasks: boolOr('notifyDueTasks', fallback: defaults.notifyDueTasks),
      notifyOverdueTasks: boolOr('notifyOverdueTasks', fallback: defaults.notifyOverdueTasks),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'useSystemDarkmode': useSystemDarkmode,
      'useDarkmode': useDarkmode,
      'useSystemTextScaling': useSystemTextScaling,
      'didCompleteOnboarding': didCompleteOnboarding,
      'plantIdentificationEnabled': plantIdentificationEnabled,
      'localeCode': localeCode,
      'temperatureUnit': temperatureUnit == TemperatureUnit.fahrenheit ? 'fahrenheit' : 'celsius',
      'notificationsEnabled': notificationsEnabled,
      'notifyDueTasks': notifyDueTasks,
      'notifyOverdueTasks': notifyOverdueTasks,
    };
  }
}
