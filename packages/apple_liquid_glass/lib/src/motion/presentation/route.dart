import 'dart:async';

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/motion/animation/clock.dart'
    show MotionClockInternal;
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/presentation/dismiss.dart';
import 'package:apple_liquid_glass/src/motion/presentation/level.dart';
import 'package:apple_liquid_glass/src/motion/presentation/page_watch.dart';
import 'package:apple_liquid_glass/src/motion/presentation/presentation.dart';
import 'package:apple_liquid_glass/src/motion/presentation/session.dart';
import 'package:apple_liquid_glass/src/motion/presentation/shell.dart';
import 'package:apple_liquid_glass/src/motion/widgets/leaving_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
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
  );

  /// Starts the content's close after a dismissal by [trigger]; false when
  /// there is nothing to close, which ends the route at once.
  @protected
  @mustCallSuper
  bool leave(DismissTrigger trigger) =>
      _session.startLeave(withPage: _placeGoes);

  /// Whether the route is dismissed as the place it was shown from goes, whose
  /// context [showPresentation] was given.
  @protected
  bool get leavesWithPlace => false;

  // Whether the place it was shown from goes, which dismisses it.
  bool _placeGoes = false;

  // The dismissal is marked before [leave] runs, so an override reads it.
  bool _leave(DismissTrigger trigger, T? result) {
    _session.markDismissing(result);
    switch (_gesture) {
      // The leave takes the motion from the back gesture, as its commit does:
      // later moves would overwrite the leave's course.
      case final _BackGesture back when back.phase == _GesturePhase.held:
        back.end(commits: true);
        _endGesture();
      case _Gesture(phase: _GesturePhase.returns):
        _endGesture();
      // The one that dismisses, or whose finger is still on the content, ends
      // after the leave, as what holds it says.
      case _Gesture() || null:
    }
    return leave(trigger);
  }

  /// The clock the route's motion runs on, which a motion the route makes
  /// before its commit takes: that of the context the route was shown from
  /// with [showPresentation], else of its navigator (`MotionClockScope`),
  /// read once.
  @protected
  MotionClock get clock =>
      _clock ??= _presenter?.clock ?? MotionClockScope.of(navigator!.context);

  late final WidgetsBindingObserver _back = _BackObserver(this);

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
    WidgetsBinding.instance.addObserver(_back);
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

  // The gesture that moves the presentation toward its dismissal, from its
  // start until the presentation is gone or back at rest: the one place that
  // knows whether what is below shows for it. Null while there is none.
  _Gesture? _gesture;

  // The content while it is built, which hears whether it is in sight.
  _ContentRootState? _shown;

  // Where the content was built last, below the framework's own widgets.
  BuildContext? _built;

  // What a finger may catch now: the content that another one let go of. The
  // framework takes every touch from the pages of a navigator while a user
  // gesture runs on it, and the gesture runs until the content is back.
  RenderBox? _caught() {
    if (_gesture case _Gesture(phase: _GesturePhase.returns)) {
      final box = (_built?.mounted ?? false)
          ? _built!.findRenderObject()
          : null;
      if (box is RenderBox && box.attached) return box;
    }
    return null;
  }

  /// Whether the content is on the screen and moves: not under a page that
  /// covers it, nor in a tab that was left, where its motion stands still.
  bool get isInSight => _shown?.inSight ?? false;

  /// A gesture of the content takes it toward its dismissal: the routes below
  /// stay built and painted, and the navigator knows that a user gesture runs,
  /// until the gesture is over.
  ///
  /// The content says when its finger takes it and, with [endInteraction], when
  /// the finger lets go. The rest is the route's: whatever became of the
  /// presentation by then, the gesture ends with it, and until it does a finger
  /// may catch the content on its way back, which calls this again.
  @mustCallSuper
  void beginInteraction() {
    if (!isActive || isDismissing) return;
    _session.hideSource();
    switch (_gesture) {
      case null:
        _beginGesture(_Gesture());
      // The content is caught on its way back.
      case _Gesture(phase: _GesturePhase.returns):
        _setGesture(_Gesture());
      case _Gesture():
    }
  }

  /// The finger of [beginInteraction] let go of the content.
  ///
  /// Call it after the dismissal the gesture made, if it made one, and once the
  /// motion heads back if it did not: what is below shows until the
  /// presentation is back, its presence turned to [PresenceStatus.shown] or its
  /// motion at rest there. Where it is dismissed, at rest already, out of sight
  /// ([isInSight]) or gone, the gesture is over at once, and so it is as soon
  /// as one of these comes.
  ///
  /// The focus ends where it would without the gesture: in the content,
  /// at what had it, when the gesture gave up, in the route the dismissal
  /// revealed, at what had it there, as after a pop, and in a route pushed
  /// over the gesture, as after a push.
  @mustCallSuper
  void endInteraction() {
    // Android's own gesture ends itself, whatever the content does meanwhile.
    if (_gesture case final gesture? when gesture is! _BackGesture) {
      _letGo(gesture);
    }
  }

  /// Called as a gesture of the content ([beginInteraction]) or Android's
  /// predictive back takes the presentation toward its dismissal, and not again
  /// where one catches it on its way back: [didEndInteraction] follows once.
  @protected
  @mustCallSuper
  void didBeginInteraction() {}

  /// Called once the gesture [didBeginInteraction] told of is over, which
  /// [endInteraction] says when it is.
  @protected
  @mustCallSuper
  void didEndInteraction() {}

  void _setGesture(_Gesture? gesture) {
    _gesture?.dispose();
    _gesture = gesture;
  }

  void _beginGesture(_Gesture gesture) {
    _setGesture(gesture);
    _restFocus();
    navigator?.didStartUserGesture();
    _projection.update(AnimationStatus.forward);
    didBeginInteraction();
  }

  // While a gesture runs no route may hold the focus, and each lets go of it as
  // it builds, to the one that had it before: a covered one that builds later,
  // or not at all, would be left with the keys, a field of it with what is
  // typed. The navigator holds them until the gesture is over.
  void _restFocus() {
    final (navigator, content) = (this.navigator, subtreeContext);
    if (navigator == null || content == null) return;
    if (!FocusScope.of(content, createDependency: false).hasFocus) return;
    navigator.focusNode.requestFocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
  }

  void _letGo(_Gesture gesture) {
    gesture.phase = _GesturePhase.returns;
    final motion = _session.motion;
    // One that another route replaces is on the screen, and goes back there,
    // until that one covers it.
    if (isDismissing || !isInSight || motion == null) {
      return _endGesture();
    }
    // A motion that keeps what a finger does to it apart from its presence is
    // back once it rests; one whose presence knows the finger says so itself
    // ([_didOpen]).
    final rests = motion.select(
      (m) => m.isSettled && m.presence == PresenceStatus.shown,
    );
    if (rests.value) return _endGesture();
    gesture.follow(rests, () {
      if (rests.value) _endGesture();
    });
  }

  void _endGesture() {
    _setGesture(null);
    didEndInteraction();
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
          _gesture == null &&
          _projection.status != AnimationStatus.reverse) {
        _projection.update(AnimationStatus.completed);
      }
      focusTop(navigator);
    });
  }

  // The navigator, this route's own or one around it, whose top route lies over
  // this one and is modal.
  NavigatorState? _covering() {
    final content = subtreeContext;
    if (content == null) return null;
    final own = FocusScope.of(content, createDependency: false);
    NavigatorState? covering;
    for (
      var at = navigator;
      at != null;
      at = at.context.findAncestorStateOfType<NavigatorState>()
    ) {
      final top = focusableTop(at);
      if (top == null ||
          top.scope == own ||
          own.ancestors.contains(top.scope)) {
        continue;
      }
      final beside = switch (top.route) {
        final PresentationRouteMixin<Object?> route =>
          !route._session.modal.value,
        _ => false,
      };
      if (!beside) covering = at;
    }
    return covering;
  }

  // Out of sight nothing shows of the way in or back, and nothing is left to
  // show below: the push would only keep the pages that were taken from under
  // this one, as its motion stands still until it shows, and the navigator's
  // gesture the touches from the page that came over.
  void _sightChanged() {
    if (isInSight) return;
    _completeSettle();
    final gesture = _gesture;
    if (gesture == null) return;
    final held = gesture.phase == _GesturePhase.held;
    if (held && gesture is _BackGesture) gesture.end(commits: false);
    if (!held || gesture is _BackGesture) _endGesture();
  }

  void _didOpen() {
    _completeSettle();
    switch (_gesture) {
      case null:
        _projection.update(AnimationStatus.completed);
      case _Gesture(phase: _GesturePhase.returns):
        _endGesture();
      // Under the finger the content may stand in its place: what is below
      // still shows.
      case _Gesture():
    }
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
  /// A programmatic one always goes while the route is presented. A finger
  /// ([DismissTrigger.interaction]) dismisses only what is in sight
  /// ([isInSight]), and a page only from the top of its navigator, as Back
  /// does: a page may have come over it since the finger came down, and the
  /// owner of a page list hears of no pop from the middle of it.
  bool canDismiss(DismissTrigger trigger) =>
      isActive &&
      !isDismissing &&
      _reaches(trigger) &&
      (trigger == DismissTrigger.programmatic ||
          (_allows(trigger) &&
              !willHandlePopInternally &&
              super.popDisposition == RoutePopDisposition.pop));

  bool _reaches(DismissTrigger trigger) =>
      trigger != DismissTrigger.interaction ||
      isInSight && (isCurrent || this is! PageRoute<T>);

  /// Dismisses the presentation for [trigger] with [result].
  ///
  /// A [DismissTrigger.programmatic] dismissal pops at once; any other
  /// goes through the [presentation]'s [Presentation.dismiss] and the
  /// content's `PopScope`s first, and a refusal by either calls its
  /// [Presentation.onDismissAttempt]. An [DismissTrigger.interaction] one that
  /// no longer reaches the presentation ([canDismiss]) does nothing.
  void dismiss(DismissTrigger trigger, [T? result]) {
    final nav = navigator;
    if (nav == null || !isActive || isDismissing) return;
    if (!_reaches(trigger)) return;
    if (trigger != DismissTrigger.programmatic) {
      if (!_session.admits(trigger)) return;
      if (super.popDisposition != RoutePopDisposition.pop) {
        super.onPopInvokedWithResult(false, result);
        tellApp(() => presentation.onDismissAttempt?.call(trigger));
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
    if (motion is! PredictiveBack || _gesture is _BackGesture) return;
    if (!isActive || isDismissing) return;
    final back = _BackGesture(motion);
    _gesture == null ? _beginGesture(back) : _setGesture(back);
    motion.clock.inputNow(() {
      motion.backStarted(motion.clock.now);
      back.moved(1 - progress);
    });
  }

  /// Moves the presentation with the gesture.
  @override
  void handleUpdateBackGestureProgress({required double progress}) {
    if (_gesture case final _BackGesture back
        when back.phase == _GesturePhase.held) {
      back.motion.clock.inputNow(() => back.moved(1 - progress));
    }
  }

  /// Dismisses the presentation for [DismissTrigger.back], its motion
  /// continuing from the gesture with the gesture's velocity.
  @override
  void handleCommitBackGesture() => _endBack(commits: true);

  /// Returns the presentation to rest open.
  @override
  void handleCancelBackGesture() => _endBack(commits: false);

  void _endBack({required bool commits}) {
    final back = _gesture;
    if (back is! _BackGesture || back.phase != _GesturePhase.held) return;
    final goes = commits && isCurrent && canDismiss(DismissTrigger.back);
    back.motion.clock.inputNow(() {
      back.end(commits: goes);
      if (!goes) return;
      back.phase = _GesturePhase.dismisses;
      dismiss(DismissTrigger.back);
    });
    if (identical(_gesture, back)) _letGo(back);
  }

  void _presentFrom(BuildContext from, NavigatorState to) {
    _themes = InheritedTheme.capture(from: from, to: to.context);
    if (kDebugMode) _from = from;
    _presenter = (
      clock: MotionClockScope.of(from),
      traits: MotionTraitsOverride.of(from),
    );
    _session.followScrollable(Scrollable.maybeOf(from)?.position);
    if (leavesWithPlace) _followPlace(from);
  }

  void _followPlace(BuildContext place) {
    final page = PageWatch.around(place);
    PlaceFollower(
      shows: () => isActive && !isDismissing,
      goes: () =>
          !place.mounted ||
          !TickerMode.getValuesNotifier(place).value.enabled ||
          page.leaves,
      leaves: () {
        _placeGoes = true;
        dismiss(DismissTrigger.programmatic);
      },
    ).follow();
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
  /// [Presentation.barrierLabel] by default. Where it is null the barrier asks
  /// [Presentation.barrierLabelOf].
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

  // The route below asks it as it is told of this one, right before it goes
  // over from the animation of the last one above it to this one's, and so to
  // [delegatedTransition]. It does so at once only where the two animations
  // meet: at 1 they would once this route is all the way in.
  @override
  bool canTransitionFrom(TransitionRoute<Object?> previousRoute) {
    if (!super.canTransitionFrom(previousRoute)) return false;
    if (delegatedTransition != null) {
      _projection.meeting = previousRoute.secondaryAnimation?.value;
    }
    return true;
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
    _tellOf(nextRoute, () => super.didPopNext(nextRoute));
  }

  @override
  void didChangeNext(Route<Object?>? nextRoute) =>
      _tellOf(nextRoute, () => super.didChangeNext(nextRoute));

  // The presentation over this one whose [delegatedTransition] moves it.
  WeakReference<PresentationRouteMixin<Object?>>? _mover;

  // The one that moves the route below, while that hears of this one.
  PresentationRouteMixin<Object?>? _handedOn;

  // Has the framework hear in [tell] that [next] is over this one now. It asks
  // [next] alone how this one moves: where that says nothing, what moved it
  // until now does so until it has gone.
  void _tellOf(Route<Object?>? next, VoidCallback tell) {
    if (next is! PresentationRouteMixin<Object?>) {
      _mover = null;
      return tell();
    }
    final moves =
        next.delegatedTransition != null &&
        canTransitionTo(next) &&
        next.canTransitionFrom(this);
    final mover = moves ? next : _mover?.target;
    final live = mover?._session.motion == null ? null : mover;
    _mover = live == null ? null : WeakReference(live);
    next._handedOn = moves ? null : live;
    tell();
    next._handedOn = null;
  }

  /// How this route moves the one below: by default not at all, but what leaves
  /// from between the two moves that one until it has gone.
  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      _handedOn?.delegatedTransition;

  @override
  bool canTransitionTo(TransitionRoute<Object?> nextRoute) =>
      super.canTransitionTo(nextRoute) ||
      nextRoute is PresentationRouteMixin && nextRoute._handedOn != null;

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

  // Whether the page goes for good, for the touches on it.
  final _leaves = ValueNotifier(false);

  // The fingers that came down on the live page beside the presentation.
  final Set<int> _onPage = {};

  void _pageTouched(PointerDownEvent down) {
    final router = GestureBinding.instance.pointerRouter;
    late final PointerRoute ends;
    ends = (event) {
      if (event is! PointerUpEvent && event is! PointerCancelEvent) return;
      router.removeRoute(down.pointer, ends);
      _onPage.remove(down.pointer);
    };
    if (_onPage.add(down.pointer)) router.addRoute(down.pointer, ends);
  }

  // A navigator cancels every touch on it as a route goes. These are the
  // page's, which was live and stays: a finger whose scroll closes a popover
  // goes on with the scroll.
  void _leavePageTouches() {
    if (navigator case final navigator?) {
      for (final pointer in _onPage) {
        keepTouch(navigator.context, pointer);
      }
    }
  }

  /// Completes the push with [result], or with the one the route already
  /// closes with: a dismissal says what the route ends in, and what removes it
  /// before its close is over only cuts the close short.
  @override
  void didComplete(T? result) {
    final kept = isDismissing ? _session.result as T? : result ?? currentResult;
    _session.result = kept;
    _leavePageTouches();
    _leaves.value = true;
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
      onScroll: () => dismiss(DismissTrigger.scroll),
      pageTouched: _pageTouched,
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
    Widget content = Builder(
      key: _content,
      builder: (context) => buildContent(_built = context),
    );
    if (this is PageRoute<T>) {
      content = LeavingPage(
        leaves: _leaves,
        child: _PageHeroes(this, child: content),
      );
    }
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
    WidgetsBinding.instance.removeObserver(_back);
    // Whoever moved the presentation, the gesture goes with it, and so does its
    // hold on the motion, which a sheet that came up over it may follow.
    if (_gesture case final gesture?) {
      if (gesture is _BackGesture && gesture.phase == _GesturePhase.held) {
        gesture.end(commits: false);
      }
      _endGesture();
    }
    _settle?.dispose();
    _finish();
    super.dispose();
    _projection.dispose();
    _session.dispose();
    _leaves.dispose();
  }
}

/// The motion that takes [route] in and out, while it is presented.
@internal
Presented? motionOf(PresentationRouteMixin<Object?> route) =>
    route._session.motion;

/// A presented route whose motion lives in its content: a sheet, an alert,
/// a popover, a menu.
///
/// UIKit: a presented `UIViewController` with a custom transition.
/// SwiftUI: `.sheet`, `.alert`, `.popover`. Flutter: a [PopupRoute].
///
/// The route owns the lifecycle and the content owns the motion. The push
/// completes when the motion's open comes to rest, or as the route goes out of
/// sight before that, and the route goes when its close first reaches its end;
/// the route starts the close through [leave] once it is popped. Only the
/// status of [animation] follows the motion, its value stays 1, so nothing the
/// route builds rebuilds as the motion runs. The push's transition completes
/// at the open's rest, so a `pushReplacement` keeps the replaced route until
/// the new one is in place. The future of `Navigator.push` completes at the
/// pop, as the close starts; for a route dismissed under another, when it
/// leaves the navigator.
///
/// Every user dismissal (an outside tap, Escape, Back, a screen reader's
/// dismiss, a gesture of the content) goes through one gate: the
/// [Presentation.dismiss] policy for the trigger, then the content's
/// `PopScope`s. A `PopScope` veto tells the `PopScope`s with `didPop`
/// false, as a blocked Back does, and calls
/// [Presentation.onDismissAttempt], as a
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

  /// Whether the presentation is dismissed as the place it was shown from goes:
  /// what a control opens by itself, as its menu or its calendar, is of no use
  /// without the control. False by default, as for what an app presents.
  ///
  /// The place is the context given to [showPresentation]. It goes as its page
  /// starts to, popped or under another page that comes over it, as its tab is
  /// left, and as it leaves the tree. The motion hears it as
  /// [Presented.leaveWithPage]. A `PresentationPortal` always does this.
  @override final bool leavesWithPlace = false,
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
  bool get enabled => !_route.isDismissing && _route._gesture == null;
}

class const _ContentRoot({
  required final PresentationRouteMixin<Object?> route,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_ContentRoot> createState() => _ContentRootState();
}

class _ContentRootState() extends State<_ContentRoot> {
  ValueListenable<TickerModeData>? _ticking;

  // Heard, not depended on: nothing the content builds changes with it.
  bool get inSight => _ticking?.value.enabled ?? false;

  void _sightChanged() => widget.route._sightChanged();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.route._shown = this;
    final ticking = TickerMode.getValuesNotifier(context);
    if (identical(ticking, _ticking)) return;
    _ticking?.removeListener(_sightChanged);
    _ticking = ticking..addListener(_sightChanged);
    _sightChanged();
  }

  @override
  void reassemble() {
    super.reassemble();
    widget.route._reassembled();
  }

  @override
  void dispose() {
    _ticking?.removeListener(_sightChanged);
    // A page pushed over the route wraps it in a transition of its own, which
    // makes the content anew: the next one may be there already.
    final route = widget.route;
    if (identical(route._shown, this)) route._shown = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    // Not the barrier, which a route that is popped leaves out of every touch.
    return PresentationInert(
      session: route._session,
      absorbs: route.presentation.holdsTouchesUntilGone,
      catches: route._caught,
      child: PresentationRoot(
        session: route._session,
        allows: (trigger) => route.isActive && route._allows(trigger),
        dismiss: route.dismiss,
        pageTouched: route._pageTouched,
        edges: () =>
            route.traversalEdgeBehavior ??
            route.navigator?.widget.routeTraversalEdgeBehavior,
        covering: route._covering,
        child: widget.child,
      ),
    );
  }
}

/// Where a gesture that moves a presentation stands.
enum _GesturePhase() {
  /// A finger has the presentation.
  held,

  /// The finger let go of it: it is on its way back, and what is below shows
  /// until it is there.
  returns,

  /// The finger let go of it for good, and its dismissal is under way.
  dismisses,
}

/// A gesture that moves a presentation toward its dismissal.
final class _Gesture() {
  /// Where the gesture stands.
  _GesturePhase phase = _GesturePhase.held;

  VoidCallback? _unfollow;

  /// Hears the way back by [listener] until the gesture is over or another
  /// takes the presentation.
  void follow(Listenable way, VoidCallback listener) {
    way.addListener(listener);
    _unfollow = () => way.removeListener(listener);
  }

  void dispose() => _unfollow?.call();
}

/// Android's predictive back, which moves the presentation's [motion].
final class _BackGesture(final PredictiveBack motion) extends _Gesture {
  // The gesture's progress as a pan along x.
  final PanVelocityTracker _pan = PanVelocityTracker();

  /// The gesture stands at [progress], 0 where it started.
  void moved(double progress) {
    final t = motion.clock.now;
    _pan.addPosition(t, Offset(progress, 0));
    motion.backMoved(t, progress);
  }

  /// The gesture gives the motion back, at the speed of its last moves.
  void end({required bool commits}) => motion.backEnded(
    motion.clock.now,
    commits: commits,
    velocity: _pan.velocity.dx,
  );
}

/// Hears Android's predictive back for [_route], as long as it is presented:
/// the gesture reaches routes only through binding observers.
final class _BackObserver(final PresentationRouteMixin<Object?> _route)
    with WidgetsBindingObserver {
  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.isButtonEvent || !_route.popGestureEnabled) return false;
    _route.handleStartBackGesture(progress: 1 - backEvent.progress);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) =>
      _route.handleUpdateBackGestureProgress(progress: 1 - backEvent.progress);

  @override
  void handleCommitBackGesture() => _route.handleCommitBackGesture();

  @override
  void handleCancelBackGesture() => _route.handleCancelBackGesture();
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

  /// Where the next read finds it, and only that one: whoever asks later, as a
  /// `HeroController` does in the same call, finds it at its end.
  double? meeting;

  /// Always 1, but for the read a [meeting] is for.
  @override
  double get value {
    final value = meeting ?? 1;
    meeting = null;
    return value;
  }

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
