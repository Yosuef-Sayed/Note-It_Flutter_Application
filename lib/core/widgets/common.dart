import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../routes/app_routes.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import 'illustrations.dart';
import 'paper.dart';

/// Direction of a string from its first strong character, so an English
/// note inside the Arabic UI (or vice versa) lays out correctly.
TextDirection? detectDirection(String text) {
  for (final r in text.runes) {
    if ((r >= 0x0590 && r <= 0x08FF) || (r >= 0xFB1D && r <= 0xFDFF) || (r >= 0xFE70 && r <= 0xFEFF)) {
      return TextDirection.rtl;
    }
    if ((r >= 0x41 && r <= 0x5A) || (r >= 0x61 && r <= 0x7A) || (r >= 0xC0 && r <= 0x24F)) {
      return TextDirection.ltr;
    }
  }
  return null;
}

/// "#name", with the # in front of the name as its own script is read, also
/// inside text of the other direction.
String tagLabel(String name) => '\u2068#$name\u2069';

/// The first line with text in it, for lists where a note has no title.
String firstLine(String text) {
  final start = text.trimLeft();
  final end = start.indexOf('\n');
  final line = end < 0 ? start : start.substring(0, end);
  return line.length > 160 ? '${line.characters.take(160)}…' : line;
}

/// Text that picks its own direction from content, falling back to the
/// ambient direction for neutral strings (numbers, emoji).
class AutoDirText extends StatelessWidget {
  const AutoDirText(this.text, {super.key, this.style, this.maxLines, this.overflow});
  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final dir = detectDirection(text) ?? Directionality.of(context);
    return Text(
      text,
      style: style,
      maxLines: maxLines,
      overflow: overflow ?? (maxLines != null ? TextOverflow.ellipsis : null),
      textDirection: dir,
      textAlign: TextAlign.start,
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.illustration,
    required this.title,
    required this.body,
    this.action,
    this.compact = false,
  });
  final Illustration illustration;
  final String title;
  final String body;
  final Widget? action;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.xxxl, vertical: Gap.xxl),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: Motion.slow,
          curve: Motion.stroke,
          builder: (context, v, child) => Opacity(
            opacity: v,
            child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: child),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IllustrationView(illustration, size: compact ? 110 : 168),
              const SizedBox(height: Gap.lg),
              Text(title, style: context.text.headlineSmall, textAlign: TextAlign.center),
              const SizedBox(height: Gap.sm),
              Text(
                body,
                style: context.text.bodyMedium?.copyWith(color: context.tokens.inkSoft),
                textAlign: TextAlign.center,
              ),
              if (action != null) ...[const SizedBox(height: Gap.xl), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// A text field that must not be empty. Submit buttons stay enabled; calling
/// [check] on submit shows a clear message under the field instead of
/// silently doing nothing, and the message clears as soon as they type.
class RequiredText {
  RequiredText(this.controller, {this.message = 'field_required'}) {
    controller.addListener(_clear);
    // Nobody is being asked any more once they leave the empty field.
    focus.addListener(() {
      if (!focus.hasFocus) error.value = null;
    });
  }
  final TextEditingController controller;
  final String message;
  final error = RxnString();
  final focus = FocusNode();

  void _clear() {
    if (error.value != null && controller.text.trim().isNotEmpty) error.value = null;
  }

  bool check() {
    if (controller.text.trim().isNotEmpty) return true;
    error.value = message.tr;
    focus.requestFocus();
    Haptics.medium();
    return false;
  }

  void dispose() {
    controller.dispose();
    focus.dispose();
  }
}

abstract final class Dialogs {
  static Future<bool> confirm({
    required String title,
    String? message,
    String? confirmLabel,
    bool destructive = false,
  }) async {
    final ctx = Get.context!;
    final t = ctx.tokens;
    final r = await showDialog<bool>(
      context: ctx,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: message == null ? null : Text(message, style: c.text.bodyMedium?.copyWith(color: t.inkSoft)),
        actionsPadding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text('cancel'.tr)),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(backgroundColor: t.danger, foregroundColor: Colors.white)
                : null,
            onPressed: () => Navigator.pop(c, true),
            child: Text(confirmLabel ?? 'confirm'.tr),
          ),
        ],
      ),
    );
    return r ?? false;
  }

  /// Asks for one line of text. Returns null when cancelled; an empty value
  /// is refused with an inline message.
  static Future<String?> prompt({
    required String title,
    String initial = '',
    String? hint,
    String? help,
    String? action,
    int maxLength = 80,
    TextInputType? keyboard,
  }) async {
    final field = RequiredText(TextEditingController(text: initial));
    final r = await showDialog<String>(
      context: Get.context!,
      builder: (c) {
        void submit() {
          if (field.check()) Navigator.pop(c, field.controller.text.trim());
        }

        return OnDispose(
          // The dialog keeps using the controller during its exit animation,
          // so it is released only when the dialog is actually removed.
          onDispose: field.dispose,
          child: AlertDialog(
            title: Text(title),
            content: Obx(
              () => TextField(
                controller: field.controller,
                focusNode: field.focus,
                autofocus: true,
                maxLength: maxLength,
                keyboardType: keyboard,
                decoration: InputDecoration(
                  hintText: hint,
                  helperText: help,
                  helperMaxLines: 5,
                  errorText: field.error.value,
                ),
                onSubmitted: (_) => submit(),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c), child: Text('cancel'.tr)),
              FilledButton(onPressed: submit, child: Text(action ?? 'save'.tr)),
            ],
          ),
        );
      },
    );
    return r;
  }

  /// [onDisposed] runs when the sheet is removed (after its exit animation) —
  /// the place to dispose controllers the sheet's content uses.
  static Future<T?> sheet<T>(Widget child, {bool scroll = true, VoidCallback? onDisposed}) {
    final ctx = Get.context!;
    return showModalBottomSheet<T>(
      context: ctx,
      isScrollControlled: true,
      useSafeArea: true,
      // Full width on phones (content never shrink-wraps to a narrow sheet).
      constraints: const BoxConstraints(maxWidth: 720),
      builder: (c) => OnDispose(
        onDispose: onDisposed,
        child: LayoutBuilder(
          builder: (_, box) => ConstrainedBox(
            // A strip of the page stays in view above a long sheet, to tap it
            // away: iOS keeps taps on the status bar for itself.
            constraints: BoxConstraints(
              maxHeight: MediaQuery.viewInsetsOf(c).bottom > 0 ? box.maxHeight : math.max(0, box.maxHeight - 56),
            ),
            child: Padding(
              // Above the keyboard, or the system's own strip at the bottom.
              padding: EdgeInsets.only(
                bottom: math.max(MediaQuery.viewInsetsOf(c).bottom, MediaQuery.viewPaddingOf(c).bottom),
              ),
              child: MediaQuery.removePadding(
                context: c,
                removeBottom: true,
                child: SizedBox(
                  width: double.infinity,
                  child: scroll ? SingleChildScrollView(child: child) : child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Calls [onDispose] when this subtree is unmounted.
class OnDispose extends StatefulWidget {
  const OnDispose({super.key, required this.onDispose, required this.child});
  final VoidCallback? onDispose;
  final Widget child;
  @override
  State<OnDispose> createState() => _OnDisposeState();
}

class _OnDisposeState extends State<OnDispose> {
  @override
  void dispose() {
    widget.onDispose?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

enum ToastKind { info, success, undo, error }

/// Global, consistent transient feedback.
///
/// Every snackbar gets a finite duration and `persist: false` — since
/// Flutter 3.3x a SnackBar with an action persists *by default*, which made
/// "Undo" toasts stay on screen forever.
abstract final class Toast {
  static Duration durationFor(ToastKind k) => switch (k) {
    ToastKind.success => const Duration(milliseconds: 1900),
    ToastKind.info => const Duration(milliseconds: 2300),
    ToastKind.undo => const Duration(seconds: 5),
    ToastKind.error => const Duration(milliseconds: 4500),
  };

  /// Extra bottom space so toasts clear the floating dock and capture button
  /// on the main tabs (set by the app shell; core can't depend on features).
  static double Function()? bottomClearance;

  static void show(String message, {String? actionLabel, VoidCallback? onAction, IconData? icon, ToastKind? kind}) {
    final ctx = Get.context;
    if (ctx == null) return;
    final m = ScaffoldMessenger.maybeOf(ctx);
    if (m == null) return;
    final k = kind ?? (actionLabel != null ? ToastKind.undo : ToastKind.info);
    final t = ctx.tokens;
    m.hideCurrentSnackBar();
    m.showSnackBar(
      SnackBar(
        persist: false,
        duration: durationFor(k),
        margin: EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg + (bottomClearance?.call() ?? 0)),
        dismissDirection: DismissDirection.horizontal,
        content: Row(
          children: [
            if (icon != null || k == ToastKind.error) ...[
              Icon(
                icon ?? Icons.error_outline_rounded,
                color: k == ToastKind.error ? AppColors.legible(t.danger, t.ink) : t.paper,
                size: 20,
              ),
              const SizedBox(width: Gap.sm),
            ],
            Expanded(child: Text(message)),
          ],
        ),
        action: actionLabel == null
            ? null
            : SnackBarAction(
                label: actionLabel,
                // The bar is the page's ink colour, the opposite of what the
                // accent is made to be read on.
                textColor: AppColors.legible(t.accent, t.ink),
                onPressed: onAction ?? () {},
              ),
      ),
    );
  }

  static void error(String message) => show(message, kind: ToastKind.error);
  static void success(String message, {IconData icon = Icons.check_rounded}) =>
      show(message, kind: ToastKind.success, icon: icon);
}

/// A sheet row used in action sheets.
class SheetAction extends StatelessWidget {
  const SheetAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
    this.trailing,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = danger ? context.tokens.danger : context.tokens.ink;
    return ListTile(
      leading: Icon(icon, color: c),
      title: Text(label, style: context.text.bodyLarge?.copyWith(color: c)),
      trailing: trailing,
      onTap: () {
        Haptics.light();
        onTap();
      },
    );
  }
}

/// Small rounded pill used for metadata (due date, tag, folder).
class MetaPill extends StatelessWidget {
  const MetaPill({super.key, required this.label, this.icon, this.color, this.filled = false, this.onTap});
  final String label;
  final IconData? icon;
  final Color? color;
  final bool filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final base = color ?? t.inkSoft;
    final fill = base.withValues(alpha: 0.14);
    final c = color == null ? base : AppColors.legible(base, filled ? Color.alphaBlend(fill, t.raised) : t.raised);
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: filled ? fill : Colors.transparent,
        borderRadius: BorderRadius.circular(Radii.pill),
        border: filled ? null : Border.all(color: t.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: c), const SizedBox(width: 4)],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelSmall?.copyWith(color: c, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    return onTap == null ? child : GestureDetector(onTap: onTap, child: child);
  }
}

/// Opens global search; the same button on every tab.
class SearchButton extends StatelessWidget {
  const SearchButton({super.key});
  @override
  Widget build(BuildContext context) =>
      IconCircleButton(icon: Icons.search_rounded, tooltip: 'search'.tr, onTap: () => Get.toNamed(Routes.search));
}

class IconCircleButton extends StatelessWidget {
  const IconCircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.color,
    this.background,
  });
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Tooltip(
      message: tooltip ?? '',
      child: Semantics(
        button: true,
        child: Material(
          color: background ?? t.raised,
          shape: CircleBorder(side: BorderSide(color: t.line)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 21, color: color ?? t.ink)),
          ),
        ),
      ),
    );
  }
}
