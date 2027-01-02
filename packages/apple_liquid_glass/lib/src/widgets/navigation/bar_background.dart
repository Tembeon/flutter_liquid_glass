import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_parts.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_content_scroll.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where a bar's background lies, measured into the page from the edge of the
/// bar's box that is nearest to the page's: it starts `outer` in, which is less
/// than 0 past the box, and ends `inner` in.
@internal
typedef BarReach = ({double outer, double inner});

/// A bar over its background, which [builder] draws, or the stock part in
/// [color]; with none of both the bar stands alone.
///
/// The background takes the touches on it that the bar does not, as far as the
/// bar's box goes: what it covers is no content to a finger.
@internal
class const BackedBar({
  /// The edge of the page the bar stands at, up or down.
  required final AxisDirection edge,

  /// The fill of the stock background, resolved.
  required final Color? color,

  /// Builds the background in place of the stock one.
  required final GlassBarBackgroundBuilder? builder,

  /// Where the background lies.
  required final ValueListenable<BarReach> reach,

  /// The bar.
  required final Widget child,

  /// How much of the background shows, or null for all of it.
  final ValueListenable<double>? shown,
  super.key,
}) extends StatelessWidget {
  /// Draws [child] over its background.
  this;

  @override
  Widget build(BuildContext context) {
    final background = _Background(edge: edge, color: color, builder: builder);
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        if (color != null || builder != null)
          Positioned.fill(
            key: const ValueKey(_Layer.background),
            child: _Reach(
              edge: edge,
              reach: reach,
              child: ExcludeSemantics(
                child: switch (shown) {
                  final shown? => MotionTransition(
                    opacity: shown,
                    child: background,
                  ),
                  null => background,
                },
              ),
            ),
          ),
        KeyedSubtree(key: const ValueKey(_Layer.bar), child: child),
      ],
    );
  }
}

enum _Layer() {
  background,
  bar,
}

class const _Background({
  required final AxisDirection edge,
  required final Color? color,
  required final GlassBarBackgroundBuilder? builder,
}) extends StatefulWidget {
  @override
  State<_Background> createState() => _BackgroundState();
}

class _BackgroundState() extends State<_Background> {
  late final MotionClock _clock;
  ValueListenable<MotionScroll?>? _active;
  late final _scroll = MotionSignal<MotionScroll?>(null, clock: _clock);
  late final _scrolledUnder = MotionSelection<double>(
    () => switch (_scroll.value?.underBarAt(widget.edge)) {
      final under? => under.progressListenable.value.clamp(0.0, 1.0),
      null => 0,
    },
    clock: _clock,
  );

  @override
  void initState() {
    super.initState();
    _clock = MotionClockScope.of(context);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = GlassContentScroll.maybeFollowedOf(context);
    if (identical(active, _active)) return;
    _active?.removeListener(_follow);
    _active = active?..addListener(_follow);
    _follow();
  }

  @override
  void dispose() {
    _active?.removeListener(_follow);
    super.dispose();
  }

  void _follow() => _scroll.write(_clock.now, _active?.value);

  @override
  Widget build(BuildContext context) {
    final details = GlassBarBackgroundDetails(
      edge: widget.edge,
      color: widget.color,
      scrolledUnder: _scrolledUnder,
    );
    return switch (widget.builder) {
      final builder? => builder(context, details),
      null => GlassBarBackground(details: details),
    };
  }
}

/// Lays the background out where its [reach] has it, each time that moves, and
/// takes the touches on it.
class const _Reach({
  required final AxisDirection edge,
  required final ValueListenable<BarReach> reach,
  required Widget super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderReach createRenderObject(BuildContext context) =>
      _RenderReach(edge, reach)..following = followsMotion(context);

  @override
  void updateRenderObject(BuildContext context, _RenderReach renderObject) =>
      renderObject
        ..edge = edge
        ..reach = reach
        ..following = followsMotion(context)
        ..built();
}

class _RenderReach(
  var AxisDirection _edge,
  var ValueListenable<BarReach> _reach,
) extends RenderShiftedBox with RenderMotionFollowMixin {
  this : super(null) {
    _hear();
  }

  AxisDirection get edge => _edge;
  set edge(AxisDirection value) {
    if (value == _edge) return;
    _edge = value;
    markNeedsLayout();
  }

  ValueListenable<BarReach> get reach => _reach;
  set reach(ValueListenable<BarReach> value) {
    if (value == _reach) return;
    _reach = value;
    _hear();
    markNeedsLayout();
  }

  BarReach? _laidOut;

  /// A build tells where the background lies after the frame's motion, which
  /// is heard in the next one.
  void built() {
    if (_laidOut != _reach.value) markNeedsLayout();
  }

  void _hear() => motionFollow.hear([(_reach, markNeedsLayout)]);

  // From its top to its bottom in this box.
  ({double top, double bottom}) get _lies {
    final (:outer, :inner) = _reach.value;
    return _edge == AxisDirection.up
        ? (top: outer, bottom: inner)
        : (top: size.height - inner, bottom: size.height - outer);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    _laidOut = _reach.value;
    final (:top, :bottom) = _lies;
    final child = this.child!
      ..layout(
        BoxConstraints.tight(Size(size.width, math.max(0, bottom - top))),
      );
    (child.parentData! as BoxParentData).offset = Offset(0, top);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final (:top, :bottom) = _lies;
    if (!size.contains(position) ||
        position.dy < top ||
        position.dy >= bottom) {
      return false;
    }
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}
