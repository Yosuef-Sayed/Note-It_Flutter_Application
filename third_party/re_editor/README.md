# Re-Editor, changed for Nauta

> **This is a copy of [re_editor 0.10.0](https://pub.dev/packages/re_editor/versions/0.10.0) (MIT) with five changes.**
> Each is marked `Changed for Nauta` in the code. Pictures, example and tests are left out. When a new version is used,
> make the same changes there, or drop this folder if the package no longer needs them.

1. **No lost text while typing fast** (`lib/src/_code_input.dart`). The editor changes a line by itself: it closes
   brackets and quotes and starts new lines. The phone's keyboard hears about that a moment later, and letters typed in
   that moment arrive together with an out-of-date copy of the line. The package took that copy over, so everything
   typed in between was gone (`<html lang="en">` turned into `<html lang="</ti"`). Now such a letter is placed at the
   cursor and the keyboard is told the real text again. `test/features/code_typing_test.dart` types this way.
2. **Coloring a line doesn't lay out all the others again** (`forceRepaint` in `lib/src/_code_field.dart`).
3. **The cache of drawn lines has a limit** (`lib/src/_code_paragraph.dart`). It kept every version of every line that
   was typed.
4. **The blinking cursor stops when the editor is closed** (`lib/src/_code_editable.dart`). Its timer went on and ended
   in an error.
5. **Closing quotes** (`lib/src/_code_input.dart`). Typing the closing quote of a string steps over the one the editor
   had put there; it used to add two more. An apostrophe inside a word is just an apostrophe.
