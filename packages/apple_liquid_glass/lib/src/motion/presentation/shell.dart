import 'dart:async';

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/presentation/dismiss.dart';
import 'package:apple_liquid_glass/src/motion/presentation/presentation.dart';
import 'package:apple_liquid_glass/src/motion/presentation/session.dart';
import 'package:apple_liquid_glass/src/motion/presentation/source_follower.dart';
import 'package:apple_liquid_glass/src/motion/widgets/pointer_line.dart'
    show scrollablesUnder;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The barrier of a presentation while its session is modal: it absorbs every
/// tap and hands it to [onTap], which goes through the dismissal gate, and
/// blocks the semantics painted before it in its semantics container, which is
/// the shell's to choose.
///
/// A finger that drags on it scrolls what it lies over where a scroll dismisses
/// the presentation ([Presentation.dismissesOnScroll]), and dismisses it as the
/// scroll begins.
///
/// With a [label], or one of the presentation's own
/// ([Presentation.barrierLabelOf]), and a policy that lets an outside tap
/// through, screen readers find it after the content as a dismiss target where
/// the platform offers one.
@internal
class const PresentationBarrier({
  /// The presentation's session.
  required final PresentationSession session,

  /// What screen readers call the barrier.
  required final String? label,

  /// Called for every tap on the barrier.
  required final VoidCallback onTap,

  /// Called as a scroll view under the barrier starts to scroll with a finger
  /// that came down on the barrier.
  required final VoidCallback onScroll,

  /// Called for each touch the scroll views under the barrier hear, which goes
  /// on after the presentation is dismissed; null hears none.
  final void Function(PointerDownEvent event)? pageTouched,
  super.key,
}) extends StatelessWidget {
  /// The barrier of [session].
  this;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: session.modal,
    builder: (context, modal, _) => _SemanticsBlock(
      blocks: modal,
      child: modal ? _barrier(context) : const SizedBox.shrink(),
    ),
  );

  Widget _barrier(BuildContext context) {
    final presentation = session.presentation;
    final label = this.label ?? presentation.barrierLabelOf?.call(context);
    final dismissible = presentation.dismiss.allows(DismissTrigger.outsideTap);
    final Widget barrier = ModalBarrier(
      barrierSemanticsDismissible: dismissible,
      semanticsLabel: label,
      // Every tap goes through the gate, so a refused one is reported as
      // a veto, as UIKit reports a tap on the dimming of a sheet that may
      // not leave.
      onDismiss: onTap,
    );
    final scrolls =
        presentation.dismissesOnScroll &&
            presentation.dismiss.allows(DismissTrigger.scroll)
        ? _ScrollsBelow(
            scrolled: onScroll,
            pageTouched: pageTouched,
            child: barrier,
          )
        : barrier;
    if (!dismissible || label == null) return scrolls;
    return Semantics(sortKey: const OrdinalSortKey(1), child: scrolls);
  }
}

/// Gives each touch on [child] to the scroll views it lies over too. In the
/// gesture arena a tap is then [child]'s and a drag along one of them its.
class const _ScrollsBelow({
  required final VoidCallback scrolled,
  required final void Function(PointerDownEvent event)? pageTouched,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderScrollsBelow(scrolled, pageTouched);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderScrollsBelow renderObject,
  ) {
    renderObject
      ..scrolled = scrolled
      ..pageTouched = pageTouched;
  }
}

class _RenderScrollsBelow(
  var VoidCallback scrolled,
  var void Function(PointerDownEvent event)? pageTouched,
) extends RenderProxyBox {
  bool _looksBelow = false;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      !_looksBelow && super.hitTest(result, position: position);

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    if (event is! PointerDownEvent) return;
    final down = (event.original ?? event) as PointerDownEvent;
    final under = HitTestResult();
    _looksBelow = true;
    WidgetsBinding.instance.hitTestInView(under, down.position, down.viewId);
    _looksBelow = false;
    final scrolls = {
      for (final scrollable in scrollablesUnder(
        WidgetsBinding.instance.rootElement!,
        under.path.map((hit) => hit.target),
      ))
        scrollable.notificationContext!.findRenderObject():
            scrollable.position.isScrollingNotifier,
    };
    if (scrolls.isEmpty) return;
    for (final hit in under.path) {
      // The box of a gesture detector is its semantics, around what listens.
      if (hit.target case final RenderPointerListener listener
          when scrolls.containsKey(listener) ||
              scrolls.containsKey(listener.parent)) {
        listener.handleEvent(down.transformed(hit.transform), hit);
      }
    }
    pageTouched?.call(down);
    _hear(down.pointer, scrolls.values);
  }

  // Tells of the first of [scrolls] that begins while [pointer] is down.
  void _hear(int pointer, Iterable<ValueListenable<bool>> scrolls) {
    void changed() {
      if (scrolls.any((scroll) => scroll.value)) scrolled();
    }

    for (final scroll in scrolls) {
      scroll.addListener(changed);
    }
    final router = GestureBinding.instance.pointerRouter;
    late final PointerRoute ends;
    ends = (event) {
      if (event is! PointerUpEvent && event is! PointerCancelEvent) return;
      router.removeRoute(pointer, ends);
      for (final scroll in scrolls) {
        scroll.removeListener(changed);
      }
    };
    router.addRoute(pointer, ends);
  }
}

// Holds the barrier, which goes in its place while the presentation stays.
//
// Works around a cache of Flutter's (3.50.4 and master): each render object
// remembers that something in it blocks what was painted before. Where a
// barrier over this one hides it from the semantics tree since the frame they
// both came in, Flutter clears that memory up to the first object above only,
// and the page stays lost to screen readers once both barriers are gone.
class const _SemanticsBlock({
  required final bool blocks,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSemanticsBlock(blocks);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSemanticsBlock renderObject,
  ) => renderObject.blocks = blocks;
}

class _RenderSemanticsBlock(var bool _blocks) extends RenderProxyBox {
  bool get blocks => _blocks;
  set blocks(bool value) {
    if (value == _blocks) return;
    _blocks = value;
    for (RenderObject? o = this; o != null; o = o.parent) {
      o.markNeedsSemanticsUpdate();
    }
  }
}

/// The root every shell puts around a presentation's content: it names it
/// to screen readers as a route of its own, offers their dismiss and maps
/// Escape (`DismissIntent`) to [dismiss] where [allows] lets the trigger
/// through, dismisses for a tap outside the content while the
/// presentation is not modal, if it asks, and moves the focus in when the
/// shell's scope gets it.
@internal
class const PresentationRoot({
  /// The presentation's session.
  required final PresentationSession session,

  /// Whether the shell lets a trigger through.
  required final bool Function(DismissTrigger trigger) allows,

  /// Dismisses through the shell's gate.
  required final void Function(DismissTrigger trigger) dismiss,

  /// How focus traversal behaves at the edges of the shell's scope now,
  /// applied again whenever the session's modality changes; null leaves
  /// the scope as it is.
  required final TraversalEdgeBehavior? Function() edges,

  /// The content.
  required final Widget child,

  /// The navigator whose top route lies over the presentation and leaves
  /// nothing below to the user, or null.
  final NavigatorState? Function()? covering,

  /// The tap region group of the content and what counts as inside it.
  final Object? tapRegion,

  /// Called for each touch that lands on the page while the presentation is
  /// not modal, before a dismissal by it; null hears none.
  final void Function(PointerDownEvent event)? pageTouched,
  super.key,
}) extends StatelessWidget {
  /// The root around [child].
  this;

  @override
  Widget build(BuildContext context) {
    final presentation = session.presentation;
    final label =
        presentation.semanticLabel ??
        presentation.semanticLabelOf?.call(context);
    final root = Semantics(
      scopesRoute: true,
      namesRoute: label != null,
      explicitChildNodes: true,
      label: label,
      // The order of all it holds, where an app's Directionality is not its
      // locale's.
      textDirection: Directionality.maybeOf(context),
      role: presentation.semanticsRole,
      onDismiss: allows(DismissTrigger.accessibility)
          ? () => dismiss(DismissTrigger.accessibility)
          : null,
      child: Actions(
        actions: <Type, Action<Intent>>{DismissIntent: _DismissAction(this)},
        child: _Edges(
          modal: session.modal,
          edges: edges,
          child: _FocusIn(
            session: session,
            focusNode: presentation.focusNode,
            initialFocus: presentation.initialFocus,
            covering: covering,
            child: child,
          ),
        ),
      ),
    );
    return presentation.takesFocus
        ? _told(root)
        : TextFieldTapRegion(child: _told(root));
  }

  // Hears a tap outside where the presentation asks for one, and where the
  // page beside it is live the touches there and the clicks that move the keys.
  Widget _told(Widget root) {
    final presentation = session.presentation;
    final dismisses = presentation.dismissesOnOutsideTap;
    final live = presentation.changesModality || !session.modal.value;
    final shares = presentation.takesFocus && live;
    final pageTouched = live ? this.pageTouched : null;
    if (!dismisses && !shares && pageTouched == null) return root;
    return Builder(
      builder: (context) => TapRegion(
        groupId: tapRegion,
        onTapInside: shares ? (event) => _clickedInside(context, event) : null,
        onTapOutside: (event) {
          if (session.modal.value) return;
          pageTouched?.call(event);
          if (dismisses) return dismiss(DismissTrigger.outsideTap);
          if (shares) _clickedOutside(context, event);
        },
        child: root,
      ),
    );
  }

  // The keys go where the mouse clicks, as among the windows of a desktop: the
  // place clicked gets back what had them there. A finger moves no focus, as on
  // iOS, where a field in a sheet goes on taking what is typed.
  static bool _movesKeys(PointerDownEvent event) =>
      event.kind == PointerDeviceKind.mouse;

  void _clickedInside(BuildContext context, PointerDownEvent event) {
    if (session.modal.value || session.isDismissing) return;
    if (!_movesKeys(event)) return;
    final scope = FocusScope.of(context, createDependency: false);
    if (!scope.hasFocus) scope.requestFocus();
  }

  // To the page under the click: what else lies over the page, such as a toast,
  // is no page beside this one.
  void _clickedOutside(BuildContext context, PointerDownEvent event) {
    if (!_movesKeys(event)) return;
    final scope = FocusScope.of(context, createDependency: false);
    final around = scope.enclosingScope;
    if (!scope.hasFocus || around == null) return;
    final hits = HitTestResult();
    WidgetsBinding.instance.hitTestInView(hits, event.position, event.viewId);
    final under = {for (final entry in hits.path) entry.target};
    for (final page in around.descendants) {
      if (page is! FocusScopeNode || identical(page, scope)) continue;
      if (!identical(page.enclosingScope, around)) continue;
      if (!page.canRequestFocus) continue;
      if (under.contains(page.context?.findRenderObject())) {
        return page.requestFocus();
      }
    }
  }
}

class _DismissAction(final PresentationRoot root) extends DismissAction {
  // A disabled action still ends the search, so Escape on a presentation
  // that may not leave by it never reaches one below.
  @override
  bool isEnabled(DismissIntent intent) =>
      !root.session.isDismissing && root.allows(DismissTrigger.escape);

  // One press of the key closes one thing: held, it would go on through all
  // that lies below, a sheet and then the pages under it.
  @override
  void invoke(DismissIntent intent) {
    if (!KeyboardUse.keyRepeats) root.dismiss(DismissTrigger.escape);
  }
}

/// Applies [edges] to the shell's scope at once whenever [modal] changes:
/// the scope reads its edge behaviour only when it builds.
class const _Edges({
  required final ValueListenable<bool> modal,
  required final TraversalEdgeBehavior? Function() edges,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_Edges> createState() => _EdgesState();
}

class _EdgesState() extends State<_Edges> {
  FocusScopeNode? _scope;

  @override
  void initState() {
    super.initState();
    widget.modal.addListener(_apply);
  }

  @override
  void didUpdateWidget(_Edges oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.modal, widget.modal)) return;
    oldWidget.modal.removeListener(_apply);
    widget.modal.addListener(_apply);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope = Focus.maybeOf(
      context,
      scopeOk: true,
      createDependency: false,
    )?.nearestScope;
    _apply();
  }

  void _apply() {
    final scope = _scope;
    final edges = widget.edges();
    if (scope != null && edges != null) scope.traversalEdgeBehavior = edges;
  }

  @override
  void dispose() {
    widget.modal.removeListener(_apply);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Moves the focus into the content whenever the shell's scope holds it
/// itself: to the presentation's node, so the focus falls back to it when a
/// focused node inside goes. On the way in it goes on to the named node, or to
/// the first focusable one while the keyboard is in use. What the content
/// focuses itself wins.
///
/// The way in is where the presentation gets the focus first, where one
/// brought back while it left gets it again, and where the focus comes from
/// the page around it, as Tab brings it: on the presentation's node, which
/// shows nothing, that press would be lost. What closes over it only gives the
/// focus back: it stays on the presentation's node if it was there.
///
/// A presentation that comes in under one that covers it leaves the focus
/// there, and gets it once that one has gone: to a route it pushes and to an
/// `autofocus` in it Flutter gives the focus wherever they are.
class const _FocusIn({
  required final PresentationSession session,
  required final FocusNode? focusNode,
  required final FocusNode? initialFocus,
  required final NavigatorState? Function()? covering,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_FocusIn> createState() => _FocusInState();
}

class _FocusInState() extends State<_FocusIn> {
  FocusNode? _made;
  FocusScopeNode? _scope;
  bool _entered = false;

  // What had the focus before the change this hears of: the manager tells of
  // it after the nodes.
  FocusNode? _before;

  // The frame that built the content: until the next one, what focuses itself
  // there does so as it comes, and nobody asked for it since.
  final _built = WidgetsBinding.instance.currentSystemFrameTimeStamp;

  bool get _comes =>
      WidgetsBinding.instance.currentSystemFrameTimeStamp == _built;

  FocusNode get _node =>
      widget.focusNode ??
      (_made ??= FocusNode(debugLabel: 'Presentation', skipTraversal: true));

  // [KeyboardUse] keeps count while somebody listens, and a presentation asks
  // it as the keys come: here, and at Escape ([_DismissAction]).
  static void _follow() {}

  @override
  void initState() {
    super.initState();
    KeyboardUse.changes.addListener(_follow);
    FocusManager.instance.addListener(_remember);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = Focus.maybeOf(
      context,
      scopeOk: true,
      createDependency: false,
    )?.nearestScope;
    if (identical(scope, _scope)) return;
    _scope?.removeListener(_caught);
    _scope = scope;
    _entered = scope?.hasFocus ?? false;
    scope?.addListener(_caught);
  }

  void _remember() => _before = FocusManager.instance.primaryFocus;

  // Whether the focus comes from a page around this one, as Tab brings it from
  // a bar beside a tab. What closes over this one gives it back from a scope
  // of its own, and a window that is used again from the root of all.
  bool _comesFromAround(FocusScopeNode scope) {
    final from = _before?.nearestScope;
    final navigator = Navigator.maybeOf(context, rootNavigator: true);
    return from != null &&
        navigator != null &&
        scope.ancestors.contains(from) &&
        from.ancestors.contains(navigator.focusNode);
  }

  // The scope gets the focus after the frame that built the content, so
  // the content's nodes are in the focus tree by then. A node inside that
  // lets go of the focus leaves it on the presentation: only the way in
  // moves it to the named or the first node.
  void _caught() {
    final scope = _scope;
    if (scope == null) return;
    if (!scope.hasFocus) {
      if (widget.session.isDismissing) _entered = false;
      return;
    }
    final enters = !_entered || _comesFromAround(scope);
    if (enters && _comes) {
      if (widget.covering?.call() case final covering?) {
        // The scope tells of its focus as the focus manager goes through what
        // changed, which a change of a node would add to.
        return scheduleMicrotask(() {
          if (covering.mounted) focusTop(covering);
        });
      }
    }
    _entered = true;
    final node = _node;
    if (!scope.hasPrimaryFocus && !(enters && node.hasPrimaryFocus)) return;
    assert(
      node.context != null,
      "A presentation's focusNode is attached inside its content.",
    );
    node.requestFocus();
    if (!enters) return;
    final named = widget.initialFocus;
    if (named != null && named.context != null && named.canRequestFocus) {
      named.requestFocus();
      return;
    }
    if (!KeyboardUse.inUse) return;
    if (_laidOut) return _focusFirst(scope);
    // After the frame: which node is the first is told by where they stand,
    // and a page that was built under an opaque one stands nowhere before the
    // frame that shows it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _laidOut && _node.hasPrimaryFocus) _focusFirst(scope);
    });
  }

  bool get _laidOut => switch (context.findRenderObject()) {
    RenderBox(:final hasSize) => hasSize,
    _ => false,
  };

  void _focusFirst(FocusScopeNode scope) {
    final policy =
        FocusTraversalGroup.maybeOf(context) ?? ReadingOrderTraversalPolicy();
    final first = policy.findFirstFocus(scope, ignoreCurrentFocus: true);
    if (first == null || identical(first, scope)) return;
    // A text field answers the focus: it raises the keyboard, and one that
    // searches opens its search. It takes the focus where it is named, or by
    // Tab.
    if (first.context?.findAncestorWidgetOfExactType<EditableText>() != null) {
      return;
    }
    first.requestFocus();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_remember);
    KeyboardUse.changes.removeListener(_follow);
    _scope?.removeListener(_caught);
    _made?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.focusNode != null
      ? widget.child
      : Focus(focusNode: _node, includeSemantics: false, child: widget.child);
}

/// Makes [child] inert from the moment its presentation is dismissed:
/// it takes no new touch (the session is asked at each touch, as a close
/// can start in any phase of a frame, and a finger already down stays with
/// what it touched), holds no focus and leaves the semantics tree once the
/// session's `dismissing` turns true.
@internal
class const PresentationInert({
  /// The presentation's session.
  required final PresentationSession session,

  /// The content.
  required final Widget child,

  /// Whether a touch then stops here while the presentation is modal, instead
  /// of going on to what lies below.
  final bool absorbs = false,

  /// A box in [child] that takes each touch itself while this answers it,
  /// whatever between it and here would keep the touch from it.
  final ValueGetter<RenderBox?>? catches,
  super.key,
}) extends StatelessWidget {
  /// Makes [child] inert while [session] is dismissed.
  this;

  @override
  Widget build(BuildContext context) => _DismissingGate(
    session: session,
    absorbs: absorbs,
    catches: catches,
    child: ValueListenableBuilder<bool>(
      valueListenable: session.dismissing,
      builder: (context, dismissing, child) => ExcludeFocus(
        excluding: dismissing,
        child: ExcludeSemantics(excluding: dismissing, child: child),
      ),
      child: child,
    ),
  );
}

class const _DismissingGate({
  required final PresentationSession session,
  required final bool absorbs,
  required final ValueGetter<RenderBox?>? catches,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderDismissingGate(session, catches, absorbs: absorbs);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderDismissingGate renderObject,
  ) {
    renderObject
      ..session = session
      ..absorbs = absorbs
      ..catches = catches;
  }
}

class _RenderDismissingGate(
  var PresentationSession session,
  var ValueGetter<RenderBox?>? catches, {
  required var bool absorbs,
}) extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (session.isDismissing) {
      return absorbs && session.modal.value && size.contains(position);
    }
    final caught = catches?.call();
    if (caught == null || !caught.hasSize) {
      return super.hitTest(result, position: position);
    }
    return result.addWithPaintTransform(
      transform: caught.getTransformTo(this),
      position: position,
      hitTest: (result, at) => caught.hitTest(result, position: at),
    );
  }
}

/// Runs the motion a session committed inside its shell: holds it on the
/// clock, tells the shell when it opened and left, tells the session when
/// the presentation's modality moved, draws the dim and follows the source.
@internal
class const PresentedContent({
  /// The presentation's session; its motion is committed.
  required final PresentationSession session,

  /// The content's hold on its shell.
  required final PresentationHandle handle,

  /// Called when the motion's leave reaches its end, or at once where a page
  /// covers the content and the motion stands still.
  required final VoidCallback onLeave,

  /// Called when the motion's open comes to rest.
  final VoidCallback? onOpen,

  /// Puts the content over its dim, which may be null.
  final Widget Function(Widget content, Widget? dim) stage = _overDim,
  super.key,
}) extends StatefulWidget {
  /// Shows the motion of [session], with [handle] for the content.
  this;

  static Widget _overDim(Widget content, Widget? dim) => dim == null
      ? content
      : Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(child: dim),
            content,
          ],
        );

  @override
  State<PresentedContent> createState() => _PresentedContentState();
}

class _PresentedContentState() extends State<PresentedContent> {
  late Presented _motion;
  late MotionSelection<PresenceStatus> _presence;
  late MotionSelection<double>? _dim;

  // Whether the content follows its motion: under a page that covers it the
  // motion stands still.
  bool _follows = true;

  // The content as built last, which a page that covers or uncovers it
  // leaves alone.
  Widget? _built;

  @override
  void initState() {
    super.initState();
    _bind();
    widget.session.dismissing.addListener(_endUnseen);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follows = followsMotion(context);
    _endUnseen();
  }

  // A portal that ends and presents again before the content builds keeps
  // this state for the new motion; after the end the content keeps showing
  // the motion it had.
  @override
  void didUpdateWidget(PresentedContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    _built = null;
    final motion = widget.session.motion;
    if (motion == null || identical(motion, _motion)) return;
    _unbind();
    _bind();
  }

  @override
  void dispose() {
    widget.session.dismissing.removeListener(_endUnseen);
    _unbind();
    super.dispose();
  }

  // A leave that stands still would play once the page over it has gone,
  // so it ends there: after the dismissal that calls this, and before the
  // next build.
  void _endUnseen() {
    bool unseen() => mounted && !_follows && widget.session.isDismissing;
    if (!unseen()) return;
    _motion.clock.schedulePublish(() {
      if (unseen()) widget.onLeave();
    });
  }

  void _bind() {
    final session = widget.session;
    final motion = _motion = session.motion!;
    _presence = motion.select((m) => m.presence);
    _presence.addListener(_heard);
    _dim = session.presentation.dimOf(motion);
    // What a motion already there tells may rebuild the pages below, which
    // are building now: a route popped before its first build is.
    tellApp(() {
      if (!mounted || !identical(motion, _motion)) return;
      // A motion may wait, hidden, before it opens.
      if (_presence.value != PresenceStatus.hidden || session.isDismissing) {
        _heard();
      }
    });
  }

  void _unbind() => _presence.removeListener(_heard);

  void _heard() {
    final session = widget.session;
    // A portal that ended and presented again shows another motion by the
    // time this one is heard: its end is not that one's.
    if (!identical(session.motion, _motion)) return;
    final presence = _presence.value;
    switch (presence) {
      case PresenceStatus.shown when !session.isDismissing:
        widget.onOpen?.call();
      // A finger may still catch it.
      case PresenceStatus.leaving
          when !session.isDismissing && session.presentation.catchable:
        break;
      // A motion that leaves on its own, as a menu does once a row is
      // chosen, takes the shell with it.
      case PresenceStatus.leaving || PresenceStatus.hidden
          when !session.isDismissing:
        widget.handle.dismiss(DismissTrigger.programmatic);
      case PresenceStatus.shown ||
          PresenceStatus.hidden ||
          PresenceStatus.opening ||
          PresenceStatus.leaving:
    }
    if (presence == PresenceStatus.hidden && session.isDismissing) {
      widget.onLeave();
    }
  }

  @override
  Widget build(BuildContext context) => _built ??= _content();

  Widget _content() {
    final presentation = widget.session.presentation;
    final motion = _motion;
    Widget content = Builder(
      builder: (context) => presentation.build(context, motion),
    );
    final source = presentation.source;
    if (source != null && motion is Sourced) {
      content = SourceFollower(
        source: source,
        motion: motion as Sourced,
        child: content,
      );
    }
    final dim = _dim;
    content = widget.stage(
      content,
      dim == null
          ? null
          : MotionTransition(
              opacity: dim,
              child: switch (presentation.dimBuilder) {
                final builder? => Builder(builder: builder),
                null => ColoredBox(color: presentation.dimColor),
              },
            ),
    );
    return PresentationHandleScope(
      handle: widget.handle,
      child: MotionScope(motion: motion, child: content),
    );
  }
}

/// The route on top of [navigator], one that is popped left out.
@internal
Route<Object?>? topRouteOf(NavigatorState navigator) {
  Route<Object?>? top;
  navigator.popUntil((route) {
    top = route;
    return true;
  });
  return top;
}

/// Gives the focus to the route on top of [navigator], and in it to what had
/// it there.
///
/// While a user gesture runs, the navigator makes every route's scope
/// unfocusable and skips the focus a route takes when it becomes current;
/// the scope turns focusable again only when the route rebuilds. This does
/// now what the route would have done without the gesture.
void focusTop(NavigatorState navigator) {
  if (focusableTop(navigator) case (route: _, :final scope)?) {
    scope.canRequestFocus = true;
    navigator.focusNode.enclosingScope?.setFirstFocus(scope);
  }
}

/// The route on top of [navigator] and its scope, or null where that one has
/// yet to build or takes no focus.
({ModalRoute<Object?> route, FocusScopeNode scope})? focusableTop(
  NavigatorState navigator,
) => switch (topRouteOf(navigator)) {
  final ModalRoute<Object?> route &&
      ModalRoute(
        :final subtreeContext?,
        requestFocus: true,
      ) =>
    (
      route: route,
      scope: FocusScope.of(subtreeContext, createDependency: false),
    ),
  _ => null,
};
