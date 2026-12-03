import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/pinned_headers.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Marks the scroll view the bars of its page follow, and draws its edge
/// effects where its content passes under them.
///
/// UIKit: a `UIScrollView` whose edge a bar observes
/// (`contentScrollView(for:)`). SwiftUI: the scroll view a `NavigationStack`
/// or `TabView` finds. Flutter: `PrimaryScrollController`, without the
/// controller.
///
/// Wrap the page's main scroll view in it: the navigation bar fades its title
/// and the tab bar minimizes from it, through its notifications, so any
/// scrollable works without a controller. [notificationPredicate] selects the
/// scroll view among nested ones (depth 0 by default). Each page of a
/// `PageView` has its own; the bars follow the latest one shown. Inside a
/// `GlassPageScaffold` the content scrolls under the bars, and each edge effect
/// fades in, on a 0.35 s spring, once content lies under its bar; it fades only
/// while the content moves on its own or under a finger, and a jump of the
/// content shows or hides it at once, as UIKit does.
///
/// Fitted to iPhone 16 Pro frames: the edge effect's spring (bars passport,
/// "Inline title, large title, edge effect").
///
/// See also:
///
///  * `GlassPageScaffold`, the page whose bars follow it.
///  * [GlassScrollEdgeEffects], the effects it draws.
///  * `GlassSafeAreaBar`, a bar of an app that it draws an edge effect under.
class GlassContentScroll extends StatefulWidget {
  /// Marks [child] as the page's scroll view.
  const GlassContentScroll({
    required this.child,
    this.edgeEffects = const GlassScrollEdgeEffects(),
    this.notificationPredicate = defaultScrollNotificationPredicate,
    this.onScrollToTop,
    this.keyboardDismissBehavior = GlassKeyboardDismissBehavior.manual,
    super.key,
  });

  /// The scroll view.
  final Widget child;

  /// The effects at its top and bottom edges.
  final GlassScrollEdgeEffects edgeEffects;

  /// Which scroll notifications come from the page's scroll view.
  final ScrollNotificationPredicate notificationPredicate;

  /// Called in place of scrolling the content to its top when the status bar
  /// is tapped, for content whose top is not a scroll offset, such as a feed
  /// laid out from estimated heights; null scrolls to the top end, the start
  /// of a list or the far end of a list that grows from the bottom, as
  /// UIKit's `scrollsToTop` does.
  final VoidCallback? onScrollToTop;

  /// How a drag on the scroll view lets the software keyboard go, as
  /// `UIScrollView.keyboardDismissMode` does; manual by default.
  ///
  /// [GlassKeyboardDismissBehavior.interactive] wraps the scroll view in a
  /// [GlassKeyboardDismissRegion]: the keyboard follows a finger that drags
  /// down into it, and [GlassKeyboard.heightOf] with it.
  final GlassKeyboardDismissBehavior keyboardDismissBehavior;

  @override
  State<GlassContentScroll> createState() => _GlassContentScrollState();
}

/// The start a claimed scroll view brings for the status bar's tap.
@internal
final scrollToTopCallbacks = Expando<VoidCallback>('onScrollToTop');

class _GlassContentScrollState extends State<GlassContentScroll> {
  late final MotionClock _clock;
  late MotionScroll _scroll = MotionScroll(
    predicate: widget.notificationPredicate,
    clock: _clock,
  );
  late MotionSelection<ScrollMetrics?> _metrics;
  late final _top = PartPresence.scrollEdge(clock: _clock);
  late final _bottom = PartPresence.scrollEdge(clock: _clock);
  GlassChrome? _chrome;
  bool _laidOut = false;
  final _pinned = PinnedHeaders();

  MotionSelection<ScrollMetrics?> _follow(MotionScroll scroll) {
    final metrics = scroll.select((s) => s.metrics);
    metrics.addRenderListener(_scrolled);
    return metrics;
  }

  @override
  void initState() {
    super.initState();
    _clock = MotionClockScope.of(context);
    _metrics = _follow(_scroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final chrome = GlassChrome.maybeOf(context);
    if (!_followedBySameBars(chrome, _chrome)) _release();
    _chrome = chrome;
    _scrolled();
    if (TickerMode.valuesOf(context).enabled) _claim();
  }

  @override
  void didUpdateWidget(GlassContentScroll oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.notificationPredicate != widget.notificationPredicate) {
      _release();
      _metrics.removeRenderListener(_scrolled);
      _scroll = MotionScroll(
        predicate: widget.notificationPredicate,
        clock: _clock,
      );
      _metrics = _follow(_scroll);
      _claim();
    }
  }

  @override
  void dispose() {
    _release();
    _metrics.removeRenderListener(_scrolled);
    _pinned.dispose();
    super.dispose();
  }

  // A scaffold around this one rebuilds with a new chrome for the same bars:
  // only other bars take the claim away, or the bars would drop the scroll
  // view for a frame and a large title scrolled away would come back.
  static bool _followedBySameBars(GlassChrome? a, GlassChrome? b) {
    if (a == null || b == null) return identical(a, b);
    return identical(a.active, b.active) &&
        _followedBySameBars(a.outer, b.outer);
  }

  // The bars follow the claimed scroll view by swapping their render
  // listeners, without building, so the claim takes effect at once.
  void _claim() {
    for (var scope = _chrome; scope != null; scope = scope.outer) {
      scope.active.value = _scroll;
    }
  }

  void _release() {
    for (var scope = _chrome; scope != null; scope = scope.outer) {
      if (identical(scope.active.value, _scroll)) scope.active.value = null;
    }
  }

  // A glide that starts while the scroll still reads as a drag starts at
  // the finger's release.
  bool _released() => _scroll.phase == MotionScrollPhase.dragging;

  void _scrolled() {
    final after = _chrome?.edges.scrolledUnderAfter ?? 0;
    final metrics = _scroll.metrics;
    final laidOut = metrics != null && metrics.hasContentDimensions;
    // Content under a bar when the page appears shows its effect at once.
    final appears = laidOut && !_laidOut;
    _laidOut = laidOut;
    final (above, below) = laidOut
        ? switch (metrics.axisDirection) {
            AxisDirection.down => (metrics.extentBefore, metrics.extentAfter),
            AxisDirection.up => (metrics.extentAfter, metrics.extentBefore),
            AxisDirection.left || AxisDirection.right => (0.0, 0.0),
          }
        : (0.0, 0.0);
    _show(_top, above > after + 0.5, appears);
    _show(_bottom, below > 0.5, appears);
  }

  void _show(Presence edge, bool shown, bool appears) {
    final moving = _scroll.position?.isScrollingNotifier.value ?? false;
    edge.turn(
      _clock.now,
      shown: shown,
      animated: !appears && moving,
    );
  }

  /// How far a hard band reaches past a floating bar at the bottom: 86
  /// points over a 76 point toolbar, 93 over an 83 point tab bar, where a
  /// custom bar's band is as tall as the bar (bars passport, iOS 27.2
  /// simulator).
  static const double _hardFloatingReach = 10;

  /// The band [style] draws over [bar]: none, or whether it is hard and
  /// how far it reaches past the bar's extent.
  static ({bool hard, double past})? _band(
    GlassScrollEdgeEffect style,
    ChromeBar bar,
  ) => switch ((style, bar)) {
    (GlassScrollEdgeEffect.hidden, _) => null,
    (GlassScrollEdgeEffect.soft, _) => (hard: false, past: 0),
    (GlassScrollEdgeEffect.hard, ChromeBar.floating) => (
      hard: true,
      past: _hardFloatingReach,
    ),
    (GlassScrollEdgeEffect.hard, _) => (hard: true, past: 0),
    (_, ChromeBar.navigation) => (hard: true, past: 0),
    (_, ChromeBar.floating) => null,
    _ => (hard: false, past: 0),
  };

  bool _dismissKeyboardOnDrag(ScrollStartNotification notification) {
    if (notification.dragDetails != null &&
        widget.notificationPredicate(notification)) {
      FocusManager.instance.primaryFocus?.unfocus();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    scrollToTopCallbacks[_scroll] = widget.onScrollToTop;
    final renderer = GlassRendererScope.of(context);
    final edges = _chrome?.edges;
    final top = _band(
      widget.edgeEffects.top,
      edges?.top ?? ChromeBar.none,
    );
    final bottom = _band(
      widget.edgeEffects.bottom,
      edges?.bottom ?? ChromeBar.none,
    );
    final page =
        edges?.background ??
        GlassDynamicColor.resolve(GlassColors.systemBackground, context);
    // On glass the band fades the content toward the glass, on an opaque
    // fill toward the page (iOS 27.2: in a floating sheet the pocket replays
    // the blurred glass behind the content, docked the page's colour).
    final background = GlassMaterialContext.of(context).isGlass
        ? page.withValues(alpha: 0)
        : page;
    final padding = MediaQuery.paddingOf(context);
    final topExtent = edges?.topExtent ?? padding.top;
    final bottomExtent = edges?.bottomExtent ?? padding.bottom;
    final after = edges?.scrolledUnderAfter ?? 0;
    final configuration = ScrollConfiguration.of(context);
    final scrollView = after <= 0
        ? widget.child
        : ScrollConfiguration(
            behavior: configuration.copyWith(
              physics: LargeTitleScrollPhysics(
                collapseExtent: after,
                released: _released,
                parent: configuration.getScrollPhysics(context),
              ),
            ),
            child: widget.child,
          );
    final content = switch (widget.keyboardDismissBehavior) {
      GlassKeyboardDismissBehavior.manual => scrollView,
      GlassKeyboardDismissBehavior.onDrag =>
        NotificationListener<ScrollStartNotification>(
          onNotification: _dismissKeyboardOnDrag,
          child: scrollView,
        ),
      GlassKeyboardDismissBehavior.interactive => GlassKeyboardDismissRegion(
        child: scrollView,
      ),
    };
    return MotionScope(
      motion: _top,
      child: MotionScope(
        motion: _bottom,
        child: NotificationListener<Notification>(
          onNotification: _scroll.handle,
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              PinnedHeaderScope(
                top: topExtent,
                collapse: after,
                headers: _pinned,
                child: content,
              ),
              if (top != null && topExtent > 0)
                Positioned.fill(
                  child: renderer.buildScrollEdge(
                    context,
                    GlassScrollEdgeDetails(
                      edge: AxisDirection.up,
                      hard: top.hard,
                      extent: topExtent - after,
                      systemExtent: math.min(
                        edges?.topSystemExtent ?? topExtent,
                        topExtent - after,
                      ),
                      presence: _top.progressListenable,
                      background: background,
                      reach: _pinned,
                    ),
                  ),
                ),
              if (bottom != null && bottomExtent > 0)
                Positioned.fill(
                  child: renderer.buildScrollEdge(
                    context,
                    GlassScrollEdgeDetails(
                      edge: AxisDirection.down,
                      hard: bottom.hard,
                      extent: bottomExtent + bottom.past,
                      presence: _bottom.progressListenable,
                      background: background,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Scroll physics that settle a large title out of or fully under the
/// navigation bar ([LargeTitleSnap]): a finger's release that would leave
/// the title partly away springs to the nearer end; content the app moves
/// stays where it is put.
@internal
class LargeTitleScrollPhysics extends ScrollPhysics {
  /// Creates the physics for a bar whose collapsing part is
  /// [collapseExtent] tall.
  const LargeTitleScrollPhysics({
    required this.collapseExtent,
    required this.released,
    super.parent,
  });

  /// The scroll distance over which the bar's collapsing part (a stacked
  /// search field, then the large title) goes under the row.
  final double collapseExtent;

  /// Whether a glide that starts now starts at a finger's release.
  final bool Function() released;

  @override
  LargeTitleScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      LargeTitleScrollPhysics(
        collapseExtent: collapseExtent,
        released: released,
        parent: buildParent(ancestor),
      );

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final base = super.createBallisticSimulation(position, velocity);
    if (position.outOfRange || !released()) return base;
    final start = position.minScrollExtent;
    final rest =
        (base == null ? position.pixels : LargeTitleSnap.restOf(base)) - start;
    final snap = LargeTitleSnap.target(rest, collapseExtent);
    if (snap == null) return base;
    return ScrollSpringSimulation(
      LargeTitleSnap.spring,
      position.pixels,
      math.min(start + snap, position.maxScrollExtent),
      velocity,
      tolerance: toleranceFor(position),
    );
  }
}
