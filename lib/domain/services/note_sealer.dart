/// Marks encrypted text, so it is never mistaken for something written.
const sealedTextPrefix = 'nit-sealed-v1:';

bool isSealedText(String s) => s.startsWith(sealedTextPrefix);

/// Encrypts what belongs to locked notes. The storage layer only knows this
/// much about the private space: whether it is open, and how to ask.
abstract interface class NoteSealer {
  bool get isOpen;

  /// Throws [PrivateSpaceClosed] when the space isn't open.
  String seal(String text);

  /// Null when the space is closed or the text is damaged.
  String? unseal(String sealed);

  Future<void> sealFile(String from, String to);
  Future<void> unsealFile(String from, String to);
}

class PrivateSpaceClosed implements Exception {
  const PrivateSpaceClosed();
}

/// Before a private space exists there is nothing to open.
class NoSealer implements NoteSealer {
  const NoSealer();
  @override
  bool get isOpen => false;
  @override
  String seal(String text) => throw const PrivateSpaceClosed();
  @override
  String? unseal(String sealed) => null;
  @override
  Future<void> sealFile(String from, String to) => throw const PrivateSpaceClosed();
  @override
  Future<void> unsealFile(String from, String to) => throw const PrivateSpaceClosed();
}
