import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:openplants/pages/diagnosis/diagnosis_item_entity.dart';
import 'package:openplants/pages/symptom_logger/symptom_logger_datasource.dart';
import 'package:openplants/pages/symptom_logger/symptom_logger_item_entity.dart';
import 'package:openplants/pages/symptom_logger/symptom_logger_repository.dart';

void main() {
  late Directory tempDir;
  late SymptomLoggerRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    repository = SymptomLoggerRepository(dataSource: SymptomLoggerDataSource(prefs: prefs));
    tempDir = await Directory.systemTemp.createTemp('symptom_photos_test');
  });

  tearDown(() async {
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  File photo(String name) {
    final file = File('${tempDir.path}/$name.jpg')..writeAsBytesSync([1, 2, 3]);
    return file;
  }

  SymptomLogEntry entry({
    required String plantId,
    String? photoPath,
  }) {
    return SymptomLogEntry(
      id: '',
      plantId: plantId,
      symptomTypes: const [PlantSymptom.yellowingLeaves],
      severity: Severity.mild,
      affectedParts: const [AffectedPart.leaves],
      onsetTiming: OnsetTiming.today,
      photoPath: photoPath,
      createdAt: DateTime(2026),
    );
  }

  test('deleting an entry deletes its photo', () async {
    final file = photo('entry');
    final saved = await repository.logSymptom(entry(plantId: 'plant-1', photoPath: file.path));

    await repository.deleteEntry(saved.id);

    expect(file.existsSync(), isFalse);
    expect(await repository.getAllByPlant('plant-1'), isEmpty);
  });

  test('deleting a plant deletes its entry photos and draft photo', () async {
    final first = photo('first');
    final second = photo('second');
    final draft = photo('draft');
    await repository.logSymptom(entry(plantId: 'plant-1', photoPath: first.path));
    await repository.logSymptom(entry(plantId: 'plant-1', photoPath: second.path));
    await repository.saveDraft('plant-1', {'photoPath': draft.path});

    await repository.deleteEntriesForPlant('plant-1');

    expect(first.existsSync(), isFalse);
    expect(second.existsSync(), isFalse);
    expect(draft.existsSync(), isFalse);
    expect(await repository.getAllByPlant('plant-1'), isEmpty);
  });

  test('deleting a missing photo file does not fail', () async {
    final saved = await repository.logSymptom(
      entry(plantId: 'plant-1', photoPath: '${tempDir.path}/never-written.jpg'),
    );

    await expectLater(repository.deleteEntry(saved.id), completes);
  });

  test('deletePhoto removes an unreferenced file', () async {
    final file = photo('replaced');

    await repository.deletePhoto(file.path);

    expect(file.existsSync(), isFalse);
  });
}
