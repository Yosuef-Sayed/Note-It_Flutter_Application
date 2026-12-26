import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:llamadart/llamadart.dart';
import 'package:path/path.dart' as p;

import '../../core/services/file_storage.dart';

/// Remembers a model's reading of its fixed instructions.
///
/// Reading them takes most of the time of a short answer: 20 to 40 seconds on
/// a slow phone. The result only depends on the model and the text, so it is
/// kept in a file (30 to 60 MB) and restored in a moment the next time.
class PromptMemory {
  PromptMemory(this._files);
  final FileStorage _files;

  Future<Directory> _dir() => _files.dir('warm');

  /// Has [engine] ready to continue after [prefix]. Never fails: without a
  /// usable file the model simply reads the instructions itself.
  ///
  /// [model] identifies the model file, [use] what the prefix is for; there
  /// is one file for each pair.
  Future<void> prepare(LlamaEngine engine, {required String model, required String use, required String prefix}) async {
    if (prefix.isEmpty || !engine.supportsStatePersistence) return;
    final File file;
    try {
      final id = await engine.stateIdentity();
      final key = sha256.convert(
        utf8.encode(
          [id.runtimeBuild, id.sessionFormatVersion, id.contextSize, id.contextConfigDigest, prefix].join('\u0000'),
        ),
      );
      final name = '$model-$use-${key.toString().substring(0, 16)}';
      file = File(p.join((await _dir()).path, name));
      if (await file.exists()) {
        await engine.stateLoadFile(file.path, tokenCapacity: id.contextSize);
        return;
      }
      await _forget('$model-$use-');
      await engine.scoreNextToken(prefix, topK: 1);
      // Renamed when complete: half a file must never be found next time.
      final part = '${file.path}.part';
      if (await engine.stateSaveFile(part, tokens: await engine.tokenize(prefix))) await File(part).rename(file.path);
    } on Exception {
      // Written by another version of the engine, or no space left.
      await _forget('$model-$use-');
    }
  }

  Future<void> _forget(String start) async {
    try {
      await for (final f in (await _dir()).list()) {
        if (p.basename(f.path).startsWith(start)) await f.delete();
      }
    } on FileSystemException {
      // Tried again the next time.
    }
  }

  /// When a model is deleted.
  Future<void> forget(String model) => _forget('$model-');
}
