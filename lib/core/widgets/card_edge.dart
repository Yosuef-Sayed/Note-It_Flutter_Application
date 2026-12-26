import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/card_styles.dart';

/// Loads the shader and the textures once, the first time a card asks.
class EdgeArt extends ChangeNotifier {
  EdgeArt._();
  static final instance = EdgeArt._();

  ui.FragmentProgram? _program;
  final _textures = <String, ui.Image>{};
  final _loading = <String>{};

  ui.FragmentShader? shader() => _program?.fragmentShader();

  ui.Image? texture(CardStyle s) {
    final t = _textures[s.texture];
    if (t == null || _program == null) unawaited(load(s));
    return t;
  }

  Future<void> load(CardStyle s) async {
    if (!_loading.add(s.texture)) return;
    try {
      _program ??= await ui.FragmentProgram.fromAsset('shaders/card_edge.frag');
      final data = await rootBundle.load('assets/textures/${s.texture}.webp');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      _textures[s.texture] = (await codec.getNextFrame()).image;
      codec.dispose();
      notifyListeners();
    } catch (_) {
      // Decoration only: the card stays plain, and a later one tries again.
      _loading.remove(s.texture);
    }
  }
}

/// A slow shared clock for moving edges. It only runs while a moving card is
/// on screen, and at 20 pictures a second: these are backgrounds, and every
/// extra frame costs battery.
class EdgeClock extends ChangeNotifier with WidgetsBindingObserver {
  EdgeClock._();
  static final instance = EdgeClock._();
  static const _step = Duration(milliseconds: 50);

  Timer? _timer;
  double seconds = 0;
  int _users = 0;

  void join() {
    if (_users++ == 0) {
      WidgetsBinding.instance.addObserver(this);
      _start();
    }
  }

  void leave() {
    if (--_users > 0) return;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _timer = null;
  }

  void _start() => _timer ??= Timer.periodic(_step, (_) {
    seconds += _step.inMilliseconds / 1000;
    notifyListeners();
  });

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) return _start();
    _timer?.cancel();
    _timer = null;
  }
}

/// Paints [style] into [shape]. The canvas is expected to be mirrored for
/// right-to-left cards already, so the wave follows the reading direction.
void paintCardEdge(Canvas canvas, Path shape, Size size, CardStyle style, Color ink, {double seconds = 0}) {
  final image = EdgeArt.instance.texture(style);
  final shader = image == null ? null : EdgeArt.instance.shader();
  if (shader == null) return;
  final (dx, dy) = switch (style.motion) {
    EdgeMotion.drift => (seconds * 0.012, 0.0),
    EdgeMotion.fall => (-seconds * 0.05, -seconds * 0.15),
    _ => (0.0, 0.0),
  };
  final glow = style.motion == EdgeMotion.glow ? 0.5 + 0.55 * _wave(seconds / 9) : 0.82;
  // Wide list cards are low: let the texture reach further up the side.
  final rise = size.width > size.height * 1.6 ? 0.60 : 0.46;
  shader
    ..setFloat(0, size.width)
    ..setFloat(1, size.height)
    ..setFloat(2, style.tile)
    ..setFloat(3, dx % 1)
    ..setFloat(4, dy % 1)
    ..setFloat(5, style.motion == EdgeMotion.twinkle ? seconds + 0.01 : 0)
    ..setFloat(6, glow)
    ..setFloat(7, 0.86)
    ..setFloat(8, rise)
    ..setFloat(9, ink.r)
    ..setFloat(10, ink.g)
    ..setFloat(11, ink.b)
    ..setFloat(12, (ink.a * style.strength).clamp(0, 1))
    ..setImageSampler(0, image!);
  canvas.drawPath(shape, Paint()..shader = shader);
  shader.dispose();
}

/// Back and forth between -1 and 1, resting at the ends.
double _wave(double x) {
  final t = (x % 2) - 1; // -1..1
  final a = 1 - t.abs(); // 0..1..0
  return (a * a * (3 - 2 * a)) * 2 - 1;
}

/// Rebuilds [builder] when textures arrive and, for moving styles, with the
/// shared clock.
class CardEdgeTicker extends StatefulWidget {
  const CardEdgeTicker({super.key, required this.style, required this.builder});
  final CardStyle? style;
  final Widget Function(BuildContext context, Listenable? repaint, double Function() seconds) builder;

  @override
  State<CardEdgeTicker> createState() => _CardEdgeTickerState();
}

class _CardEdgeTickerState extends State<CardEdgeTicker> {
  bool _joined = false;

  void _sync() {
    final want =
        (widget.style?.motion ?? EdgeMotion.still) != EdgeMotion.still &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (want == _joined) return;
    want ? EdgeClock.instance.join() : EdgeClock.instance.leave();
    _joined = want;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(CardEdgeTicker old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    if (_joined) EdgeClock.instance.leave();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    widget.style == null ? null : Listenable.merge([EdgeArt.instance, if (_joined) EdgeClock.instance]),
    () => _joined ? EdgeClock.instance.seconds : 3,
  );
}
