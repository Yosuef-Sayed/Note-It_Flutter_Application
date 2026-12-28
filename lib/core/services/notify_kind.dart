/// What the app can notify about. Each has its own switch and its own sound.
enum NotifyKind {
  tasks('reminders', 'drop'),
  notes('notes', 'page'),
  cards('cards', 'pebble'),
  summary('summary', 'lantern'),
  alarms('alarms', 'reed'),
  focus('timers', 'oud'),
  captures('ai', 'lantern');

  const NotifyKind(this.channel, this.defaultSound);

  /// Android files each kind under a channel. A channel's sound can't be
  /// changed once it exists, so its id is this plus the sound.
  final String channel;
  final String defaultSound;
}

/// Sounds a notification can have: the phone's own, none, or one of the
/// app's (tool/make_sounds.py).
abstract final class NotifySound {
  static const system = 'system', silent = 'silent';
  static const own = ['drop', 'pebble', 'oud', 'reed', 'lantern', 'page'];
  static const all = [...own, system, silent];

  static String asset(String sound) => 'assets/sounds/notify_$sound.wav';
}
