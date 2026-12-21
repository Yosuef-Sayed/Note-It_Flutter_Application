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
    final list = kind == ModelKind.speech ? speechModels : organizerModels;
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
        : const ['qwen3-4b-q4_k_m', 'qwen2.5-1.5b-q4_k_m', 'qwen3-0.6b-q8_0'];
    for (final id in preferred) {
      final m = list.firstWhere((e) => e.id == id);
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
