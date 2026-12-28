/// The app's own errands outside itself: choosing a file, taking a picture,
/// sharing. The person hasn't left, so what is unlocked stays so for a short
/// while (see AppLock and VaultService).
abstract final class Errand {
  static const allowance = Duration(minutes: 2);

  static int _running = 0;
  static bool get running => _running > 0;

  static Future<T> run<T>(Future<T> Function() errand) async {
    _running++;
    try {
      return await errand();
    } finally {
      _running--;
    }
  }

  /// How long being away may last, given what was chosen.
  static Duration limit(Duration chosen, {required bool errand}) => errand && chosen < allowance ? allowance : chosen;
}
