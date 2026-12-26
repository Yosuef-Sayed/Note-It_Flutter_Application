import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import 'paper.dart';

/// A sliver list or grid whose items share one long-press gesture everywhere
/// in the app:
///  * press and hold, then move → drag to reorder (live preview, auto-scroll);
///  * press and hold, then let go → the item's options ([onMenu]).
///
/// The widget never needs the full collection: [onMove] reports the new
/// neighbours, so paged lists reorder correctly.
class SliverDragReorder<T extends Object> extends StatefulWidget {
  const SliverDragReorder({
    super.key,
    required this.items,
    required this.idOf,
    required this.itemBuilder,
    this.onMove,
    this.onMenu,
    this.gridDelegate,
    this.spacing = 0,
  });

  final List<T> items;
  final String Function(T) idOf;
  final Widget Function(BuildContext, T) itemBuilder;

  /// Item dropped between [above] and [below] (null at the edges).
  final void Function(T item, T? above, T? below)? onMove;
  final void Function(T item)? onMenu;

  /// Null = vertical list.
  final SliverGridDelegate? gridDelegate;

  /// Gap under each list item (grids use their delegate's spacing).
  final double spacing;

  @override
  State<SliverDragReorder<T>> createState() => _SliverDragReorderState<T>();
}

/// [SliverDragReorder] for a short list inside an ordinary column or card.
class DragReorderList<T extends Object> extends StatelessWidget {
  const DragReorderList({
    super.key,
    required this.items,
    required this.idOf,
    required this.itemBuilder,
    this.onMove,
    this.onMenu,
    this.spacing = 0,
  });

  final List<T> items;
  final String Function(T) idOf;
  final Widget Function(BuildContext, T) itemBuilder;
  final void Function(T item, T? above, T? below)? onMove;
  final void Function(T item)? onMenu;
  final double spacing;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    shrinkWrap: true,
    primary: false,
    clipBehavior: Clip.none,
    physics: const NeverScrollableScrollPhysics(),
    slivers: [
      SliverDragReorder<T>(
        items: items,
        idOf: idOf,
        itemBuilder: itemBuilder,
        onMove: onMove,
        onMenu: onMenu,
        spacing: spacing,
      ),
    ],
  );
}

class _SliverDragReorderState<T extends Object> extends State<SliverDragReorder<T>> {
  late List<T> _items = widget.items;
  String? _dragging;
  String? _lastOver;
  DateTime _lastSwap = DateTime(0);

  /// Keeps the dropped order on screen until the database stream confirms it
  /// (otherwise the item would jump back for a frame).
  Timer? _settle;

  @override
  void didUpdateWidget(SliverDragReorder<T> old) {
    super.didUpdateWidget(old);
    if (_dragging != null) return;
    if (_settle != null && _sameSetDifferentOrder(widget.items, _items)) return;
    _settle?.cancel();
    _settle = null;
    _items = widget.items;
  }

  bool _sameSetDifferentOrder(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    final ia = a.map(widget.idOf).toList(), ib = b.map(widget.idOf).toList();
    if (!ia.toSet().containsAll(ib)) return false;
    for (var i = 0; i < ia.length; i++) {
      if (ia[i] != ib[i]) return true;
    }
    return false;
  }

  @override
  void dispose() {
    _settle?.cancel();
    super.dispose();
  }

  void _over(String target) {
    final from = _dragging;
    if (from == null || from == target || target == _lastOver) return;
    // Uneven heights could make two items trade places forever.
    final now = DateTime.now();
    if (now.difference(_lastSwap) < const Duration(milliseconds: 90)) return;
    final a = _items.indexWhere((e) => widget.idOf(e) == from);
    final b = _items.indexWhere((e) => widget.idOf(e) == target);
    if (a < 0 || b < 0) return;
    _lastSwap = now;
    _lastOver = target;
    Haptics.tick();
    setState(() {
      final next = [..._items];
      next.insert(b, next.removeAt(a));
      _items = next;
    });
  }

  void _start(String id) {
    setState(() {
      _dragging = id;
      _lastOver = null;
      _items = [...widget.items];
    });
  }

  void _end(T item, {required bool moved}) {
    final id = widget.idOf(item);
    final before = widget.items.indexWhere((e) => widget.idOf(e) == id);
    final after = _items.indexWhere((e) => widget.idOf(e) == id);
    setState(() => _dragging = null);
    if (!moved) {
      _items = widget.items;
      widget.onMenu?.call(item);
      return;
    }
    if (before == after || after < 0) {
      setState(() => _items = widget.items);
      return;
    }
    Haptics.light();
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 1500), () {
      _settle = null;
      if (mounted) setState(() => _items = widget.items);
    });
    widget.onMove?.call(
      item,
      after > 0 ? _items[after - 1] : null,
      after < _items.length - 1 ? _items[after + 1] : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final delegate = SliverChildBuilderDelegate(
      (context, i) {
        final item = _items[i];
        final id = widget.idOf(item);
        Widget child = _Cell<T>(
          key: ValueKey(id),
          owner: this,
          id: id,
          item: item,
          child: widget.itemBuilder(context, item),
        );
        if (widget.gridDelegate == null && widget.spacing > 0) {
          child = Padding(
            key: ValueKey('p$id'),
            padding: EdgeInsets.only(bottom: widget.spacing),
            child: child,
          );
        }
        return child;
      },
      childCount: _items.length,
      findChildIndexCallback: (key) {
        final v = (key as ValueKey<String>).value;
        final id = widget.gridDelegate == null && widget.spacing > 0 ? v.substring(1) : v;
        final i = _items.indexWhere((e) => widget.idOf(e) == id);
        return i < 0 ? null : i;
      },
    );
    return widget.gridDelegate == null
        ? SliverList(delegate: delegate)
        : SliverGrid(delegate: delegate, gridDelegate: widget.gridDelegate!);
  }
}

class _Payload {
  const _Payload(this.owner, this.id);
  final Object owner;
  final String id;
}

class _Cell<T extends Object> extends StatefulWidget {
  const _Cell({super.key, required this.owner, required this.id, required this.item, required this.child});
  final _SliverDragReorderState<T> owner;
  final String id;
  final T item;
  final Widget child;
  @override
  State<_Cell<T>> createState() => _CellState<T>();
}

class _CellState<T extends Object> extends State<_Cell<T>> with AutomaticKeepAliveClientMixin {
  bool _active = false;
  double _travel = 0;
  Size _size = Size.zero;
  EdgeDraggingAutoScroller? _scroller;

  /// The list that actually scrolls: a [DragReorderList] sits still inside it.
  ScrollableState _page() {
    var s = Scrollable.of(context);
    while (s.widget.physics is NeverScrollableScrollPhysics) {
      final outer = Scrollable.maybeOf(s.context);
      if (outer == null) break;
      s = outer;
    }
    return s;
  }

  // A dragged item must survive scrolling out of view, or its drag is lost.
  @override
  bool get wantKeepAlive => _active;

  @override
  void dispose() {
    _scroller?.stopAutoScroll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final o = widget.owner;
    if (o.widget.onMove == null && o.widget.onMenu == null) return widget.child;
    return DragTarget<_Payload>(
      onWillAcceptWithDetails: (d) {
        if (!identical(d.data.owner, o)) return false;
        o._over(widget.id);
        return true;
      },
      onMove: (d) {
        if (identical(d.data.owner, o)) o._over(widget.id);
      },
      onLeave: (_) {
        if (o._lastOver == widget.id) o._lastOver = null;
      },
      builder: (context, _, _) => LongPressDraggable<_Payload>(
        data: _Payload(o, widget.id),
        delay: const Duration(milliseconds: 380),
        maxSimultaneousDrags: 1,
        feedback: Builder(
          builder: (_) => SizedBox.fromSize(
            size: _size,
            child: _Lifted(child: widget.child),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.28, child: widget.child),
        onDragStarted: () {
          _size = context.size ?? Size.zero;
          _travel = 0;
          _active = true;
          updateKeepAlive();
          _scroller = EdgeDraggingAutoScroller(_page(), velocityScalar: 24);
          Haptics.medium();
          o._start(widget.id);
        },
        onDragUpdate: (d) {
          _travel += d.delta.distance;
          _scroller?.startAutoScrollIfNecessary(Rect.fromCenter(center: d.globalPosition, width: 1, height: 160));
        },
        onDragEnd: (_) {
          _scroller?.stopAutoScroll();
          _scroller = null;
          _active = false;
          updateKeepAlive();
          o._end(widget.item, moved: _travel > 14);
        },
        child: widget.child,
      ),
    );
  }
}

class _Lifted extends StatelessWidget {
  const _Lifted({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 1, end: 1.03),
    duration: Motion.fast,
    builder: (_, s, c) => Transform.scale(scale: s, child: c),
    child: Material(
      color: Colors.transparent,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: Radii.card,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: context.tokens.isDark ? 0.45 : 0.16),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: child,
      ),
    ),
  );
}
