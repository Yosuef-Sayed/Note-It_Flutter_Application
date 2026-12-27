import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import 'common.dart';
import 'ink_slider.dart';

/// Pick any colour: hue, strength and lightness, or type its code.
/// [preview] shows what it will really look like.
abstract final class ColorPicker {
  static Future<Color?> show({required Color initial, required Widget Function(Color) preview}) =>
      Dialogs.sheet<Color>(_Picker(initial: initial, preview: preview));
}

class _Picker extends StatefulWidget {
  const _Picker({required this.initial, required this.preview});
  final Color initial;
  final Widget Function(Color) preview;

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  late HSVColor _c = HSVColor.fromColor(widget.initial);
  late final _hex = TextEditingController(text: AccentOption.hexOf(widget.initial));
  bool _bad = false;

  void _set(HSVColor c) => setState(() {
    _c = c;
    _bad = false;
    _hex.text = AccentOption.hexOf(c.toColor());
  });

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _done() {
    if (AccentOption.parseHex(_hex.text) case final c?) return Navigator.pop(context, c);
    setState(() => _bad = true);
  }

  @override
  Widget build(BuildContext context) {
    final hue = HSVColor.fromAHSV(1, _c.hue, 1, 1);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('custom_color'.tr, style: context.text.titleLarge),
          const SizedBox(height: Gap.lg),
          widget.preview(_c.toColor()),
          const SizedBox(height: Gap.lg),
          _Track(
            label: 'color_hue'.tr,
            value: _c.hue / 360,
            colors: [for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, h % 360, 1, 1).toColor()],
            thumb: hue.toColor(),
            onChanged: (v) => _set(_c.withHue((v * 360).clamp(0, 359.9))),
          ),
          _Track(
            label: 'color_strength'.tr,
            value: _c.saturation,
            colors: [_c.withSaturation(0).toColor(), _c.withSaturation(1).toColor()],
            thumb: _c.toColor(),
            onChanged: (v) => _set(_c.withSaturation(v)),
          ),
          _Track(
            label: 'color_light'.tr,
            value: _c.value,
            colors: [Colors.black, _c.withValue(1).toColor()],
            thumb: _c.toColor(),
            onChanged: (v) => _set(_c.withValue(v)),
          ),
          const SizedBox(height: Gap.sm),
          TextField(
            controller: _hex,
            textDirection: TextDirection.ltr,
            autocorrect: false,
            maxLength: 7,
            decoration: InputDecoration(
              labelText: 'color_code'.tr,
              counterText: '',
              errorText: _bad ? 'color_code_bad'.tr : null,
            ),
            onChanged: (v) {
              final c = AccentOption.parseHex(v);
              if (c != null) {
                setState(() {
                  _c = HSVColor.fromColor(c);
                  _bad = false;
                });
              }
            },
            onSubmitted: (_) => _done(),
          ),
          const SizedBox(height: Gap.lg),
          FilledButton(onPressed: _done, child: Text('use_color'.tr)),
        ],
      ),
    );
  }
}

class _Track extends StatelessWidget {
  const _Track({
    required this.label,
    required this.value,
    required this.colors,
    required this.thumb,
    required this.onChanged,
  });
  final String label;
  final double value;
  final List<Color> colors;
  final Color thumb;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: context.text.labelMedium),
      Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: 14,
            margin: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Radii.pill),
              gradient: LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: colors,
              ),
            ),
          ),
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 14,
              activeTrackColor: Colors.transparent,
              inactiveTrackColor: Colors.transparent,
              thumbColor: thumb,
              overlayColor: thumb.withValues(alpha: 0.18),
              thumbShape: const _RingThumb(),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: InkSlider(name: label, value: value.clamp(0, 1), onChanged: onChanged),
          ),
        ],
      ),
    ],
  );
}

class _RingThumb extends SliderComponentShape {
  const _RingThumb();
  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(26, 26);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) => context.canvas
    ..drawCircle(center, 13, Paint()..color = const Color(0x33000000))
    ..drawCircle(center, 12, Paint()..color = Colors.white)
    ..drawCircle(center, 9, Paint()..color = sliderTheme.thumbColor!);
}
