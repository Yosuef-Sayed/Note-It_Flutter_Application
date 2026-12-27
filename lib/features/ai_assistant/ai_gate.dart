import 'dart:async';

/// Lets one model job run at a time.
///
/// Each model takes a large part of the memory an app may use. Two at once,
/// say a recording being transcribed while the editor rewrites a paragraph,
/// is how the system comes to close the app. Everything that loads a model
/// goes through here and waits for its turn.
class AiGate {
  AiGate._();
  static final instance = AiGate._();

  Future<void> _last = Future.value();
  int _waiting = 0;

  bool get isBusy => _waiting > 0;

  Future<T> run<T>(Future<T> Function() job) async {
    final before = _last;
    final done = Completer<void>();
    _last = done.future;
    final busy = _waiting++ > 0;
    try {
      if (busy) await before;
      return await job();
    } finally {
      _waiting--;
      done.complete();
    }
  }
}
