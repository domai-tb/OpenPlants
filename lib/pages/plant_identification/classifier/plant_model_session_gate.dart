import 'dart:async';

class PlantModelSessionGate {
  int _inFlight = 0;
  int _pendingChanges = 0;
  Completer<void>? _drained;
  Future<void> _changeTail = Future<void>.value();

  Future<T> inference<T>(Future<T> Function() run) async {
    if (_pendingChanges > 0) throw StateError('Model is changing');
    _inFlight++;
    try {
      return await run();
    } finally {
      _inFlight--;
      if (_inFlight == 0) _drained?.complete();
    }
  }

  Future<T> change<T>({required Future<void> Function() closeSession, required Future<T> Function() changeModel}) {
    final previous = _changeTail;
    final completed = Completer<void>();
    _changeTail = completed.future;
    _pendingChanges++;

    return _runChange(previous, closeSession, changeModel).whenComplete(() {
      _pendingChanges--;
      completed.complete();
    });
  }

  Future<T> _runChange<T>(
    Future<void> previous,
    Future<void> Function() closeSession,
    Future<T> Function() changeModel,
  ) async {
    await previous;
    final drained = _drained = Completer<void>();
    if (_inFlight == 0) drained.complete();

    try {
      await drained.future;
      await closeSession();
      return await changeModel();
    } finally {
      if (identical(_drained, drained)) _drained = null;
    }
  }
}
