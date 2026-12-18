import 'package:flutter_test/flutter_test.dart';

import 'package:openplants/pages/plant_collection/plant_collection_item_entity.dart';

PlantEntity _plant({DateTime? deadAt}) {
  return PlantEntity(
    id: 'p1',
    name: 'Fern',
    deadAt: deadAt,
    createdAt: DateTime(2025),
    updatedAt: DateTime(2025),
  );
}

void main() {
  test('new plant is alive by default', () {
    expect(_plant().isDead, isFalse);
    expect(_plant().deadAt, isNull);
  });

  test('dead state round-trips through JSON', () {
    final dead = _plant(deadAt: DateTime(2026, 3, 4, 5, 6));
    final restored = PlantEntity.fromJson(dead.toJson());
    expect(restored.isDead, isTrue);
    expect(restored.deadAt, DateTime(2026, 3, 4, 5, 6));
  });

  test('alive state round-trips through JSON', () {
    final restored = PlantEntity.fromJson(_plant().toJson());
    expect(restored.isDead, isFalse);
  });

  test('legacy JSON without deadAt loads as alive', () {
    final json = _plant().toJson()..remove('deadAt');
    final restored = PlantEntity.fromJson(json);
    expect(restored.isDead, isFalse);
    expect(restored.deadAt, isNull);
  });

  test('copyWith clearDeadAt revives plant, preserving care status', () {
    final dead = _plant(deadAt: DateTime(2026))
        .copyWith(careStatus: CareStatus.needsAttention);
    final revived = dead.copyWith(clearDeadAt: true);
    expect(revived.isDead, isFalse);
    expect(revived.careStatus, CareStatus.needsAttention);
  });
}
