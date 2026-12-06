import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:openplants/pages/care_schedule/care_schedule_datasource.dart';
import 'package:openplants/pages/care_schedule/care_task.dart';
import 'package:openplants/pages/care_schedule/care_task_type.dart';
import 'package:openplants/pages/care_schedule/schedule_config.dart';
import 'package:openplants/pages/care_schedule/schedule_engine.dart';
import 'package:openplants/pages/care_schedule/species_care_profile.dart';
import 'package:openplants/pages/care_schedule/task_completion.dart';

void main() {
  const profile = SpeciesCareProfile(
    id: 'pothos',
    name: 'Pothos',
    defaultIntervals: {'watering': 7},
  );
  const watering = CareTaskType.builtIn(BuiltInTaskType.watering);

  late SharedPreferences prefs;
  late CareScheduleDataSource dataSource;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    dataSource = CareScheduleDataSource(prefs: prefs);
  });

  Future<void> addWateringHistory(String plantId, int count) async {
    for (var i = 0; i < count; i++) {
      await dataSource.addCompletion(
        TaskCompletion(
          taskType: watering,
          plantId: plantId,
          completedAt: DateTime(2026).add(Duration(days: i)),
        ),
      );
    }
  }

  CareTask wateringTask(List<TaskCompletion> history) {
    final tasks = ScheduleEngine.computeForPlant(
      input: PlantScheduleInput(
        plantId: 'plant-1',
        plantName: 'Pothos',
        config: ScheduleConfig.defaults(),
        profile: profile,
        completionHistory: history,
      ),
      today: DateTime(2026, 2),
    );
    return tasks.firstWhere((task) => task.taskType == watering);
  }

  test('keeps the newest completions and drops superseded ones', () async {
    await addWateringHistory('plant-1', 25);

    final completions = await dataSource.loadCompletions();

    expect(completions, hasLength(CareScheduleDataSource.maxCompletionsPerTask));
    final dates = completions.map((c) => c.completedAt).toList()..sort();
    expect(dates.first, DateTime(2026, 1, 6));
    expect(dates.last, DateTime(2026, 1, 25));
  });

  test('prunes each plant and task type independently', () async {
    await addWateringHistory('plant-1', 25);
    await addWateringHistory('plant-2', 3);

    final completions = await dataSource.loadCompletions();

    expect(completions.where((c) => c.plantId == 'plant-1'), hasLength(20));
    expect(completions.where((c) => c.plantId == 'plant-2'), hasLength(3));
  });

  test('computed due date is unchanged by pruning', () async {
    await addWateringHistory('plant-1', 25);
    final pruned = await dataSource.loadCompletions();

    final before = wateringTask(
      List.generate(
        25,
        (i) => TaskCompletion(
          taskType: watering,
          plantId: 'plant-1',
          completedAt: DateTime(2026).add(Duration(days: i)),
        ),
      ),
    );

    expect(wateringTask(pruned).dueDate, before.dueDate);
    expect(wateringTask(pruned).status, before.status);
  });

  test('pruning leaves user-authored collections untouched', () async {
    final seeded = {
      'plant_journal_v1': '[{"id":"journal-1"}]',
      'symptom_logs_v1': '[{"id":"symptom-1"}]',
      'diagnosis_results_v1': '[{"id":"diagnosis-1"}]',
      'metric_measurements_v1': '[{"id":"measurement-1"}]',
    };
    for (final entry in seeded.entries) {
      await prefs.setString(entry.key, entry.value);
    }

    await addWateringHistory('plant-1', 25);

    for (final entry in seeded.entries) {
      expect(prefs.getString(entry.key), entry.value, reason: entry.key);
    }
  });
}
