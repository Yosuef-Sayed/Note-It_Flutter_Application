import 'package:flutter/widgets.dart';

/// Undo and redo arrows that look the same in every language.
///
/// Flutter mirrors its own ones in right-to-left layouts. There the undo
/// button showed the arrow everyone knows as redo.
abstract final class InkIcons {
  static const undo = IconData(0xf0261, fontFamily: 'MaterialIcons');
  static const redo = IconData(0xf00e7, fontFamily: 'MaterialIcons');
}
