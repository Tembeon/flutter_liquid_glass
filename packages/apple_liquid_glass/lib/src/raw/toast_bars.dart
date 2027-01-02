import 'dart:math' as math;

import 'package:apple_liquid_glass/src/foundation/in_sight.dart';
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The bars under a toaster, which its toasts keep clear of: each
/// [ClearOfToasts] below its [ToastBarsScope] is one.
///
/// Nothing tells that a bar moves: a page slides, a sheet is dragged, a tab
/// goes out of sight without a build. The toaster asks [clearOf] after each
/// frame it shows a toast in, and in the frame of a step of the window once the
/// bars are laid out in it. No bar costs anything while it shows none.
@internal
final class ToastBars() {
  final _bars = <_ClearOfToastsState>{};

  /// How far toasts that stand in [stack], a part of [toaster], move in from
  /// its top and its bottom to keep [margin] away from the bars there, one
  /// behind another included.
  ///
  /// A bar further in than a toast [least] tall reaches is none of theirs, as
  /// the one of a sheet at half height.
  EdgeInsets clearOf(
    RenderBox toaster, {
    required Rect stack,
    required double margin,
    required double least,
  }) {
    final tops = <Rect>[];
    final bottoms = <Rect>[];
    for (final bar in _bars) {
      final rect = bar._rectIn(toaster);
      if (rect == null ||
          rect.left >= stack.right ||
          rect.right <= stack.left) {
        continue;
      }
      (bar.widget.edge == AxisDirection.up ? tops : bottoms).add(rect);
    }
    tops.sort((a, b) => a.top.compareTo(b.top));
    bottoms.sort((a, b) => b.bottom.compareTo(a.bottom));
    var top = stack.top;
    for (final bar in tops) {
      if (bar.top < top + least) top = math.max(top, bar.bottom + margin);
    }
    var bottom = stack.bottom;
    for (final bar in bottoms) {
      if (bar.bottom > bottom - least) {
        bottom = math.min(bottom, bar.top - margin);
      }
    }
    return EdgeInsets.only(top: top - stack.top, bottom: stack.bottom - bottom);
  }
}

/// Gives the bars below it the toaster they are under.
@internal
class const ToastBarsScope({
  /// The bars of the toaster.
  required final ToastBars bars,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Collects the bars in [child] in [bars].
  this;

  @override
  bool updateShouldNotify(ToastBarsScope oldWidget) =>
      !identical(bars, oldWidget.bars);
}

/// A bar that the toasts of the toaster above it keep clear of while it is in
/// sight.
@internal
class const ClearOfToasts({
  /// The edge of the page the bar stands at: [AxisDirection.up] or
  /// [AxisDirection.down].
  required final AxisDirection edge,

  /// What holds the bar.
  required final Widget child,

  /// How much of [child] is the bar, from its side at [edge], or null for all
  /// of it.
  ///
  /// A navigation bar leaves out what its page scrolls away, such as a large
  /// title.
  final double? extent,

  /// Whether the bar shows, or null for a bar that always does.
  final ValueListenable<bool>? shown,
  super.key,
}) extends StatefulWidget {
  /// Keeps toasts clear of the bar in [child].
  this;

  @override
  State<ClearOfToasts> createState() => _ClearOfToastsState();
}

class _ClearOfToastsState() extends State<ClearOfToasts> {
  ToastBars? _bars;

  // Where the bar is drawn in [toaster], or null for one out of sight.
  Rect? _rectIn(RenderBox toaster) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    if (!(widget.shown?.value ?? true)) return null;
    if (!isShownAt(context)) return null;
    final height = math.min(widget.extent ?? box.size.height, box.size.height);
    if (height <= 0) return null;
    final toToaster = transformBetween(box, toaster);
    if (toToaster.isZero()) return null;
    return MatrixUtils.transformRect(
      toToaster,
      Rect.fromLTWH(
        0,
        widget.edge == AxisDirection.up ? 0 : box.size.height - height,
        box.size.width,
        height,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bars = context
        .dependOnInheritedWidgetOfExactType<ToastBarsScope>()
        ?.bars;
    if (identical(bars, _bars)) return;
    _bars?._bars.remove(this);
    _bars = bars?.._bars.add(this);
  }

  // Not in [dispose]: the toaster looks at the bars in the frame that takes one
  // out, before what went out in it is disposed of. A bar that only moves in
  // the tree finds its toaster again as its dependencies change.
  @override
  void deactivate() {
    _bars?._bars.remove(this);
    _bars = null;
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
