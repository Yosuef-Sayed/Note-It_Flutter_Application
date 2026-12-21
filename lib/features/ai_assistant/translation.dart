import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:llamadart/llamadart.dart';

import '../../core/di/injector.dart';
import '../../data/database/app_database.dart';
import '../model_management/device_profile.dart';
import '../model_management/model_manager.dart';
import 'ai_engines.dart';

/// Detects whether text is predominantly Arabic script.
abstract final class Lang {
  static String detect(String text) {
    var ar = 0, latin = 0;
    for (final r in text.runes) {
      if ((r >= 0x0600 && r <= 0x06FF) || (r >= 0x0750 && r <= 0x077F) || (r >= 0xFB50 && r <= 0xFEFF)) {
        ar++;
      } else if ((r >= 0x41 && r <= 0x5A) || (r >= 0x61 && r <= 0x7A)) {
        latin++;
      }
    }
    if (ar + latin == 0) return 'und';
    return ar / (ar + latin) >= 0.35 ? 'ar' : 'en';
  }
}

abstract interface class Translator {
  bool get available;

  /// Translates every string (order preserved). Must never return fewer
  /// items; on any failure the original strings are returned.
  Future<List<String>> translateAll(List<String> texts, {required String from, required String to});
}

/// Keeps names, numbers and personal glossary terms intact across
/// translation by swapping them for opaque markers and restoring them.
class TermShield {
  TermShield(this.glossary);

  /// (arabic, english) pairs, longest first.
  final List<(String, String)> glossary;
  final _restore = <String, String>{};
  int _n = 0;

  String _mark(String replacement) {
    final key = '⟦${++_n}⟧';
    _restore[key] = replacement;
    return key;
  }

  String protect(String text, {required String from}) {
    var s = text;
    for (final (ar, en) in glossary) {
      final src = from == 'ar' ? ar : en;
      final dst = from == 'ar' ? en : ar;
      if (src.isEmpty || !s.contains(src)) continue;
      s = s.replaceAll(src, _mark(dst));
    }
    // Numbers (incl. times like 5:30 and dates like 24/12) are kept verbatim,
    // normalized to ASCII digits.
    s = s.replaceAllMapped(RegExp(r'[0-9٠-٩۰-۹]+([:/.,][0-9٠-٩۰-۹]+)*'), (m) => _mark(_ascii(m[0]!)));
    return s;
  }

  String restore(String text) {
    var s = text;
    _restore.forEach((k, v) => s = s.replaceAll(k, v));
    // A marker the model dropped can't be restored; strip leftovers.
    return s.replaceAll(RegExp(r'⟦\d+⟧'), '').trim();
  }

  static String _ascii(String s) => String.fromCharCodes(
    s.runes.map((r) {
      if (r >= 0x0660 && r <= 0x0669) return 0x30 + r - 0x0660;
      if (r >= 0x06F0 && r <= 0x06F9) return 0x30 + r - 0x06F0;
      return r;
    }),
  );
}

/// Arabic ↔ English translation with a local Hala (LFM2) GGUF model via
/// llama.cpp. Loaded only for the duration of a job and released before the
/// organizer model loads.
class HalaTranslator implements Translator {
  HalaTranslator(this._models);
  final ModelManager _models;

  @override
  bool get available => _models.activeTranslator != null;

  Future<List<(String, String)>> _glossary() async {
    if (!sl.isRegistered<AppDatabase>()) return const [];
    final db = sl<AppDatabase>();
    final rows = await (db.select(db.glossaryEntries)..orderBy([(g) => OrderingTerm.desc(g.id)])).get();
    final list = [for (final r in rows) (r.arabic.trim(), r.english.trim())];
    list.sort((a, b) => b.$1.length.compareTo(a.$1.length));
    return list;
  }

  @override
  Future<List<String>> translateAll(List<String> texts, {required String from, required String to}) async {
    if (texts.every((t) => t.trim().isEmpty)) return texts;
    final spec = _models.activeTranslator;
    if (spec == null) throw const AiUnavailable(AiUnavailableReason.noTranslatorModel);
    final live = await _models.device.refresh();
    if (!MemoryPolicy.canLoadNow(spec, live)) throw const AiUnavailable(AiUnavailableReason.insufficientMemory);
    final path = await _models.pathFor(spec);
    if (!await File(path).exists()) throw const AiUnavailable(AiUnavailableReason.noTranslatorModel);
    final threads = math.max(2, math.min(6, live.cores - 2));
    final engine = await LlamaEngine.load(
      LlamaModel(ModelSource.path(path)),
      params: ModelParams(contextSize: 4096, numberOfThreads: threads, numberOfThreadsBatch: threads, gpuLayers: 0, preferredBackend: GpuBackend.cpu),
    );
    final glossary = await _glossary();
    final target = to == 'ar' ? 'Arabic' : 'English';
    final source = from == 'ar' ? 'Arabic (including Egyptian colloquial)' : 'English';
    try {
      final out = <String>[];
      for (final text in texts) {
        if (text.trim().isEmpty) {
          out.add(text);
          continue;
        }
        final shield = TermShield(glossary);
        final protected = shield.protect(text, from: from);
        try {
          final reply = await engine
              .create(
                [
                  LlamaChatMessage.fromText(
                    role: LlamaChatRole.system,
                    text:
                        'You are a precise translator. Translate the user message from $source to $target. '
                        'Keep the meaning, tone and every detail. Keep markers like ⟦1⟧ exactly as they are. '
                        'Do not add explanations. Output only the translation.',
                  ),
                  LlamaChatMessage.fromText(role: LlamaChatRole.user, text: protected),
                ],
                params: GenerationParams(maxTokens: math.min(1500, protected.length * 2 + 64), temp: 0.1, topP: 0.9),
              )
              .text();
          final restored = shield.restore(reply);
          out.add(restored.isEmpty ? text : restored);
        } catch (_) {
          out.add(text); // never lose content
        }
      }
      return out;
    } finally {
      await engine.dispose();
    }
  }
}
