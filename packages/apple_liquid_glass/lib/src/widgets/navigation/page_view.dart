import 'dart:async';

import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/raw/page_control.dart';
import 'package:apple_liquid_glass/src/widgets/controls/page_control.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_scroll_physics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// When a [GlassPageView] shows its page control.
///
/// SwiftUI: `PageTabViewStyle.IndexDisplayMode`.
enum GlassPageIndexDisplay() {
  /// Only with more than one page.
  automatic,

  /// Always, one page or none included.
  always,

  /// Never.
  never,
}

/// Pages that turn under a finger, with a page control over their bottom
/// edge that follows them and turns them.
///
/// UIKit: a `UIPageViewController` with a `UIPageControl`. SwiftUI: a
/// `TabView` with `.tabViewStyle(.page)`. Flutter: a `PageView`.
///
/// The pages turn on [GlassPageScrollPhysics]. A [GlassPageControl] stands
/// centered across the bottom edge, 25.67 points tall, as SwiftUI's page style
/// lays it out; its current page changes as a turning page passes halfway. A
/// tap on it changes the dot once, at the lift, and turns the page there; a
/// scrub along it shows each page it steps onto at once, without a turn.
/// [indexDisplay] says when it shows, and [backgroundStyle] when its platter
/// does: SwiftUI's `.always` background display mode is
/// [GlassPageControlBackground.prominent].
///
/// A drag starts moving the pages once the finger has gone 10 points, as a
/// UIKit scroll view's does, where Flutter waits 18; the pages' own
/// recognizers take the same slop.
///
/// A mouse drags the pages as a finger does, whatever the app's
/// [ScrollBehavior.dragDevices], and turns one with a step of its wheel. Text
/// it can select in them it selects, and a slider or another control that
/// follows a drag keeps it.
///
/// Pages inside another scroll view of the same axis, such as those of a page,
/// give it a drag that starts off their first or last page and has nowhere to
/// go in them, for as long as the finger stays down: a fling there turns the
/// page around them.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the control's place at the
/// foot of a full-screen `TabView` (page control API passport, "SwiftUI page
/// styles"), the dot that changes once at a tap's lift, and the scrub's pages,
/// which come unanimated. The turn a tap starts shows its last step 0.30 to
/// 0.31 s after the lift there, as one from code does, 0.32 s easing in and out
/// ([GlassPageScrollPhysics.turnFromCodeDuration]). Not measured: the dot while
/// a finger catches that turn, which shows the page nearest the finger here:
/// NEAR; and the drag pages give to those around them.
///
/// See also:
///
///  * [GlassPageScrollPhysics], the physics its pages turn on.
///  * [GlassPageControl], the control over its pages.
///  * [PageView], Flutter's pages without a control.
class GlassPageView extends StatefulWidget {
  /// Creates pages of [children].
  const GlassPageView({
    required List<Widget> this.children,
    this.controller,
    this.onPageChanged,
    this.scrollDirection = Axis.horizontal,
    this.pageSpacing = 0,
    this.indexDisplay = GlassPageIndexDisplay.automatic,
    this.backgroundStyle = GlassPageControlBackground.automatic,
    this.semanticLabel,
    super.key,
  }) : assert(
         pageSpacing >= 0,
         'GlassPageView.pageSpacing is in points, 0 or more, not $pageSpacing.',
       ),
       _itemCount = null,
       _itemBuilder = null;

  /// Creates [itemCount] pages that `itemBuilder` builds as each comes near
  /// the screen, as [PageView.builder] does.
  const GlassPageView.builder({
    required int this._itemCount,
    required IndexedWidgetBuilder this._itemBuilder,
    this.controller,
    this.onPageChanged,
    this.scrollDirection = Axis.horizontal,
    this.pageSpacing = 0,
    this.indexDisplay = GlassPageIndexDisplay.automatic,
    this.backgroundStyle = GlassPageControlBackground.automatic,
    this.semanticLabel,
    super.key,
  }) : assert(
         pageSpacing >= 0,
         'GlassPageView.pageSpacing is in points, 0 or more, not $pageSpacing.',
       ),
       children = null;

  /// The pages; null in a [GlassPageView.builder].
  final List<Widget>? children;

  final int? _itemCount;
  final IndexedWidgetBuilder? _itemBuilder;

  /// Which page shows and turns them from code, or null for the view's
  /// own.
  final PageController? controller;

  /// Called with the page that shows as a turning page passes halfway.
  final ValueChanged<int>? onPageChanged;

  /// The axis the pages turn along.
  ///
  /// Vertical pages show no page control, as UIKit's vertical page view
  /// controller draws none.
  final Axis scrollDirection;

  /// The space between two pages as they turn, each page as large as the
  /// view (UIKit `interPageSpacing`): 20 turns a 402 point page on a pitch
  /// of 422.
  final double pageSpacing;

  /// When the page control shows.
  final GlassPageIndexDisplay indexDisplay;

  /// When the page control's platter shows.
  final GlassPageControlBackground backgroundStyle;

  /// What screen readers read for the page control.
  final String? semanticLabel;

  /// How many pages there are: the page control's count.
  int get itemCount => children?.length ?? _itemCount!;

  /// The points a finger travels before a drag moves the pages.
  ///
  /// Measured on the iOS 27.2 simulator (page view passport, "Paging motion").
  static const _touchSlop = InteractionSession.panHysteresis;

  @override
  State<GlassPageView> createState() => _GlassPageViewState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        DiagnosticsProperty<PageController>(
          'controller',
          controller,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<ValueChanged<int>>.has(
          'onPageChanged',
          onPageChanged,
        ),
      )
      ..add(
        EnumProperty<Axis>(
          'scrollDirection',
          scrollDirection,
          defaultValue: Axis.horizontal,
        ),
      )
      ..add(DoubleProperty('pageSpacing', pageSpacing, defaultValue: 0))
      ..add(
        EnumProperty<GlassPageIndexDisplay>(
          'indexDisplay',
          indexDisplay,
          defaultValue: GlassPageIndexDisplay.automatic,
        ),
      )
      ..add(
        EnumProperty<GlassPageControlBackground>(
          'backgroundStyle',
          backgroundStyle,
          defaultValue: GlassPageControlBackground.automatic,
        ),
      )
      ..add(StringProperty('semanticLabel', semanticLabel, defaultValue: null));
  }
}

class _GlassPageViewState() extends State<GlassPageView> {
  // The pages, which keep their state as a space comes between them or goes.
  final _pages = GlobalKey();

  final _hold = _ArenaHold();
  late DragInteraction _mouse = _mouseAlong(widget.scrollDirection);
  Drag? _drag;
  double _dragged = 0;
  late final _around = _DragAround(this);
  late final _physics = WholePixelScrollPhysics(
    parent: _PagesInsidePhysics(
      _around,
      parent: const GlassPageScrollPhysics(),
    ),
  );
  PageController? _own;

  // The page in view, and the one a tap on the control turns to until that
  // turn ends: what the control shows, which the pages do not rebuild for.
  late final _page = ValueNotifier<int>(_controller.initialPage);
  final _picked = ValueNotifier<int?>(null);
  late final _current = Listenable.merge([_page, _picked]);

  PageController get _controller =>
      widget.controller ?? (_own ??= PageController());

  @override
  void didUpdateWidget(GlassPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollDirection != widget.scrollDirection) {
      _mouse = _mouseAlong(widget.scrollDirection);
    }
  }

  @override
  void dispose() {
    // What hears of the end of the drag may rebuild the tree, locked here.
    tellApp(_around.cancel);
    _page.dispose();
    _picked.dispose();
    _own?.dispose();
    super.dispose();
  }

  void _shown(int page) {
    _page.value = page;
    tellApp(() => widget.onPageChanged?.call(page));
  }

  void _pick(int page) {
    _picked.value = page;
    unawaited(_turnTo(page));
  }

  // The turn also ends where a finger, the app or a later pick takes the
  // pages over.
  Future<void> _turnTo(int page) async {
    await _controller.animateToPage(
      page,
      duration: GlassPageScrollPhysics.turnFromCodeDuration,
      curve: GlassPageScrollPhysics.turnFromCodeCurve,
    );
    if (mounted && _picked.value == page) _picked.value = null;
  }

  DragInteraction _mouseAlong(Axis axis) => _MouseDrag(
    axis: axis,
    onStart: (details) {
      // Pages it catches as they move tell of no start.
      _around.begins();
      _drag = _controller.position.drag(DragStartDetails(), () => _drag = null);
      _dragged = 0;
      _dragOn(details);
    },
    onUpdate: _dragOn,
    onEnd: (details) {
      final along = details.heldStill ? 0.0 : _along(details.velocity);
      _drag?.end(
        DragEndDetails(
          velocity: Velocity(pixelsPerSecond: _offsetOf(along)),
          primaryVelocity: along,
        ),
      );
    },
    onCancel: (t) => _drag?.cancel(),
  );

  void _dragOn(DragInteractionDetails details) {
    final along = _along(details.translation);
    final moved = along - _dragged;
    _dragged = along;
    if (moved == 0) return;
    _drag?.update(
      DragUpdateDetails(
        globalPosition: Offset.zero,
        delta: _offsetOf(moved),
        primaryDelta: moved,
      ),
    );
  }

  double _along(Offset offset) => switch (widget.scrollDirection) {
    Axis.horizontal => offset.dx,
    Axis.vertical => offset.dy,
  };

  Offset _offsetOf(double along) => switch (widget.scrollDirection) {
    Axis.horizontal => Offset(along, 0),
    Axis.vertical => Offset(0, along),
  };

  // A count that shrinks under the page on show, or an offset Flutter
  // restores, turns the pages without a word to `onPageChanged`.
  bool _heard(Notification notification) {
    switch (notification) {
      case ScrollMetricsNotification(
        depth: 0,
        metrics: PageMetrics(page: final at?),
      ):
        _page.value = at.round();
      case ScrollStartNotification(depth: 0, dragDetails: _?):
        _around.begins();
      default:
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.itemCount;
    final horizontal = widget.scrollDirection == Axis.horizontal;
    final shows =
        horizontal &&
        switch (widget.indexDisplay) {
          GlassPageIndexDisplay.never => false,
          GlassPageIndexDisplay.always => true,
          GlassPageIndexDisplay.automatic => count > 1,
        };
    final spacing = widget.pageSpacing;
    final gap = horizontal
        ? EdgeInsets.symmetric(horizontal: spacing / 2)
        : EdgeInsets.symmetric(vertical: spacing / 2);
    // Each element of a page is a node of its own: the sliver would join
    // all of them into the page's one.
    Widget spaced(Widget page) => Semantics(
      container: true,
      explicitChildNodes: true,
      child: Padding(padding: gap, child: page),
    );
    final builder = widget._itemBuilder;
    Widget pages = PageView.custom(
      key: _pages,
      controller: _controller,
      scrollDirection: widget.scrollDirection,
      pageSnapping: false,
      physics: _physics,
      onPageChanged: _shown,
      childrenDelegate: builder == null
          ? SliverChildListDelegate([
              for (final child in widget.children!) spaced(child),
            ])
          : SliverChildBuilderDelegate(
              (context, index) => spaced(builder(context, index)),
              childCount: count,
            ),
    );
    if (spacing > 0) {
      final spaced = pages;
      pages = ClipRect(
        child: RepaintBoundary(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              return OverflowBox(
                minWidth: size.width + gap.horizontal,
                maxWidth: size.width + gap.horizontal,
                minHeight: size.height + gap.vertical,
                maxHeight: size.height + gap.vertical,
                child: spaced,
              );
            },
          ),
        ),
      );
    }
    pages = InputRegion(
      interactions: [_hold, _mouse],
      child: NotificationListener<Notification>(
        onNotification: _heard,
        child: pages,
      ),
    );
    if (MediaQuery.maybeOf(context) case final media?) {
      pages = MediaQuery(
        data: media.copyWith(
          gestureSettings: const DeviceGestureSettings(
            touchSlop: GlassPageView._touchSlop,
          ),
        ),
        child: pages,
      );
    }
    return Stack(
      fit: StackFit.passthrough,
      children: [
        pages,
        if (shows)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: PageControlScrubs(
              onScrubbed: (page) => _controller.jumpToPage(page),
              child: Center(
                child: ListenableBuilder(
                  listenable: _current,
                  builder: (context, _) => GlassPageControl(
                    count: count,
                    page: (_picked.value ?? _page.value).clamp(
                      0,
                      count == 0 ? 0 : count - 1,
                    ),
                    backgroundStyle: widget.backgroundStyle,
                    semanticLabel: widget.semanticLabel,
                    onChanged: _pick,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// Takes every touch on the pages and fails it at the lift without ever
// claiming it, so the pages' drag waits for its slop even with nothing
// else under the finger, as a UIKit scroll view's pan does.
final class _ArenaHold() extends Interaction {
  this : super(role: InteractionRole.content);

  @override
  InteractionUpdate handle(InteractionInput input) => switch (input) {
    PointerUpInput() || PointerCancelInput() => const InteractionUpdate(
      fails: true,
    ),
    _ => InteractionUpdate.none,
  };
}

/// A mouse that drags the pages, which Flutter's scroll views leave to the
/// wheel ([ScrollBehavior.dragDevices]).
///
/// It is no recognizer of the pages' scroll view: past the 2 points a mouse
/// moves before it selects text, that one would have taken the drag.
final class _MouseDrag({
  required super.axis,
  required super.onStart,
  required super.onUpdate,
  required super.onEnd,
  required super.onCancel,
}) extends DragInteraction {
  this : super(contendsWithControls: true, trackpadPans: false);

  @override
  bool accepts(PointerDownInput down) =>
      super.accepts(down) && down.kind == PointerDeviceKind.mouse;

  // A control that follows a drag keeps it, as in a row that swipes.
  @override
  Set<Axis> get contestedAxes => const {};
}

/// The drag of the pages in [_pages] while it moves the scroll view around
/// them in their place.
///
/// Which of the two follows a finger is settled by its first move, as UIKit's
/// pans settle it: the pages where they can go its way, else the nearest scroll
/// view around them along the same axis that can, else the pages again, past
/// their end.
final class _DragAround(final State<GlassPageView> _pages) {
  bool _begins = false;
  bool _holds = false;
  Drag? _drag;

  /// A finger starts to drag the pages.
  void begins() {
    cancel();
    _begins = true;
  }

  /// Whether [delta], a move toward the start of the pages at [position] where
  /// positive, went to the scroll view around them.
  bool takes(ScrollMetrics position, double delta) {
    if (_begins && delta != 0) {
      _begins = false;
      final screen = _onScreen(position, delta);
      if (!_goes(position, screen)) {
        final around = _aroundFor(position.axis, screen);
        _holds = around != null;
        _drag = around?.drag(DragStartDetails(), () => _drag = null);
      }
    }
    if (!_holds) return false;
    final screen = _onScreen(position, delta);
    _drag?.update(
      DragUpdateDetails(
        globalPosition: Offset.zero,
        delta: _along(position.axis, screen),
        primaryDelta: screen,
      ),
    );
    return true;
  }

  /// Whether the drag that the finger lets go of at [velocity], the pages' own,
  /// was the scroll view's around them.
  bool ends(ScrollMetrics position, double velocity) {
    _begins = false;
    if (!_holds) return false;
    _holds = false;
    final screen = -_onScreen(position, velocity);
    _drag?.end(
      DragEndDetails(
        velocity: Velocity(pixelsPerSecond: _along(position.axis, screen)),
        primaryVelocity: screen,
      ),
    );
    return true;
  }

  /// Lets go of the scroll view around the pages where it is.
  void cancel() {
    _begins = false;
    _holds = false;
    _drag?.cancel();
  }

  static double _onScreen(ScrollMetrics position, double along) =>
      axisDirectionIsReversed(position.axisDirection) ? -along : along;

  static Offset _along(Axis axis, double distance) => switch (axis) {
    Axis.horizontal => Offset(distance, 0),
    Axis.vertical => Offset(0, distance),
  };

  // Whether the content at [position] can follow a finger moving by [screen].
  static bool _goes(ScrollMetrics position, double screen) =>
      _onScreen(position, screen) > 0
      ? position.extentBefore > 0
      : position.extentAfter > 0;

  ScrollPosition? _aroundFor(Axis axis, double screen) {
    var around = _pages.context.findAncestorStateOfType<ScrollableState>();
    while (around != null) {
      final position = around.position;
      if (position.axis == axis &&
          position.hasContentDimensions &&
          position.physics.shouldAcceptUserOffset(position) &&
          _goes(position, screen)) {
        return position;
      }
      around = around.context.findAncestorStateOfType<ScrollableState>();
    }
    return null;
  }
}

/// The physics of pages that may stand inside another scroll view: a drag
/// [_around] takes leaves them where they are.
class const _PagesInsidePhysics(final _DragAround _around, {super.parent})
    extends ScrollPhysics {
  @override
  _PagesInsidePhysics applyTo(ScrollPhysics? ancestor) =>
      _PagesInsidePhysics(_around, parent: buildParent(ancestor));

  @override
  bool get allowImplicitScrolling => parent!.allowImplicitScrolling;

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) =>
      _around.takes(position, offset)
      ? 0
      : super.applyPhysicsToUserOffset(position, offset);

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) => super.createBallisticSimulation(
    position,
    _around.ends(position, velocity) ? 0 : velocity,
  );
}
