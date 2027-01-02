part of 'tab_bar.dart';

/// A tab bar and its trailing circle in one group, or the bar alone. A circle
/// that comes or goes after the first build slides and fades as
/// [TabCircleMotion] says while the bar takes or gives back its room, its tabs
/// moving inside an animation as a change of tabs does; the bar keeps its state
/// throughout. When [minimized] runs, the trailing circle shrinks to the
/// minimized bar's circle size and inset without relayouting the bar.
class const _BarGroup({
  required final Widget? circle,
  required final GlassTabBarMetrics metrics,
  required final Widget bar,
  required final GlassTabBarGroupBuilder? around,
  final ValueListenable<double>? minimized,
}) extends StatefulWidget {
  @override
  State<_BarGroup> createState() => _BarGroupState();
}

class _BarGroupState() extends State<_BarGroup> {
  final _bar = GlobalKey(debugLabel: 'RawGlassTabBar bar');
  late final _motion = TabCircleMotion(
    shown: widget.circle != null,
    clock: MotionClockScope.of(context),
  );
  late final _shown = _motion.select((motion) => motion.shown);
  late final _slide = _motion.select((motion) => motion.slide);
  late final _gone = _motion.select((motion) => motion.isGone);
  // The circle shown, or the one going.
  late Widget? _circle = widget.circle;

  @override
  void initState() {
    super.initState();
    _gone.addListener(_drop);
  }

  @override
  void didUpdateWidget(_BarGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    final circle = widget.circle;
    if (circle != null) _circle = circle;
    if ((circle == null) == (oldWidget.circle == null)) return;
    _motion.show(
      _motion.clock.now,
      shown: circle != null,
      away: widget.metrics.circleSize / 2 * (context.isRightToLeft ? -1 : 1),
    );
  }

  @override
  void dispose() {
    _gone.removeListener(_drop);
    super.dispose();
  }

  void _drop() {
    if (_gone.value && widget.circle == null && _circle != null) {
      setState(() => _circle = null);
    }
  }

  Widget _around(BuildContext context, Widget group) =>
      widget.around?.call(
        context,
        GlassTabBarGroupDetails(hasTrailing: _circle != null, child: group),
      ) ??
      group;

  @override
  Widget build(BuildContext context) {
    final bar = KeyedSubtree(key: _bar, child: widget.bar);
    final circle = _circle;
    if (circle == null) {
      return _around(
        context,
        Align(widthFactor: 1, heightFactor: 1, child: bar),
      );
    }
    final rtl = context.isRightToLeft;
    return _around(
      context,
      Stack(
        clipBehavior: Clip.none,
        children: [
          CustomSingleChildLayout(
            delegate: _BarSlotLayout(
              rtl: rtl,
              metrics: widget.metrics,
              hosts: widget.circle != null,
            ),
            child: bar,
          ),
          Positioned.fill(
            child: CustomSingleChildLayout(
              delegate: _CircleSlotLayout(
                rtl: rtl,
                metrics: widget.metrics,
                minimized: widget.minimized,
              ),
              child: Leaving(
                leaving: widget.circle == null,
                child: MotionTransition(
                  opacity: _shown,
                  translateX: _slide,
                  child: circle,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lays the tab bar at the leading side of its group, leaving room for a
/// trailing circle when [hosts] is true, and centered when its circle is
/// going. Never relayouts on minimize frames.
class _BarSlotLayout({
  required final bool rtl,
  required final GlassTabBarMetrics metrics,
  required final bool hosts,
}) extends SingleChildLayoutDelegate {
  Rect _groupIn(Size size) =>
      tabBarGroupGeometry(size: size, metrics: metrics).group;

  @override
  Size getSize(BoxConstraints constraints) => constraints.constrain(
    Size(
      constraints.hasBoundedWidth ? constraints.maxWidth : metrics.unboundWidth,
      metrics.height,
    ),
  );

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final size = getSize(constraints);
    final width = _groupIn(size).width;
    final room = hosts
        ? math.max<double>(
            0,
            width - metrics.circleSize - TabBarLayout.circleGap,
          )
        : size.width;
    return BoxConstraints.loose(Size(room, size.height));
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final group = _groupIn(size);
    final barTop = (size.height - childSize.height) / 2;
    final barStart = !hosts
        ? (size.width - childSize.width) / 2
        : rtl
        ? group.right - childSize.width
        : group.left;
    return Offset(barStart, barTop);
  }

  @override
  bool shouldRelayout(_BarSlotLayout oldDelegate) =>
      rtl != oldDelegate.rtl ||
      metrics != oldDelegate.metrics ||
      hosts != oldDelegate.hosts;
}

/// Lays the trailing circle at the trailing end of the bar group, shrinking
/// to the minimized bar's circle size and inset as [minimized] runs.
class _CircleSlotLayout({
  required final bool rtl,
  required final GlassTabBarMetrics metrics,
  required final ValueListenable<double>? minimized,
}) extends SingleChildLayoutDelegate {
  this : super(relayout: minimized?.inFrame);

  Rect _rectIn(Size size) {
    final g = tabBarGroupGeometry(
      size: size,
      metrics: metrics,
      hasTrailing: true,
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    );
    final t = minimized?.value ?? 0;
    if (t == 0) return g.trailingCircle;
    return Rect.lerp(g.trailingCircle, g.minimizedTrailingCircle, t)!;
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tight(_rectIn(constraints.biggest).size);

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      _rectIn(size).topLeft;

  @override
  bool shouldRelayout(_CircleSlotLayout oldDelegate) =>
      rtl != oldDelegate.rtl ||
      metrics != oldDelegate.metrics ||
      !identical(minimized, oldDelegate.minimized);
}
