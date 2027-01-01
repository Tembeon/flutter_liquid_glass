import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart'
    show MotionTransition, followsMotion;
import 'package:apple_liquid_glass/src/motion/animation/motion.dart'
    show MotionInternal;
import 'package:apple_liquid_glass/src/motion/presentation/dismiss.dart';
import 'package:apple_liquid_glass/src/motion/presentation/level.dart';
import 'package:apple_liquid_glass/src/motion/presentation/page_watch.dart';
import 'package:apple_liquid_glass/src/motion/presentation/portal_remains.dart';
import 'package:apple_liquid_glass/src/motion/presentation/portal_stand_in.dart';
import 'package:apple_liquid_glass/src/motion/presentation/presentation.dart';
import 'package:apple_liquid_glass/src/motion/presentation/session.dart';
import 'package:apple_liquid_glass/src/motion/presentation/shell.dart';
import 'package:apple_liquid_glass/src/motion/presentation/under_routes.dart';
import 'package:apple_liquid_glass/src/motion/widgets/resolve.dart'
    show runAfterLayout;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Presents and dismisses the presentation of a [PresentationPortal].
///
/// See also:
///
///  * [PresentationPortal], the widget it drives.
///  * [PresentationHandle], the content's hold on the shell.
final class PresentationPortalController() {
  /// Creates a controller for one portal.
  this;

  _PresentationPortalState? _portal;

  /// Whether the presentation shows, leaving included.
  bool get isPresented => _portal?._session.motion != null;

  /// Presents at the clock's time: inside an input, the input's stamp.
  ///
  /// A presentation on its way out comes back: its motion opens again from
  /// where it is.
  void present() => _portal?._present();

  /// Dismisses for [trigger] with [result], through the policy unless it is
  /// programmatic, as [PresentationHandle.dismiss] does.
  void dismiss(DismissTrigger trigger, [Object? result]) =>
      _portal?.dismiss(trigger, result);

  /// Lets Back through to the page below while the presentation still shows,
  /// as it is once it leaves: for a choice that is about to end it, whose
  /// action may ask the page to pop.
  void releaseBack() => _portal?._canPop.value = true;

  /// Watches the page of the portal from now on: what this returns tells
  /// whether the page has started to go since, popped or under another page
  /// that came over it, or is not shown, as in a tab that is left.
  ///
  /// For what is about to present, as a menu between the tap on its button and
  /// its opening, which does not on a page that goes. What presents is
  /// dismissed with its page ([Presented.leaveWithPage]).
  ValueGetter<bool> watchPage() {
    final portal = _portal;
    final watch = portal?._watchPage();
    return () =>
        (watch?.leaves ?? false) ||
        portal != null && portal._active && !portal._placeShown;
  }

  /// Whether a dismissal by [trigger] would go through now; false while
  /// nothing is presented.
  bool canDismiss(DismissTrigger trigger) =>
      _portal?.canDismiss(trigger) ?? false;

  /// Whether the presentation was dismissed and still leaves.
  bool get isDismissing => isPresented && _portal!.isDismissing;

  /// The overlay the presentation shows on, as [PresentationContext] says for
  /// a portal: what measures a source and maps a touch for it, as
  /// `NavigatorState.overlay` does for a route.
  ///
  /// It answers while the portal is mounted, presented or not, and throws
  /// otherwise.
  OverlayState get overlay {
    final portal = _portal;
    if (portal == null) {
      throw FlutterError(
        'PresentationPortalController.overlay was read with no portal '
        'mounted: give the controller to a PresentationPortal in the tree '
        'first.',
      );
    }
    return Overlay.of(
      portal.context,
      rootOverlay:
          presentationOverlayLocationOf(portal.context) ==
          OverlayChildLocation.rootOverlay,
    );
  }
}

// How what a portal shows fades out over a page that comes: its opacity is the
// square of this spring.
//
// Measured on the iOS 27.3 simulator: what a context menu lifted and its card,
// over a page that an item pushes or zooms in, by frames of 60 a second. It is
// the spring the menu's dim goes on.
const _overPage = Spring.response(0.35, dampingRatio: 0.85);

/// The overlay shell: the [presentation] shows over [child] on the overlay
/// [PresentationContext] names for a portal, with the dismissal policy, dim,
/// barrier, focus, Escape, Back and the screen reader's dismiss of a route,
/// but nothing is pushed, so the touch that presented it is never
/// cancelled: a hold that opens a context menu keeps its finger on the rows.
///
/// The content's `PopScope`s are not asked. As on a route, new touches reach
/// what is below as soon as the presentation leaves, while its close plays on.
/// It leaves with its page: as that starts to go, popped or under another page
/// that comes over it, the presentation is dismissed, whatever
/// [Presentation.dismiss] lets through ([Presented.leaveWithPage]). Where that
/// page comes in a navigator below the overlay it shows on, as in a tab, what
/// shows stays above the page and the bars and fades out there as it closes, in
/// about 0.13 s, and its dim goes by itself over all of it. A sheet, an alert,
/// a [PageRoute.fullscreenDialog] or any other route there that is presented
/// over the page comes over all that shows, its dim included, once the
/// presentation leaves.
///
/// It ends at once with its place: where a page covers the portal, or its tab
/// is left, nothing of it is drawn from that frame on and
/// [Presentation.onDismissed] is called with no close played. Where the portal
/// itself goes from the tree, as with a list row whose menu deletes it, there
/// is no place left to close to: [Presentation.onDismissed] is called too, and
/// what showed fades out where it stood.
///
/// While it is modal, screen readers find the presentation and its labelled
/// barrier alone, as they do a route's; one that is not they find right after
/// [child].
///
/// The focus moves in at the open (see [Presentation.initialFocus]), Tab
/// stays inside while the presentation is modal, and the focus goes back
/// to what had it as soon as the presentation starts to leave, or to what
/// had it before that when it is gone.
///
/// See also:
///
///  * `PresentationRoute`, the shell that pushes a route.
///  * [Presentation], what it shows.
///  * [OverlayPortal], the Flutter widget that shows an overlay child.
class const PresentationPortal({
  /// Presents and dismisses.
  required final PresentationPortalController controller,

  /// What is presented.
  required final Presentation<Object?, Presented> presentation,

  /// What the portal sits on: the source of the presentation.
  required final Widget child,
  super.key,
}) extends StatefulWidget {
  /// Shows [presentation] over [child] when [controller] presents it.
  this;

  @override
  State<PresentationPortal> createState() => _PresentationPortalState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty('controller', controller))
      ..add(DiagnosticsProperty('presentation', presentation));
  }
}

class _PresentationPortalState()
    extends State<PresentationPortal>
    implements PresentationHandle, PopEntry<Object?> {
  OverlayPortalController _overlay = OverlayPortalController();
  final ValueNotifier<bool> _canPop = ValueNotifier<bool>(true);
  final _PortalScope _scope = _PortalScope(
    debugLabel: 'PresentationPortal',
  );
  late final PresentationSession _session;
  ModalRoute<Object?>? _route;

  // The page it shows from, while it does.
  PageWatch? _page;
  late final PlaceFollower _place = PlaceFollower(
    shows: () => _shows,
    goes: () => _page?.leaves ?? false,
    leaves: () {
      if (!_session.isDismissing) _leave(null, withPage: true);
    },
  );
  late final PlaceFollower _cover = PlaceFollower(
    shows: () => _shows,
    goes: () => switch ((_page, _shownOn?.box)) {
      (final page?, final overlay?) => page.comesUnder(
        overlay,
        place: context.findRenderObject(),
      ),
      _ => false,
    },
    leaves: () => _left.retarget(_left.clock.now, 0, spring: _overPage),
  );

  // How much of what shows is left over a page that comes, before it is
  // squared.
  late MotionValue<double> _left;
  late ValueListenable<double> _opacity;

  // Whether nothing is left of it: it is not read then, as its content alone,
  // faded out, would be, which leaves a menu with no rows.
  late ValueListenable<bool> _unseen;
  FocusNode? _restore;

  // The overlay the presentation shows on and what it shows there, which
  // outlives the portal by a fade.
  ({OverlayState overlay, RenderObject? box})? _shownOn;
  final _shown = GlobalKey(debugLabel: 'PresentationPortal.shown');

  // The entry of that overlay it shows in, on top of what the entry holds.
  Element? _entry;

  // Where screen readers find what shows, while they do not find the page.
  final _carrier = ValueNotifier<Object?>(null);
  OverlayEntry? _standIn;
  bool _active = true;

  // Whether it has presented yet: a page has many portals, one in each row with
  // a menu, and few are ever opened, so what carries the presentation is built
  // at the first opening.
  bool _isCarried = false;

  // Whether this frame looks after its layout for a portal that is gone: one
  // moved on the way out leaves its place twice.
  bool _looksAfterLayout = false;

  // What had asked for the focus in the frame the portal leaves its place: the
  // nodes in it that have the focus come before it again as they leave.
  FocusNode? _asked;

  @override
  void initState() {
    super.initState();
    _session = PresentationSession(
      presentation: () => widget.presentation,
      dismiss: dismiss,
    );
    widget.controller._portal = this;
  }

  @override
  void didUpdateWidget(PresentationPortal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      if (identical(oldWidget.controller._portal, this)) {
        oldWidget.controller._portal = null;
      }
      widget.controller._portal = this;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _session.followScrollable(Scrollable.maybeOf(context)?.position);
    final route = ModalRoute.of(context);
    if (identical(route, _route)) return;
    _route?.unregisterPopEntry(this);
    _route = route;
    route?.registerPopEntry(this);
    // A bar goes from page to page, and leaves the one that goes with what it
    // shows.
    if (_page case final page? when !page.leaves) _page = _watchPage();
    _standOnTop();
  }

  // A bar comes to the next page with a menu that still opens or closes, and
  // the page may have shown the bar later than the menu: what was shown last in
  // an entry lies on top there. A controller that has no portal yet says so in
  // a build too.
  void _standOnTop() {
    final entry = _overlay.isShowing ? _entryHere() : null;
    if (entry == null || identical(entry, _entry)) return;
    _entry = entry;
    _overlay = OverlayPortalController()..show();
  }

  // The entry the overlay child goes to, which stands on the overlay itself.
  Element? _entryHere() {
    final overlay = widget.controller.overlay.context.findRenderObject();
    Element? entry;
    context.visitAncestorElements((element) {
      if (identical(element.renderObject, overlay)) return false;
      entry = element;
      return true;
    });
    return entry;
  }

  PageWatch? _watchPage() => switch (_route) {
    final route? => PageWatch(route),
    null => null,
  };

  @override
  void activate() {
    super.activate();
    _active = true;
  }

  @override
  void deactivate() {
    _active = false;
    _asked = _focusedNext;
    final motion = _session.motion;
    if ((motion, _shownOn)
        case (
          final motion?,
          (:final overlay, box: RenderObject(owner: final view?) && final box),
        )
        when !_looksAfterLayout && _placeShown) {
      // After the layout: a key may yet put the portal elsewhere in this
      // frame, and an overlay takes no entry in a build.
      _looksAfterLayout = true;
      runAfterLayout(view, () {
        _looksAfterLayout = false;
        if (_active || !box.attached) return;
        _letFocusGo();
        final stays = showPortalRemains(
          overlay: overlay,
          key: _shown,
          clock: motion.clock,
        );
        if (stays) motion.stop();
      });
    }
    super.deactivate();
  }

  @override
  void dispose() {
    if (identical(widget.controller._portal, this)) {
      widget.controller._portal = null;
    }
    _route?.unregisterPopEntry(this);
    if (_session.end()) widget.presentation.dismissed(_session.result);
    _standDown();
    _carrier.dispose();
    _session.dispose();
    _canPop.dispose();
    _scope.dispose();
    super.dispose();
  }

  void _present() {
    if (_session.motion != null) {
      if (!_session.isDismissing) return;
      _canPop.value = false;
      _session.reopen();
      _left.retarget(_left.clock.now, 1, spring: _overPage);
      _followPage();
    } else {
      _session.commit(PresentationEnvironment.of(context));
      final left = _left = MotionValue(1, clock: _session.motion!.clock);
      _opacity = MotionSelection(
        () => math.pow(left.value.clamp(0, 1), 2).toDouble(),
        clock: left.clock,
      );
      _unseen = MotionSelection(
        () => _opacity.value < 0.01,
        clock: left.clock,
      );
      _restore = FocusManager.instance.primaryFocus;
      _canPop.value = false;
      final overlay = widget.controller.overlay;
      _shownOn = (overlay: overlay, box: overlay.context.findRenderObject());
      if (!_isCarried) setState(() => _isCarried = true);
      _overlay.show();
      _entry = _entryHere();
      overlay.insert(
        _standIn = OverlayEntry(
          builder: (_) => _blocking(
            (blocks, _) => PortalStandIn(portal: _carrier, stands: blocks),
          ),
        ),
      );
      _followPage();
    }
    // Presented from a page that is covered, or a tab that is not shown.
    if (!followsMotion(context)) return _placeLeft();
    if (!widget.presentation.takesFocus) return;
    final motion = _session.motion;
    // After the frame: the scope's node joins the focus tree only in the
    // build that shows the overlay, and a content brought back stays out of
    // focus until the build that ends its leave; a scope node asked before
    // that drops the request, and the clock's publish phase may come first.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Once the frame is over: a page presented over the portal's in it, or a
      // field there, asked for the focus before, and gets it back.
      scheduleMicrotask(() {
        if (!mounted || !identical(_session.motion, motion)) return;
        if (_session.isDismissing) return;
        FocusManager.instance.applyFocusChangesIfNeeded();
        if (!_scope.hasFocus) _restore = FocusManager.instance.primaryFocus;
        _scope.requestFocus();
      });
    });
  }

  // What a presentation that holds the page stands under in the
  // focus tree: the page's own scope, or that of the portal it opened from. A
  // key goes up from there, past what lies between the opener and the page: a
  // list that answers the arrows and Escape itself hears none that the menu on
  // its row is for, and one that keeps the focus out of its rows
  // (`ExcludeFocus`) keeps no menu from it. Null for the opener's own place.
  FocusNode? get _above {
    if (widget.presentation.changesModality) return null;
    final opener = Focus.maybeOf(
      context,
      scopeOk: true,
      createDependency: false,
    );
    final page = switch (_route?.subtreeContext) {
      final page? => FocusScope.of(page, createDependency: false),
      null => null,
    };
    for (final node in [?opener, ...?opener?.ancestors]) {
      if (node is _PortalScope || identical(node, page)) return node;
    }
    return null;
  }

  bool get _shows => mounted && _session.motion != null;

  // Follows the page it shows from now.
  void _followPage() {
    _page = _watchPage();
    _place.follow();
    _cover.follow();
  }

  // Whether the page of the portal, or its tab, is the one shown.
  bool get _placeShown => TickerMode.getValuesNotifier(context).value.enabled;

  // A page is over the portal's, or its tab is left. The motion takes its
  // ticks from there, so it would stand on the overlay, taking every touch,
  // with no way to close: it goes with its place, at once.
  void _placeLeft() {
    if (_shownOn?.box?.owner case final view?) {
      // Nothing of it is drawn from this frame on, so its source is. After the
      // layout: a bar around the source may not build while the tree does.
      runAfterLayout(view, () {
        if (!_active || !_placeShown) _session.releaseSource();
      });
    }
    // After the frame: a page that comes to the front in it takes its ticks
    // again, and the presentation stays.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _session.motion == null || _placeShown) {
        return;
      }
      if (!_session.isDismissing) {
        _canPop.value = true;
        _session.leave(_session.resultOf(null));
      }
      _didLeave();
    });
  }

  @override
  void dismiss(DismissTrigger trigger, [Object? result]) {
    if (_session.motion == null || _session.isDismissing) return;
    if (_session.admits(trigger)) _leave(result);
  }

  void _leave(Object? result, {bool withPage = false}) {
    final resolved = _session.resultOf(result);
    _canPop.value = true;
    _restoreFocus();
    if (!_session.leave(resolved, withPage: withPage)) _didLeave();
  }

  // An opener that is gone hands the focus to the page on top, which gives it
  // to what had it before: that may be another than the portal's own, which
  // it covers, and a covered page must not get the keys.
  void _restoreFocus() {
    if (!_scope.hasFocus || _focusedNext != null) return;
    if (_restores) return _restore!.requestFocus();
    _scope.unfocus(disposition: UnfocusDisposition.previouslyFocusedChild);
    if (_route?.navigator case final navigator?) focusTop(navigator);
  }

  // The portal goes, in this frame. What it shows takes no focus from here on,
  // where it stays to fade out too, and hands on what it has.
  void _letFocusGo() {
    final hadFocus = _scope.hasFocus;
    final asked = _focusedNext ?? _asked;
    _scope.canRequestFocus = false;
    if (!hadFocus) return;
    final handedTo = _focusedLast;
    // After the frame: the nodes that go in it hand on the focus once more, and
    // what had it before may be one of them.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final focus = FocusManager.instance..applyFocusChangesIfNeeded();
      if (!identical(focus.primaryFocus, handedTo)) return;
      if (asked == null || !_isInFocusTree(asked)) return _returnFocus();
      asked.requestFocus();
    });
  }

  // What has asked in this frame for the focus that is in the presentation.
  FocusNode? get _focusedNext {
    if (!_scope.hasFocus) return null;
    final last = _focusedLast;
    final isInside = last == _scope || last.ancestors.contains(_scope);
    return isInside ? null : last;
  }

  // What was last asked to take the focus, whether it has it yet or not.
  static FocusNode get _focusedLast {
    FocusNode node = FocusManager.instance.rootScope;
    while (node is FocusScopeNode) {
      final child = node.focusedChild;
      if (child == null) break;
      node = child;
    }
    return node;
  }

  // Once the portal, and its scope with it, is gone.
  void _returnFocus() {
    if (_restores) return _restore!.requestFocus();
    if (_route?.navigator case final navigator? when navigator.mounted) {
      focusTop(navigator);
    }
  }

  bool get _restores {
    final restore = _restore;
    return restore != null &&
        (restore.context?.mounted ?? false) &&
        _isInFocusTree(restore) &&
        restore.canRequestFocus;
  }

  // A node of what a portal that went leaves to fade out is mounted and stands
  // under a scope that is gone from the tree: this portal's, or that of one
  // which went before it in the same frame.
  static bool _isInFocusTree(FocusNode node) {
    var top = node;
    for (var above = node.parent; above != null; above = above.parent) {
      top = above;
    }
    return top == FocusManager.instance.rootScope;
  }

  @override
  bool canDismiss(DismissTrigger trigger) =>
      _session.motion != null &&
      !_session.isDismissing &&
      widget.presentation.dismiss.allows(trigger);

  void _didLeave() {
    if (!_session.end()) return;
    _restoreFocus();
    _restore = null;
    _page = null;
    _entry = null;
    if (mounted) _overlay.hide();
    _standDown();
    // Last: what hears of the end may present again, which shows the overlay.
    widget.presentation.dismissed(_session.result);
  }

  void _standDown() {
    _standIn
      ?..remove()
      ..dispose();
    _standIn = null;
  }

  @override
  void beginInteraction() {}

  @override
  void endInteraction() {}

  @override
  bool get isDismissing => _session.isDismissing;

  @override
  ValueListenable<bool> get dismissing => _session.dismissing;

  @override
  ValueListenable<bool> get canPopNotifier => _canPop;

  @override
  void onPopInvoked(bool didPop) {}

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {
    if (!didPop) dismiss(DismissTrigger.back, result);
  }

  // Screen readers find an overlay portal's child under the node of the
  // portal's own child, among that node's children in an order they read by
  // geometry, where a full-screen presentation comes first. A node of its own
  // after the source, with nothing else under it, carries the presentation.
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        Semantics(
          container: true,
          sortKey: const OrdinalSortKey(0),
          child: widget.presentation.dismissesOnOutsideTap
              ? TapRegion(groupId: this, child: widget.child)
              : widget.child,
        ),
        if (_isCarried)
          Positioned.fill(
            child: OverlayPortal(
              controller: _overlay,
              overlayLocation: presentationOverlayLocationOf(context),
              overlayChildBuilder: _build,
              child: Semantics(sortKey: const OrdinalSortKey(1)),
            ),
          ),
      ],
    ),
  );

  Widget _build(BuildContext context) {
    _carrier.value = context.findAncestorStateOfType<State<OverlayPortal>>();
    if (_session.motion == null) return const SizedBox.shrink();
    final placeShown = followsMotion(context);
    if (!placeShown) _placeLeft();
    final presentation = widget.presentation;
    final content = Stack(
      fit: StackFit.expand,
      children: [
        PresentationBarrier(
          session: _session,
          label: presentation.barrierLabel,
          onTap: () => dismiss(DismissTrigger.outsideTap),
          onScroll: () => dismiss(DismissTrigger.scroll),
        ),
        Semantics(
          sortKey: const OrdinalSortKey(0),
          child: FocusScope(
            node: _scope,
            child: PresentationRoot(
              session: _session,
              allows: presentation.dismiss.allows,
              dismiss: dismiss,
              edges: () => _session.edgesOr(TraversalEdgeBehavior.parentScope),
              tapRegion: this,
              child: PresentedContent(
                session: _session,
                handle: this,
                onLeave: _didLeave,
                stage: (content, dim) => UnderRoutes(
                  leaves: _canPop,
                  overlay: () => _shownOn?.overlay,
                  // The overlay's layer holds all that lies there, the app's
                  // ground included: painted into it, each frame of a motion
                  // would paint all of that again, and all glass would read it
                  // anew.
                  child: RepaintBoundary(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (dim != null) IgnorePointer(child: dim),
                        MotionTransition(opacity: _opacity, child: content),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    // The barrier blocks nothing outside the container: what does is told with
    // the stand-in.
    return _blocking(
      (blocks, child) => BlockSemantics(blocking: blocks, child: child),
      child: Offstage(
        key: _shown,
        offstage: !placeShown,
        child: Focus(
          parentNode: _above,
          canRequestFocus: false,
          skipTraversal: true,
          includeSemantics: false,
          child: PresentationInert(
            session: _session,
            absorbs: presentation.holdsTouchesUntilGone,
            child: ValueListenableBuilder(
              valueListenable: _unseen,
              builder: (_, unseen, child) =>
                  ExcludeSemantics(excluding: unseen, child: child),
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Built with whether what shows keeps screen readers from the page.
  Widget _blocking(
    Widget Function(bool blocks, Widget? child) builder, {
    Widget? child,
  }) => ListenableBuilder(
    listenable: Listenable.merge([_session.modal, _session.dismissing]),
    builder: (_, child) =>
        builder(_session.modal.value && !_session.dismissing.value, child),
    child: child,
  );
}

// The focus scope of what a portal shows.
class _PortalScope({super.debugLabel}) extends FocusScopeNode;
