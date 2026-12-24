import 'dart:async';

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/motion/animation/motion.dart'
    show MotionInternal;
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/presentation/dismiss.dart';
import 'package:apple_liquid_glass/src/motion/presentation/level.dart';
import 'package:apple_liquid_glass/src/motion/presentation/presentation.dart';
import 'package:apple_liquid_glass/src/motion/presentation/session.dart';
import 'package:apple_liquid_glass/src/motion/presentation/shell.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/animation.dart' show Presented;
export 'package:apple_liquid_glass/motion/widgets.dart' show keepTouch;

/// Lifecycle, dismissal gating, focus restoration, and predictive-back
/// behavior shared by [PresentationRoute] and [PresentationPageRoute].
///
/// Mix into a custom [ModalRoute] subclass to host a [Presentation] with the
/// same dismissal and focus contract, and present it with `showPresentation`.
///
/// See also:
///
///  * [PresentationRoute], the popup route built with it.
///  * [PresentationPageRoute], the page route built with it.
///  * [ModalRoute], the route it mixes into.
mixin PresentationRouteMixin<T> on ModalRoute<T> {
  /// The presentation the route shows.
  Presentation<T, Presented> get presentation;

  late final PresentationSession _session = PresentationSession(
    presentation: () => presentation,
    dismiss: dismiss,
  );
  late final _RouteHandle<T> _handle = _RouteHandle(this);

  late final _StatusProjection _projection = _StatusProjection();
  Ticker? _settle;
  DismissTrigger _trigger = DismissTrigger.programmatic;
  _Exit _exit = _Exit.none;
  CapturedThemes? _themes;
  // Where the route was shown from, kept in debug mode for a hot reload.
  BuildContext? _from;
  late final GlobalKey? _content = kDebugMode ? GlobalKey() : null;
  ({MotionClock clock, MotionTraits traits})? _presenter;
  MotionClock? _clock;

  /// Builds the content, which runs the [presentation]'s motion; a
  /// subclass wraps what this builds.
  @protected
  @mustCallSuper
  Widget buildContent(BuildContext context) => PresentedContent(
    session: _session,
    handle: _handle,
    onOpen: _didOpen,
    onLeave: _didLeave,
    onUnseen: _endReturn,
  );

  /// Starts the content's close after a dismissal by [trigger]; false when
  /// there is nothing to close, which ends the route at once.
  @protected
  @mustCallSuper
  bool leave(DismissTrigger trigger) => _session.startLeave();

  // The dismissal is marked before [leave] runs, so an override reads it.
  bool _leave(DismissTrigger trigger, T? result) {
    _session.markDismissing(result);
    if (_backing) _yieldBack();
    return leave(trigger);
  }

  // A leave during a back gesture takes the motion from it, as the
  // gesture's commit does: its later moves would overwrite the leave's
  // course, and its cancel would come after the end.
  void _yieldBack() {
    _backing = false;
    final motion = _session.motion;
    if (motion is PredictiveBack) {
      motion.backEnded(
        motion.clock.now,
        commits: true,
        velocity: _backPan.velocity.dx,
      );
    }
    endInteraction();
  }

  /// The clock the route's motion runs on, which a motion the route makes
  /// before its commit takes: that of the context the route was shown from
  /// with [showPresentation], else of its navigator (`MotionClockScope`),
  /// read once.
  @protected
  MotionClock get clock =>
      _clock ??= _presenter?.clock ?? MotionClockScope.of(navigator!.context);

  bool _allows(DismissTrigger trigger) => presentation.dismiss.allows(trigger);

  T? _resultFor(T? result) => _session.resultOf(result ?? currentResult) as T?;

  /// Called when the route is presented, by a push or without one, before
  /// its content builds: the [presentation]'s motion is made and opened at
  /// the clock's time, and its source leased.
  ///
  /// It commits on [clock] and the motion preferences of the context that
  /// clock comes from, in the navigator's bounds.
  @protected
  @mustCallSuper
  void didPresent() {
    final navigator = this.navigator;
    if (navigator == null || _session.motion != null) return;
    final place = PresentationEnvironment.of(navigator.context);
    final clock = this.clock;
    _session.commit(
      PresentationEnvironment(
        clock: clock,
        time: clock.now,
        bounds: place.bounds,
        traits: _presenter?.traits ?? place.traits,
      ),
    );
  }

  /// Called once, when the route's close has finished or the route was
  /// disposed before that, with the result the route completed with.
  @protected
  @mustCallSuper
  void didFinish(T? result) {
    final presentation = this.presentation;
    void tell() => presentation.dismissed(result);
    // What hears of the end may push the next route, which the navigator takes
    // once it is done with this pop.
    _popping ? scheduleMicrotask(tell) : tell();
  }

  /// Whether the route was dismissed and its content closes.
  bool get isDismissing => _session.isDismissing;

  bool _interacting = false;

  /// Shows the routes below while a gesture of the content moves it toward
  /// its dismissal, as an interactive pop does: they stay built and painted
  /// until [endInteraction], and the navigator knows a user gesture runs.
  @mustCallSuper
  void beginInteraction() {
    if (!isActive || isDismissing || _interacting) return;
    _interacting = true;
    navigator?.didStartUserGesture();
    _projection.update(AnimationStatus.forward);
  }

  /// Ends what [beginInteraction] began; a route the gesture did not dismiss
  /// rests again.
  ///
  /// Call it once the content has come back, or after the dismissal the gesture
  /// made.
  ///
  /// The focus ends where it would without the gesture: in the content,
  /// at what had it, when the gesture gave up, in the route the dismissal
  /// revealed, at what had it there, as after a pop, and in a route pushed
  /// over the gesture, as after a push.
  @mustCallSuper
  void endInteraction() => _stopInteracting();

  void _stopInteracting() {
    if (!_interacting) return;
    _interacting = false;
    final navigator = this.navigator;
    // The gesture's end rebuilds every route of the navigator, and it may come
    // as the tree is locked: from content that goes under the finger, or from
    // the route itself, removed by a deep link under a back swipe.
    tellApp(() {
      if (navigator == null || !navigator.mounted) return;
      navigator.didStopUserGesture();
      // The status, not isDismissing: once a popped route's close has ended the
      // navigator holds it dismissed, and the gesture's end leaves it alone.
      if (this.navigator != null &&
          !_interacting &&
          _projection.status != AnimationStatus.reverse) {
        _projection.update(AnimationStatus.completed);
      }
      focusTop(navigator);
    });
  }

  void _didOpen() {
    if (!isActive) return;
    _projection.update(AnimationStatus.completed);
    _completeSettle();
  }

  void _didLeave() {
    if (_session.motion == null) return;
    _completeSettle();
    switch (_exit) {
      // removeRoute disposes the route itself; a dismissed status would ask
      // the navigator to finalize a route it no longer has.
      case _Exit.underCover when isActive:
        _remove();
      case _Exit.popped:
        _projection.update(AnimationStatus.dismissed);
      case _Exit.none || _Exit.underCover:
    }
    _finish();
  }

  /// Whether a dismissal by [trigger] would close the presentation now: the
  /// [presentation]'s [Presentation.dismiss] lets it, no `PopScope` of the
  /// content vetoes it and no local history entry takes it first.
  ///
  /// A programmatic one always goes while the route is presented.
  bool canDismiss(DismissTrigger trigger) =>
      isActive &&
      !isDismissing &&
      (trigger == DismissTrigger.programmatic ||
          (_allows(trigger) &&
              !willHandlePopInternally &&
              super.popDisposition == RoutePopDisposition.pop));

  /// Dismisses the presentation for [trigger] with [result].
  ///
  /// A [DismissTrigger.programmatic] dismissal pops at once; any other
  /// goes through the [presentation]'s [Presentation.dismiss] and the
  /// content's `PopScope`s first, and a refusal by either calls its
  /// [Presentation.onVeto].
  void dismiss(DismissTrigger trigger, [T? result]) {
    final nav = navigator;
    if (nav == null || !isActive || isDismissing) return;
    if (trigger != DismissTrigger.programmatic) {
      if (!_session.admits(trigger)) return;
      if (super.popDisposition != RoutePopDisposition.pop) {
        super.onPopInvokedWithResult(false, result);
        tellApp(() => presentation.onVeto?.call(trigger));
        return;
      }
    }
    _trigger = trigger;
    if (isCurrent) {
      nav.pop<T>(result);
      return;
    }
    final resolved = _resultFor(result);
    _completeSettle();
    _projection.update(AnimationStatus.reverse);
    if (_leave(trigger, resolved)) {
      _exit = _Exit.underCover;
    } else {
      _remove();
      _finish();
    }
  }

  // The back gesture under way, and its progress as a pan along x.
  bool _backing = false;
  PanVelocityTracker _backPan = PanVelocityTracker();
  VoidCallback? _cancelReturn;

  /// Whether Android's predictive back gesture may start on this route: its
  /// motion is [PredictiveBack], it rests open as the navigator's top route
  /// above another, no gesture runs already and nothing would refuse its
  /// pop: the [presentation]'s [Presentation.dismiss] lets Back through and
  /// no `PopScope` or local history entry takes it.
  @override
  bool get popGestureEnabled {
    final navigator = this.navigator;
    return _session.motion is PredictiveBack &&
        navigator != null &&
        !navigator.userGestureInProgress &&
        isCurrent &&
        !isFirst &&
        _projection.status == AnimationStatus.completed &&
        canDismiss(DismissTrigger.back);
  }

  /// Starts the presentation's interactive dismissal under Android's
  /// predictive back gesture; [progress] is the route's, 1 open and 0
  /// gone, as `PredictiveBackRoute` counts it.
  @override
  void handleStartBackGesture({double progress = 0}) {
    final motion = _session.motion;
    if (motion is! PredictiveBack || _backing) return;
    _cancelReturn?.call();
    _cancelReturn = null;
    _backing = true;
    beginInteraction();
    final t = motion.clock.now;
    _backPan = PanVelocityTracker();
    motion.backStarted(t);
    _backMoved(motion, t, 1 - progress);
  }

  /// Moves the presentation with the gesture.
  @override
  void handleUpdateBackGestureProgress({required double progress}) {
    final motion = _session.motion;
    if (!_backing || motion is! PredictiveBack) return;
    _backMoved(motion, motion.clock.now, 1 - progress);
  }

  void _backMoved(PredictiveBack motion, double t, double progress) {
    _backPan.addPosition(t, Offset(progress, 0));
    motion.backMoved(t, progress);
  }

  /// Dismisses the presentation for [DismissTrigger.back], its motion
  /// continuing from the gesture with the gesture's velocity.
  @override
  void handleCommitBackGesture() => _endBack(commits: true);

  /// Returns the presentation to rest open.
  @override
  void handleCancelBackGesture() => _endBack(commits: false);

  void _endBack({required bool commits}) {
    final motion = _session.motion;
    if (!_backing || motion is! PredictiveBack) return;
    _backing = false;
    final t = motion.clock.now;
    final goes = commits && isCurrent && canDismiss(DismissTrigger.back);
    motion.backEnded(
      t,
      commits: goes,
      velocity: _backPan.velocity.dx,
    );
    if (goes) {
      dismiss(DismissTrigger.back);
      endInteraction();
    } else {
      _awaitReturn(motion, t);
    }
  }

  // What is below stays shown until the presentation is back at rest, or until
  // a page that covers it holds its motion still.
  void _awaitReturn(Presented motion, double t) {
    final restAt = motion.restTime();
    if (!isActive ||
        isDismissing ||
        motion.muted ||
        (restAt != null && restAt <= t)) {
      endInteraction();
      return;
    }
    final clock = motion.clock;
    _cancelReturn = clock.schedule(
      restAt ?? t + (clock.framePeriod ?? 1 / clock.frameRate),
      (time) {
        _cancelReturn = null;
        _awaitReturn(motion, time);
      },
    );
  }

  // Under a page that covers it nothing shows of the way back, and nothing is
  // left to show below: the gesture is over.
  void _endReturn() {
    if (_cancelReturn case final cancel?) {
      cancel();
      _cancelReturn = null;
      endInteraction();
    }
  }

  void _presentFrom(BuildContext from, NavigatorState to) {
    _themes = InheritedTheme.capture(from: from, to: to.context);
    if (kDebugMode) _from = from;
    _presenter = (
      clock: MotionClockScope.of(from),
      traits: MotionTraitsOverride.of(from),
    );
    _session.followScrollable(Scrollable.maybeOf(from)?.position);
  }

  // The captured themes are values of the frame the route was shown in, which a
  // hot reload changes in the page: this brings them to what is up.
  void _reassembled([int? below]) {
    // After the frame: a reload rebuilds the page in no order with this route,
    // and nothing outside development runs this.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final navigator = this.navigator;
      final from = _from;
      if (navigator == null || from == null || !from.mounted) return;
      _themes = InheritedTheme.capture(from: from, to: navigator.context);
      changedExternalState();
      // What this was shown over has its own a frame later for each below it.
      final left = below ?? _presentedBelow;
      if (left > 0) _reassembled(left - 1);
    }, debugLabel: 'PresentationRoute.reassembled');
  }

  // How many presentations this one was shown over, each from the content of
  // the one before.
  int get _presentedBelow {
    var count = 0;
    for (var from = _from; from != null && from.mounted; count++) {
      final below = from.findAncestorStateOfType<_ContentRootState>();
      if (below == null) break;
      from = below.widget.route._from;
    }
    return count;
  }

  /// How focus traversal behaves at the content's edges: as given, or a
  /// closed loop while a popup presentation ([PopupRoute]) is modal
  /// ([Presentation.modal]), as in a dialog.
  @override
  TraversalEdgeBehavior? get traversalEdgeBehavior =>
      super.traversalEdgeBehavior ??
      (this is PopupRoute<T> ? _session.edgesOr(null) : null);

  /// Whether the route takes the focus as it comes: as given, but never where
  /// the [presentation] leaves the focus ([Presentation.takesFocus]).
  @override
  bool get requestFocus => super.requestFocus && presentation.takesFocus;

  @override
  @nonVirtual
  Color? get barrierColor => null;

  @override
  @nonVirtual
  bool get barrierDismissible => false;

  /// What screen readers call the barrier: the [presentation]'s
  /// [Presentation.barrierLabel] by default.
  @override
  String? get barrierLabel => presentation.barrierLabel;

  @override
  @nonVirtual
  Duration get transitionDuration => Duration.zero;

  @override
  @nonVirtual
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  @nonVirtual
  Animation<double> createAnimation() => _projection;

  @override
  @nonVirtual
  bool get finishedWhenPopped => false;

  // Flutter's asserts that the route has built, which the one that Back meets
  // in the frame of its push has not: no callback can be in it yet.
  @Deprecated('Use popDisposition instead, as Flutter says of its own.')
  @override
  Future<RoutePopDisposition> willPop() async {
    if (subtreeContext == null) {
      return isFirst ? RoutePopDisposition.bubble : RoutePopDisposition.pop;
    }
    return super.willPop();
  }

  // While presented, Back reaches the gate through onPopInvokedWithResult
  // instead of popping the route under the Navigator's own check.
  @override
  @nonVirtual
  RoutePopDisposition get popDisposition {
    final base = super.popDisposition;
    return isActive && !isDismissing && base != RoutePopDisposition.bubble
        ? RoutePopDisposition.doNotPop
        : base;
  }

  @override
  @nonVirtual
  void onPopInvokedWithResult(bool didPop, T? result) {
    if (didPop) {
      super.onPopInvokedWithResult(didPop, result);
    } else {
      dismiss(DismissTrigger.back, result);
    }
  }

  @override
  @nonVirtual
  TickerFuture didPush() {
    didPresent();
    _projection.update(AnimationStatus.forward);
    final settle = _settle = Ticker((_) {});
    settle.muted = true;
    final opened = settle.start();
    super.didPush();
    return opened;
  }

  @override
  void didPopNext(Route<Object?> nextRoute) {
    // A gesture that ended since the last frame left the scope unfocusable
    // until the route builds, and it would miss the focus the pop gives it.
    if (navigator case NavigatorState(userGestureInProgress: false)) {
      if (subtreeContext case final context?) {
        FocusScope.of(context, createDependency: false).canRequestFocus = true;
      }
    }
    super.didPopNext(nextRoute);
  }

  @override
  @nonVirtual
  void didAdd() {
    didPresent();
    super.didAdd();
    _projection.update(AnimationStatus.completed);
  }

  @override
  @nonVirtual
  void didReplace(Route<Object?>? oldRoute) {
    didPresent();
    super.didReplace(oldRoute);
    _projection.update(AnimationStatus.completed);
  }

  // Whether the navigator is in the middle of popping this route, which takes
  // no push or pop then.
  bool _popping = false;

  @override
  @nonVirtual
  bool didPop(T? result) {
    final trigger = _trigger;
    _trigger = DismissTrigger.programmatic;
    // A route already closing under its cover keeps its result and its
    // close; the pop only makes it leave as a popped route.
    final closing = _exit == _Exit.underCover;
    final resolved = closing ? _session.result as T? : _resultFor(result);
    if (!super.didPop(resolved)) return false;
    _exit = _Exit.popped;
    _completeSettle();
    _projection.update(AnimationStatus.reverse);
    if (!closing) {
      _popping = true;
      if (!_leave(trigger, resolved)) _didLeave();
      _popping = false;
    }
    return true;
  }

  /// Completes the push with [result], or with the one the route already
  /// closes with: a dismissal says what the route ends in, and what removes it
  /// before its close is over only cuts the close short.
  @override
  void didComplete(T? result) {
    final kept = isDismissing ? _session.result as T? : result ?? currentResult;
    _session.result = kept;
    super.didComplete(kept);
  }

  @override
  @nonVirtual
  Widget buildModalBarrier() => PresentationInert(
    session: _session,
    child: PresentationBarrier(
      session: _session,
      label: barrierLabel,
      onTap: () => dismiss(DismissTrigger.outsideTap),
    ),
  );

  // The content root sits outside the page's repaint boundary, so the
  // content repainting every frame of its motion does not repaint it.
  @override
  @nonVirtual
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _ContentRoot(route: this, child: child);

  @override
  @nonVirtual
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    Widget content = Builder(key: _content, builder: buildContent);
    if (this is PageRoute<T>) content = _PageHeroes(this, child: content);
    return _themes?.wrap(content) ?? content;
  }

  // A route removed from under others still tells its PopScopes it went.
  void _remove() {
    final result = _session.result as T?;
    super.onPopInvokedWithResult(true, result);
    navigator?.removeRoute(this, result);
  }

  void _completeSettle() {
    final settle = _settle;
    if (settle != null && settle.isActive) settle.stop();
  }

  void _finish() {
    if (_session.end()) didFinish(_session.result as T?);
  }

  @override
  void dispose() {
    _cancelReturn?.call();
    _settle?.dispose();
    _finish();
    _stopInteracting();
    super.dispose();
    _projection.dispose();
    _session.dispose();
  }
}

/// A presented route whose motion lives in its content: a sheet, an alert,
/// a popover, a menu.
///
/// UIKit: a presented `UIViewController` with a custom transition.
/// SwiftUI: `.sheet`, `.alert`, `.popover`. Flutter: a [PopupRoute].
///
/// The route owns the lifecycle and the content owns the motion. The push
/// completes when the motion's open comes to rest and the route goes when
/// its close first reaches its end; the route starts the close through
/// [leave] once it is popped. Only the status of [animation]
/// follows the motion, its value stays 1, so nothing the route builds
/// rebuilds as the motion runs. The push's transition completes at the
/// open's rest, so a `pushReplacement` keeps the replaced route until the
/// new one is in place. The future of `Navigator.push` completes at the
/// pop, as the close starts; for a route dismissed under another, when it
/// leaves the navigator.
///
/// Every user dismissal (an outside tap, Escape, Back, a screen reader's
/// dismiss, a gesture of the content) goes through one gate: the
/// [Presentation.dismiss] policy for the trigger, then the content's
/// `PopScope`s. A `PopScope` veto tells the `PopScope`s with `didPop`
/// false, as a blocked Back does, and calls [Presentation.onVeto], as a
/// trigger the policy refuses does. On the first route of its navigator
/// Back goes on to whatever is outside the navigator. A dismissal always
/// pops this route, never whatever is on top: one under another route
/// closes under it and leaves the navigator when its close ends.
/// `Navigator.pop` is programmatic and consults nothing.
///
/// While the presentation is modal ([Presentation.modal]), the barrier
/// absorbs taps and hides the routes below from screen readers; with a
/// [barrierLabel] and a policy that lets an outside tap through it is a
/// labelled dismiss target, read after the content.
///
/// The focus moves into the content at the open (see
/// [Presentation.initialFocus]), Tab stays inside while it is modal
/// unless a `traversalEdgeBehavior` is given, and the navigator hands the
/// focus back to the route below, to what had it there, at the pop.
///
/// Unlike a [PopupRoute], it takes no `filter`: the presentation's motion
/// draws what is behind it ([Presentation.dim]), where a filter would stand
/// at full strength from the push to the end of the close.
///
/// See also:
///
///  * [PresentationPageRoute], for a page.
///  * `PresentationPortal`, for a touch that must not be cancelled.
///  * [showPresentation], which pushes it.
class PresentationRoute<T>({
  @override required final Presentation<T, Presented> presentation,
  super.settings,
  super.requestFocus,
  super.traversalEdgeBehavior,
  super.directionalTraversalEdgeBehavior,
}) extends PopupRoute<T> with PresentationRouteMixin<T> {
  /// Creates a route that shows [presentation].
  this;
}

/// A page whose motion lives in its content, such as a page that zooms out
/// of its source.
///
/// UIKit: a pushed `UIViewController` whose transition the content drives
/// (a slide, `.zoom`). Flutter: a [PageRoute].
///
/// It has the lifecycle, the dismissal gate and the barrier of
/// [PresentationRoute], and is a [PageRoute] to `RouteAware` observers and
/// to its neighbours. Its [animation]'s value stays 1: a neighbour's
/// secondary transition jumps to its end (a page below that should stay
/// put returns false from `canTransitionTo` for it), and no `Hero` flies to it
/// or from it as it comes and goes.
///
/// A subclass describes its [presentation], as a [PageRoute] describes its
/// page in `buildPage`: a page's motion often needs the route itself.
///
/// Unlike a [PageRoute], it takes no `allowSnapshotting`: its transition is
/// its content's motion, which no page transition builder snapshots.
///
/// See also:
///
///  * [PresentationRoute], for what is not a page.
///  * [showPresentation], which pushes it.
///  * [PageRoute], what it is to the navigator.
abstract class PresentationPageRoute<T>({
  super.settings,
  super.requestFocus,
  super.traversalEdgeBehavior,
  super.directionalTraversalEdgeBehavior,
  super.fullscreenDialog,
}) extends PageRoute<T> with PresentationRouteMixin<T> {
  /// Creates a page route.
  this;

  @override
  bool get maintainState => true;
}

/// The heroes of a page, which stay in it while its own motion takes it out:
/// a flight runs on the route's `animation`, whose value stays 1, so a
/// hero would hang where it took off until the page has gone. Those of a page
/// that another route comes over or leaves fly on that route's animation.
class const _PageHeroes(
  final PresentationRouteMixin<Object?> _route, {
  required super.child,
}) extends HeroMode {
  // Read as the flight starts, which a build after the pop or the gesture
  // would come too late for.
  @override
  bool get enabled => !_route.isDismissing && !_route._interacting;
}

class const _ContentRoot({
  required final PresentationRouteMixin<Object?> route,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_ContentRoot> createState() => _ContentRootState();
}

class _ContentRootState()
    extends State<_ContentRoot>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void reassemble() {
    super.reassemble();
    widget.route._reassembled();
  }

  // Whether a back gesture that this content heard begin goes on.
  bool _backs = false;

  // Android's predictive back reaches routes only through binding
  // observers, as it reaches a page through its transitions builder.
  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    final route = widget.route;
    if (backEvent.isButtonEvent || !route.popGestureEnabled) return false;
    route.handleStartBackGesture(progress: 1 - backEvent.progress);
    return _backs = true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) =>
      widget.route.handleUpdateBackGestureProgress(
        progress: 1 - backEvent.progress,
      );

  @override
  void handleCommitBackGesture() {
    _backs = false;
    widget.route.handleCommitBackGesture();
  }

  @override
  void handleCancelBackGesture() {
    _backs = false;
    widget.route.handleCancelBackGesture();
  }

  // The binding tells the gesture's end to who heard it begin. The content goes
  // before that where the route is removed, and where a page pushed over it
  // wraps it in a transition of its own; the next one hears nothing.
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_backs) widget.route.handleCancelBackGesture();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    return PresentationInert(
      session: route._session,
      child: PresentationRoot(
        session: route._session,
        allows: (trigger) => route.isActive && route._allows(trigger),
        dismiss: route.dismiss,
        edges: () =>
            route.traversalEdgeBehavior ??
            route.navigator?.widget.routeTraversalEdgeBehavior,
        child: widget.child,
      ),
    );
  }
}

/// How a presented route goes: not yet, closing under the route that
/// covers it and leaving the navigator at the end of its close, or popped.
enum _Exit() {
  none,
  underCover,
  popped,
}

final class _StatusProjection()
    extends Animation<double>
    with AnimationLocalListenersMixin, AnimationLocalStatusListenersMixin {
  AnimationStatus _status = AnimationStatus.dismissed;

  @override
  double get value => 1;

  @override
  AnimationStatus get status => _status;

  void update(AnimationStatus status) {
    if (status == _status) return;
    _status = status;
    notifyStatusListeners(status);
  }

  void dispose() {
    clearListeners();
    clearStatusListeners();
  }

  @override
  void didRegisterListener() {}

  @override
  void didUnregisterListener() {}
}

final class _RouteHandle<T>(final PresentationRouteMixin<T> route)
    implements PresentationHandle {
  @override
  void dismiss(DismissTrigger trigger, [Object? result]) =>
      route.dismiss(trigger, result as T?);

  @override
  bool canDismiss(DismissTrigger trigger) => route.canDismiss(trigger);

  @override
  void beginInteraction() => route.beginInteraction();

  @override
  void endInteraction() => route.endInteraction();

  @override
  bool get isDismissing => route._session.isDismissing;

  @override
  ValueListenable<bool> get dismissing => route._session.dismissing;
}

/// Presents [route] from [context] at [level] and completes with its
/// result.
///
/// The content carries the themes around [context], so a presentation
/// looks like the place it was shown from, and the motion and its content run
/// on the clock and motion preferences there (`MotionClockScope`,
/// `MotionTraitsOverride`).
///
/// See also:
///
///  * [PresentationRoute], the route it pushes.
///  * `PresentationPortal`, which shows a presentation without pushing.
///  * [showGeneralDialog], the Flutter counterpart.
Future<T?> showPresentation<T>(
  BuildContext context,
  PresentationRouteMixin<T> route, {
  PresentationLevel level = PresentationLevel.window,
}) {
  final navigator = presentationNavigatorOf(context, level: level);
  if (navigator == null) {
    throw FlutterError.fromParts([
      ErrorSummary('A presentation found no Navigator above its context.'),
      ErrorDescription(
        'A sheet, an alert, a popover or another presentation is pushed on '
        'the navigator above the context it is shown from, and none is above '
        '$context.',
      ),
      ErrorHint(
        'The context of the widget that builds the app, and that of the '
        "app's builder, are above the navigator. Give the context of a widget "
        "in a page, or the navigator's own: navigatorKey.currentContext.",
      ),
      context.describeOwnershipChain(
        'The ownership chain of the context given is',
      ),
    ]);
  }
  route._presentFrom(context, navigator);
  return navigator.push(route);
}
