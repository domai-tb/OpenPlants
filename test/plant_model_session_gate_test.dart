import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_session_gate.dart';

void main() {
  test('waits for in-flight inference and closes session before model changes', () async {
    final gate = PlantModelSessionGate();
    final inferenceStarted = Completer<void>();
    final finishInference = Completer<void>();
    final events = <String>[];
    final inference = gate.inference(() async {
      events.add('inference started');
      inferenceStarted.complete();
      await finishInference.future;
      events.add('inference finished');
      return 1;
    });
    await inferenceStarted.future;

    final mutation = gate.change(
      closeSession: () async => events.add('session closed'),
      changeModel: () async {
        events.add('model changed');
        return 2;
      },
    );

    await expectLater(gate.inference(() async => 3), throwsStateError);
    expect(events, ['inference started']);

    finishInference.complete();

    expect(await inference, 1);
    expect(await mutation, 2);
    expect(events, ['inference started', 'inference finished', 'session closed', 'model changed']);
  });

  test('serializes concurrent model changes while keeping inference blocked', () async {
    final gate = PlantModelSessionGate();
    final firstStarted = Completer<void>();
    final finishFirst = Completer<void>();
    final events = <String>[];

    final first = gate.change(
      closeSession: () async => events.add('close first'),
      changeModel: () async {
        events.add('start first');
        firstStarted.complete();
        await finishFirst.future;
        events.add('finish first');
        return 1;
      },
    );
    await firstStarted.future;

    final second = gate.change(
      closeSession: () async => events.add('close second'),
      changeModel: () async {
        events.add('change second');
        return 2;
      },
    );

    await expectLater(gate.inference(() async => 3), throwsStateError);
    expect(events, ['close first', 'start first']);

    finishFirst.complete();

    expect(await first, 1);
    expect(await second, 2);
    expect(events, ['close first', 'start first', 'finish first', 'close second', 'change second']);
  });

  test('unblocks inference after a failed model change', () async {
    final gate = PlantModelSessionGate();

    await expectLater(
      gate.change(closeSession: () async {}, changeModel: () async => throw StateError('failed')),
      throwsStateError,
    );

    expect(await gate.inference(() async => 'available'), 'available');
  });
}
