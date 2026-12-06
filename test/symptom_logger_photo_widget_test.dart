import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:openplants/core/app_scope.dart';
import 'package:openplants/core/app_services.dart';
import 'package:openplants/core/settings.dart';
import 'package:openplants/l10n/l10n.dart';
import 'package:openplants/l10n/l10n_x.dart';
import 'package:openplants/pages/diagnosis/diagnosis_item_entity.dart';
import 'package:openplants/pages/symptom_logger/symptom_logger_item_entity.dart';
import 'package:openplants/pages/symptom_logger/symptom_logger_page.dart';
import 'package:openplants/pages/symptom_logger/symptom_logger_usecases.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('symptom_logger_widget_test');
  });

  tearDown(() async {
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  testWidgets('Remove Photo clears the saved path and deletes the file after save', (tester) async {
    final photo = File('${tempDir.path}/symptom.png')..writeAsBytesSync(img.encodePng(img.Image(width: 2, height: 2)));
    final usecases = _TestSymptomLoggerUseCases();
    final entry = SymptomLogEntry(
      id: 'entry-1',
      plantId: 'plant-1',
      symptomTypes: const [PlantSymptom.yellowingLeaves],
      severity: Severity.moderate,
      affectedParts: const [AffectedPart.leaves],
      onsetTiming: OnsetTiming.today,
      photoPath: photo.path,
      createdAt: DateTime(2026),
    );
    final settings = await SettingsController.load();

    await tester.pumpWidget(_buildApp(settings, usecases, entry));
    await tester.tap(find.text('Open form'));
    await tester.pumpAndSettle();
    await _openPhotoStep(tester);

    await tester.ensureVisible(find.text('Remove Photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove Photo'));
    await tester.pump();
    expect(photo.existsSync(), isTrue);
    expect(find.text('Add Photo'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Entry'));
    await tester.pumpAndSettle();

    expect(usecases.updatedEntry?.photoPath, isNull);
    expect(usecases.deletedPhotoPaths, [photo.path]);
    expect(photo.existsSync(), isFalse);
  });

  testWidgets('discarding a photo removal keeps the existing entry photo', (tester) async {
    final photo = File('${tempDir.path}/symptom.png')..writeAsBytesSync(img.encodePng(img.Image(width: 2, height: 2)));
    final usecases = _TestSymptomLoggerUseCases();
    final entry = SymptomLogEntry(
      id: 'entry-1',
      plantId: 'plant-1',
      symptomTypes: const [PlantSymptom.yellowingLeaves],
      severity: Severity.moderate,
      affectedParts: const [AffectedPart.leaves],
      onsetTiming: OnsetTiming.today,
      photoPath: photo.path,
      createdAt: DateTime(2026),
    );

    await tester.pumpWidget(_buildApp(await SettingsController.load(), usecases, entry));
    await tester.tap(find.text('Open form'));
    await tester.pumpAndSettle();
    await _openPhotoStep(tester);
    await tester.ensureVisible(find.text('Remove Photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove Photo'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    expect(photo.existsSync(), isTrue);
    expect(usecases.deletedPhotoPaths, isEmpty);
    expect(usecases.savedDrafts, isEmpty);
    expect(usecases.updatedEntry, isNull);
  });
}

Widget _buildApp(SettingsController settings, _TestSymptomLoggerUseCases usecases, SymptomLogEntry entry) {
  return AppScope(
    settings: settings,
    services: _TestServices(symptomLogger: usecases),
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SymptomLoggerPage(plantId: entry.plantId, entry: entry),
                ),
              ),
              child: const Text('Open form'),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _openPhotoStep(WidgetTester tester) async {
  for (var step = 0; step < 5; step++) {
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
  }
}

class _TestServices implements AppServices {
  @override
  final SymptomLoggerUseCases symptomLogger;

  _TestServices({required this.symptomLogger});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestSymptomLoggerUseCases implements SymptomLoggerUseCases {
  SymptomLogEntry? updatedEntry;
  final deletedPhotoPaths = <String>[];
  final savedDrafts = <Map<String, dynamic>>[];

  @override
  Future<void> saveDraft(String plantId, Map<String, dynamic> draft) async {
    savedDrafts.add(draft);
  }

  @override
  Future<void> updateSymptom(SymptomLogEntry entry) async {
    updatedEntry = entry;
  }

  @override
  Future<void> deletePhoto(String photoPath) async {
    deletedPhotoPaths.add(photoPath);
    final photo = File(photoPath);
    if (photo.existsSync()) await photo.delete();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
