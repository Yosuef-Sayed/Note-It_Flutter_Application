import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'model_catalog.dart';

@immutable
class DeviceProfile {
  const DeviceProfile({
    required this.platform,
    required this.totalBytes,
    required this.availableBytes,
    this.is64Bit = true,
    this.isLowRamDevice = false,
    this.cores = 4,
    this.model = '',
  });

  final String platform; // 'android' | 'ios' | other
  final int totalBytes;

  /// Memory the app could use right now (Android availMem, iOS
  /// os_proc_available_memory). Changes constantly; re-query before loads.
  final int availableBytes;
  final bool is64Bit;
  final bool isLowRamDevice;
  final int cores;
  final String model;

  int get totalMb => totalBytes ~/ (1024 * 1024);
  int get availableMb => availableBytes ~/ (1024 * 1024);

  static const unknown = DeviceProfile(platform: 'unknown', totalBytes: 0, availableBytes: 0);

  factory DeviceProfile.fromMap(Map<Object?, Object?> m) => DeviceProfile(
    platform: m['platform'] as String? ?? 'unknown',
    totalBytes: (m['totalBytes'] as num?)?.toInt() ?? 0,
    availableBytes: (m['availableBytes'] as num?)?.toInt() ?? 0,
    is64Bit: m['is64Bit'] as bool? ?? true,
    isLowRamDevice: m['isLowRamDevice'] as bool? ?? false,
    cores: (m['cores'] as num?)?.toInt() ?? 4,
    model: m['model'] as String? ?? '',
  );
}

enum Compatibility { recommended, compatible, incompatible }

/// Conservative memory policy for on-device models.
///
/// A model is allowed only if its estimated *peak* runtime memory fits a
/// platform-specific share of physical RAM, leaving room for the OS, other
/// apps, the UI and inference spikes. Fitting the budget is necessary but
/// not sufficient: [canLoadNow] re-checks live available memory right before
/// every load, and loads are wrapped so failures degrade gracefully.
abstract final class MemoryPolicy {
  /// Share of physical RAM one model may use at peak.
  static double budgetShare(DeviceProfile d) => switch (d.platform) {
    // iOS enforces a per-app limit (jetsam); without the increased-memory
    // entitlement it is roughly half of RAM on current devices, so a third
    // keeps a margin for the app itself.
    'ios' => 0.33,
    // Android OEMs differ wildly in background-kill aggressiveness.
    'android' => d.isLowRamDevice ? 0.18 : 0.30,
    _ => 0.25,
  };

  static int budgetMb(DeviceProfile d) {
    if (d.totalBytes <= 0) return 0;
    var budget = (d.totalMb * budgetShare(d)).floor();
    // 32-bit processes cannot map large files reliably.
    if (!d.is64Bit) budget = budget.clamp(0, 900);
    return budget;
  }

  static Compatibility classify(ModelSpec m, DeviceProfile d) {
    final budget = budgetMb(d);
    if (budget == 0 || m.peakRamMb > budget) return Compatibility.incompatible;
    return m.id == recommended(m.kind, d)?.id ? Compatibility.recommended : Compatibility.compatible;
  }

  /// The best model of [kind] that fits comfortably (≤ 75% of the budget),
  /// so the recommendation never sits right at the edge.
  static ModelSpec? recommended(ModelKind kind, DeviceProfile d) {
    final budget = budgetMb(d);
    final list = modelsOf(kind);
    if (list.isEmpty) return null;
    // Speech: Small is the sweet spot of accuracy vs. latency on phone CPUs;
    // Turbo is only recommended on high-memory flagships.
    final preferred = kind == ModelKind.speech
        ? [
            if (budget >= 3000) 'whisper-large-v3-turbo-q5_0',
            // RAM tracks CPU class: phones under ~6 GB transcribe Small too
            // slowly to feel responsive, so Base is recommended there.
            if (budget >= 1700) 'whisper-small-q5_1',
            'whisper-base-q8_0',
            'whisper-base-q5_1',
            'whisper-tiny-q8_0',
            'whisper-tiny-q5_1',
          ]
        : kind == ModelKind.organizer
        ? const ['qwen3-4b-q4_k_m', 'qwen2.5-1.5b-q4_k_m', 'qwen3-0.6b-q8_0']
        : const ['hala-1.2b-q8_0', 'hala-700m-q8_0', 'hala-350m-q8_0'];
    for (final id in preferred) {
      final m = list.where((e) => e.id == id).firstOrNull;
      if (m == null) continue;
      if (m.peakRamMb <= budget * 0.75) return m;
    }
    return null;
  }

  /// Live check before loading: the model's peak must fit in currently
  /// available memory with a 15% safety margin.
  static bool canLoadNow(ModelSpec m, DeviceProfile live) {
    if (live.availableBytes <= 0) return classify(m, live) != Compatibility.incompatible;
    return m.peakRamMb * 1.15 <= live.availableMb;
  }
}

class DeviceProfileService {
  static const _channel = MethodChannel('noteit/device');
  DeviceProfile _cached = DeviceProfile.unknown;
  DeviceProfile get cached => _cached;

  Future<DeviceProfile> refresh() async {
    try {
      final m = await _channel.invokeMapMethod<Object?, Object?>('memoryInfo');
      if (m != null) _cached = DeviceProfile.fromMap(m);
    } on PlatformException {
      // Keep the last known profile.
    } on MissingPluginException {
      // Tests / unsupported platforms.
    }
    return _cached;
  }
}

enum DeviceTier { low, mid, high }

/// A coordinated set of models for one device class: speech, translation
/// (Arabic ↔ English) and organizer. Models run one at a time, so each must
/// fit the budget on its own; the bundle never pairs a model with one that
/// would make it unsafe.
class ModelBundle {
  const ModelBundle(this.tier, this.models);
  final DeviceTier tier;
  final List<ModelSpec> models;
  int get totalBytes => models.fold(0, (a, m) => a + m.sizeBytes);
}

abstract final class BundlePolicy {
  static DeviceTier tierOf(DeviceProfile d) {
    final b = MemoryPolicy.budgetMb(d);
    if (b >= 3000) return DeviceTier.high;
    if (b >= 1700) return DeviceTier.mid;
    return DeviceTier.low;
  }

  static const _speechFor = {
    DeviceTier.low: ['whisper-base-q5_1', 'whisper-tiny-q8_0', 'whisper-tiny-q5_1'],
    DeviceTier.mid: ['whisper-small-q5_1', 'whisper-base-q8_0', 'whisper-base-q5_1'],
    DeviceTier.high: ['whisper-large-v3-turbo-q5_0', 'whisper-medium-q5_0', 'whisper-small-q8_0', 'whisper-small-q5_1'],
  };
  static const _translatorFor = {
    DeviceTier.low: ['hala-350m-q8_0'],
    DeviceTier.mid: ['hala-700m-q8_0', 'hala-350m-q8_0'],
    DeviceTier.high: ['hala-1.2b-q8_0', 'hala-700m-q8_0', 'hala-350m-q8_0'],
  };
  static const _organizerFor = {
    DeviceTier.low: ['qwen3-0.6b-q8_0'],
    DeviceTier.mid: ['qwen2.5-1.5b-q4_k_m', 'qwen3-0.6b-q8_0'],
    DeviceTier.high: ['qwen3-4b-q4_k_m', 'qwen2.5-1.5b-q4_k_m'],
  };

  /// First compatible model of each preference list, falling back to
  /// smaller ones when the preferred model would not fit.
  static ModelBundle recommend(DeviceProfile d) {
    final tier = tierOf(d);
    final budget = MemoryPolicy.budgetMb(d);
    ModelSpec? pick(List<String> ids) {
      for (final id in ids) {
        final m = modelById(id);
        if (m != null && m.peakRamMb <= budget) return m;
      }
      return null;
    }

    return ModelBundle(tier, [?pick(_speechFor[tier]!), ?pick(_translatorFor[tier]!), ?pick(_organizerFor[tier]!)]);
  }
}
