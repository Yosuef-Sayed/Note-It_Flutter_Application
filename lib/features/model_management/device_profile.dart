import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'model_catalog.dart';

/// How well the processor runs neural networks. RAM alone doesn't tell: there
/// are 8 GB phones with 2016-class cores.
enum CpuClass {
  /// No dot-product instructions (Cortex-A53/A73 generation).
  basic,

  /// Dot-product instructions (Cortex-A55/A76 and later).
  modern,

  /// Matrix instructions as well (2021+ flagships, recent iPhones).
  fast,
}

@immutable
class DeviceProfile {
  const DeviceProfile({
    required this.platform,
    required this.totalBytes,
    required this.availableBytes,
    this.is64Bit = true,
    this.isLowRamDevice = false,
    this.cores = 4,
    this.fastCores = 0,
    this.cpu = CpuClass.modern,
    this.freeStorageBytes = 0,
    this.lowMemory = false,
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

  /// Performance cores; 0 when unknown.
  final int fastCores;
  final CpuClass cpu;
  final int freeStorageBytes;

  /// The system says it is short of memory right now.
  final bool lowMemory;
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
    fastCores: (m['fastCores'] as num?)?.toInt() ?? 0,
    cpu: CpuClass.values.asNameMap()[m['cpuClass']] ?? CpuClass.modern,
    freeStorageBytes: (m['freeStorageBytes'] as num?)?.toInt() ?? 0,
    lowMemory: m['lowMemory'] as bool? ?? false,
    model: m['model'] as String? ?? '',
  );
}

enum Compatibility {
  /// The best option this device runs comfortably.
  recommended,
  compatible,

  /// Fits in memory, but this processor will need a while.
  slow,

  /// Would take more memory than is safe. Can't be downloaded or selected.
  tooLarge,
}

/// Which models a device may run.
///
/// Two checks. The first, before a download, compares the option's measured
/// peak memory with a share of physical RAM that leaves room for the system
/// and other apps. The second, right before every load, compares it with the
/// memory that is actually free at that moment. The app also never holds two
/// models at once (`AiGate`), so the peaks don't add up.
///
/// Passing both makes a crash unlikely, not impossible: another app can take
/// memory while a model runs. Work is therefore saved before each load, and
/// picked up again on the next start.
abstract final class MemoryPolicy {
  static double budgetShare(DeviceProfile d) => switch (d.platform) {
    // iOS ends an app at roughly half of the RAM on current devices; this
    // keeps a margin for the app itself.
    'ios' => 0.36,
    // The system and its services take 2–3 GB whatever the total is, so a
    // larger share of a larger memory is safe.
    'android' when d.isLowRamDevice => 0.18,
    'android' when d.totalMb < 5000 => 0.32,
    'android' when d.totalMb < 7000 => 0.34,
    'android' => 0.37,
    _ => 0.25,
  };

  static int budgetMb(DeviceProfile d) {
    if (d.totalBytes <= 0) return 0;
    var budget = (d.totalMb * budgetShare(d)).floor();
    // 32-bit processes cannot map large files reliably.
    if (!d.is64Bit) budget = budget.clamp(0, 900);
    return budget;
  }

  static bool fits(ModelOption o, DeviceProfile d) {
    final budget = budgetMb(d);
    return budget > 0 && o.peakRamMb <= budget;
  }

  /// Largest tier the processor runs at a bearable speed.
  static ModelTier comfortableTier(DeviceProfile d) => switch (d.cpu) {
    CpuClass.basic => ModelTier.low,
    CpuClass.modern => ModelTier.mid,
    CpuClass.fast => ModelTier.high,
  };

  static Compatibility classify(ModelOption o, DeviceProfile d) {
    if (!fits(o, d)) return Compatibility.tooLarge;
    if (o.id == recommended(o.kind, d)?.id) return Compatibility.recommended;
    return o.tier.index > comfortableTier(d).index ? Compatibility.slow : Compatibility.compatible;
  }

  /// The best option that is comfortable for both the memory and the
  /// processor; null when not even the smallest fits.
  static ModelOption? recommended(ModelKind kind, DeviceProfile d) {
    final fitting = optionsOf(kind).where((o) => fits(o, d)).toList();
    if (fitting.isEmpty) return null;
    final easy = fitting.where((o) => o.tier.index <= comfortableTier(d).index).toList();
    return easy.isEmpty ? fitting.first : easy.last;
  }

  /// Live check before loading [part]: its peak must fit in the memory that
  /// is free now, with a margin.
  static bool canLoadNow(int peakRamMb, DeviceProfile live) {
    if (live.lowMemory) return false;
    if (live.availableBytes <= 0) return peakRamMb <= budgetMb(live);
    return peakRamMb * 1.1 <= live.availableMb;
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
