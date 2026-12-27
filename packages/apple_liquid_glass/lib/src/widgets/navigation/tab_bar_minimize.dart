part of 'tab_bar.dart';

/// What a minimizing bar reads of its motion: the hint scale, the morph to
/// the circle, the accessory's two axes and whether the bar is minimized;
/// and the collapse it gives the bar below it.
final class _MinimizeFrames(final TabBarMinimizeMotion motion)
    implements GlassSelectorCollapse {
  late final hint = motion.select((m) => m.hint);
  @override
  late final morph = motion.select((m) => m.morph);
  late final searchCircleMorph = motion.select((m) => m.searchCircleMorph);
  @override
  late final press = motion.select((m) => m.press);
  late final accessoryX = motion.select((m) => m.accessoryX);
  late final accessoryY = motion.select((m) => m.accessoryY);
  late final accessoryShown = motion.select((m) => m.accessoryShown);
  late final accessoryGone = motion.select((m) => m.accessoryGone);
  late final minimized = motion.select((m) => m.minimized);

  /// Whether the group runs right to left, which puts the circle at its
  /// right.
  bool rtl = false;

  /// The record the bar lays out by.
  GlassTabBarMetrics metrics = GlassTabBarMetrics.compact;

  /// Whether the bar hosts a circle, which bounds a wide group as an accessory
  /// does. A wide bar that hosts nothing minimizes to its box's leading end
  /// however wide its tabs, as iOS's collapsed item follows the bar's widest
  /// layout; only the hosted group is measured.
  bool hasCircle = false;

  /// Between the two groups the circle goes as the accessory comes or leaves.
  /// NEAR, ours: iOS's own way there is not measured.
  @override
  Rect circleIn(Size size) {
    Rect circle({required bool hosted}) => tabBarGroupGeometry(
      size: size,
      metrics: metrics,
      hosted: hosted,
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    ).leadingCircle;
    final hosted = circle(hosted: true);
    return hasCircle
        ? hosted
        : Rect.lerp(circle(hosted: false), hosted, accessoryShown.value)!;
  }

  @override
  bool get takesFinger => motion.minimized;

  @override
  Listenable get takesFingerChanges => minimized;

  @override
  void pressDown(double t, double x) => motion.pressDown(t, x);

  @override
  bool pressMove(double t, double x) => motion.pressMove(t, x);

  @override
  void pressUp(double t) => motion.pressUp(t);

  @override
  void pressCancel(double t) => motion.pressCancel(t);

  @override
  void activate() => motion.setMinimized(motion.clock.now, minimized: false);
}

/// The [standing] bar while it is [alone], with nothing that minimizes it or
/// stands beside it, and the [minimizing] one otherwise: one the app has
/// minimize no longer goes on to be that until it has expanded.
class const _StandingOrMinimizing({
  required final bool alone,
  required final Widget Function() standing,
  required final Widget Function(Key key) minimizing,
}) extends StatefulWidget {
  @override
  State<_StandingOrMinimizing> createState() => _StandingOrMinimizingState();
}

class _StandingOrMinimizingState() extends State<_StandingOrMinimizing> {
  final _bar = GlobalKey<_MinimizingBarState>();

  // The morph of a bar alone that still expands.
  ValueListenable<double>? _expanding;

  void _hear(ValueListenable<double>? morph) {
    if (identical(morph, _expanding)) return;
    _expanding?.removeListener(_expanded);
    _expanding = morph?..addListener(_expanded);
  }

  void _expanded() {
    if (_expanding?.value == 0) setState(() {});
  }

  @override
  void dispose() {
    _hear(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final morph = _bar.currentState?._body.morph;
    _hear(widget.alone && morph != null && morph.value != 0 ? morph : null);
    return widget.alone && _expanding == null
        ? widget.standing()
        : widget.minimizing(_bar);
  }
}

/// A tab bar that minimizes into a circle as the followed content scrolls,
/// with its bottom accessory and search tab under the same motion.
class const _MinimizingBar({
  required super.key,
  required final GlassTabBarMinimizeBehavior behavior,
  required final Widget? accessory,
  required final GlassTabBarSearch? search,
  required final GlassTabBarMetrics metrics,
  required final GlassTabBarStyle look,
  required final _BarBuilder bar,
  final GlassTabBarAccessoryBuilder? accessoryBuilder,
  final Widget? Function(
    ValueListenable<double> minimized,
    GlassSelectorCollapse collapse,
  )?
  circleBuilder,
}) extends StatefulWidget {
  @override
  State<_MinimizingBar> createState() => _MinimizingBarState();
}

class _MinimizingBarState() extends State<_MinimizingBar> {
  late final _MinimizeFrames _body = _MinimizeFrames(
    TabBarMinimizeMotion(
      behavior: widget.behavior,
      clock: MotionClockScope.of(context),
    ),
  );

  double get _now => _body.motion.clock.now;
  ValueListenable<MotionScroll?>? _active;
  Listenable? _taps;
  MotionScroll? _scroll;
  MotionSelection<Object?>? _scrolling;
  MotionScrollPhase _phase = MotionScrollPhase.idle;

  // The accessory the app took away, kept while it dematerializes.
  Widget? _leaving;

  @override
  void initState() {
    super.initState();
    widget.search?.controller.addListener(_searched);
  }

  bool _hearsAccessory = false;

  void _accessoryGone() {
    if (!_body.accessoryGone.value || _leaving == null || !mounted) return;
    setState(() => _leaving = null);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hearsAccessory) {
      _hearsAccessory = true;
      _body.accessoryGone.addListener(_accessoryGone);
      if (widget.accessory == null) {
        _body.motion.showAccessory(_now, shown: false, animated: false);
      }
      if (_searching) {
        _body.motion.setSearching(_now, searching: true, animated: false);
      }
    }
    final taps = GlassContentScroll.maybeStatusBarTapsOf(context);
    if (!identical(taps, _taps)) {
      _taps?.removeListener(_scrolledToTop);
      _taps = taps?..addListener(_scrolledToTop);
    }
    final active = GlassContentScroll.maybeFollowedOf(context);
    if (identical(active, _active)) return;
    _active?.removeListener(_follow);
    _active = active;
    active?.addListener(_follow);
    _follow();
  }

  @override
  void didUpdateWidget(_MinimizingBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final had = oldWidget.accessory;
    final has = widget.accessory;
    if ((had == null) != (has == null)) {
      _leaving = has == null ? had : null;
      _body.motion.showAccessory(_now, shown: has != null, animated: true);
    }
    if (oldWidget.behavior != widget.behavior) {
      _body.motion.setBehavior(_now, widget.behavior);
    }
    if (!identical(oldWidget.search?.controller, widget.search?.controller)) {
      oldWidget.search?.controller.removeListener(_searched);
      widget.search?.controller.addListener(_searched);
      _searched();
    }
  }

  @override
  void dispose() {
    _taps?.removeListener(_scrolledToTop);
    _body.accessoryGone.removeListener(_accessoryGone);
    widget.search?.controller.removeListener(_searched);
    _active?.removeListener(_follow);
    _scrolling?.removeRenderListener(_scrolled);
    super.dispose();
  }

  bool get _searching => widget.search?.controller.isOpen ?? false;

  // An open search takes the bar from the scroll through the same collapsed
  // morph: the scroll-away starts over from where the bar stands.
  void _searched() {
    _body.motion.setSearching(_now, searching: _searching);
  }

  void _follow() {
    final next = _active?.value;
    if (identical(next, _scroll)) return;
    _scrolling?.removeRenderListener(_scrolled);
    final away = _body.motion.scrollAway;
    if (_phase != MotionScrollPhase.idle) {
      _body.motion.advance(_now);
      away.endDrag(decelerates: false);
    }
    final metrics = next?.metrics;
    away.last = metrics != null && metrics.hasContentDimensions
        ? metrics.downward(metrics.pixels)
        : null;
    _scroll = next;
    _phase = MotionScrollPhase.idle;
    final scrolling = _scrolling = next?.select((s) => (s.phase, s.metrics));
    scrolling?.addRenderListener(_scrolled);
  }

  void _scrolled() {
    final scroll = _scroll;
    final metrics = scroll?.metrics;
    if (scroll == null || metrics == null || !metrics.hasContentDimensions) {
      return;
    }
    final away = _body.motion.scrollAway;
    final phase = scroll.phase;
    final previous = _phase;
    _phase = phase;
    final offset = metrics.downward(metrics.pixels);
    final min = metrics.topEnd;
    final max = metrics.bottomEnd;
    if (!_body.motion.behavior.minimizes || _searching) {
      away.last = offset;
      return;
    }
    _body.motion.advance(_now);
    if (phase == MotionScrollPhase.dragging &&
        previous != MotionScrollPhase.dragging) {
      away.beginDrag();
    }
    // A drag that began and went into its glide within one frame is heard
    // only as its glide.
    if (phase == MotionScrollPhase.decelerating && !previous.byUser) {
      away.beginDrag();
      away.endDrag(decelerates: true);
    }
    if (previous == MotionScrollPhase.dragging &&
        phase != MotionScrollPhase.dragging) {
      away.endDrag(decelerates: phase == MotionScrollPhase.decelerating);
    }
    switch (phase) {
      case MotionScrollPhase.dragging:
        away.scroll(offset, min: min, max: max, tracking: true);
      case MotionScrollPhase.decelerating:
        away.scroll(
          switch (scroll.glideTarget) {
            final target? => metrics.downward(target),
            null => offset,
          },
          min: min,
          max: max,
          tracking: false,
          position: offset,
        );
      case MotionScrollPhase.programmatic || MotionScrollPhase.idle:
        if (previous == MotionScrollPhase.decelerating) {
          // A glide that stops at an end, as a clamped fling does, reaches
          // it in the frame it stops in, bound for where it was going; one
          // the app takes over arrives nowhere.
          if (phase == MotionScrollPhase.idle) {
            away.scroll(
              away.last ?? offset,
              min: min,
              max: max,
              tracking: false,
              position: offset,
            );
          }
          away.endDeceleration();
        }
        // Clamped content let go at an end has nothing to glide back from,
        // as content past its end does.
        if (previous == MotionScrollPhase.dragging &&
            phase == MotionScrollPhase.idle) {
          away.scroll(offset, min: min, max: max, tracking: false);
        }
        away.last = offset;
    }
  }

  // The status bar's tap expands a minimized bar at once, wherever the
  // content still is; a scroll the app drives only records its offset.
  void _scrolledToTop() {
    if (!_body.motion.behavior.minimizes || _searching) return;
    _body.motion.advance(_now);
    _body.motion.scrollAway.scrollToTop();
  }

  @override
  Widget build(BuildContext context) {
    final accessory = widget.accessory ?? _leaving;
    final metrics = widget.metrics;
    final rtl = context.isRightToLeft;
    final circle = widget.circleBuilder?.call(_body.searchCircleMorph, _body);
    final hasCircle = circle != null;
    _body
      ..rtl = rtl
      ..metrics = metrics
      ..hasCircle = hasCircle;
    if (widget.search case final search?) {
      return MotionScope(
        motion: _body.motion,
        child: _SearchTabBar(
          search: search,
          metrics: metrics,
          minimize: _body,
          accessory: accessory,
          accessoryLeaves: widget.accessory == null,
          accessoryBuilder: widget.accessoryBuilder,
          look: widget.look,
          bar: widget.bar,
        ),
      );
    }
    // An accessory taken away lets the bar go as it starts to leave.
    final host = switch ((hasCircle, widget.accessory != null)) {
      (true, true) => TabBarHost.circleWithAccessory,
      (true, false) => TabBarHost.circle,
      (false, true) => TabBarHost.accessory,
      (false, false) => TabBarHost.none,
    };
    return MotionScope(
      motion: _body.motion,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          _body.motion.extent = width;
          final bar = SizedBox(
            width: width,
            height: metrics.height,
            child: _CircleTabBar(
              circle: circle,
              metrics: metrics,
              minimized: _body.searchCircleMorph,
              bar: widget.bar(_body, host: host),
            ),
          );
          if (accessory == null) {
            return MotionTransition(scale: _body.hint, child: bar);
          }
          final size = Size(
            width,
            GlassTabBar.groupHeight(metrics, accessory: true),
          );
          return SizedBox.fromSize(
            size: size,
            child: MotionTransition(
              scale: _body.hint,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _BesideIslands(
                      child: Leaving(
                        leaving: widget.accessory == null,
                        child: _Accessory(
                          body: _body,
                          places: _accessoryPlaces(
                            size,
                            metrics,
                            rtl: rtl,
                            hasCircle: hasCircle,
                          ),
                          look: widget.look,
                          builder: widget.accessoryBuilder,
                          child: accessory,
                        ),
                      ),
                    ),
                  ),
                  Positioned(left: 0, right: 0, bottom: 0, child: bar),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The accessory's places in a bar group of [size]: across the group above
/// the bar, and level with the minimized circle, 14 after it, to the
/// group's trailing end less the circle's inset.
_AccessoryPlaces _accessoryPlaces(
  Size size,
  GlassTabBarMetrics metrics, {
  required bool rtl,
  required bool hasCircle,
}) {
  final g = tabBarGroupGeometry(
    size: size,
    metrics: metrics,
    hasTrailing: hasCircle,
    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
  );
  return (
    expanded: g.expandedAccessory,
    inline: g.inlineAccessory,
    searching: null,
  );
}
