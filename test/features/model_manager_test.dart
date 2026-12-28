import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:nauta/core/services/file_storage.dart';
import 'package:nauta/core/services/settings_service.dart';
import 'package:nauta/data/database/app_database.dart';
import 'package:nauta/domain/services/transcript_gate.dart';
import 'package:nauta/features/ai_assistant/ai_engines.dart';
import 'package:nauta/features/model_management/device_profile.dart';
import 'package:nauta/features/model_management/model_catalog.dart';
import 'package:nauta/features/model_management/model_manager.dart';
import 'package:nauta/features/model_management/part_downloader.dart';

const _gb = 1024 * 1024 * 1024;
DeviceProfile phone(num gb, {CpuClass cpu = CpuClass.modern, String platform = 'android', int? freeMb}) =>
    DeviceProfile(
      platform: platform,
      totalBytes: (gb * _gb).round(),
      availableBytes: (freeMb ?? (gb * 400).round()) * 1024 * 1024,
      cpu: cpu,
    );

class FakeDownloads implements PartDownloader {
  final _events = StreamController<PartEvent>.broadcast(sync: true);
  final enqueued = <String>[];
  final cancelled = <String>[];
  final records = <String, PartRecord>{};
  final progress = <String, double>{};
  bool canResume = false;

  void send(ModelPart p, PartEventKind k, {double? progress}) => _events.add(PartEvent(p.id, k, progress: progress));

  @override
  Stream<PartEvent> get events => _events.stream;
  @override
  Future<void> start() async {}
  @override
  Future<bool> enqueue(ModelPart part, {required String directory, required String title}) async {
    enqueued.add(part.id);
    return true;
  }

  @override
  Future<bool> pause(ModelPart part) async {
    send(part, PartEventKind.paused);
    return true;
  }

  @override
  Future<bool> resume(ModelPart part) async => canResume;
  @override
  Future<void> cancel(ModelPart part) async => cancelled.add(part.id);
  @override
  Future<PartRecord> record(ModelPart part) async => records[part.id] ?? PartRecord.none;
  @override
  Future<double> progressOf(ModelPart part) async => progress[part.id] ?? 0;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Which models a device may run', () {
    test('every option states a size, a checksum and a pinned address', () {
      for (final p in allParts) {
        expect(p.sha256, matches(r'^[0-9a-f]{64}$'), reason: p.id);
        expect(p.revision, matches(r'^[0-9a-f]{40}$'), reason: p.id);
        expect(p.sizeBytes, greaterThan(500000), reason: p.id);
        expect(p.url.scheme, 'https');
        expect(p.url.host, 'huggingface.co');
        expect(p.fileName, isNot(contains('/')));
      }
      expect(allParts.map((p) => p.fileName).toSet().length, allParts.length);
    });

    test('exactly three options for speech and for the organizer', () {
      for (final k in [ModelKind.speech, ModelKind.organizer]) {
        expect(optionsOf(k).map((o) => o.tier), ModelTier.values, reason: k.name);
      }
      expect(speechOptions.map((o) => o.main.fileName), everyElement(isNot(contains('.en'))));
      expect(speechOptions.last.main.label, 'Whisper Large V3');
    });

    test('a better tier never needs less memory', () {
      for (final k in ModelKind.values) {
        final ram = optionsOf(k).map((o) => o.peakRamMb).toList();
        expect(ram, [...ram]..sort());
      }
    });

    test('an option that is too large is never offered as recommended', () {
      for (final gb in [2, 3, 4, 6, 8, 12, 16]) {
        for (final cpu in CpuClass.values) {
          final d = phone(gb, cpu: cpu);
          for (final k in [ModelKind.speech, ModelKind.organizer]) {
            final r = MemoryPolicy.recommended(k, d);
            if (r != null) expect(r.peakRamMb, lessThanOrEqualTo(MemoryPolicy.budgetMb(d)), reason: '$gb GB $cpu');
            for (final o in optionsOf(k)) {
              if (o.peakRamMb > MemoryPolicy.budgetMb(d)) expect(MemoryPolicy.classify(o, d), Compatibility.tooLarge);
            }
          }
        }
      }
    });

    test('memory alone does not decide: old processors get the small option', () {
      final old = phone(7.4, cpu: CpuClass.basic);
      expect(MemoryPolicy.recommended(ModelKind.speech, old)!.tier, ModelTier.low);
      expect(MemoryPolicy.classify(speechOptions[1], old), Compatibility.slow);
    });

    test('nothing is offered to a phone with 1.5 GB', () {
      expect(MemoryPolicy.recommended(ModelKind.organizer, phone(1.5)), isNull);
    });

    test('a load is refused when memory is short right now', () {
      expect(MemoryPolicy.canLoadNow(1500, phone(8, freeMb: 1500)), isFalse);
      expect(MemoryPolicy.canLoadNow(1500, phone(8, freeMb: 1700)), isTrue);
      expect(
        MemoryPolicy.canLoadNow(
          100,
          const DeviceProfile(platform: 'android', totalBytes: 8 * _gb, availableBytes: 4 * _gb, lowMemory: true),
        ),
        isFalse,
      );
    });

    test('settings of earlier versions carry over', () {
      expect(optionIdFromStored('qwen3-0.6b-q8_0', ModelKind.organizer), 'organizer-low');
      expect(optionIdFromStored('whisper-large-v3-turbo-q5_0', ModelKind.speech), 'speech-mid');
      expect(optionIdFromStored('qwen2.5-1.5b-q4_k_m', ModelKind.organizer), isNull);
      expect(optionIdFromStored('organizer-high', ModelKind.speech), isNull);
    });
  });

  group('The organizer', () {
    test('every option reads Arabic, with files nobody has to pick', () {
      for (final o in organizerOptions) {
        expect(o.parts.map((p) => p.role), [PartRole.main, PartRole.arabic], reason: o.id);
      }
    });

    test('each language goes to the half that is better at it', () {
      ModelPart of(ModelTier tier, SpokenLanguage l, {bool sorting = true}) =>
          LlamaOrganizer.partFor(organizerOptions.firstWhere((o) => o.tier == tier), l, sorting: sorting);
      for (final tier in ModelTier.values) {
        for (final l in [SpokenLanguage.arabic, SpokenLanguage.mixed, SpokenLanguage.arabizi]) {
          expect(of(tier, l).role, PartRole.arabic);
          expect(of(tier, l, sorting: false).role, PartRole.arabic);
        }
        expect(of(tier, SpokenLanguage.english, sorting: false).role, PartRole.main);
      }
      expect(of(ModelTier.low, SpokenLanguage.english).role, PartRole.arabic);
      expect(of(ModelTier.high, SpokenLanguage.english).role, PartRole.main);
    });

    test('only one half counts towards the memory', () {
      for (final o in organizerOptions) {
        expect(o.peakRamMb, o.parts.map((p) => p.peakRamMb).reduce((a, b) => a > b ? a : b));
      }
    });
  });

  group('Options that share a file', () {
    final low = scannerOptions[0], mid = scannerOptions[1];
    final shared = low.main;
    final states = <String, PartState>{};
    PartState of(String id) => states[id] ?? PartState.none;
    setUp(states.clear);

    test('one being downloaded leaves the other alone', () {
      expect(mid.main, shared);
      states[shared.id] = const PartState(ModelPhase.downloading, progress: 0.5, mbPerSecond: 9);
      expect(OptionState.of(low, of, going: true).phase, ModelPhase.downloading);
      final other = OptionState.of(mid, of, going: null);
      expect(other.phase, ModelPhase.notInstalled);
      expect(other.doneBytes, 0);
      expect(other.partial, isFalse);
    });

    test('once one is ready, the other says what is left', () {
      for (final p in low.parts) {
        states[p.id] = PartState.done;
      }
      expect(OptionState.of(low, of, going: null).phase, ModelPhase.installed);
      final other = OptionState.of(mid, of, going: null);
      expect(other.phase, ModelPhase.notInstalled);
      expect(other.partial, isTrue);
      expect(other.totalBytes - other.doneBytes, mid.part(PartRole.vision)!.sizeBytes);
    });

    test('a paused option stays paused while its file is fetched for another', () {
      states[shared.id] = const PartState(ModelPhase.downloading, progress: 0.5);
      expect(OptionState.of(mid, of, going: false).phase, ModelPhase.paused);
    });
  });

  group('Installing', () {
    late Directory dir;
    late AppDatabase db;
    late FakeDownloads net;
    late ModelManager m;
    late SettingsService settings;
    final o = speechOptions.first;
    final voice = o.main, vad = o.part(PartRole.voiceActivity)!;

    Future<File> part(ModelPart p) async => File('${await m.pathFor(p)}.part');

    setUp(() async {
      Get.testMode = true;
      dir = await Directory.systemTemp.createTemp('models_test');
      db = AppDatabase(NativeDatabase.memory());
      settings = Get.put(SettingsService(db));
      net = FakeDownloads();
      m =
          ModelManager(
              db: db,
              files: FileStorage(root: dir),
              downloader: net,
            )
            ..profile.value = phone(8)
            ..searchDirs = () async => [Directory('${dir.path}/shared')];
      await m.init();
      m.profile.value = phone(8);
    });

    tearDown(() async {
      m.onClose();
      await db.close();
      Get.reset();
      await dir.delete(recursive: true);
    });

    test('downloads every part and shows one combined progress', () async {
      await m.download(o);
      expect(net.enqueued, [voice.id, vad.id]);
      expect(settings.modelOptions['speech'], o.id);
      net.send(voice, PartEventKind.progress, progress: 0.5);
      final s = m.stateOf(o);
      expect(s.phase, ModelPhase.downloading);
      expect(s.progress, closeTo(0.5 * voice.sizeBytes / o.sizeBytes, 0.001));
      expect(m.active(ModelKind.speech), isNull, reason: 'not usable before it is complete');
    });

    test('refuses an option the device has no room for', () async {
      m.profile.value = phone(3);
      expect(await m.download(organizerOptions.last), isFalse);
      expect(net.enqueued, isEmpty);
    });

    test('a damaged file is removed and never counts as installed', () async {
      await m.download(o);
      final f = await part(vad);
      await f.writeAsBytes(List.filled(vad.sizeBytes, 7)); // right size, wrong contents
      net.send(vad, PartEventKind.complete);
      await _until(() => m.partState(vad.id).phase == ModelPhase.failed);
      expect(m.partState(vad.id).failure, ModelFailure.checksum);
      expect(await f.exists(), isFalse);
      expect(await File(await m.pathFor(vad)).exists(), isFalse);
      expect(m.isInstalled(o), isFalse);
    });

    test('a failed part is fetched again without the others', () async {
      await m.download(o);
      m.parts[voice.id] = PartState.done;
      net.send(vad, PartEventKind.refused);
      expect(m.stateOf(o).phase, ModelPhase.failed);
      expect(m.stateOf(o).missing, [vad]);
      net.enqueued.clear();
      await m.resume(o);
      expect(net.enqueued, [vad.id]);
    });

    test('a lost connection is retried by itself and keeps the progress', () async {
      await m.download(o);
      net
        ..send(voice, PartEventKind.progress, progress: 0.4)
        ..send(voice, PartEventKind.offline);
      final s = m.partState(voice.id);
      expect(s.phase, ModelPhase.waitingRetry);
      expect(s.progress, 0.4);
      expect(s.retryAt, isNotNull);
      net.canResume = true;
      m.retryNow();
      await _until(() => m.partState(voice.id).phase == ModelPhase.downloading);
      expect(m.partState(voice.id).progress, 0.4);
    });

    test('pausing stops all parts; resuming continues them', () async {
      await m.download(o);
      net
        ..send(voice, PartEventKind.progress, progress: 0.3)
        ..send(vad, PartEventKind.progress, progress: 0.9);
      await m.pause(o);
      expect(m.stateOf(o).phase, ModelPhase.paused);
      expect(m.stateOf(o).doneBytes, greaterThan(0));
      net.canResume = true;
      await m.resume(o);
      expect(m.stateOf(o).phase, ModelPhase.downloading);
      expect(m.partState(voice.id).progress, 0.3);
    });

    test('cancelling removes the files and late news is ignored', () async {
      await m.download(o);
      final f = await part(voice);
      await f.writeAsString('half');
      await m.cancel(o);
      expect(await f.exists(), isFalse);
      net.send(voice, PartEventKind.progress, progress: 0.7);
      expect(m.stateOf(o).phase, ModelPhase.notInstalled);
      expect(settings.modelOptions['speech'], isNull);
    });

    // What the person reported: starting the first scanner model started the
    // second one too.
    test('two scanner models are started, paused and cancelled apart', () async {
      final low = scannerOptions[0], mid = scannerOptions[1];
      final text = low.main, lowEye = low.part(PartRole.vision)!, midEye = mid.part(PartRole.vision)!;
      await m.download(low);
      expect(net.enqueued, [text.id, lowEye.id]);
      net.send(text, PartEventKind.progress, progress: 0.4);
      expect(m.stateOf(low).phase, ModelPhase.downloading);
      expect(m.stateOf(mid).phase, ModelPhase.notInstalled);

      // The second one only adds what the first doesn't bring.
      await m.download(mid);
      expect(net.enqueued, [text.id, lowEye.id, midEye.id]);
      expect(m.stateOf(mid).phase, ModelPhase.downloading);

      await m.pause(low);
      expect(m.stateOf(low).phase, ModelPhase.paused);
      expect(m.partState(lowEye.id).phase, ModelPhase.paused);
      expect(m.partState(text.id).phase, ModelPhase.downloading, reason: 'the other one still needs it');
      expect(m.stateOf(mid).phase, ModelPhase.downloading);

      await m.cancel(low);
      expect(m.stateOf(low).phase, ModelPhase.notInstalled);
      expect(m.partState(lowEye.id).phase, ModelPhase.notInstalled);
      expect(m.partState(text.id).phase, ModelPhase.downloading);

      await m.cancel(mid);
      expect(m.stateOf(mid).phase, ModelPhase.notInstalled);
      expect(m.partState(text.id).phase, ModelPhase.notInstalled);
      expect(await db.select(db.modelInstalls).get(), isEmpty);
    });

    test('deleting a model keeps the file another one uses', () async {
      final low = scannerOptions[0], mid = scannerOptions[1];
      for (final p in {...low.parts, ...mid.parts}) {
        m.parts[p.id] = PartState.done;
      }
      await m.delete(low);
      expect(m.isInstalled(mid), isTrue);
      expect(m.stateOf(low).phase, ModelPhase.notInstalled);
      expect(m.stateOf(low).partial, isTrue);
    });

    test('a cancelled download stays cancelled, whatever happens after', () async {
      await m.download(o);
      net
        ..send(voice, PartEventKind.progress, progress: 0.4)
        ..send(voice, PartEventKind.offline); // a retry is due
      await m.cancel(o);
      net.enqueued.clear();
      net.canResume = true;
      m.retryNow();
      await m.checkStalled(now: DateTime.now().add(const Duration(hours: 1)));
      for (final k in PartEventKind.values) {
        net.send(voice, k, progress: 0.9);
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(m.stateOf(o).phase, ModelPhase.notInstalled);
      expect(net.enqueued, isEmpty);
      expect(await db.select(db.modelInstalls).get(), isEmpty);

      // Nor does it come back after a restart.
      net.records[voice.id] = PartRecord.active;
      net.cancelled.clear();
      final again = ModelManager(
        db: db,
        files: FileStorage(root: dir),
        downloader: net,
      );
      await again.init();
      expect(again.stateOf(o).phase, ModelPhase.notInstalled);
      expect(net.cancelled, contains(voice.id));
      again.onClose();
    });

    test('cancelling at the last moment, after the file has arrived', () async {
      await m.download(o);
      final f = await part(voice);
      final sink = f.openSync(mode: FileMode.write)..truncateSync(voice.sizeBytes); // sparse, right size
      sink.closeSync();
      net.send(voice, PartEventKind.complete);
      expect(m.partState(voice.id).phase, ModelPhase.verifying);
      await m.cancel(o);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(m.stateOf(o).phase, ModelPhase.notInstalled);
      expect(await f.exists(), isFalse);
      expect(await File(await m.pathFor(voice)).exists(), isFalse);
    });

    test('a file that arrives after cancelling is removed', () async {
      await m.download(o);
      await m.cancel(o);
      final f = await part(vad);
      await f.writeAsString('late');
      net.send(vad, PartEventKind.complete);
      await _untilAsync(() async => !await f.exists());
      await pumpEventQueue(); // its record goes right after the file
      expect(m.stateOf(o).phase, ModelPhase.notInstalled);
    });

    test('cancelling one kind leaves the others downloading', () async {
      await m.download(o);
      await m.download(organizerOptions.first);
      net.send(organizerOptions.first.main, PartEventKind.progress, progress: 0.2);
      await m.cancel(o);
      expect(m.stateOf(organizerOptions.first).phase, ModelPhase.downloading);
      expect(m.wanted.keys, [organizerOptions.first.id]);
    });

    test('a paused download is still paused after a restart', () async {
      await m.download(o);
      net.send(voice, PartEventKind.progress, progress: 0.3);
      await m.pause(o);
      net.progress[voice.id] = 0.3;
      net.records[voice.id] = PartRecord.paused;
      final again = ModelManager(
        db: db,
        files: FileStorage(root: dir),
        downloader: net,
      );
      await again.init();
      expect(again.stateOf(o).phase, ModelPhase.paused);
      expect(again.partState(voice.id).progress, 0.3);
      again.onClose();
    });

    test('a file copied to the device is found, whatever its name', () async {
      final shared = Directory('${dir.path}/shared/Download')..createSync(recursive: true);
      final wrong = File('${shared.path}/other.bin')..writeAsBytesSync(List.filled(vad.sizeBytes, 3));
      await m.findOnDevice();
      expect(m.found, isEmpty);
      expect(m.partState(vad.id).phase, ModelPhase.notInstalled);
      expect(wrong.existsSync(), isTrue, reason: 'not ours to touch');
    });

    test('a download that went silent is noticed', () async {
      await m.download(o);
      net.send(voice, PartEventKind.progress, progress: 0.2);
      m.parts[vad.id] = PartState.done;
      net.records[voice.id] = PartRecord.failed;
      await m.checkStalled(now: DateTime.now().add(const Duration(seconds: 60)));
      expect(m.partState(voice.id).phase, ModelPhase.downloading, reason: 'a minute is not long');
      await m.checkStalled(now: DateTime.now().add(const Duration(minutes: 2)));
      expect(m.partState(voice.id).phase, ModelPhase.waitingRetry);
    });

    test('after a restart, an interrupted download carries on', () async {
      await m.download(o);
      net.progress[voice.id] = 0.6;
      net.records[voice.id] = PartRecord.failed; // the process was killed
      net.records[vad.id] = PartRecord.paused;
      final again = ModelManager(
        db: db,
        files: FileStorage(root: dir),
        downloader: net,
      );
      await again.init();
      expect(again.partState(voice.id).phase, ModelPhase.waitingRetry);
      expect(again.partState(voice.id).progress, 0.6);
      expect(again.stateOf(o).phase, ModelPhase.waitingRetry);
      expect(settings.modelOptions['speech'], o.id);
      again.onClose();
    });

    test('a file of the wrong kind cannot be imported', () async {
      final f = File('${dir.path}/holiday.bin');
      await f.writeAsString('not a model');
      expect(await m.importFile(f.path), ImportResult.unknownFile);
      final fake = File('${dir.path}/fake.bin');
      await fake.writeAsBytes(List.filled(vad.sizeBytes, 1));
      expect(await m.importFile(fake.path), ImportResult.damaged);
      expect(m.partInstalled(vad), isFalse);
      expect(await fake.exists(), isTrue, reason: "the person's own file is left alone");
    });

    test('older models are listed, and deleted only on request', () async {
      final models = Directory('${dir.path}/models')..createSync(recursive: true);
      final f = File('${models.path}/${retiredModels.last.fileName}')..writeAsStringSync('old');
      final again = ModelManager(
        db: db,
        files: FileStorage(root: dir),
        downloader: net,
      );
      await again.init();
      expect(again.retired.keys.single.fileName, retiredModels.last.fileName);
      expect(f.existsSync(), isTrue);
      await again.deleteRetired(again.retired.keys.single);
      expect(f.existsSync(), isFalse);
      again.onClose();
    });

    test('matching looks at the contents, not the name', () async {
      final f = File('${dir.path}/x.bin');
      await f.writeAsBytes([1, 2, 3]);
      final sha = '${sha256.convert([1, 2, 3])}';
      expect(await ModelManager.matches(f.path, 3, sha), isTrue);
      expect(await ModelManager.matches(f.path, 4, sha), isFalse);
      expect(await ModelManager.matches(f.path, 3, 'a' * 64), isFalse);
      expect(await ModelManager.matches('${f.path}2', 3, sha), isFalse);
    });
  });

  test('the half of a paused download on iOS is found by its name', () {
    const resumeData =
        'YnBsaXN0MDDUAQIDBAUGBwhfEBdOU1VSTFNlc3Npb25Eb3dubG9hZFVSTF8QH05TVVJMU2Vzc2lvblJlc3VtZUJ5dGVzUmVj'
        'ZWl2ZWRfECJOU1VSTFNlc3Npb25SZXN1bWVJbmZvVGVtcEZpbGVOYW1lXxAdTlNVUkxTZXNzaW9uUmVzdW1lSW5mb1ZlcnNp'
        'b25fEBlodHRwczovL2V4YW1wbGUub3JnL2EuYmluEgHEQX5fEBxDRk5ldHdvcmtEb3dubG9hZF9xRDk1ZmoudG1wEAIIEStN'
        'cpKus9IAAAAAAAABAQAAAAAAAAAJAAAAAAAAAAAAAAAAAAAA1A==';
    expect(pausedFileName(resumeData), 'CFNetworkDownload_qD95fj.tmp');
    expect(pausedFileName(''), isNull);
    expect(pausedFileName('/data/user/0/app/cache/part.tmp'), isNull);
  });
}

Future<void> _untilAsync(Future<bool> Function() ok) async {
  for (var i = 0; i < 200 && !await ok(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

Future<void> _until(bool Function() ok) async {
  for (var i = 0; i < 200 && !ok(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  expect(ok(), isTrue);
}
