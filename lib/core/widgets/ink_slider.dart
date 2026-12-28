import 'package:flutter/material.dart';

/// A slider that says what it sets and how far along it is.
///
/// Flutter's own slider keeps a hidden value bubble in the app's top layer and
/// tells screen readers that the two belong together. On iOS that link empties
/// the whole page for VoiceOver as soon as the slider is scrolled, so it is
/// left out here and the slider is described as one plain control instead.
class InkSlider extends StatelessWidget {
  const InkSlider({
    super.key,
    required this.name,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.describe,
  });

  /// What the slider sets, for screen readers.
  final String name;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;

  /// The value in words; a percentage when left out.
  final String Function(double)? describe;

  String _say(double v) => describe?.call(v) ?? '${((v - min) / (max - min) * 100).round()}%';

  void _set(double v) {
    onChanged?.call(v);
    onChangeEnd?.call(v);
  }

  @override
  Widget build(BuildContext context) {
    final step = (max - min) / (divisions ?? 10);
    final up = (value + step).clamp(min, max);
    final down = (value - step).clamp(min, max);
    final on = onChanged != null;
    return Semantics(
      container: true,
      slider: true,
      enabled: on,
      label: name,
      value: _say(value),
      increasedValue: on ? _say(up) : null,
      decreasedValue: on ? _say(down) : null,
      onIncrease: on ? () => _set(up) : null,
      onDecrease: on ? () => _set(down) : null,
      child: ExcludeSemantics(
        // It still stops at [divisions]; only the dots for them are not drawn.
        child: SliderTheme(
          data: SliderTheme.of(context).copyWith(tickMarkShape: SliderTickMarkShape.noTickMark),
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            showValueIndicator: ShowValueIndicator.never,
            onChanged: onChanged,
            onChangeEnd: onChangeEnd,
          ),
        ),
      ),
    );
  }
}
