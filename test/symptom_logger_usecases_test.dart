import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:openplants/pages/diagnosis/auto_diagnosis_service.dart';
import 'package:openplants/pages/diagnosis/diagnosis_datasource.dart';
import 'package:openplants/pages/diagnosis/diagnosis_result_entity.dart';
import 'package:openplants/pages/diagnosis/diagnosis_item_entity.dart';
import 'package:openplants/pages/diagnosis/diagnosis_repository.dart';
import 'package:openplants/pages/diagnosis/diagnosis_usecases.dart';
import 'package:openplants/pages/plant_collection/plant_collection_datasource.dart';
import 'package:openplants/pages/plant_collection/plant_collection_repository.dart';
import 'package:openplants/pages/plant_collection/plant_collection_item_entity.dart';
import 'package:openplants/pages/plant_collection/plant_collection_usecases.dart';
import 'package:openplants/pages/symptom_logger/symptom_logger_datasource.dart';
import 'package:openplants/pages/symptom_logger/symptom_logger_item_entity.dart';
import 'package:openplants/pages/symptom_logger/symptom_logger_repository.dart';
import 'package:openplants/pages/symptom_logger/symptom_logger_usecases.dart';

void main() {
  test('logSymptom waits for diagnosis persistence and returns the linked entry', () async {
    SharedPreferences.setMockInitialValues({});
    final diagnosisEngine = DiagnosisEngine();
    final diagnosisRepository = DiagnosisRepository(
      engine: diagnosisEngine,
      dataSource: DiagnosisDataSource(),
    );
    final autoDiagnosis = AutoDiagnosisService(
      repository: diagnosisRepository,
      engine: diagnosisEngine,
    );
    final symptomDataSource = SymptomLoggerDataSource();
    final useCases = SymptomLoggerUseCases(
      repository: SymptomLoggerRepository(dataSource: symptomDataSource),
      plantCollection: PlantCollectionUsecases(
        repository: PlantCollectionRepository(dataSource: PlantCollectionDataSource()),
      ),
      autoDiagnosis: autoDiagnosis,
    );
    final entry = SymptomLogEntry(
      id: '',
      plantId: 'plant-1',
      symptomTypes: const [PlantSymptom.yellowingLeaves, PlantSymptom.droopingWilt],
      severity: Severity.moderate,
      affectedParts: const [AffectedPart.leaves],
      onsetTiming: OnsetTiming.today,
      createdAt: DateTime(2026),
    );

    final savedEntry = await useCases.logSymptom(entry);

    expect(savedEntry.diagnosisResultId, isNotNull);
    final persistedEntry = (await symptomDataSource.loadAllEntries()).single;
    final diagnosis = await diagnosisRepository.getResultById(savedEntry.diagnosisResultId!);
    expect(persistedEntry.diagnosisResultId, savedEntry.diagnosisResultId);
    expect(diagnosis?.symptomLogEntryId, savedEntry.id);
  });

  test('diagnosis failure does not report failure after the symptom is saved', () async {
    SharedPreferences.setMockInitialValues({});
    final symptomDataSource = SymptomLoggerDataSource();
    final useCases = SymptomLoggerUseCases(
      repository: SymptomLoggerRepository(dataSource: symptomDataSource),
      plantCollection: PlantCollectionUsecases(
        repository: PlantCollectionRepository(dataSource: PlantCollectionDataSource()),
      ),
      autoDiagnosis: _FailingAutoDiagnosisService(),
    );
    final entry = SymptomLogEntry(
      id: '',
      plantId: 'plant-1',
      symptomTypes: const [PlantSymptom.yellowingLeaves],
      severity: Severity.moderate,
      affectedParts: const [AffectedPart.leaves],
      onsetTiming: OnsetTiming.today,
      createdAt: DateTime(2026),
    );

    final savedEntry = await useCases.logSymptom(entry);

    expect(savedEntry.id, isNotEmpty);
    expect(savedEntry.diagnosisResultId, isNull);
    expect((await symptomDataSource.loadAllEntries()).single.id, savedEntry.id);
  });

  test('severe symptom does not mutate a dead plant', () async {
    SharedPreferences.setMockInitialValues({});
    final plantDataSource = PlantCollectionDataSource();
    final deadPlant = PlantEntity(
      id: 'plant-1',
      name: 'Dead Fern',
      deadAt: DateTime(2026),
      createdAt: DateTime(2025),
      updatedAt: DateTime(2025),
    );
    await plantDataSource.savePlants([deadPlant]);
    final useCases = SymptomLoggerUseCases(
      repository: SymptomLoggerRepository(dataSource: SymptomLoggerDataSource()),
      plantCollection: PlantCollectionUsecases(
        repository: PlantCollectionRepository(dataSource: plantDataSource),
      ),
    );
    final entry = SymptomLogEntry(
      id: '',
      plantId: 'plant-1',
      symptomTypes: const [PlantSymptom.yellowingLeaves],
      severity: Severity.severe,
      affectedParts: const [AffectedPart.leaves],
      onsetTiming: OnsetTiming.today,
      createdAt: DateTime(2026),
    );

    await useCases.logSymptom(entry);

    final stored = (await plantDataSource.loadPlants()).single;
    expect(stored.isDead, isTrue);
    expect(stored.careStatus, CareStatus.happy);
  });
}

class _FailingAutoDiagnosisService implements AutoDiagnosisService {
  @override
  Future<String?> diagnoseAndSave(SymptomLogEntry entry) async => throw StateError('diagnosis unavailable');

  @override
  Future<DiagnosisResultEntity?> getLatestDiagnosis(String plantId) async => null;
}
