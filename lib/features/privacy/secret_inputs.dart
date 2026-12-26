import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/paper.dart';
import 'vault_service.dart';

/// What makes a secret too weak to accept, as a message; null when fine.
String? weakness(VaultMethod m, String s) => switch (m) {
  VaultMethod.pin when s.length < 4 => 'pin_too_short'.tr,
  VaultMethod.pin when _isRun(s) => 'pin_too_simple'.tr,
  VaultMethod.password when s.length < 8 => 'password_too_short'.tr,
  VaultMethod.pattern when s.split('-').length < 4 => 'pattern_too_short'.tr,
  _ => null,
};

/// 1111, 1234, 9876 …
bool _isRun(String s) {
  final steps = {for (var i = 1; i < s.length; i++) s.codeUnitAt(i) - s.codeUnitAt(i - 1)};
  return steps.length == 1 && const {0, 1, -1}.contains(steps.single);
}

/// Asks for a PIN, password or pattern. Reports it when complete and then
/// clears itself.
class SecretInput extends StatelessWidget {
  const SecretInput({super.key, required this.method, required this.onDone, this.length = 0, this.enabled = true});
  final VaultMethod method;
  final ValueChanged<String> onDone;

  /// Known PIN length: submits by itself. 0 shows a confirm key.
  final int length;
  final bool enabled;

  @override
  Widget build(BuildContext context) => AbsorbPointer(
    absorbing: !enabled,
    child: AnimatedOpacity(
      duration: Motion.fast,
      opacity: enabled ? 1 : 0.45,
      child: switch (method) {
        VaultMethod.pin => _PinPad(length: length, onDone: onDone),
        VaultMethod.pattern => _PatternPad(onDone: onDone),
        _ => _PasswordField(onDone: onDone),
      },
    ),
  );
}

class _PinPad extends StatefulWidget {
  const _PinPad({required this.length, required this.onDone});
  final int length;
  final ValueChanged<String> onDone;
  @override
  State<_PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<_PinPad> {
  static const _max = 12;
  String _pin = '';

  void _add(String d) {
    if (_pin.length >= _max) return;
    Haptics.light();
    setState(() => _pin += d);
    if (_pin.length == widget.length) _submit();
  }

  void _submit() {
    final pin = _pin;
    setState(() => _pin = '');
    widget.onDone(pin);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget key(Widget child, {required String label, VoidCallback? onTap}) => Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 38,
        child: SizedBox(width: 76, height: 64, child: Center(child: child)),
      ),
    );
    Widget digit(String d) => key(
      Text(d, style: context.text.headlineMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
      label: d,
      onTap: () => _add(d),
    );
    final dots = widget.length > 0 ? widget.length : (_pin.length < 4 ? 4 : _pin.length);
    // Digits keep their places in every language.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 32,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < dots; i++)
                  AnimatedContainer(
                    duration: Motion.fast,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _pin.length ? t.accent : Colors.transparent,
                      border: Border.all(color: i < _pin.length ? t.accent : t.inkFaint, width: 1.6),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Gap.md),
          for (final row in const ['123', '456', '789'])
            Row(mainAxisSize: MainAxisSize.min, children: [for (final d in row.split('')) digit(d)]),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              key(
                Icon(Icons.backspace_outlined, color: _pin.isEmpty ? t.inkFaint : t.ink),
                label: 'delete'.tr,
                onTap: _pin.isEmpty ? null : () => setState(() => _pin = _pin.substring(0, _pin.length - 1)),
              ),
              digit('0'),
              widget.length > 0
                  ? const SizedBox(width: 76, height: 64)
                  : key(
                      CircleAvatar(
                        radius: 23,
                        backgroundColor: _pin.isEmpty ? t.line : t.accent,
                        child: Icon(
                          Icons.check_rounded,
                          color: _pin.isEmpty ? t.inkFaint : Theme.of(context).colorScheme.onPrimary,
                        ),
                      ),
                      label: 'confirm'.tr,
                      onTap: _pin.isEmpty ? null : _submit,
                    ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PasswordField extends StatefulWidget {
  const _PasswordField({required this.onDone});
  final ValueChanged<String> onDone;
  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  final _c = TextEditingController();
  bool _show = false;

  void _submit() {
    if (_c.text.isEmpty) return;
    final s = _c.text;
    _c.clear();
    widget.onDone(s);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _c,
        autofocus: true,
        obscureText: !_show,
        // Nothing typed here may end up in the keyboard's dictionary.
        enableSuggestions: false,
        autocorrect: false,
        keyboardType: TextInputType.visiblePassword,
        textDirection: TextDirection.ltr,
        maxLength: 128,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: 'password'.tr,
          counterText: '',
          suffixIcon: IconButton(
            tooltip: 'show_password'.tr,
            icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            onPressed: () => setState(() => _show = !_show),
          ),
        ),
      ),
      const SizedBox(height: Gap.lg),
      FilledButton(onPressed: _submit, child: Text('continue'.tr)),
    ],
  );
}

class _PatternPad extends StatefulWidget {
  const _PatternPad({required this.onDone});
  final ValueChanged<String> onDone;
  @override
  State<_PatternPad> createState() => _PatternPadState();
}

class _PatternPadState extends State<_PatternPad> {
  static const _size = 264.0;
  final _path = <int>[];
  Offset? _finger;

  static Offset _center(int i) => Offset((i % 3 + 0.5) * _size / 3, (i ~/ 3 + 0.5) * _size / 3);

  void _move(Offset at) {
    for (var i = 0; i < 9; i++) {
      if (_path.contains(i) || (_center(i) - at).distance > 30) continue;
      if (_path.isNotEmpty) {
        // Passing straight over a dot includes it.
        final a = _path.last, mid = (a + i) / 2;
        final between = (a % 3 + i % 3).isEven && (a ~/ 3 + i ~/ 3).isEven;
        if (between && !_path.contains(mid.toInt())) _path.add(mid.toInt());
      }
      _path.add(i);
      Haptics.light();
    }
    setState(() => _finger = at);
  }

  void _end() {
    final s = _path.join('-');
    setState(() {
      _path.clear();
      _finger = null;
    });
    if (s.isNotEmpty) widget.onDone(s);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: Semantics(
          label: 'draw_pattern'.tr,
          // Claims the drag, so a sheet around it doesn't scroll.
          child: GestureDetector(
            onPanDown: (d) => _move(d.localPosition),
            onPanUpdate: (d) => _move(d.localPosition),
            onPanEnd: (_) => _end(),
            onPanCancel: _end,
            onVerticalDragUpdate: null,
            child: CustomPaint(
              size: const Size.square(_size),
              painter: _PatternPainter([..._path], _finger, t.accent, t.inkFaint),
            ),
          ),
        ),
      ),
    );
  }
}

class _PatternPainter extends CustomPainter {
  _PatternPainter(this.path, this.finger, this.on, this.off);
  final List<int> path;
  final Offset? finger;
  final Color on, off;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = on.withValues(alpha: 0.55)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    if (path.isNotEmpty) {
      final p = Path()..addPolygon([for (final i in path) _PatternPadState._center(i), ?finger], false);
      canvas.drawPath(p, line);
    }
    for (var i = 0; i < 9; i++) {
      final c = _PatternPadState._center(i), hit = path.contains(i);
      if (hit) canvas.drawCircle(c, 24, Paint()..color = on.withValues(alpha: 0.16));
      canvas.drawCircle(c, hit ? 9 : 7, Paint()..color = hit ? on : off);
    }
  }

  @override
  bool shouldRepaint(_PatternPainter old) => old.path != path || old.finger != finger || old.on != on;
}
