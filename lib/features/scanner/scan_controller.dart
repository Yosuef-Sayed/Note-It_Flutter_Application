import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../core/di/injector.dart';
import '../../core/services/file_storage.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../ai_assistant/ai_engines.dart';
import 'page_image.dart';
import 'page_reader.dart';
import 'page_text.dart';

/// One photographed page and how it is to be cut and cleaned.
class ScanPage {
  ScanPage({
    required this.source,
    required this.width,
    required this.height,
    required this.quad,
    required this.found,
    this.turns = 0,
    this.look = PageLook.clean,
    this.result,
  });

  /// The app's own copy of the photo.
  final File source;
  final int width, height;
  final Quad quad;

  /// The page's edges were recognized; otherwise the whole photo is used
  /// until the person says where the page is.
  final bool found;
  final int turns;
  final PageLook look;

  /// The straightened, cleaned page; null while it is being made.
  final File? result;

  ScanPage copyWith({Quad? quad, int? turns, PageLook? look, File? result}) => ScanPage(
    source: source,
    width: width,
    height: height,
    quad: quad ?? this.quad,
    found: found || quad != null,
    turns: turns ?? this.turns,
    look: look ?? this.look,
    // Any other change makes the old result wrong.
    result: result,
  );
}

/// How the scanner was opened. With [onInsert] the text goes into an open
/// note; without it, the scanner makes notes and tasks of its own.
class ScanArgs {
  const ScanArgs({required this.onInsert});

  /// Receives the rich text and, when the pages are to be kept, a function
  /// that adds them to a note.
  final Future<void> Function(List<Map<String, Object?>> text, Future<List<Attachment>> Function(String noteId)? attach)
  onInsert;
}

enum ScanStage { pages, reading, review, sort }

/// Why there is nothing to review.
enum ScanProblem { emptyPage, stopped, noModel, memory, failed }

class ScanController extends GetxController {
  ScanController(this._reader, {FileStorage? files}) : _files = files ?? sl<FileStorage>();
  final PageReader _reader;
  final FileStorage _files;

  final pages = <ScanPage>[].obs;
  final current = 0.obs;
  final adding = false.obs;
  final stage = ScanStage.pages.obs;

  /// What has been read so far, and how far that is.
  final reading = Rx<({int page, int part, int parts, String text})>((page: 0, part: 0, parts: 1, text: ''));
  final problem = Rxn<ScanProblem>();
  List<String> texts = const [];

  int _run = 0, _name = 0;
  Directory? _dir;
  Future<Directory>? _making;

  static final _open = <String>{};

  /// A folder of its own for every scan. Pictures are cached by their path, so
  /// a second scan with the same names would show the pages of the first.
  Future<Directory> _folder() => _making ??= () async {
    final all = await _files.dir(p.join('tmp', 'scan'));
    final mine = await Directory(p.join(all.path, const Uuid().v4())).create();
    _open.add(p.basename(mine.path));
    // Left over from a scan the system interrupted.
    await for (final f in all.list()) {
      if (_open.contains(p.basename(f.path))) continue;
      try {
        await f.delete(recursive: true);
      } on FileSystemException {
        // The scan it belonged to is clearing it right now.
      }
    }
    return _dir = mine;
  }();

  @override
  void onClose() {
    _run++;
    final d = _dir;
    if (d != null) {
      _open.remove(p.basename(d.path));
      unawaited(d.delete(recursive: true).then<void>((_) {}, onError: (_) {}));
    }
    super.onClose();
  }

  // --------------------------------------------------------------- pages

  /// Adds photos; returns how many could not be opened.
  Future<int> add(List<String> paths) async {
    adding.value = true;
    var failed = 0;
    try {
      for (final path in paths) {
        try {
          final to = p.join((await _folder()).path, 'photo${_name++}${p.extension(path)}');
          final copy = await _files.usePicked(path, (path) => File(path).copy(to));
          final pixels = await loadPixels(copy);
          final quad = await _find(pixels);
          final page = ScanPage(
            source: copy,
            width: pixels.width,
            height: pixels.height,
            quad: quad ?? Quad.whole,
            found: quad != null,
          );
          pages.add(page);
          current.value = pages.length - 1;
          await _make(page, pixels);
        } on Exception {
          failed++;
        }
      }
    } finally {
      adding.value = false;
    }
    return failed;
  }

  Future<void> change(int i, {Quad? quad, int? turns, PageLook? look}) async {
    final page = pages[i] = pages[i].copyWith(quad: quad, turns: turns, look: look);
    await _make(page, await loadPixels(page.source));
  }

  void remove(int i) {
    pages.removeAt(i);
    if (current.value >= pages.length) current.value = math.max(0, pages.length - 1);
  }

  /// [to] is the page's place once it has been taken out.
  void move(int from, int to) {
    final page = pages.removeAt(from);
    pages.insert(to, page);
  }

  // Static, so that the isolate is handed the pixels and not the controller.
  static Future<Quad?> _find(Pixels p) => Isolate.run(() => findPage(p));
  static Future<Uint8List> _render(Pixels p, Quad quad, int turns, PageLook look) =>
      Isolate.run(() => _jpeg(applyLook(straighten(p, quad, turns: turns), look)));
  static Future<List<Uint8List>> _parts(Pixels p, Quad quad, int turns, int max) =>
      Isolate.run(() => prepare(p, quad, turns, max));

  Future<void> _make(ScanPage page, Pixels pixels) async {
    final bytes = await _render(pixels, page.quad, page.turns, page.look);
    final file = await File(p.join((await _folder()).path, 'page${_name++}.jpg')).writeAsBytes(bytes);
    // Changed or removed again meanwhile: a newer run makes that one.
    final at = pages.indexWhere((x) => identical(x, page));
    if (at >= 0) pages[at] = page.copyWith(result: file);
  }

  static Uint8List _jpeg(Pixels p, {int quality = 88}) => img.encodeJpg(
    img.Image.fromBytes(width: p.width, height: p.height, bytes: p.rgba.buffer, numChannels: 4),
    quality: quality,
  );

  /// The photo's pixels, upright and at a workable size. The system decodes
  /// it, so every format the phone knows is fine.
  static Future<Pixels> loadPixels(File f, {int maxSide = 2600}) async {
    final buffer = await ui.ImmutableBuffer.fromFilePath(f.path);
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (w, h) {
        final k = math.min(1.0, maxSide / math.max(w, h));
        return ui.TargetImageSize(width: (w * k).round(), height: (h * k).round());
      },
    );
    final image = (await codec.getNextFrame()).image;
    final data = (await image.toByteData())!.buffer.asUint8List();
    final (w, h) = (image.width, image.height);
    image.dispose();
    codec.dispose();
    // Transparent parts lie on white paper.
    for (var i = 3; i < data.length; i += 4) {
      final rest = 255 - data[i];
      if (rest == 0) continue;
      data
        ..[i - 3] += rest
        ..[i - 2] += rest
        ..[i - 1] += rest
        ..[i] = 255;
    }
    return Pixels(w, h, data);
  }

  // ------------------------------------------------------------- reading

  /// Reads all pages. The result is in [texts] once [stage] is review;
  /// otherwise [problem] says what went wrong.
  Future<void> read() async {
    final run = ++_run;
    bool stopped() => run != _run;
    problem.value = null;
    reading.value = (page: 0, part: 0, parts: 1, text: '');
    stage.value = ScanStage.reading;
    try {
      final max = _reader.maxTokens;
      final all = <List<Uint8List>>[];
      for (final page in [...pages]) {
        all.add(await _parts(await loadPixels(page.source), page.quad, page.turns, max));
        if (stopped()) return;
      }
      if (all.every((parts) => parts.isEmpty)) return _fail(ScanProblem.emptyPage);
      final result = await _reader.read(
        all,
        stopped: stopped,
        onText: (page, part, text) {
          if (!stopped()) reading.value = (page: page, part: part, parts: all[page].length, text: text);
        },
      );
      if (stopped()) return;
      if (result.every((t) => t.trim().isEmpty)) return _fail(ScanProblem.emptyPage);
      texts = result;
      stage.value = ScanStage.review;
    } on ReadingStopped {
      return;
    } on AiUnavailable catch (e) {
      if (!stopped()) {
        _fail(e.reason == AiUnavailableReason.insufficientMemory ? ScanProblem.memory : ScanProblem.noModel);
      }
    } on Exception catch (e) {
      // The type only: the message could contain what is on the page.
      if (kDebugMode) debugPrint('scan failed: ${e.runtimeType}');
      if (!stopped()) _fail(ScanProblem.failed);
    }
  }

  void _fail(ScanProblem why) {
    problem.value = why;
    stage.value = ScanStage.pages;
  }

  void stop() {
    _run++;
    stage.value = ScanStage.pages;
  }

  /// What the model gets for one page. Always from the cleaned page, whatever
  /// look was chosen for keeping it.
  static List<Uint8List> prepare(Pixels src, Quad quad, int turns, int maxTokens) {
    final flat = straighten(src, quad, turns: turns);
    final parts = readingParts(applyLook(darkOnLight(flat), PageLook.clean), maxTokens: maxTokens);
    return [for (final part in parts) _jpeg(part, quality: 94)];
  }

  // -------------------------------------------------------------- keeping

  List<File> get images => [for (final page in pages) ?page.result];

  /// Adds the pages' pictures to a note.
  Future<List<Attachment>> attachTo(String noteId) async {
    final repo = sl<AttachmentRepository>();
    final out = <Attachment>[];
    for (final (i, f) in images.indexed) {
      out.add(
        await repo.importFile(
          f.path,
          fileName: '${'scan_page'.tr} ${i + 1}.jpg',
          owner: AttachmentOwner.note,
          ownerId: noteId,
        ),
      );
    }
    return out;
  }

  Future<Note> saveNote({String title = '', String body = '', String plainText = '', bool keep = true}) async {
    final note = await sl<NoteRepository>().create(title: title, body: body, plainText: plainText);
    if (keep) await attachTo(note.id);
    return note;
  }

  static ({String title, String body, String plainText}) noteOf(List<String> texts) => PageText.toNote(texts);
}
