import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/heard_in_frame.dart';
import 'package:apple_liquid_glass/src/foundation/in_sight.dart';
import 'package:apple_liquid_glass/src/foundation/keyboard.dart'
    show GlassKeyboardScope;
import 'package:apple_liquid_glass/src/motion_laws/row_scroll_motion.dart';
import 'package:apple_liquid_glass/src/raw/reveal_insets.dart';
import 'package:apple_liquid_glass/src/raw/scroll_from_top.dart';
import 'package:apple_liquid_glass/src/raw/window_corners.dart';
import 'package:apple_liquid_glass/src/widgets/controls/parent_scroll_behavior.dart';
import 'package:apple_liquid_glass/src/widgets/controls/scroll_indicator.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_misuse.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/lifted_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/pinned_headers.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/scroll_to_top.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/top_bar_collapse.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, RenderListWheelViewport, RenderProxyBox;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/foundation.dart'
    show GlassKeyboardDismissBehavior;
export 'package:apple_liquid_glass/motion/widgets.dart' show MotionScroll;

/// What stands at a bar's edge for the content scrolled under it.
@internal
extension BarEdgeScroll on MotionScroll {
  // When a scroll that frames had shown on its way came to its end.
  static final _ended = Expando<double>('BarEdgeScroll.ended');

  // Whether content lies beyond the edge of a bar, by the edge.
  static final _under = Expando<({Presence top, Presence bottom})>(
    'BarEdgeScroll.under',
  );

  /// Tells the bars of what shows content under them: [top] under the one at
  /// the top, and [bottom] under the one at the bottom.
  void tellUnderBars({required Presence top, required Presence bottom}) =>
      _under[this] = (top: top, bottom: bottom);

  /// How present content is under the bar at [edge], or null of a scroll that
  /// no [GlassContentScroll] follows.
  Presence? underBarAt(AxisDirection edge) =>
      edge == AxisDirection.up ? _under[this]?.top : _under[this]?.bottom;

  /// Follows [notification] ([MotionScroll.handle]), and knows a scroll that
  /// comes to rest from content that jumps: both are over as what stands at
  /// the edge hears of them, but only of the first did a frame hear before.
  void follow(Notification notification) {
    final was = phase;
    handle(notification);
    if (was != MotionScrollPhase.idle &&
        phase == MotionScrollPhase.idle &&
        notification is ScrollEndNotification) {
      _ended[this] = clock.now;
    }
  }

  /// Shows or hides [part] at [t] for where the content is: on its animation
  /// while the content moves, and at once where it [appears] with the content
  /// already there or the content jumps. A scroll that comes to rest leaves a
  /// fade on its way alone.
  void turn(
    Presence part,
    double t, {
    required bool shown,
    required bool appears,
  }) {
    final heads = switch (part.status) {
      PresenceStatus.shown || PresenceStatus.opening => true,
      PresenceStatus.hidden || PresenceStatus.leaving => false,
    };
    if (heads == shown && !appears) return;
    final moving =
        (position?.isScrollingNotifier.value ?? false) || _ended[this] == t;
    part.turn(t, shown: shown, animated: !appears && moving);
  }
}

/// Marks the scroll view the bars of its page follow, and draws its edge
/// effects where its content passes under them.
///
/// UIKit: a `UIScrollView` whose edge a bar observes
/// (`contentScrollView(for:)`). SwiftUI: the scroll view a `NavigationStack`
/// or `TabView` finds. Flutter: `PrimaryScrollController`, without the
/// controller.
///
/// A `GlassPageScaffold` marks its scroll view by itself. Wrap the scroll view
/// in one for what it takes besides ([edgeEffects], [keyboardDismissBehavior]
/// and the others), where the page's scroll view is nested in another, as in
/// each page of a `PageView`, and outside a page scaffold, as under a
/// `GlassFloatingTabBar`. The navigation bar fades its title
/// and the tab bar minimizes from it, through its notifications, so any
/// scrollable works without a controller. [notificationPredicate] selects the
/// scroll view among nested ones (depth 0 by default). The bars follow the
/// latest one shown. Inside a
/// `GlassPageScaffold` the content scrolls under the bars, and each edge effect
/// fades in, on a 0.35 s spring, once content lies under its bar; it fades only
/// while the content moves on its own or under a finger, and a jump of the
/// content shows or hides it at once, as UIKit does.
///
/// In glass that floats over a page, such as a list in a [GlassSurface] or a
/// popover of the app's, it is none of the page's content: the page's bars go
/// on following the page, and none of them lies over it; nor do they follow
/// one in a presentation shown from the page, such as a sheet on
/// [PresentationLevel.page]. In floating glass the rim cuts the rows as they
/// are, since an edge effect separates them from what stands over them: a
/// header pinned at the rim (`GlassPinnedSection`) has the top one behind it,
/// for as long as it is there. A `GlassSafeAreaBar` around it in that glass is
/// its bar, with an edge effect of its own.
///
/// A tap on the status bar sends it to its top ([onScrollToTop]) while its
/// page is in front, or, outside a page, while its own top is what a touch
/// at the top of the screen hits: under a `GlassFloatingTabBar` or a
/// `GlassTabScaffold`, a page in front without a scroll view of its own
/// leaves the pages under it in place. An app's own bars read the scroll view
/// they follow and the taps through [maybeFollowedOf] and
/// [maybeStatusBarTapsOf].
///
/// Over each vertical scroll view inside it, it shows iOS 27's scroll
/// indicator ([GlassScrollIndicator]) through the scroll views' own
/// `ScrollBehavior.buildScrollbar`, in place of the platform's scrollbar:
/// it shows while the content scrolls and hides after it, and a finger held
/// on it scrubs the content. The first scroll view keeps its track clear of
/// the bars, the home indicator and the display's corners; a scroll view
/// inside another keeps it within its own box, since the insets it reads
/// are its page's, or none where a list around it took them.
///
/// The scroll views inside it move by whole device pixels
/// ([WholePixelScrollPhysics]), so the glass on their content moves along as it
/// was drawn. One given physics of its own that answer a drag, such as
/// [BouncingScrollPhysics], scrolls on those alone.
///
/// Fitted to iPhone 16 Pro frames: the edge effect's spring (bars passport,
/// "Inline title, large title, edge effect"). Measured on the iOS 27.3
/// simulator: the rim, and the effect behind a header there at rest. NEAR: that
/// it comes and goes there on the same spring, and Reduce Transparency.
///
/// See also:
///
///  * `GlassPageScaffold`, the page whose bars follow it.
///  * [GlassScrollEdgeEffects], the effects it draws.
///  * `GlassSafeAreaBar`, a bar of an app that it draws an edge effect under.
///  * [GlassScrollIndicator], the indicator it shows.
class const GlassContentScroll({
  /// The scroll view.
  required final Widget child,

  /// The effects at its top and bottom edges.
  final GlassScrollEdgeEffects edgeEffects = const GlassScrollEdgeEffects(),

  /// Which scroll notifications come from the page's scroll view.
  final ScrollNotificationPredicate notificationPredicate =
      defaultScrollNotificationPredicate,

  /// Called in place of scrolling the content to its top when the status bar
  /// is tapped, for content whose top is not a scroll offset, such as a feed
  /// laid out from estimated heights; null scrolls to the top end, the start
  /// of a list or the far end of a list that grows from the bottom, as
  /// UIKit's `scrollsToTop` does.
  final VoidCallback? onScrollToTop,

  /// How a drag on the scroll view lets the software keyboard go, as
  /// `UIScrollView.keyboardDismissMode` does; manual by default.
  ///
  /// [GlassKeyboardDismissBehavior.onDrag] puts Flutter's
  /// [ScrollViewKeyboardDismissBehavior.onDrag] into the scroll behavior of
  /// the scroll views inside, each of which lets the keyboard go as a drag
  /// first scrolls it; a scroll from code leaves it.
  /// [GlassKeyboardDismissBehavior.manual] leaves the scroll behavior's own.
  ///
  /// [GlassKeyboardDismissBehavior.interactive] wraps the scroll view in a
  /// [GlassKeyboardDismissRegion]: the keyboard follows a finger that drags
  /// down into it, and [GlassKeyboard.heightOf] with it. Where the platform
  /// does not track the keyboard, anywhere but on iOS under a
  /// `GlassPlatformScope`, the region does nothing, and a drag lets the
  /// keyboard go as [GlassKeyboardDismissBehavior.onDrag] does.
  final GlassKeyboardDismissBehavior keyboardDismissBehavior =
      GlassKeyboardDismissBehavior.manual,

  /// Whether the vertical scroll views inside show their scroll indicator, as
  /// UIKit's `showsVerticalScrollIndicator` and SwiftUI's
  /// `scrollIndicators(_:)` say; true by default.
  final bool showsIndicators = true,

  /// A value that flashes the scroll indicators each time it changes, as
  /// SwiftUI's `scrollIndicatorsFlash(trigger:)` does: each indicator whose
  /// content does not fit fades in, shows for a moment and fades out, as
  /// UIKit's `flashScrollIndicators()` does.
  final Object? indicatorsFlashTrigger,
  super.key,
}) extends StatefulWidget {
  /// Marks [child] as the page's scroll view.
  this;

  /// The scroll view the bars around [context] follow, the latest onstage
  /// [GlassContentScroll] to claim the page, the floating tab bar or the tab
  /// scaffold [context] is in, or null outside them and in a presentation
  /// shown from one, such as a sheet, that has no page of its own.
  ///
  /// An app's own bar minimizes or fades a title from it, as UIKit's bars
  /// observe `contentScrollView(for:)`. It changes without a rebuild:
  /// listen to it.
  static ValueListenable<MotionScroll?>? maybeFollowedOf(
    BuildContext context,
  ) => GlassChrome.isPresentedAt(context)
      ? null
      : GlassChrome.maybeOf(context)?.active;

  /// Notifies in the frame of each tap on the status bar that sends a
  /// scroll view around [context] to its top, before the scroll view moves,
  /// or null outside a page, a floating tab bar or a tab scaffold.
  ///
  /// A minimized tab bar expands on it at once, as iOS 27's does while the
  /// content is still far from its top.
  static Listenable? maybeStatusBarTapsOf(BuildContext context) =>
      GlassChrome.maybeOf(context)?.taps;

  @override
  State<GlassContentScroll> createState() => _GlassContentScrollState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        DiagnosticsProperty<GlassScrollEdgeEffects>(
          'edgeEffects',
          edgeEffects,
          defaultValue: const GlassScrollEdgeEffects(),
        ),
      )
      ..add(
        ObjectFlagProperty<ScrollNotificationPredicate>.has(
          'notificationPredicate',
          notificationPredicate,
        ),
      )
      ..add(
        ObjectFlagProperty<VoidCallback>.has('onScrollToTop', onScrollToTop),
      )
      ..add(
        EnumProperty<GlassKeyboardDismissBehavior>(
          'keyboardDismissBehavior',
          keyboardDismissBehavior,
          defaultValue: GlassKeyboardDismissBehavior.manual,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'showsIndicators',
          showsIndicators,
          defaultValue: true,
        ),
      )
      ..add(
        DiagnosticsProperty<Object>(
          'indicatorsFlashTrigger',
          indicatorsFlashTrigger,
          defaultValue: null,
        ),
      );
  }
}

/// The [GlassContentScroll] a page scaffold and a `GlassSafeAreaBar` put
/// around their content, so that the bars follow the page's scroll view
/// without the app marking it.
///
/// It follows the outermost vertical scroll view that passes under the page's
/// bars, from its first layout until it leaves the tree: the one at the top of
/// the page, or, where a page with no bar at its top has none there, one that
/// passes under the bar at its bottom. A [GlassContentScroll]
/// of the app's in the page keeps its scroll views to itself, and with it, or
/// with no such scroll view, this one follows nothing and draws nothing.
@internal
class const PageContentScroll({required super.child, super.key})
    extends GlassContentScroll;

class _GlassContentScrollState() extends State<GlassContentScroll> {
  // The scroll and metrics notifications a content scroll heard, which a
  // page's around it leaves to that one.
  static final _taken = Expando<bool>();

  late final bool _ofPage = widget is PageContentScroll;
  // Whether there is a scroll view to follow: a page's own waits for one.
  late bool _follows = !_ofPage;
  // The scroll view whose place in the page [_passesUnderBars] looked up last.
  BuildContext? _lookedUp;
  bool _passes = false;
  // The outermost vertical scroll views, the latest last.
  final _scrollViews = <_FollowableState>[];
  // Those of them that came to show in this frame.
  final _arrived = <_FollowableState>{};
  bool _shown = true;

  late final MotionClock _clock;
  // One scroll for the state's life: an inline predicate rebuilt in a glide
  // keeps the glide.
  late final MotionScroll _scroll = MotionScroll(
    predicate: (notification) => widget.notificationPredicate(notification),
    clock: _clock,
  );
  late final MotionSelection<ScrollMetrics?> _metrics;
  late final _top = PartPresence.scrollEdge(clock: _clock);
  late final _bottom = PartPresence.scrollEdge(clock: _clock);
  GlassChrome? _chrome;
  TopBarCollapse _collapse = const TopBarCollapse();
  _RowEdge? _rowEdge;
  bool _floats = false;
  bool _liesOver = false;
  final _tapBand = GlobalKey(debugLabel: 'GlassContentScroll');
  // The scroll view keeps its state as a region comes around it or goes.
  final _scrollView = GlobalKey(debugLabel: 'GlassContentScroll scroll view');
  final _bare = FollowedScroll();
  ChromeTaps? _bandTaps;
  bool _laidOut = false;
  // The headers of a scroll view with no [_Followable].
  final _pinned = PinnedHeaders();
  // The [_heading] of the last build.
  _FollowableState? _headed;
  late final _flashes = MotionSignal<Object?>(
    widget.indicatorsFlashTrigger,
    clock: _clock,
  );

  @override
  void initState() {
    super.initState();
    _clock = MotionClockScope.of(context);
    _metrics = _scroll.select((s) => s.metrics)..addRenderListener(_scrolled);
    _scroll.tellUnderBars(top: _top, bottom: _bottom);
    FocusManager.instance.addListener(_focusMoved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _floats = GlassChrome.floatsAt(context);
    final liesOver = GlassChrome.liesOverAt(context);
    final chrome = _floats ? null : GlassChrome.maybeOf(context);
    final sameBars =
        liesOver == _liesOver && _followedBySameBars(chrome, _chrome);
    if (!sameBars) _release();
    _chrome = chrome;
    _liesOver = liesOver;
    _collapseBy(chrome?.edges.collapse ?? const TopBarCollapse());
    _scrolled();
    final wasShown = _shown;
    _shown = isShownAt(context);
    if (!_follows) return;
    if (_shown) {
      _claim();
    } else if (wasShown) {
      for (final chrome in _followers) {
        chrome.active.hide(_scroll);
      }
    }
  }

  void _collapseBy(TopBarCollapse collapse) {
    if (collapse == _collapse) return;
    _collapse.rowAway?.removeListener(_scrolled);
    _collapse = collapse;
    final away = collapse.rowAway?..addListener(_scrolled);
    _rowEdge = switch (collapse.rowEdge) {
      final edge? when away != null => (
        presence: _RowEdgePresence(_top.progressListenable, edge),
        strength: _RowEdgeStrength(edge),
        away: away,
      ),
      _ => null,
    };
  }

  @override
  void didUpdateWidget(GlassContentScroll oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.indicatorsFlashTrigger != widget.indicatorsFlashTrigger) {
      _flashes.write(_clock.now, widget.indicatorsFlashTrigger);
    }
  }

  // The content's mask while it lies on glass, which its bands fade toward.
  GlassScrollEdgeMask? _mask;

  @override
  void dispose() {
    FocusManager.instance.removeListener(_focusMoved);
    _release();
    _mask?.dispose();
    _bare.dispose();
    _metrics.removeRenderListener(_scrolled);
    _collapse.rowAway?.removeListener(_scrolled);
    _pinned.dispose();
    super.dispose();
  }

  // A scaffold around this one rebuilds with a new chrome for the same bars:
  // only other bars take the claim away, or the bars would drop the scroll
  // view for a frame and a large title scrolled away would come back.
  static bool _followedBySameBars(GlassChrome? a, GlassChrome? b) {
    if (a == null || b == null) return identical(a, b);
    return identical(a.active, b.active) &&
        a.liesOver == b.liesOver &&
        _followedBySameBars(a.outer, b.outer);
  }

  Iterable<GlassChrome> get _followers =>
      _liesOver ? const [] : _chrome?.followers ?? const [];

  // The bars follow the claimed scroll view by swapping their render
  // listeners, without building, so the claim takes effect at once.
  void _claim() {
    for (final chrome in _followers) {
      chrome.active.follow(_scroll, _scrollToTop);
    }
    _placeBand();
  }

  void _release() {
    for (final chrome in _followers) {
      chrome.active.release(_scroll);
    }
    _bare.release(_scroll);
    _dropBand();
  }

  // Outside any page the status bar's tap reaches the scroll view through
  // its own box, under the root around it; in a page, through the page's
  // band.
  void _placeBand() {
    var scope = _chrome;
    while (scope != null && scope.band == null) {
      scope = scope.outer;
    }
    final taps = scope == null ? _chrome?.taps : null;
    if (taps != null) _bare.follow(_scroll, _scrollToTop);
    if (identical(taps, _bandTaps)) return;
    _dropBand();
    _bandTaps = taps?..addBand(_tapBand, _bare);
  }

  void _dropBand() {
    _bandTaps?.removeBand(_tapBand, _bare);
    _bandTaps = null;
  }

  // What a tap on the status bar does: the widget's own start, or the
  // scroll to the top end, as UIKit's `scrollsToTop` does.
  void _scrollToTop() {
    if (widget.onScrollToTop case final custom?) return custom();
    final position = _scroll.position;
    if (position == null || !position.hasPixels) return;
    scrollToTop(position);
  }

  // Flutter brings what the keys focus into the scroll view, whose ends lie
  // under the bars: here it goes on to clear them.
  void _focusMoved() {
    final position = _scroll.position;
    var at = FocusManager.instance.primaryFocus?.context;
    if (!KeyboardUse.inUse || position == null || !position.haveDimensions) {
      return;
    }
    while (at != null) {
      final scrollable = Scrollable.maybeOf(at);
      if (scrollable == null) return;
      if (identical(scrollable.position, position)) break;
      at = scrollable.context;
    }
    final focused = at?.findRenderObject();
    if (focused == null) return;
    final (top, bottom) = _covered;
    final to = revealOffsetOf(
      position,
      focused,
      covered: EdgeInsets.only(top: top, bottom: bottom),
    );
    if (to != position.pixels) position.jumpTo(to);
  }

  // How much of the scroll view the bars cover at its top and its bottom.
  (double, double) _covered = (0, 0);

  // A glide that starts while the scroll still reads as a drag starts at
  // the finger's release; one that does not know where it rests yet is
  // still that release's, as the scroll works out its target.
  bool _released() => switch (_scroll.phase) {
    MotionScrollPhase.dragging => true,
    MotionScrollPhase.decelerating => _scroll.glideTarget == null,
    MotionScrollPhase.idle || MotionScrollPhase.programmatic => false,
  };

  // Whether the glass the content floats in ends at its top with no bar there:
  // the edge effect lies behind the header pinned at that rim, while one is.
  bool get _topRim {
    final edges = _chrome?.edges;
    return (edges?.rim ?? _floats) && edges?.top == null;
  }

  bool get _pinsAtRim => _topRim && (_headed?.headers.value ?? 0) > 0;
  // The [_pinsAtRim] the effect last heard of.
  bool _heardPinned = false;

  void _scrolled() {
    final metrics = _scroll.metrics;
    final laidOut = metrics != null && metrics.hasContentDimensions;
    // Content under a bar when the page appears shows its effect at once.
    final appears = laidOut && !_laidOut;
    if (kDebugMode && appears) _debugCheckPadding();
    _laidOut = laidOut;
    final (above, below) = laidOut && metrics.axis == Axis.vertical
        ? (metrics.fromTop, metrics.toBottom)
        : (0.0, 0.0);
    _heardPinned = _pinsAtRim;
    final scrolled = above > _collapse.riseAt(above) + 0.5;
    _show(_top, _topRim ? _heardPinned : scrolled, appears);
    _show(_bottom, below > 0.5, appears);
  }

  void _debugCheckPadding() {
    // After the frame: the page stands where it is laid out; a report.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final position = _scroll.position;
      final edges = _chrome?.edges;
      if (!mounted || position == null || edges?.top == null) return;
      debugTellPaddedUnderBar(position, edges!.topExtent);
    }, debugLabel: 'GlassContentScroll.debugCheckPadding');
  }

  void _show(Presence edge, bool shown, bool appears) =>
      _scroll.turn(edge, _clock.now, shown: shown, appears: appears);

  /// How far a band reaches past a floating bar at the bottom, soft or
  /// hard alike: the bar's length in UIKit's layout, 86 points over a 76
  /// point toolbar and 93 over an 83 point tab bar, where a custom bar's
  /// band is as tall as the bar (bars passport, "Hard band (thin film):
  /// fully explained", iOS 27.2 simulator).
  static const double _floatingReach = 10;

  static double _pastOf(GlassBarScrollEdge? bar) =>
      bar != null && bar.floats ? _floatingReach : 0;

  /// The band [style] draws over [bar], or behind the header at the [rim] of
  /// floating glass: none, or whether it is hard and how far it reaches past
  /// the bar's extent.
  ///
  /// A bar with a background of its own has one only where headers [pin] at it,
  /// which shows behind them alone ([_PinnedPresence]).
  static ({bool hard, double past})? _band(
    GlassScrollEdgeEffect style,
    GlassBarScrollEdge? bar, {
    bool rim = false,
    bool pin = false,
  }) => switch ((style, bar)) {
    (GlassScrollEdgeEffect.hidden, _) => null,
    (GlassScrollEdgeEffect.automatic, GlassBarScrollEdge.floating) => null,
    (GlassScrollEdgeEffect.automatic, GlassBarScrollEdge.filled) when !pin =>
      null,
    (GlassScrollEdgeEffect.soft, _) => (hard: false, past: _pastOf(bar)),
    (GlassScrollEdgeEffect.hard, _) ||
    (
      _,
      GlassBarScrollEdge.navigation ||
          GlassBarScrollEdge.filled ||
          GlassBarScrollEdge.floatingBare,
    ) => (hard: true, past: _pastOf(bar)),
    (_, GlassBarScrollEdge.plain || null) => (hard: rim, past: 0),
  };

  bool get _dismissesOnDrag => switch (widget.keyboardDismissBehavior) {
    GlassKeyboardDismissBehavior.manual => false,
    GlassKeyboardDismissBehavior.onDrag => true,
    GlassKeyboardDismissBehavior.interactive => !GlassKeyboardScope.dismissesOf(
      context,
    ),
  };

  // Whether the scroll view of [notification] is the page's: the outermost
  // vertical one, which passes under a bar. A text view or a list in the
  // middle of a page moves nothing the bars could answer to, and a wheel is a
  // control.
  bool _passesUnderBars(Notification notification) {
    final (depth, axis, scrolled) = switch (notification) {
      ScrollNotification(:final depth, :final metrics, :final context) ||
      ScrollMetricsNotification(
        :final depth,
        :final metrics,
        :final BuildContext? context,
      ) => (depth, metrics.axis, context),
      _ => (1, Axis.vertical, null),
    };
    if (depth != 0 ||
        axis != Axis.vertical ||
        scrolled == null ||
        !scrolled.mounted) {
      return false;
    }
    if (identical(scrolled, _lookedUp) &&
        notification is ScrollUpdateNotification) {
      return _passes;
    }
    _lookedUp = scrolled;
    return _passes = _isUnderBars(scrolled.findRenderObject());
  }

  bool _isUnderBars(RenderObject? scrolled) {
    final content = context.findRenderObject();
    final edges = _chrome?.edges;
    if (content is! RenderBox || edges == null) return false;
    final viewport = _viewportIn(scrolled, content);
    if (viewport == null) return false;
    bool startsAtTop(RenderBox viewport) =>
        viewport.localToGlobal(Offset.zero, ancestor: content).dy <
        edges.topExtent - 0.5;
    if (startsAtTop(viewport)) return true;
    final bottom = Offset(0, viewport.size.height);
    if (edges.top != null ||
        viewport.localToGlobal(bottom, ancestor: content).dy <=
            content.size.height - edges.bottomExtent + 0.5) {
      return false;
    }
    // Beside a list that fills the page it is a panel in it.
    return !_scrollViews.any((scrollView) {
      if (!scrollView.isShown) return false;
      final other = _viewportIn(scrollView.context.findRenderObject(), content);
      return other != null && other.hasSize && startsAtTop(other);
    });
  }

  // The viewport in [scrolled], which [content] holds and which is no wheel.
  static RenderBox? _viewportIn(RenderObject? scrolled, RenderBox content) {
    final viewport = _findViewport(scrolled);
    return viewport == null ||
            viewport is RenderListWheelViewport ||
            !_holds(content, viewport)
        ? null
        : viewport;
  }

  // The list of a menu or a popover is heard through its anchor in the page,
  // and lies over it.
  static bool _holds(RenderObject content, RenderObject viewport) {
    for (RenderObject? at = viewport; at != null; at = at.parent) {
      if (identical(at, content)) return true;
    }
    return false;
  }

  static RenderBox? _findViewport(RenderObject? object) {
    if (object is RenderBox && object is RenderAbstractViewport) return object;
    RenderBox? found;
    object?.visitChildren((child) => found ??= _findViewport(child));
    return found;
  }

  void _came(_FollowableState scrollView) {
    _scrollViews.add(scrollView);
    _arrived.add(scrollView);
  }

  // A scroll view has left the tree. Where the bars of a page followed it, they
  // go on to the latest one that shows under them, or back to how they stand
  // without one.
  void _left(_FollowableState scrollView) {
    _scrollViews.remove(scrollView);
    _arrived.remove(scrollView);
    if (_ofPage) _gone(scrollView.position);
  }

  // A scroll view tells of its layout once the frame is over: what stands at
  // the edges of its content reads that layout in the frame.
  bool get _awaitsLayout =>
      _arrived.isNotEmpty ||
      _scroll.isBehindLayout ||
      !identical(_heading, _headed) ||
      _pinsAtRim != _heardPinned;

  // The scroll view the bars follow, where it has headers to pin: the edge
  // effect of the bar at its top lies in it, under them.
  _FollowableState? get _heading {
    if (!_follows) return null;
    final position = _scroll.position;
    for (final scrollView in _scrollViews) {
      if (identical(scrollView.position, position)) {
        return scrollView.headers.isNotEmpty ? scrollView : null;
      }
    }
    return null;
  }

  void _readLayout() {
    if (_arrived.isNotEmpty || !identical(_heading, _headed)) {
      var root = context as Element;
      context.visitAncestorElements((element) {
        root = element;
        return true;
      });
      // The frame has built, so what builds for the scroll view the bars start
      // to follow builds here, as a layout builder does: an app's own bar may
      // listen for it anywhere.
      root.owner!.buildScope(root, () {
        for (final scrollView in _arrived) {
          if (scrollView.isShown) _leads(scrollView);
        }
        if (!identical(_heading, _headed)) setState(() {});
      });
      _arrived.clear();
    }
    _scroll.catchUpWithLayout();
    if (_pinsAtRim != _heardPinned) _scrolled();
  }

  void _gone(ScrollPosition position) {
    if (!_follows || !identical(position, _scroll.position)) return;
    for (final other in _scrollViews.reversed) {
      if (other.isShown && _leads(other)) return;
    }
    _follows = _laidOut = false;
    _lookedUp = null;
    _release();
    _top.turn(_clock.now, shown: false, animated: false);
    _bottom.turn(_clock.now, shown: false, animated: false);
  }

  // Follows [scrollView] if it is laid out under the bars, or, where the app
  // marks it, if none is followed yet.
  bool _leads(_FollowableState scrollView) {
    final ScrollableState(:position, :notificationContext) =
        scrollView.widget.scrollable;
    if (notificationContext == null || !position.haveDimensions) return false;
    // Its metrics, as Flutter reports them of one it has just laid out.
    final metrics = ScrollMetricsNotification(
      metrics: position.copyWith(),
      context: notificationContext,
    );
    if (_ofPage ? !_passesUnderBars(metrics) : _scroll.metrics != null) {
      return false;
    }
    scrollView.heard = true;
    _follow(metrics);
    return true;
  }

  // A scroll view whose own behavior shows no overscroll indicator has no
  // [_Followable] to tell that it leaves: the widget it was heard from does.
  void _watch() {
    final (position, context) = (_scroll.position, _lookedUp);
    if (position == null || context == null || !context.mounted) return;
    for (final scrollView in _scrollViews) {
      if (identical(scrollView.position, position)) return;
    }
    context.dependOnInheritedWidgetOfExactType<_Watched>(aspect: position);
  }

  // Whether the bars leave the scroll view of [notification] for the one they
  // follow: it is out of sight, or beside that one and only laid out again.
  bool _standsBack(Notification notification) {
    final context = _lookedUp;
    _FollowableState? from;
    _FollowableState? leader;
    for (final scrollView in _scrollViews) {
      final ScrollableState(:position, :notificationContext) =
          scrollView.widget.scrollable;
      if (identical(notificationContext, context)) from = scrollView;
      if (_follows && identical(position, _scroll.position)) {
        leader = scrollView;
      }
    }
    if (from == null || identical(from, leader)) return false;
    // In a page out of sight nothing shows: there the first one stands in.
    if (!from.isShown) return _shown || leader != null;
    final again = from.heard;
    from.heard = true;
    return again &&
        leader != null &&
        leader.isShown &&
        notification is ScrollMetricsNotification;
  }

  void _follow(Notification notification) {
    _scroll.follow(notification);
    _watch();
    if (_follows) return;
    if (_shown) _claim();
    setState(() => _follows = true);
  }

  // Whether the scroll view heard first is only being laid out, which is no
  // time to build: one that opens past its content starts back in there. It is
  // followed once its layout is over.
  bool get _isLaidOutNow =>
      !_follows &&
      SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks;

  bool _heard(Notification notification) {
    if (_ofPage) {
      if (_taken[notification] ?? !_passesUnderBars(notification)) return false;
      _taken[notification] = true;
      if (!_isLaidOutNow && !_standsBack(notification)) _follow(notification);
      return false;
    }
    if (notification is ScrollNotification ||
        notification is ScrollMetricsNotification) {
      _taken[notification] = true;
    }
    if (notification
        case ScrollUpdateNotification(
          dragDetails: _?,
          :final context?,
        )
        when _dismissesOnDrag && _leavesKeyboard(context)) {
      final scope = FocusScope.of(context);
      if (!scope.hasPrimaryFocus && scope.hasFocus) {
        FocusManager.instance.primaryFocus?.unfocus();
      }
    }
    _scroll.follow(notification);
    return false;
  }

  // Whether [context] is in a [ScrollView] with no behavior of its own, which
  // leaves the keyboard to this widget ([_IndicatorBehavior]).
  static bool _leavesKeyboard(BuildContext context) {
    var leaves = false;
    var scrollables = 0;
    context.visitAncestorElements((element) {
      final widget = element.widget;
      if (widget is ScrollView) {
        leaves = widget.keyboardDismissBehavior == null;
        return false;
      }
      return widget is! Scrollable || ++scrollables < 2;
    });
    return leaves;
  }

  // What a page's own put around this one, which takes its place, left out.
  static ScrollBehavior _withoutPages(ScrollBehavior behavior) =>
      switch (behavior) {
        _IndicatorBehavior(:final follower, :final parent)
            when follower._ofPage =>
          _withoutPages(parent),
        _ => behavior,
      };

  @override
  Widget build(BuildContext context) {
    final renderer = GlassRendererScope.of(context);
    final edges = _chrome?.edges;
    final topRim = _topRim;
    final top = _band(
      widget.edgeEffects.top,
      edges?.top,
      rim: topRim,
      pin: true,
    );
    final bottom = _band(
      widget.edgeEffects.bottom,
      edges?.bottom,
    );
    final behind = edges?.background ?? GlassTheme.colorsOf(context).background;
    // On glass the band fades the content toward the glass, by masking it,
    // on an opaque fill toward the page (iOS 27.2: in a floating sheet the
    // pocket replays the blurred glass behind the content, docked the page's
    // colour). Under Reduce Transparency the page fills on glass too
    // ([GlassVibrantFill]), and its colour covers the band; glass that floats
    // over a page keeps a fill of its own, whatever the page's.
    final rim = edges?.rim ?? _floats;
    final reduced = GlassTraits.of(context).reduceTransparency;
    final onGlass =
        rim || (GlassMaterialContext.of(context).isGlass && !reduced);
    final mask = onGlass ? _mask ??= GlassScrollEdgeMask() : null;
    final background = onGlass ? behind.withValues(alpha: 0) : behind;
    // A rim takes nothing of the insets that reach the glass: no bar is there.
    final bottomRim = rim && edges?.bottom == null;
    final padding = MediaQuery.paddingOf(context);
    final topExtent = topRim ? 0.0 : edges?.topExtent ?? padding.top;
    final bottomExtent = bottomRim
        ? 0.0
        : edges?.bottomExtent ?? padding.bottom;
    final covered = math.max<double>(0, topExtent - _collapse.atStart);
    _covered = (covered, bottomExtent);
    final headed = _headed = _heading;
    final atRim = topRim ? headed?.headers.last : null;
    final pinned = atRim ?? headed?.headers ?? _pinned;
    final rowEdge = _rowEdge;
    final presence = rowEdge?.presence ?? _top.progressListenable;
    final behindHeaders =
        edges?.top == GlassBarScrollEdge.filled &&
        widget.edgeEffects.top == GlassScrollEdgeEffect.automatic;
    final topBand = _follows && top != null && (topExtent > 0 || atRim != null)
        ? renderer.buildScrollEdge(
            context,
            GlassScrollEdgeDetails(
              edge: AxisDirection.up,
              hard: top.hard,
              extent: covered,
              systemExtent: math.min(
                edges?.topSystemExtent ?? topExtent,
                covered,
              ),
              presence: behindHeaders
                  ? _PinnedPresence(presence, pinned)
                  : presence,
              strength: rowEdge?.strength,
              background: background,
              reach: rowEdge == null
                  ? pinned
                  : _RowEdgeReach(rowEdge.away, pinned),
              mask: mask,
            ),
          )
        : null;
    final configuration = _withoutPages(ScrollConfiguration.of(context));
    final scrollView = ScrollConfiguration(
      key: _scrollView,
      behavior: _IndicatorBehavior(
        _collapse.atStart <= 0
            ? configuration
            : configuration.copyWith(
                physics: LargeTitleScrollPhysics(
                  collapseExtent: _collapse.atStart,
                  released: _released,
                  parent: configuration.getScrollPhysics(context),
                ),
              ),
        shows: widget.showsIndicators,
        collapse: _collapse.extent,
        flashTrigger: _flashes,
        follower: this,
        keyboardDismissBehavior: _dismissesOnDrag
            ? ScrollViewKeyboardDismissBehavior.onDrag
            : null,
      ),
      child: RevealInsets(
        insets: _follows
            ? EdgeInsets.only(top: _covered.$1, bottom: _covered.$2)
            : EdgeInsets.zero,
        child: _Watched(follower: this, child: widget.child),
      ),
    );
    final content =
        widget.keyboardDismissBehavior ==
            GlassKeyboardDismissBehavior.interactive
        ? GlassKeyboardDismissRegion(child: scrollView)
        : scrollView;
    return MotionScope(
      motion: _top,
      child: MotionScope(
        motion: _bottom,
        child: NotificationListener<Notification>(
          onNotification: _heard,
          child: Stack(
            key: _tapBand,
            fit: StackFit.passthrough,
            children: [
              GlassScrollEdgeMasked(
                mask: headed == null ? mask : null,
                child: PinnedHeaderScope(
                  top: topExtent,
                  collapse: _collapse,
                  headers: _pinned,
                  child: _HeadedEdge(
                    scrollView: headed,
                    band: topBand,
                    mask: mask,
                    child: _LaidOut(follower: this, child: content),
                  ),
                ),
              ),
              if (headed == null && topBand != null)
                Positioned.fill(child: topBand),
              if (_follows && bottom != null && bottomExtent > 0)
                Positioned.fill(
                  child: renderer.buildScrollEdge(
                    context,
                    GlassScrollEdgeDetails(
                      edge: AxisDirection.down,
                      hard: bottom.hard,
                      extent: bottomExtent + bottom.past,
                      presence: _bottom.progressListenable,
                      background: background,
                      mask: mask,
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

// How present the edge effect is under a navigation row that comes back over
// scrolled content.
class _RowEdgePresence(
  final ValueListenable<double> _presence,
  final ValueListenable<RowEdge> _edge,
) extends HeardThrough implements ValueListenable<double> {
  @override
  double get value => _presence.value * _edge.value.presence;

  @override
  Iterable<Listenable> get sources => [_presence, _edge];
}

// How strong it is there.
class _RowEdgeStrength(final ValueListenable<RowEdge> _edge)
    extends HeardThrough
    implements ValueListenable<double> {
  @override
  double get value => _edge.value.strength;

  @override
  Iterable<Listenable> get sources => [_edge];
}

// How far it reaches there past the bar with its row in place: short of it by
// as much of the row as is away, and past that by the headers pinned under it.
@immutable
class _RowEdgeReach(
  final ValueListenable<double> _rowAway,
  final ValueListenable<double> _pinned,
) extends HeardThrough implements ValueListenable<double> {
  @override
  double get value => _pinned.value - _rowAway.value;

  @override
  Iterable<Listenable> get sources => [_rowAway, _pinned];

  @override
  bool operator ==(Object other) =>
      other is _RowEdgeReach &&
      other._rowAway == _rowAway &&
      other._pinned == _pinned;

  @override
  int get hashCode => Object.hash(_rowAway, _pinned);
}

// How present it is under a bar with a background of its own: only while
// headers are pinned there.
@immutable
class _PinnedPresence(
  final ValueListenable<double> _presence,
  final ValueListenable<double> _pinned,
) extends HeardThrough implements ValueListenable<double> {
  @override
  double get value => _pinned.value > 0 ? _presence.value : 0;

  @override
  Iterable<Listenable> get sources => [_presence, _pinned];

  @override
  bool operator ==(Object other) =>
      other is _PinnedPresence &&
      other._presence == _presence &&
      other._pinned == _pinned;

  @override
  int get hashCode => Object.hash(_presence, _pinned);
}

typedef _RowEdge = ({
  ValueListenable<double> presence,
  ValueListenable<double> strength,
  ValueListenable<double> away,
});

/// Hands [scrollView] the edge effect of the bar at its top, which lies on its
/// rows and under the headers it pins, as a scroll view of iOS has its own, and
/// what fades its rows alone.
class const _HeadedEdge({
  /// The scroll view that has it, or null for the page.
  required final _FollowableState? scrollView,

  /// The effect, or null for none.
  required final Widget? band,

  /// What fades the rows under the effects at both ends, or null.
  required final GlassScrollEdgeMask? mask,
  required super.child,
}) extends InheritedWidget {
  static _HeadedEdge? of(BuildContext context, _FollowableState scrollView) {
    final edge = context.dependOnInheritedWidgetOfExactType<_HeadedEdge>();
    return identical(edge?.scrollView, scrollView) ? edge : null;
  }

  @override
  bool updateShouldNotify(_HeadedEdge oldWidget) =>
      scrollView != null || oldWidget.scrollView != null;
}

/// Has [follower] read the layout of its scroll views in the frame that lays
/// them out.
class const _LaidOut({
  required final _GlassContentScrollState follower,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderLaidOut createRenderObject(BuildContext context) =>
      _RenderLaidOut(follower);
}

class _RenderLaidOut(final _GlassContentScrollState _follower)
    extends RenderProxyBox
    with MotionResolveHost {
  @override
  bool get resolvesEveryFrame => _follower._awaitsLayout;

  @override
  void resolve() => _follower._readLayout();
}

/// The scroll behavior of the scroll views a [GlassContentScroll] holds: its
/// [parent]'s, with iOS 27's indicator over each vertical one in place of the
/// platform's scrollbar, unless it [shows] none, and its
/// [keyboardDismissBehavior] where it has one: a [ScrollView] is not told
/// of it, as it would lose its state in the widgets it puts around itself for
/// it, and [GlassContentScroll] lets the keyboard go in its place.
///
/// The first vertical scroll view takes the page's insets at its place, less
/// the large title's [collapse], since UIKit lays the track out under the
/// collapsed bar, and the display's corners; one inside it takes neither
/// (`GlassContentScroll`).
final class const _IndicatorBehavior(
  super.parent, {
  required final bool shows,
  required final double collapse,
  required final ValueListenable<Object?> flashTrigger,

  /// What follows the outermost scroll views.
  required final _GlassContentScrollState follower,
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior,
}) extends ParentScrollBehavior {
  this;

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final controller = details.controller;
    if (controller == null ||
        axisDirectionToAxis(details.direction) != Axis.vertical) {
      return child;
    }
    if (context.getInheritedWidgetOfExactType<_InVerticalScroll>() != null) {
      final inner = InnerReveal(
        child: RevealInsets(insets: EdgeInsets.zero, child: child),
      );
      if (!shows) return inner;
      return GlassScrollIndicator(
        controller: controller,
        flashTrigger: flashTrigger,
        child: inner,
      );
    }
    if (!shows) return child;
    return _PageIndicator(
      controller: controller,
      collapse: collapse,
      flashTrigger: flashTrigger,
      child: child,
    );
  }

  // Here and not around the scrollbar: a behavior of an app's over this one
  // that shows no scrollbars still builds this.
  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final built = super.buildOverscrollIndicator(context, child, details);
    if (axisDirectionToAxis(details.direction) != Axis.vertical ||
        context.getInheritedWidgetOfExactType<_InVerticalScroll>() != null) {
      return built;
    }
    if (context case StatefulElement(state: final ScrollableState scrollable)) {
      final lift = LiftedRoom.liftOf(context);
      return _InVerticalScroll(
        child: _Followable(
          scrollable: scrollable,
          follower: follower,
          child: lift == null
              ? built
              : LiftedScrollRoom(
                  lift: lift,
                  position: scrollable.position,
                  child: built,
                ),
        ),
      );
    }
    return _InVerticalScroll(child: built);
  }

  @override
  bool shouldNotify(_IndicatorBehavior oldDelegate) =>
      shows != oldDelegate.shows ||
      collapse != oldDelegate.collapse ||
      !identical(flashTrigger, oldDelegate.flashTrigger) ||
      keyboardDismissBehavior != oldDelegate.keyboardDismissBehavior ||
      super.shouldNotify(oldDelegate);

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      WholePixelScrollPhysics(parent: super.getScrollPhysics(context));

  @override
  ScrollViewKeyboardDismissBehavior getKeyboardDismissBehavior(
    BuildContext context,
  ) => switch (keyboardDismissBehavior) {
    final own? when context.widget is! ScrollView => own,
    _ => super.getKeyboardDismissBehavior(context),
  };
}

/// The indicator of an outermost vertical scroll view, which reads the page's
/// insets at a place of its own: read from the [Scrollable]'s, each frame of a
/// keyboard would give that a new [ScrollPosition].
class const _PageIndicator({
  required final ScrollController controller,
  required final double collapse,
  required final ValueListenable<Object?> flashTrigger,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return GlassScrollIndicator(
      controller: controller,
      insets: EdgeInsets.only(
        top: math.max(0, padding.top - collapse),
        bottom: padding.bottom,
      ),
      displayCorners: displayCornersOf(context),
      flashTrigger: flashTrigger,
      child: child,
    );
  }
}

/// Tells [follower] of an outermost scroll view: whether it shows, that it
/// shows again among others that stay in the tree, as the tabs of an
/// [IndexedStack] do, and that it leaves the tree.
///
/// It keeps the headers the scroll view pins, and draws the edge effect that
/// lies under them ([_HeadedEdge]).
class const _Followable({
  required final ScrollableState scrollable,
  required final _GlassContentScrollState follower,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_Followable> createState() => _FollowableState();
}

class _FollowableState() extends State<_Followable> {
  /// Whether the scroll view shows, as far as the widgets around it say, and
  /// is not leaving the tree with others.
  bool get isShown => _isShown && !_isLeaving;
  bool _isShown = true;
  bool _isLeaving = false;

  /// Whether the follower heard of the scroll view since it last came to show.
  bool heard = false;

  /// The headers the scroll view pins.
  final headers = PinnedHeaders();

  ScrollPosition get position => widget.scrollable.position;

  @override
  void initState() {
    super.initState();
    widget.follower._came(this);
  }

  @override
  void didUpdateWidget(_Followable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.follower, widget.follower)) return;
    oldWidget.follower._left(this);
    widget.follower._came(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = isShownAt(context);
    final returns = shown && !_isShown;
    _isShown = shown;
    if (!shown) heard = false;
    if (returns) widget.follower._arrived.add(this);
  }

  @override
  void deactivate() {
    _isLeaving = true;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _isLeaving = false;
  }

  @override
  void dispose() {
    widget.follower._left(this);
    headers.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final page = PinnedHeaderScope.maybeOf(context)!;
    final edge = _HeadedEdge.of(context, this);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        GlassScrollEdgeMasked(
          mask: edge?.mask,
          child: PinnedHeaderScope(
            top: page.top,
            collapse: page.collapse,
            headers: headers,
            child: widget.child,
          ),
        ),
        if (edge?.band case final band?) ...[
          Positioned.fill(child: band),
          Positioned.fill(child: PinnedHeadersOver(headers: headers)),
        ],
      ],
    );
  }
}

/// Hears that a scroll view [follower] follows leaves the tree, from the widget
/// that depends on it with the scroll view's position
/// ([_GlassContentScrollState._watch]).
class const _Watched({
  required final _GlassContentScrollState follower,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_Watched oldWidget) => false;

  @override
  InheritedElement createElement() => _WatchedElement(this);
}

class _WatchedElement(super.widget) extends InheritedElement {
  @override
  void updateDependencies(Element dependent, Object? aspect) =>
      setDependencies(dependent, aspect);

  @override
  void removeDependent(Element dependent) {
    final position = getDependencies(dependent);
    super.removeDependent(dependent);
    if (position is! ScrollPosition) return;
    final follower = (widget as _Watched).follower;
    // After the frame: a scroll view that moves in the tree is back by its end,
    // and heard of again.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (follower.mounted && !dependent.mounted) follower._gone(position);
    }, debugLabel: 'GlassContentScroll.scrollViewGone');
  }
}

/// Marks the scroll views inside a vertical one, which lies under the bars.
final class const _InVerticalScroll({required super.child})
    extends InheritedWidget {
  @override
  bool updateShouldNotify(_InVerticalScroll oldWidget) => false;
}

/// Scroll physics that settle a large title out of or fully under the
/// navigation bar ([LargeTitleSnap]): a finger's release that would leave
/// the title partly away springs to the nearer end; content the app moves
/// stays where it is put.
@internal
class const LargeTitleScrollPhysics({
  /// The scroll distance over which the bar's collapsing part (a stacked
  /// search field, then the large title) goes under the row.
  required final double collapseExtent,

  /// Whether a glide that starts now starts at a finger's release.
  required final bool Function() released,
  super.parent,
}) extends ScrollPhysics {
  /// Creates the physics for a bar whose collapsing part is
  /// [collapseExtent] tall.
  this;

  @override
  LargeTitleScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      LargeTitleScrollPhysics(
        collapseExtent: collapseExtent,
        released: released,
        parent: buildParent(ancestor),
      );

  // A scroll view replaces its position when the behavior that holds these
  // physics notifies, which compares them by value: each build makes new
  // physics, and the page's next build must not replace the position.
  @override
  bool operator ==(Object other) =>
      other is LargeTitleScrollPhysics &&
      other.runtimeType == runtimeType &&
      other.collapseExtent == collapseExtent &&
      other.released == released &&
      other.parent == parent;

  @override
  int get hashCode =>
      Object.hash(runtimeType, collapseExtent, released, parent);

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final base = super.createBallisticSimulation(position, velocity);
    if (position.outOfRange || !released()) return base;
    final top = position.topEnd;
    final rest =
        position.downward(
          base == null ? position.pixels : LargeTitleSnap.restOf(base),
        ) -
        top;
    final snap = LargeTitleSnap.target(rest, collapseExtent);
    if (snap == null) return base;
    final target = position.downward(
      math.min(top + snap, position.bottomEnd),
    );
    final tolerance = toleranceFor(position);
    // A page that scrolls by less than the title collapses ends short of the
    // snap. Where it stands there a spring would end as it starts, and the
    // scroll asks for the next glide as each ends.
    if ((position.pixels - target).abs() < tolerance.distance &&
        velocity.abs() < tolerance.velocity) {
      return base;
    }
    return ScrollSpringSimulation(
      LargeTitleSnap.spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }
}
