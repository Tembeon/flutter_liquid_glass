import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/raw.dart'
    show GlassSource, GlassSourceContent, GlassSourceScope;
import 'package:apple_liquid_glass/src/foundation/direction.dart';
import 'package:apple_liquid_glass/src/foundation/inherited_place.dart';
import 'package:apple_liquid_glass/src/foundation/media.dart';
import 'package:apple_liquid_glass/src/foundation/misuse.dart';
import 'package:apple_liquid_glass/src/foundation/traits.dart'
    show GlassTraitsInternal;
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:apple_liquid_glass/src/foundation/unseen_scrolls.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion_laws/navigation_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_motion.dart'
    show ZoomGlass;
import 'package:apple_liquid_glass/src/motion_laws/zoom_frame.dart'
    show ZoomFrame;
import 'package:apple_liquid_glass/src/motion_laws/zoom_page_motion.dart'
    show ZoomPageMotionInternal, ZoomPageTuning, ZoomTarget;
import 'package:apple_liquid_glass/src/motion_laws/zoom_pull.dart';
import 'package:apple_liquid_glass/src/raw/source.dart'
    show contentUnder, describedUnder;
import 'package:apple_liquid_glass/src/raw/window_corners.dart';
import 'package:apple_liquid_glass/src/surfaces/container_slot.dart';
import 'package:apple_liquid_glass/src/surfaces/press_dim.dart';
import 'package:apple_liquid_glass/src/surfaces/surface.dart'
    show drawnPartOf, drawnTintOf;
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_navigators.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_covers.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_style.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/motion_style.dart';
import 'package:apple_liquid_glass/surfaces.dart'
    show GlassHighlightPaint, GlassSurface;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/presentation.dart'
    show PresentationPageRoute;
export 'package:apple_liquid_glass/motion/widgets.dart' show MotionSource;

part 'package:apple_liquid_glass/src/widgets/navigation/page_route_card.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/page_route_pull.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/page_route_slide.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/page_route_zoom.dart';

/// An iOS 27 page pushed onto a navigator: it slides in over the page
/// below, which moves aside and dims under it.
///
/// UIKit: `UINavigationController.pushViewController(_:animated:)`.
/// SwiftUI: `NavigationLink`. Flutter: `CupertinoPageRoute`.
///
/// Without a finger the page slides on a critically damped spring of response
/// 0.3, leaving its start at 8.77 widths a second; the page below moves aside
/// by the width less 0.7 of it and dims under black at 10 percent, both with
/// the page's progress; while they move, both pages are cards with the
/// display's corners and the top one casts iOS's light shadow. In a window
/// whose corners are not known, as a desktop's, the card leaves its place
/// square and rounds as it goes, and the page below stays square
/// ([GlassEnvironment.windowCornerRadius] tells them). A finger that
/// drags the page toward the trailing side pops it as UIKit's interactive pop
/// does, from the leading edge (10 percent of the portrait width, 9 on phones
/// 390 points wide or less) after 15 points, or from anywhere else after 30
/// points within UIKit's funnel, so drags and scrolls of the page's own that
/// claim the touch first keep it: the page follows the finger, rubber bands
/// past either end, and on release pops or returns as UIKit predicts from the
/// finger's last speeds, on a spring of response 0.3 and damping 0.85. With
/// Prefer Cross-Fade Transitions, which iOS offers under Reduce Motion, a push
/// or pop without a finger cross-fades over 0.5 s instead, the page coming in
/// on top; a pop asked during the cross-fade waits for its end, and no finger
/// takes the page meanwhile. A pop asked while the page slides in turns it
/// around where it is, from 8.77 times the share of the width it has left; one
/// asked before the push's first frame, as in the same frame as the push, waits
/// for the push to run in full and then pops the page from rest, the bar
/// changing with each, as iOS queues them. Back, Escape and a screen reader's
/// dismiss pop it through the page's `PopScope`s; a pop asked for while a
/// finger holds the page waits for the release, which then takes the page out.
/// Android's predictive back slides a sliding page with the gesture, as a
/// finger's swipe does, pops it on commit and returns it on cancel. A page
/// whose `PopScope` refuses to pop does not take that gesture, nor a finger's
/// swipe, which then moves nothing and calls none of the `PopScope`'s
/// callbacks.
///
/// The pages of a navigator share one `GlassNavigationBar`, drawn right above
/// the topmost glass page and under every route pushed after it, so alerts,
/// sheets and menus cover it; its capsules stay while the pages move and change
/// into the next page's as UIKit's do. Where one of two pages has no
/// navigation bar, the whole bar slides a width aside with the sliding page
/// instead, as iOS slides a bar a page hides. The page follows the finger one
/// to one. A finger catches a page returning from a pop it let go of where the
/// page is; it does not catch a page that is already leaving, as UIKit's does
/// not: the navigator has popped it by then.
///
/// With a [source], the page zooms out of it instead, as a UIKit page with
/// `preferredTransition = .zoom` does: it grows from the source's frame to the
/// screen, center and width on a critically damped spring of response 0.317 and
/// height on one of response 0.406, damping 0.925, while the source's look
/// crossfades into it and the page underneath dims 15 percent under the growing
/// card's shadow and recedes about its center, by 34.67 points of its width (to
/// 0.8 of its size at most); popped, it shrinks back into the source on UIKit's
/// zoom-out spring and goes along with it, whatever moves that meanwhile. Where
/// another [GlassZoomSource] shows the source by then, as the card of the photo
/// a viewer turned to, it goes back into that one and shows nothing more of the
/// one it came out of. A source that goes on the way has it land where that
/// stood; where nothing shows the source as the page sets off, the page shrinks
/// to the middle of the screen and fades out.
/// Opened again on its way back, it comes out of its source once more, and the
/// last one is gone. Under Reduce Motion a push or pop without a finger fades
/// the page in and out in place instead, and the source stays shown; each goes
/// by the setting as it is then, and a pop on the way in goes back as the page
/// came. A finger zooms the page then too, over a page below that dims and
/// stands still. A drag within 22.5 degrees of down, or toward the trailing
/// side from level to 22.5 degrees down (as on iOS 27), shrinks the page under
/// the finger after 10 points, and a release pops it into the source when its
/// travel along the drag, less UIKit's 10 point slop, plus 0.099 s of its
/// release speed (the pan velocity: the last two moves, weighed 0.2 and 0.8)
/// passes 150 points, as on iOS; short of that it returns. A drag from the
/// leading edge takes the page as the interactive pop takes a sliding one, with
/// no cones, and pops it past 200 points measured from where it began. Two
/// fingers that pinch in shrink the page about the point between them, rubber
/// banded under a quarter of its size and over its full size, and pop it when
/// released under half its size or 200 points lower. Over a scroll view,
/// whichever controller it has, the scroll view takes a swipe that scrolls it;
/// a swipe down that begins with a vertical one at its top, or one back with a
/// horizontal one at its leading edge, shrinks the page instead, as UIKit
/// refuses the zoom's swipe only while a scroll view it tracks can scroll
/// toward that edge. A scroll view in a [ScrollHandoffRegion] of the page keeps
/// its swipes. The source hides while the page shows over it; a page beside it,
/// as a detail beside its list, leaves it alone. Without an attached source the
/// page slides.
///
/// To assistive technology the page is a route of its own, as a
/// `CupertinoPageRoute`'s page is, named by [title], which screen readers
/// announce as it opens.
///
/// Fidelity. Fitted to iPhone 16 Pro frames: the push and pop springs, the
/// parallax, the card and the dim, and the zoom's springs (navigation pages
/// passport, "Push/pop and edge swipe", "The card and the dim" and "Push
/// zoom"). Measured: the swipe's edge region, slop, angles and release rule
/// (navigation pages passport, "Push/pop and edge swipe" and "Edge swipe
/// recognition"), the cross-fade under Prefer Cross-Fade Transitions (liquid
/// morph transitions passport, "Spec"), and the zoom's drag, pinch and release
/// rules (navigation pages passport, "Zoom interactive dismiss"). NEAR: a
/// scroll view's swipe counts from 18 points, and a horizontal one at its
/// leading edge keeps a swipe toward the trailing side. Not ported: iOS's
/// pinch also turns the page.
///
/// See also:
///
///  * [GlassZoomSource], the widget the page can zoom out of.
///  * `showGlassFullScreen`, a page that slides up over the screen.
///  * `showGlassSheet`, a sheet over the page.
class GlassPageRoute<T>({
  /// Builds the page.
  required final WidgetBuilder builder,

  /// The page's name: what screen readers announce as it opens, and what they
  /// read for the back button of a page above when this page's navigation bar
  /// has no text title (Flutter: `CupertinoPageRoute.title`).
  ///
  /// A page that others cover from the start, as below one a deep link opens,
  /// is built and not laid out until it shows: a bar it builds in a
  /// `LayoutBuilder` has no title to give until then, and this names the page.
  final String? title,

  /// The source the page zooms out of and back into, shown by a
  /// [GlassZoomSource], or a `GlassBarButton.zoomSource`, or null for a page
  /// that slides in.
  final MotionSource? source,

  /// Asked as a finger's drag or a pinch would start to shrink a zoomed page;
  /// false keeps the page where it is, as UIKit's
  /// `ZoomOptions.interactiveDismissShouldBegin` does.
  ///
  /// Null lets every such gesture begin.
  final ValueGetter<bool>? zoomDismissShouldBegin,

  /// The dim over the page underneath a zoomed page at full strength, as
  /// UIKit's `ZoomOptions.dimmingColor`; null for the theme's
  /// [GlassColorScheme.dimming], else black at 15 percent.
  ///
  /// Measured on an iPhone 16 Pro (navigation pages passport, "Push zoom").
  final Color? zoomDimmingColor,

  /// How the page comes and goes, over the theme's style and iOS's slide; a
  /// page that zooms out of a [source] keeps its zoom.
  ///
  /// The page reads it once, as it is pushed, with the theme around its
  /// navigator.
  final GlassPageStyle? style,
  super.settings,

  /// Whether the page takes the focus when it is pushed; null follows the
  /// navigator's `requestFocus`, and leaves the focus in a list that the
  /// page opens beside, that of a split view or a tab, so its keys go on.
  super.requestFocus,

  /// What Tab does past the page's last focusable widget and Shift-Tab
  /// before its first; null follows the navigator's.
  super.traversalEdgeBehavior,

  /// What the arrow keys do at the page's edges; null follows the
  /// navigator's.
  super.directionalTraversalEdgeBehavior,
}) extends PresentationPageRoute<T> {
  /// Creates a page [builder] builds, zooming out of [source] when given.
  this;

  final bool? _asked = requestFocus;

  @override
  bool get requestFocus =>
      super.requestFocus &&
      (_asked ??
          switch (navigator) {
            final navigator? => !GlassColumnsBeside.of(
              navigator.context,
            ).any((column) => column.hasFocus),
            null => true,
          });

  // Fixed when the page is installed, so the page and the route agree on
  // its transition for its whole life. A page beside its source, as a detail
  // is beside the list, has nothing to zoom back over: the source stays there.
  late final bool _zooms = _coversSource;

  bool get _coversSource {
    final from = source?.geometry?.rect;
    if (from == null || isFirst) return false;
    final page = _navigatorRect();
    if (page.isEmpty || page.overlaps(from)) return true;
    // One scrolled out of the window is beside nothing.
    final view = View.of(navigator!.context);
    final window = Offset.zero & view.physicalSize / view.devicePixelRatio;
    return !window.overlaps(from);
  }

  late final PageMotion _motion = _zooms
      ? zoomOutOf(source!, page: _navigatorRect(), clock: clock)
      : PageSlideMotion(
          openAnimation: _moves?.open,
          closeAnimation: _moves?.close,
          fadesUnderReduceMotion: _moves?.transition != null,
          clock: clock,
        );

  // Fixed as the page is installed, as whether it zooms.
  late final GlassPresentationMotionStyle? _moves = _zooms
      ? null
      : GlassTheme.givenStyle(navigator!.context, style)?.motion;

  // The transition the page wears in place of the slide, and the page below
  // with it.
  ContentTransition? get _transition => _moves?.transition;

  late final MotionSelection<double> _progress = _motion.select(
    (m) => m.progress,
  );
  late final MotionSelection<PageFadeOpacity?> _fade = _motion.select(
    (m) => m.crossFade,
  );
  late final MotionSelection<double> _recede = _motion.select(
    (m) => m.recede,
  );

  @override
  Presentation<T, Presented> get presentation => _presentation;

  late final Presentation<T, Presented> _presentation =
      Presentation<T, PageMotion>(
        motion: (_) => _motion,
        builder: (context, motion) => motion is ZoomPageMotion
            ? _Zoom(
                host: _zoomHost,
                motion: motion,
                child: Builder(builder: builder),
              )
            : _Slide(
                route: this,
                motion: motion as PageSlideMotion,
                child: Builder(builder: builder),
              ),
        source: _zooms ? source : null,
        dismiss: DismissPolicy.allButOutside,
        semanticLabel: title,
      );

  // The motion time of the call that presented the page.
  double _presented = 0;

  // The pages above this one, whose progress moves and dims it, or makes it
  // recede where they zoom: the one on top last, and before it those that still
  // show, on their way out or until another covers them.
  late final ValueListenable<List<GlassPageRoute<Object?>>> _covers = _stack
      .over(this);

  // Which page of the navigator lies over which: its pages share the record.
  late final PageCovers<GlassPageRoute<Object?>, Route<Object?>> _stack =
      _stacks[navigator!] ??= PageCovers(
        isActive: (page) => page.isActive,
        isShown: (page) => page._motion.isShown,
        isInSight: (page) => page.isInSight,
      );
  static final _stacks =
      Expando<PageCovers<GlassPageRoute<Object?>, Route<Object?>>>();

  // Null until the navigator installs the route: one that it adds below a
  // page still on its way in may go before that, and is only disposed of.
  GlassPageBarLink? _link;
  GlassPageBarLink get _bar => _link!;
  bool _presenting = false;
  Route<Object?>? _previous;

  // Whether a sheet or another route between this page and the one below went
  // while this one moves. That one stood in its place under them, and stays
  // there until this one covers it: it would jump to where this one has it.
  bool _apart = false;

  // The time of the finger's lift that committed a swipe's pop.
  double? _lifted;

  Rect _navigatorRect() => navigatorRect(navigator);

  @override
  void install() {
    _link =
        GlassBarHost.of(
          navigator!,
        ).attach(
          this,
          presence: _progress,
          title: title,
          // A bar one of the pages lacks fades with a page that does not slide.
          slides: !_zooms && _transition == null,
          crossFades: () => _crossFades,
        );
    super.install();
    animation!.addStatusListener((status) {
      if (!_apart || !status.isCompleted) return;
      _apart = false;
      _stack.put(this, _previous);
    });
  }

  @override
  void didPresent() {
    super.didPresent();
    if (kDebugMode && source != null) {
      // After the frame: a page the navigator starts with, which grows out of
      // nothing, is fully shown by then; a report.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (animation?.isCompleted ?? true) return;
        debugTellSource(source, 'a GlassPageRoute or a GlassPage');
      }, debugLabel: 'GlassPageRoute.debugTellSource');
    }
    _presented = _motion.clock.now;
    _presenting = true;
  }

  // A glass page below hears of the pages over it by itself; any other one asks
  // the page over it, through the framework, for as long as that one is on its
  // way.
  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      (context, animation, secondaryAnimation, allowSnapshotting, child) =>
          switch (ModalRoute.of(context)) {
            null || GlassPageRoute() => null,
            final route => _coveringOther(route, child),
          };

  Widget _coveringOther(ModalRoute<Object?> route, Widget? child) {
    // A page of another kind that was popped runs its animation back.
    final leaves = !(route.animation?.status.isForwardOrCompleted ?? true);
    final covers = (_stack..replace(route, this, leaves: leaves)).over(route);
    return _PosedUnder(
      covers: covers,
      clock: _motion.clock,
      child: _Covered(covers: covers, around: route, child: child),
    );
  }

  @override
  void didChangePrevious(Route<Object?>? previousRoute) {
    super.didChangePrevious(previousRoute);
    final under = previousRoute is PageRoute ? previousRoute : null;
    final parted = !_presenting && (_apart || _previous is! PageRoute);
    _previous = previousRoute;
    if (_presenting && previousRoute is GlassPageRoute) {
      _comesBackOver(previousRoute);
    }
    _apart = parted && under != null && _progress.value < 1;
    _stack.put(this, _apart ? null : under);
    final below = previousRoute is GlassPageRoute ? previousRoute._bar : null;
    if (_presenting) {
      if (_motion case ZoomPageMotion(isPulled: true)) return;
      _presenting = false;
      if (_motion case final PageSlideMotion slide) {
        slide.comesOverOneComing =
            previousRoute is ModalRoute &&
            previousRoute.animation?.isCompleted == false;
      }
      _bar.host.presented(
        _bar,
        below: below,
        previous: previousRoute,
        animated: animation?.status == AnimationStatus.forward,
        time: _presented,
        crossFades: _crossFades,
      );
    } else {
      _bar.host.previousChanged(
        _bar,
        below: below,
        previous: previousRoute,
        time: _motion.clock.now,
      );
    }
  }

  // The one page of its key ([GlassTurningPageKey]) that is put back while the
  // route it had before is still on its way off [below] goes on from where that
  // one stands.
  void _comesBackOver(GlassPageRoute<Object?> below) {
    final (motion, key) = (_motion, _turningKeyOf(this));
    if (key == null || motion is! PageSlideMotion) return;
    for (final cover in below._covers.value.reversed) {
      if (cover._motion case final PageSlideMotion leaving
          when _turningKeyOf(cover) == key &&
              motion.goOnFrom(leaving, motion.clock.now)) {
        return;
      }
    }
  }

  static GlassTurningPageKey? _turningKeyOf(GlassPageRoute<Object?> route) =>
      switch (route.settings) {
        Page(key: final GlassTurningPageKey key) => key,
        _ => null,
      };

  // The finger that pulled the page open let it go toward its place. The bar
  // stayed the page below's until then, under this page: it changes now.
  void _pulledOpen() {
    if (!isActive || !_presenting) return;
    _presented = _motion.clock.now;
    didChangePrevious(_previous);
  }

  @override
  void didChangeNext(Route<Object?>? nextRoute) {
    super.didChangeNext(nextRoute);
    if (nextRoute is GlassPageRoute) {
      _stack.replace(this, nextRoute, leaves: !_motion.isShown);
    }
    _bar.host.nextChanged(
      _bar,
      next: nextRoute,
      covered: nextRoute is PageRoute && nextRoute is! GlassPageRoute,
    );
  }

  @override
  void didPopNext(Route<Object?> nextRoute) {
    super.didPopNext(nextRoute);
    if (nextRoute is! GlassPageRoute) _bar.host.revealed(_bar);
  }

  @override
  void didBeginInteraction() {
    super.didBeginInteraction();
    _bar.host.swipeStarted(_bar);
  }

  @override
  void didEndInteraction() {
    super.didEndInteraction();
    _bar.host.swipeEnded(_bar);
  }

  @override
  void didFinish(T? result) {
    _motion.staysFor = null;
    _stack.lift(this);
    _bar.host.finished(_bar);
    super.didFinish(result);
  }

  @override
  void dispose() {
    if (_link case final bar?) {
      _stack.forget(this);
      bar.host.detach(bar);
      _motion.onDeferredLeave = null;
    }
    super.dispose();
  }

  @override
  Widget buildContent(BuildContext context) => GlassBarSlot(
    link: _bar,
    child: UnseenInsets(
      child: UnseenScrolls(child: super.buildContent(context)),
    ),
  );

  // Whether the page cross-fades instead of sliding: under Prefer
  // Cross-Fade Transitions, unless an edge swipe slides it.
  bool get _crossFades => switch (_motion) {
    final PageSlideMotion slide => slide.crossFades,
    _ => false,
  };

  @override
  bool leave(DismissTrigger trigger) {
    final lifted = trigger == DismissTrigger.interaction ? _lifted : null;
    _lifted = null;
    final left = super.leave(trigger);
    if (!left) return false;
    final crossFades = lifted == null && _crossFades;
    void leaves(double t) {
      _bar.host.leaving(_bar, time: t, crossFades: crossFades);
      _motion.staysFor = _bar.staysForBars;
    }

    if (_motion.awaitsStart) {
      // A pop before the push's first frame waits for the push to run in
      // full, and the bar's change with it.
      _motion.onDeferredLeave = leaves;
    } else {
      leaves(lifted ?? _motion.clock.now);
    }
    return true;
  }

  VoidCallback _startAfterFirstFrame() =>
      _startOnFirstFrame(_motion, () => _presented);

  late final GlassZoomHost _zoomHost = GlassZoomHost(
    route: this,
    source: source!,
    presented: () => _presented,
    dimmingColor: () => zoomDimmingColor,
    dismissShouldBegin: () => zoomDismissShouldBegin?.call() ?? true,
    released: (t) => _lifted = t,
  );
}

// Starts [motion]'s transition from the time it counts from, the call
// [presented] gives read at the page's first frame: the clock runs the
// start at that frame's time in the next frame, before the motion steps.
VoidCallback _startOnFirstFrame(
  PageMotion motion,
  ValueGetter<double> presented,
) {
  final clock = motion.clock;
  return clock.schedule(clock.now, (firstFrame) {
    if (!motion.awaitsStart) return;
    motion.start(
      PageMotion.transitionOrigin(
        call: presented(),
        firstFrame: firstFrame,
        framePeriod: clock.framePeriod,
      ),
    );
  });
}

/// Where [navigator] stands on the screen, in global coordinates; empty
/// before it is laid out.
@internal
Rect navigatorRect(NavigatorState? navigator) {
  final box = navigator?.context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return Rect.zero;
  return box.localToGlobal(Offset.zero) & box.size;
}

// The zoom that last left each source.
final _zoomOf = Expando<ZoomPageMotion>('ZoomPageMotion');

/// The zoom of a page at [page] out of [source], a [GlassPageRoute]'s or a
/// full-screen presentation's: as one opens, the last is gone where it still
/// zooms back.
@internal
ZoomPageMotion zoomOutOf(
  MotionSource source, {
  required Rect page,
  required MotionClock clock,
}) => _zoomOf[source] =
    ZoomPageMotion(
        page: page,
        commits: zoomSourceOf(source)?.isPreview ?? false,
        clock: clock,
      )
      ..landing = _zoomOf[source]
      ..lookOf = zoomLookOf(source);

/// What a page that zooms out of its source asks of the route that shows
/// it: a [GlassPageRoute]'s, or a full-screen presentation's.
@internal
final class GlassZoomHost({
  /// The route that shows the page; a drag that lets the page go dismisses
  /// it as [DismissTrigger.interaction].
  required final PresentationRouteMixin<Object?> route,

  /// The source the page zooms out of and back into.
  required final MotionSource source,

  /// The time of the call that presented the page, which its zoom counts
  /// from.
  required final ValueGetter<double> presented,

  /// The dim over what lies under the page at full strength, as the route
  /// has it now; null for black at 15 percent.
  required final ValueGetter<Color?> dimmingColor,

  /// Asked as a drag or a pinch would start to shrink the page: whether it
  /// may.
  required final ValueGetter<bool> dismissShouldBegin,

  /// Hears the time a finger let the page go to dismiss it.
  final ValueSetter<double>? released,
}) {
  /// Describes the route of a zoomed page.
  this;
}

/// The page [child] of [host]'s route, zoomed out of its source on
/// [motion] as a [GlassPageRoute] with a source zooms its page: the
/// container, the source's look, the dim, and the drag and pinch that
/// shrink the page back.
@internal
Widget glassZoomedPage({
  required GlassZoomHost host,
  required ZoomPageMotion motion,
  required Widget child,
}) => _Zoom(host: host, motion: motion, child: child);

// What a source was last shown as, told on as another control shows it. It
// lives as long as its source, which nothing disposes.
class _ShownSource() implements Listenable {
  final _listeners = HashedObserverList<VoidCallback>();

  // What it shows, its corners and whether it is a preview.
  GlassZoomSource? look;

  // The look's background, as it is where [state] stands.
  Color? background;

  // The control that shows it.
  Object? _by;

  // How many looks of another control have come in place of the one before.
  int turn = 0;

  // The [turn] that brought what the look is of: the last one, but for a
  // control that came where the one before it had gone, as a row that its list
  // builds anew once it is back, which shows the same thing.
  int of = 0;

  // Whether nothing has shown it since a frame ended.
  bool _away = false;

  // The GlassZoomSources in the tree that show it, in the order they came, as
  // the source's views stand: the last one is where the source is
  // ([MotionSource.geometry]). One in a [MotionCopy] is none of them.
  final _sources = <_GlassZoomSourceState>[];

  // The one of them that shows it; null for a look a control gave
  // ([giveZoomLook]), and once none is left.
  _GlassZoomSourceState? state;

  // Where it stands, looked for only as long as someone draws it; null for a
  // look a control gave, which brings its own.
  InheritedPlace? get place => _place ??= switch (state) {
    final state? => InheritedPlace.of(state.context),
    null => null,
  };
  InheritedPlace? _place;

  // What a presentation draws of it a second time, so without the key by which
  // the control keeps the state of what it shows, as a context menu does.
  Widget? get picture => switch (look?.child) {
    KeyedSubtree(key: GlobalKey(), :final child) => child,
    final child => child,
  };

  // A [source] in the tree shows it, or shows another look. One that a later
  // one covers, as the held view under a context menu's copy of it, waits for
  // that one to go.
  void showIn(_GlassZoomSourceState source) {
    if (!_sources.contains(source)) _sources.add(source);
    if (state != null && !identical(source, _sources.last)) return;
    _show(source.widget, source, source);
  }

  // [source] no longer shows it: the one that came before it does, and where
  // none is left the look stays as the last one had it.
  void leave(_GlassZoomSourceState source) {
    _sources.remove(source);
    if (!identical(source, state)) return;
    state = null;
    if (_sources.lastOrNull case final left?) return showIn(left);
    // One that comes in this frame yet takes over from it.
    tellApp(() => _away = _sources.isEmpty);
  }

  // A control gave [look] ([giveZoomLook]).
  void give(GlassZoomSource look, Object by) => _show(look, by, null);

  // A build shows it, so those who draw it hear of it once the frame is over.
  // A control that shows what the last one did takes over unseen.
  void _show(GlassZoomSource look, Object by, _GlassZoomSourceState? state) {
    final (before, stood, away) = (picture, _place, _away);
    final another = _by != by;
    this
      .._away = false
      ..look = look
      ..background = state?.background
      ..state = state
      .._by = by
      .._place = null;
    final changed = !identical(picture, before);
    if (changed && another) {
      turn++;
      if (!away) of = turn;
    }
    if (_listeners.isEmpty || !changed && place == stood) return;
    tellApp(() {
      for (final listener in _listeners.toList()) {
        if (_listeners.contains(listener)) listener();
      }
    });
  }

  @override
  void addListener(VoidCallback listener) => _listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);
}

final _zoomSources = Expando<_ShownSource>('GlassZoomSource');

_ShownSource _shownAs(MotionSource source) =>
    _zoomSources[source] ??= _ShownSource();

/// The [GlassZoomSource] last built for [source], or the look a control that
/// shows [source] itself last gave it ([giveZoomLook]); null if neither:
/// what a presentation zooming out of [source] draws while the source's
/// look crossfades into it ([GlassZoomSource.child]), and whether it commits
/// out of a preview ([GlassZoomSource.isPreview]).
///
/// A source keeps its last look after its [GlassZoomSource] leaves the tree.
@internal
GlassZoomSource? zoomSourceOf(MotionSource source) =>
    _zoomSources[source]?.look;

/// Reads what the look of [source] is of, for the zoom that lays it out
/// ([ZoomPageMotionInternal.lookOf]).
@internal
ValueGetter<Object?> zoomLookOf(MotionSource source) {
  final shown = _shownAs(source);
  return () => shown.of;
}

// A look of a source that comes in over the last one. One of the two is whole
// at any time, the lower one until the upper one is: two that fade across each
// other let through a quarter of what lies under them half the way, also where
// both show the same, as a card a lazy list builds anew does.
//
// NEAR: how iOS changes a look that is drawn is not captured.
final class const _LookOverLook() extends ContentTransition {
  @override
  MotionPose poseAt(double progress, {required bool incoming}) => MotionPose(
    opacity: (2 * (incoming ? progress : 1 - progress)).clamp(0.0, 1.0),
  );
}

/// The look of [source] as a presentation that zooms out of it draws it, and as
/// it lands: one that changes shows as it is now, and where another control
/// shows the source by then, the presentation goes back into that one's look
/// and shows nothing of the one it grew out of.
///
/// Another control that comes while the look is drawn has its look fade in over
/// that one, which goes as it was laid out.
///
/// It is a picture of the control, which may be a button: the focus is for the
/// control itself.
///
/// Measured on iOS.
@internal
class const ZoomSourceLook(
  final MotionSource source, {

  /// Whether the presentation draws the look now.
  required final ValueListenable<bool> shows,

  /// Where the presentation draws a look of a size in its container now.
  required final Matrix4 Function(Size size) placed,

  /// Tells that looks of two sizes are [placed] otherwise by one another; null
  /// where they never are.
  final Listenable? moves,
  super.key,
}) extends StatefulWidget {
  @override
  State<ZoomSourceLook> createState() => _ZoomSourceLookState();
}

class _ZoomSourceLookState() extends State<ZoomSourceLook> {
  // The looks drawn since the presentation last drew none, each by its
  // [_ShownSource.turn].
  final _drawn = <int>{};
  // The first of them, which comes in place of nothing one saw.
  int _first = 0;

  @override
  void initState() {
    super.initState();
    widget.shows.addListener(_showsOrNot);
  }

  @override
  void didUpdateWidget(ZoomSourceLook oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(widget.shows, oldWidget.shows)) return;
    oldWidget.shows.removeListener(_showsOrNot);
    widget.shows.addListener(_showsOrNot);
  }

  @override
  void dispose() {
    widget.shows.removeListener(_showsOrNot);
    super.dispose();
  }

  void _showsOrNot() {
    if (!widget.shows.value) _drawn.clear();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shownAs(widget.source);
    return ExcludeFocus(
      child: ListenableBuilder(
        listenable: shown,
        builder: (context, _) {
          final picture = shown.picture;
          if (picture == null) return const SizedBox.shrink();
          if (_drawn.isEmpty) _first = shown.turn;
          return MotionContentTransition(
            key: ValueKey(_first),
            transition: const _LookOverLook(),
            child: _LookPicture(
              shown: shown,
              turn: shown.turn,
              of: shown.of,
              drawn: _drawn,
              placed: widget.placed,
              moves: widget.moves,
              key: ValueKey(shown.turn),
              child: PressDimCopy(
                pressed: _labelDimOf(widget.source),
                child: shown.place?.wrap(picture) ?? picture,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Gives [source] [look], the one of the control [by]: what a presentation
/// zooming out of [source] draws while the source's look crossfades into it,
/// where the control that shows [source] draws it itself rather than around a
/// [GlassZoomSource], as a bar draws the capsule of a
/// `GlassBarButton.zoomSource`. A build gives it, as a [GlassZoomSource] does.
@internal
void giveZoomLook(MotionSource source, Widget look, {required Object by}) =>
    _shownAs(source).give(GlassZoomSource(source: source, child: look), by);

Color? _backgroundOf(MotionSource source) => _zoomSources[source]?.background;

/// Whether [source] shows a glass control that is the source itself, as a
/// `GlassButton` given as one is: a presentation zooming out of [source]
/// then grows out of its glass ([zoomGlassOf]). A build may ask: it reads
/// no element below the source.
@internal
bool zoomsFromGlass(MotionSource source) => _glassBodyOf(source) != null;

// A glass control that is a source: its body, its glass, what it draws on that,
// and where the source and the body stand on the screen.
typedef _GlassBody = ({
  GlassSource body,
  Element glass,
  Element content,
  Rect outer,
  Rect inner,
});

// The glass control [source] shows: a body its [GlassSource] describes,
// with glass ([GlassSurface]) around what it draws on it
// ([GlassSourceContent]), that holds the source's center and covers at
// least half its width and height, so that a small control inside a larger
// source, as a button on a card, leaves the source a card. Read from what
// the control registered as it built, and upward from its content.
_GlassBody? _glassBodyOf(
  MotionSource source,
) {
  final state = _zoomSources[source]?.state;
  final outer = source.geometry?.rect;
  if (state == null || outer == null) return null;
  return _glassBodyIn(state._body, outer);
}

// [_glassBodyOf] for the source that stands at [outer] on the screen, whose
// glass control shows [shown].
_GlassBody? _glassBodyIn(
  MotionSource shown,
  Rect outer,
) {
  final body = describedUnder(shown);
  final content = contentUnder(shown);
  final inner = shown.geometry?.rect;
  if (body == null || content == null || inner == null) return null;
  if (!inner.contains(outer.center) ||
      inner.width * 2 < outer.width ||
      inner.height * 2 < outer.height) {
    return null;
  }
  Element? glass;
  var inBody = false;
  content.visitAncestorElements((element) {
    if (identical(element, body)) {
      inBody = true;
      return false;
    }
    if (element.widget is GlassSurface) glass = element;
    return true;
  });
  if (!inBody) return null;
  final surface = glass;
  if (surface == null) return null;
  return (
    body: body.widget as GlassSource,
    glass: surface,
    content: content,
    outer: outer,
    inner: inner,
  );
}

// How far a finger has dimmed the label of the glass control [source] shows
// ([_glassBodyOf]).
ValueListenable<double>? _labelDimOf(MotionSource source) =>
    switch (_glassBodyOf(source)?.content.widget) {
      GlassSourceContent(child: PressDim(:final pressed)) => pressed,
      _ => null,
    };

// Where a press draws what [source] shows, for a zoom that asks in every frame.
// The glass control there is looked for as the zoom starts and as it turns, and
// where another shows the source since: that asks boxes where they are and
// climbs the tree, and nothing but the press moves the glass in its source.
class _SourcePress(final MotionSource source) {
  bool? _shown;
  Element? _body;
  _GlassBody? _found;

  // In parts of the place the source rests in ([ZoomFrame.pressed]), all of it
  // for a source that is no glass control. The zoom has its page [shown], or
  // takes it back.
  Rect part({required bool shown}) {
    final found = _look(shown: shown);
    if (found == null) return ZoomFrame.unpressed;
    final (:glass, :outer, :inner, body: _, content: _) = found;
    final part = drawnPartOf(glass);
    if (part == ZoomFrame.unpressed) return part;
    // The body lies in the source, which goes along with it as a whole.
    double x(double at) =>
        (inner.left +
            part.left * inner.width +
            (at - inner.left) * part.width -
            outer.left) /
        outer.width;
    double y(double at) =>
        (inner.top +
            part.top * inner.height +
            (at - inner.top) * part.height -
            outer.top) /
        outer.height;
    return Rect.fromLTRB(
      x(outer.left),
      y(outer.top),
      x(outer.right),
      y(outer.bottom),
    );
  }

  _GlassBody? _look({required bool shown}) {
    final state = _zoomSources[source]?.state;
    if (state == null) return null;
    final body = describedUnder(state._body);
    if (body == null) return null;
    if (shown == _shown &&
        identical(body, _body) &&
        (_found?.glass.mounted ?? true)) {
      return _found;
    }
    final outer = source.geometry?.rect;
    if (outer == null) return null;
    _shown = shown;
    _body = body;
    return _found = _glassBodyIn(state._body, outer);
  }
}

/// The glass of what [source] shows now, where it is a glass control that
/// is the source ([zoomsFromGlass]): the body's place in the source and its
/// look, and what the control draws on its glass ([GlassSourceContent]),
/// live; null for a source of no glass of its own, or one not on the
/// screen. A build may ask, as [zoomsFromGlass].
@internal
({ZoomGlass glass, ValueGetter<RenderBox?> content})? zoomGlassOf(
  MotionSource source,
) {
  final found = _glassBodyOf(source);
  if (found == null) return null;
  final (:body, :glass, :content, :outer, :inner) = found;
  final description = body.description;
  final shape = description.shape;
  return (
    glass: ZoomGlass(
      insets: EdgeInsets.fromLTRB(
        inner.left - outer.left,
        inner.top - outer.top,
        outer.right - inner.right,
        outer.bottom - inner.bottom,
      ),
      radius: shape == LiquidShape.capsule
          ? null
          : glassCornerRadii(shape, inner.size).topLeft.x,
      tint: description.tint ?? drawnTintOf(glass),
      pressed: ({at}) => drawnPartOf(glass, at: at),
    ),
    content: () {
      final box = content.renderObject;
      return box is RenderBox && box.attached && box.hasSize ? box : null;
    },
  );
}

/// The widget a [GlassPageRoute] or a sheet with a [source] grows out of
/// when it is shown and lands in when it goes (`showGlassSheet`).
///
/// UIKit: the `sourceViewProvider` of `.zoom`. SwiftUI:
/// `matchedTransitionSource(id:in:)`.
///
/// The source hides from the frame its page is pushed in until the page
/// has gone, as UIKit hides a zoom transition's source view, and stays
/// tappable meanwhile; the zoom draws [child] while it crossfades into the
/// page.
///
/// A glass control as [child], as a `GlassButton`, presses and lifts as it
/// always does. The zoom starts from its corners and lands in them, and a
/// sheet shown from it grows out of its glass (`showGlassSheet`).
///
/// For a source with round corners, put the clip around this widget and give
/// its radius as [borderRadius]. The zoom stretches [child] over the growing
/// page, so a clip inside [child] would show its own corners stretched.
///
/// With [openRoute] the source opens what grows out of it by itself, as a
/// button does: on a tap, on Space or Enter, and for a screen reader. With
/// [pullToOpen] a finger pulls it open too, the page growing under the finger
/// from the moment it leans that way:
///
/// ```dart
/// GlassZoomSource(
///   source: _source,
///   pullToOpen: AxisDirection.up,
///   openRoute: () => GlassPageRoute<void>(
///     source: _source,
///     builder: (_) => const PlayerPage(),
///   ),
///   child: const MiniRow(),
/// )
/// ```
///
/// The finger may turn back at any moment and takes the page back into the
/// source with it. A release opens the page by the law a drag closes it by
/// ([GlassPageRoute]), run the other way: past 150 points from where the pull
/// began, 0.099 s of its speed included, or, for a finger on its way back,
/// unless it is 150 points from the open page. A finger that rested before it
/// lifted counts as no speed. Under Reduce Motion the page follows the finger
/// too, and a tap fades it in.
///
/// See also:
///
///  * [GlassPageRoute], which grows out of it.
///  * [Hero], which flies a widget from one route to the next.
class const GlassZoomSource({
  /// The source the page is pushed or the sheet shown with.
  required final MotionSource source,

  /// The widget the page grows out of and lands in; the zoom draws it
  /// while it crossfades into the page.
  required final Widget child,

  /// The source's corners, which the zoom's corners turn from into the
  /// display's; a glass control as [child] gives its own in their place.
  final BorderRadiusGeometry borderRadius = BorderRadius.zero,

  /// The color [child] stands on, as a card's; null for a source with none, as
  /// glass or a photo.
  ///
  /// A page grows taller than the stretched [child], which the zoom draws at
  /// its top. This color fills the rest of the growing page until the page's
  /// own content has faded in there; without one, what lies below the zoom
  /// shows through there meanwhile. A page that goes back fills it itself,
  /// and fades out there over this color as it nears the source.
  ///
  /// UIKit: the `backgroundColor` of the source view.
  final Color? backgroundColor,

  /// Whether [child] is a context menu's lifted preview, which a page
  /// pushed with [source] commits out of as UIKit commits a tapped preview:
  /// the preview fills the growing container and fades out over its first
  /// 0.14 s while the screen behind gives way to the page's background, in
  /// place of the zoom's crossfade and dim. `GlassContextMenu` marks its
  /// own preview; an app's own preview marks it here.
  final bool isPreview = false,

  /// Makes the route that the source opens as a button: a [GlassPageRoute], a
  /// `glassFullScreenRoute` or a `glassSheetRoute`, with [source] as its
  /// source. Null for a source that something else opens, such as the button
  /// around it.
  ///
  /// A [GlassPageRoute] goes onto the nearest navigator, as `Navigator.push`
  /// takes it, and any other presentation where its own `show` function puts
  /// it. A control in [child], such as a `GlassButton`, keeps its own taps. The
  /// source's keyboard focus shows as a ring of [borderRadius]; screen readers
  /// read the source as a button, named by what [child] says.
  final ValueGetter<Route<Object?>>? openRoute,

  /// The way on the screen a finger pulls the source to open it, such as
  /// [AxisDirection.up] for a mini player at the bottom; null for a source
  /// that opens on a tap alone. It needs [openRoute].
  ///
  /// The finger takes the source from a control in [child] once it moves, but
  /// not from a scroll view that scrolls the same axis, in [child] or around
  /// the source.
  ///
  /// Not measured: iOS opens no zoom by a finger.
  final AxisDirection? pullToOpen,
  super.key,
}) extends StatefulWidget {
  /// Marks [child] as the [source] of a page.
  this
    : assert(
        pullToOpen == null || openRoute != null,
        'A GlassZoomSource with pullToOpen needs openRoute, which makes the '
        'route the finger pulls open.',
      );

  @override
  State<GlassZoomSource> createState() => _GlassZoomSourceState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<MotionSource>('source', source))
      ..add(
        DiagnosticsProperty<BorderRadiusGeometry>(
          'borderRadius',
          borderRadius,
          defaultValue: BorderRadius.zero,
        ),
      )
      ..add(
        ColorProperty('backgroundColor', backgroundColor, defaultValue: null),
      )
      ..add(
        DiagnosticsProperty<bool>('isPreview', isPreview, defaultValue: false),
      )
      ..add(
        ObjectFlagProperty<ValueGetter<Route<Object?>>>.has(
          'openRoute',
          openRoute,
        ),
      )
      ..add(
        EnumProperty<AxisDirection>(
          'pullToOpen',
          pullToOpen,
          defaultValue: null,
        ),
      );
  }
}

class _GlassZoomSourceState() extends State<GlassZoomSource> {
  // The box of the glass body a glass control in the source describes.
  final _body = MotionSource(debugLabel: 'GlassZoomSource');

  // Keeps the child as the source turns into a button and back.
  final _kept = GlobalKey(debugLabel: 'GlassZoomSource.child');

  // [GlassZoomSource.backgroundColor] as it resolves where this stands.
  Color? background;
  WidgetStatesController? _states;
  late final List<Interaction> _interactions = [
    TapInteraction(onTap: (_, _) => _open()),
    _ZoomPull(this),
  ];

  // The route the app opens, or null where it could not make one.
  Route<Object?>? _asked() => switch (widget.openRoute) {
    final openRoute? => askApp(openRoute, otherwise: null),
    null => null,
  };

  void _open([Route<Object?>? made]) {
    final route = made ?? _asked();
    switch (route) {
      case null:
        return;
      case final PresentationRouteMixin<Object?> shown
          when shown is! GlassPageRoute<Object?>:
        unawaited(showPresentation(context, shown));
      default:
        unawaited(Navigator.of(context).push(route));
    }
  }

  // Opens the route under the finger of [pointer], which goes on through its
  // push.
  _Pulled? _pull(int pointer, AxisDirection direction) {
    final route = _asked();
    if (route == null) return null;
    keepTouch(context, pointer);
    return _Pulled(
      route,
      widget.source.pullOpen(direction, () => _open(route)),
    );
  }

  @override
  void didUpdateWidget(GlassZoomSource old) {
    super.didUpdateWidget(old);
    if (!identical(old.source, widget.source)) _shownAs(old.source).leave(this);
  }

  // One moved elsewhere by its key builds again there.
  @override
  void deactivate() {
    _shownAs(widget.source).leave(this);
    super.deactivate();
  }

  @override
  void dispose() {
    _states?.dispose();
    super.dispose();
  }

  // The corners of the glass control the source is, at the source's size.
  BorderRadius? _glassCorners(RenderBox box) {
    final at = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    final glass = _glassBodyIn(_body, at)?.body.description;
    if (glass == null) return null;
    return glassCornerRadii(glass.shape, box.size);
  }

  @override
  Widget build(BuildContext context) {
    background = GlassDynamicColor.maybeResolve(
      widget.backgroundColor,
      context,
    );
    if (MotionCopy.of(context)) {
      _shownAs(widget.source).leave(this);
    } else {
      _shownAs(widget.source).showIn(this);
    }
    final shown = GlassSourceScope(
      key: _kept,
      source: _body,
      presses: false,
      child: MatchedZoomScope(
        source: widget.source,
        part: MatchedZoomPart.source,
        child: widget.child,
      ),
    );
    return MotionSourceBox(
      source: widget.source,
      borderRadius: widget.borderRadius,
      measureBorderRadius: _glassCorners,
      child: widget.openRoute == null ? shown : _button(shown),
    );
  }

  Widget _button(Widget shown) {
    final states = _states ??= WidgetStatesController();
    return InputRegion(
      interactions: _interactions,
      statesController: states,
      semantics: const SemanticsProperties(button: true),
      child: GlassHighlightPaint(
        statesListenable: states,
        shape: LiquidShape.roundedSuperellipse(
          radius: widget.borderRadius
              .resolve(Directionality.of(context))
              .topLeft
              .x,
        ),
        child: shown,
      ),
    );
  }
}

/// The part of a page that shows what the [GlassZoomSource] it grows out of
/// does, such as the photo in the middle of a viewer: the zoom keeps the two
/// one over the other.
///
/// UIKit: the rectangle a zoom's `alignmentRectProvider` names, which the
/// source lies over as wide as that is, from its top: name there what has the
/// source's proportions, which this finds in the middle of [child].
///
/// ```dart
/// GlassPageRoute<void>(
///   source: _source,
///   builder: (context) => ColoredBox(
///     color: const Color(0xFF000000),
///     child: Center(
///       child: GlassZoomTarget(
///         child: AspectRatio(
///           aspectRatio: 3 / 2,
///           child: Image(image: _photo, fit: BoxFit.cover),
///         ),
///       ),
///     ),
///   ),
/// )
/// ```
///
/// Without one the source lies at the top of the page, from side to side, as
/// the cover of a page that opens under it does. Where the page shows the same
/// thing elsewhere, one picture fades into the other beside it.
///
/// The source lines up with the middle of [child], as a square card that shows
/// the middle of a photo does. All of [child] counts, also what goes past the
/// page's edges, as on a photo that two fingers enlarged. So this widget goes
/// inside what crops a photo to the page:
///
/// ```dart
/// FittedBox(
///   fit: BoxFit.cover,
///   clipBehavior: Clip.antiAlias,
///   child: GlassZoomTarget(child: Image(image: _photo)),
/// )
/// ```
///
/// The zoom goes along as [child] moves or changes its size. In a pager put
/// one around each photo: the one that shows most of itself counts. A page
/// that opens knows a photo that still loads by the room it is given, as from
/// the `AspectRatio` above.
///
/// What the page shows beside [child] comes in around it. Give the source the
/// color of the page's ground as its [GlassZoomSource.backgroundColor], the
/// black of the page above, and it stands there until the page has faded in,
/// and as it fades out again on the way back.
///
/// It works in a page and in a full screen cover ([GlassPageRoute.source],
/// `glassFullScreenRoute`), and does nothing in a sheet or in a page that grows
/// out of no source.
final class const GlassZoomTarget({
  required Widget super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  /// Marks [child] as what the page's source shows.
  this;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderZoomTarget(isCopy: MotionCopy.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderZoomTarget).isCopy = MotionCopy.of(context);
}

/// A page of a navigator's page list: an iOS 27 page that slides in, or
/// zooms out of a [source], as a [GlassPageRoute] does.
///
/// Flutter: `CupertinoPage`. UIKit: a view controller in a navigation
/// controller's `viewControllers`.
///
/// ```dart
/// Navigator(
///   pages: [
///     const GlassPage(key: ValueKey('inbox'), child: Inbox()),
///     if (open case final message?)
///       GlassPage(
///         key: ValueKey(message),
///         title: message.subject,
///         child: MessageView(message),
///       ),
///   ],
///   onDidRemovePage: (page) => setState(() => open = null),
/// )
/// ```
///
/// A page of an equal key in a later page list updates the route it made: the
/// route then shows the new page's [child], and its zoom reads the new
/// [zoomDismissShouldBegin] and [zoomDimmingColor]. The route keeps the
/// [title], the [source], the [style] and the focus flags of the page that made
/// it, as its transition and its name to screen readers are fixed when it is
/// pushed.
///
/// While [canPop] is false the page stays: no finger moves it, and Back, Escape
/// and the back button tell [onPopInvoked] instead of closing it, as a
/// `PopScope` in the page would have it.
final class const GlassPage<T>({
  /// What the page shows.
  required final Widget child,

  /// The page's name ([GlassPageRoute.title]).
  final String? title,

  /// The source the page zooms out of and back into
  /// ([GlassPageRoute.source]), or null for a page that slides in.
  final MotionSource? source,

  /// Asked as a gesture would start to shrink a zoomed page
  /// ([GlassPageRoute.zoomDismissShouldBegin]).
  final ValueGetter<bool>? zoomDismissShouldBegin,

  /// The dim over the page underneath a zoomed page
  /// ([GlassPageRoute.zoomDimmingColor]).
  final Color? zoomDimmingColor,

  /// How the page comes and goes ([GlassPageRoute.style]).
  final GlassPageStyle? style,

  /// Whether the page takes the focus when it is pushed
  /// ([GlassPageRoute.requestFocus]).
  final bool? requestFocus,

  /// What Tab does at the page's edges
  /// ([GlassPageRoute.traversalEdgeBehavior]).
  final TraversalEdgeBehavior? traversalEdgeBehavior,

  /// What the arrow keys do at the page's edges
  /// ([GlassPageRoute.directionalTraversalEdgeBehavior]).
  final TraversalEdgeBehavior? directionalTraversalEdgeBehavior,
  super.key,
  super.name,
  super.arguments,
  super.restorationId,
  super.canPop,
  super.onPopInvoked,
}) extends Page<T> {
  /// Creates a page showing [child].
  this;

  @override
  Route<T> createRoute(BuildContext context) => _GlassPageRoute<T>(this);

  // Of the page rather than of the extension, whose T is the caller's: an
  // onPopInvoked takes the results of its own page's type alone.
  GlassPage<T> _keyed(LocalKey key) => GlassPage<T>(
    key: key,
    name: name,
    arguments: arguments,
    restorationId: restorationId,
    canPop: canPop,
    onPopInvoked: onPopInvoked,
    title: title,
    source: source,
    zoomDismissShouldBegin: zoomDismissShouldBegin,
    zoomDimmingColor: zoomDimmingColor,
    style: style,
    requestFocus: requestFocus,
    traversalEdgeBehavior: traversalEdgeBehavior,
    directionalTraversalEdgeBehavior: directionalTraversalEdgeBehavior,
    child: child,
  );
}

/// The key of a [GlassPage] whose content its owner moves from route to route:
/// put back in the list while it is still on its way out, it turns round where
/// it stands, as a page pushed again, which is another page, does not.
@internal
final class const GlassTurningPageKey(super.value) extends ValueKey<Object> {
  /// The key of the one page [value] stands for.
  this;
}

/// A [GlassPage] under another key, for an owner of page lists.
@internal
extension GlassPageKeyed<T> on GlassPage<T> {
  /// This page under [key]: the same page to its route, which a [Navigator]
  /// tells from this one by the key.
  GlassPage<T> keyed(LocalKey key) => _keyed(key);
}

// The route a GlassPage makes: it reads its child, its zoom options and
// whether it asks for the focus from its current page.
final class _GlassPageRoute<T>(GlassPage<T> page) extends GlassPageRoute<T> {
  this
    : super(
        settings: page,
        builder: _childOf,
        title: page.title,
        source: page.source,
        style: page.style,
        traversalEdgeBehavior: page.traversalEdgeBehavior,
        directionalTraversalEdgeBehavior: page.directionalTraversalEdgeBehavior,
      );

  static Widget _childOf(BuildContext context) {
    final page = ModalRoute.settingsOf(context)! as GlassPage<Object?>;
    final wrap = context.dependOnInheritedWidgetOfExactType<GlassPageWrap>();
    return wrap == null ? page.child : wrap.wrap(context, page, page.child);
  }

  GlassPage<T> get _page => settings as GlassPage<T>;

  @override
  bool get requestFocus => _page.requestFocus ?? super.requestFocus;

  @override
  ValueGetter<bool>? get zoomDismissShouldBegin => _page.zoomDismissShouldBegin;

  @override
  Color? get zoomDimmingColor => _page.zoomDimmingColor;
}

/// Wraps the child of every [GlassPage] below it, as an owner of page
/// lists does to give each page what it needs around it.
@internal
final class const GlassPageWrap({
  /// Wraps a page's child.
  required final Widget Function(
    BuildContext context,
    GlassPage<Object?> page,
    Widget child,
  )
  wrap,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Wraps the children of the pages below.
  this;

  @override
  bool updateShouldNotify(GlassPageWrap oldWidget) =>
      !identical(wrap, oldWidget.wrap);
}
