import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// Whether the tab around [child] is the one its tab scaffold shows: the
/// bars of a tab left behind withdraw from the page's shared bar, and a
/// tab without bars of its own shows none.
@internal
class const GlassTabShown({
  /// Whether the tab shows.
  required final bool shown,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Tells the bars below whether their tab shows.
  this;

  /// Whether the tab around [context] shows; true outside a tab.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassTabShown>()?.shown ??
      true;

  @override
  bool updateShouldNotify(GlassTabShown oldWidget) => shown != oldWidget.shown;
}

/// Hands the system back to [navigator] while [active] and its tab shows.
///
/// A route asks every pop scope on it once one of them blocks, so the
/// handler of a navigator in a tab left behind, or in the column beside the
/// one that blocked, would pop too; this one pops only while it is the one
/// asked.
@internal
class const GlassNestedPop({
  /// The navigator that pops.
  required final GlobalKey<NavigatorState> navigator,

  /// The content holding [navigator].
  required final Widget child,

  /// Whether the back goes to [navigator] while its tab shows.
  final bool active = true,
  super.key,
}) extends StatelessWidget {
  /// Hands the system back to [navigator], the navigator in [child].
  this;

  @override
  Widget build(BuildContext context) {
    final asked = active && GlassTabShown.of(context);
    return NavigatorPopHandler<Object?>(
      enabled: asked,
      onPopWithResult: (result) {
        if (asked) navigator.currentState?.maybePop(result);
      },
      child: child,
    );
  }
}

/// The stack of pages of a tab or of a column, inside a page of the app's
/// navigator: the system back goes to it while it is [active] and its tab
/// shows ([GlassNestedPop]).
///
/// An app names its routes once, on its own navigator: a named route pushed
/// here is asked for by the factories of the navigator around. An app's factory
/// follows its routes by itself.
@internal
class const GlassNestedNavigator({
  /// The key of the navigator.
  required final GlobalKey<NavigatorState> navigator,

  /// The pages of the stack.
  required final List<Page<Object?>> pages,

  /// Called with each page that has left the stack.
  required final DidRemovePageCallback onDidRemovePage,

  /// What the stack is restored under, or null.
  final String? restorationScopeId,

  /// How changed pages come and go.
  final TransitionDelegate<Object?> transitionDelegate =
      const GlassStackTransitions(),

  /// Whether the back goes to the stack while its tab shows.
  final bool active = true,
  super.key,
}) extends StatefulWidget {
  /// Shows [pages] in a navigator of their own.
  this;

  @override
  State<GlassNestedNavigator> createState() => _GlassNestedNavigatorState();
}

class _GlassNestedNavigatorState() extends State<GlassNestedNavigator> {
  @override
  void initState() {
    super.initState();
    if (FocusManager.instance.primaryFocus case final held?) {
      // After the frame: what this stack shows has moved into it by then, and
      // the focus manager has not yet given the focus to the page it is built
      // with, empty until that move.
      WidgetsBinding.instance.addPostFrameCallback((_) => _keepFocus(held));
    }
  }

  // What [held] the focus and moved into the page on top of this stack as the
  // window changed its layout goes on holding it, unless something else was
  // asked to take it: a field keeps its keyboard.
  void _keepFocus(FocusNode held) {
    final stack = widget.navigator.currentState?.focusNode;
    if (stack == null || !held.ancestors.contains(stack)) return;
    var node = held;
    while (node.enclosingScope != null) {
      final scope = node.enclosingScope!;
      if (!identical(scope.focusedChild, node)) return;
      node = scope;
    }
    held.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final around = Navigator.maybeOf(context)?.widget;
    return GlassNestedPop(
      navigator: widget.navigator,
      active: widget.active,
      child: Navigator(
        key: widget.navigator,
        restorationScopeId: widget.restorationScopeId,
        onGenerateRoute: around?.onGenerateRoute,
        onUnknownRoute: around?.onUnknownRoute,
        pages: widget.pages,
        transitionDelegate: widget.transitionDelegate,
        onDidRemovePage: widget.onDidRemovePage,
      ),
    );
  }
}

/// How changed pages of a stack come and go: each page the window shows moves,
/// and those that a page at rest covers change unseen.
///
/// Pages put on the top come in as one, as with [Navigator.push] for each, so
/// that the last of them, taken off before it has come in, leaves the one
/// below it on its way too. Of those taken off the top, each that still shows
/// goes out, as with [Navigator.pop] for each, over the page that stays.
///
/// [DefaultTransitionDelegate] moves the topmost page alone, whatever shows
/// around it: a page under one that comes in, is held by a finger or is on its
/// way out is gone in one frame, or stands where it is and is then gone
/// (flutter/flutter#111137).
@internal
class const GlassStackTransitions() extends DefaultTransitionDelegate<Object?> {
  @override
  Iterable<RouteTransitionRecord> resolve({
    required List<RouteTransitionRecord> newPageRouteHistory,
    required Map<RouteTransitionRecord?, RouteTransitionRecord>
    locationToExitingPageRoute,
    required Map<RouteTransitionRecord?, List<RouteTransitionRecord>>
    pageRouteToPagelessRoutes,
  }) {
    for (final page in newPageRouteHistory.reversed) {
      if (!page.isWaitingForEnteringDecision ||
          locationToExitingPageRoute.containsKey(page)) {
        break;
      }
      page.markForPush();
    }
    final gone = <RouteTransitionRecord>[];
    var page = locationToExitingPageRoute[newPageRouteHistory.lastOrNull];
    while (page != null) {
      gone.addAll([page, ...?pageRouteToPagelessRoutes[page]]);
      page = locationToExitingPageRoute[page];
    }
    for (final record in gone.reversed) {
      // One put under a page that comes in waits for that to be in, and has not
      // come itself: there is nothing to pop.
      if (record.isWaitingForExitingDecision &&
          record.route.navigator != null) {
        record.markForPop(record.route.currentResult);
      }
      if (_covers(record.route)) break;
    }
    return super.resolve(
      newPageRouteHistory: newPageRouteHistory,
      locationToExitingPageRoute: locationToExitingPageRoute,
      pageRouteToPagelessRoutes: pageRouteToPagelessRoutes,
    );
  }

  // Whether nothing under [route] shows.
  static bool _covers(Route<Object?> route) =>
      route is TransitionRoute<Object?> &&
      route.opaque &&
      (route.animation?.isCompleted ?? false);
}

/// What each route of a stack has by the place of its page, such as how deep it
/// stands or the key of its state.
///
/// A route on its way out keeps what it had until it is gone, whatever page a
/// new route shows.
@internal
final class RoutePlaces<T extends Object>() {
  final Expando<T> _kept = Expando();

  /// What the route around [context], which shows [page], has: [place] of the
  /// index of the page in [pages], or what it had there; null for a route that
  /// was never in the stack.
  T? of(
    BuildContext context,
    List<Page<Object?>> pages,
    Page<Object?> page,
    T Function(int at) place,
  ) {
    final route = ModalRoute.of(context);
    if (route == null) return null;
    final at = route.isActive ? pages.indexOf(page) : -1;
    return at < 0 ? _kept[route] : _kept[route] = place(at);
  }
}

/// A subtree that its [GlobalKey] moves from one navigator to another,
/// keeping its state, from where it shows to under a page: the primary
/// column of a split view collapsing under the secondary, the root of a
/// list tab under the page open beside it, the bars of a navigator moving
/// into the page it pushed; or that moves while a tab left behind hides it,
/// as the secondary column and its pages do; or from one layout to another, as
/// the tabs of a scaffold do where the window narrows past its sidebar.
///
/// It starts its semantics afresh in each new place. A semantics node that
/// moves keeps its old parent until its new one reads it again, and a page
/// covered by the page above, or a hidden tab, is not read: the next layout
/// under it then sends the framework's geometry pass into the tree it left,
/// which asserts. Cleared, the subtree waits as any blocked branch does, and it
/// asks to be read again: where an ancestor moved it, as a change of
/// appearance rebuilding the presentation around it does, the parents in
/// between keep their semantics and the read of the new place stops above
/// them.
@internal
class const GlassMovableSubtree({
  required GlobalKey super.key,
  required Widget super.child,
}) extends SingleChildRenderObjectWidget {
  /// Creates a subtree that [key] moves.
  this;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMovableSubtree();
}

class _RenderMovableSubtree() extends RenderProxyBox {
  bool _placed = false;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    if (_placed && owner.semanticsOwner != null) {
      clearSemantics();
      markNeedsSemanticsUpdate();
    }
    _placed = true;
  }
}

/// A subtree kept while it does not show, [hidden] as what excludes its
/// semantics does: a tab's under an [Offstage] while its scaffold shows
/// another, a split view's primary column under an [ExcludeSemantics].
///
/// It lets its semantics go as it hides. The framework does not read what is
/// excluded, but keeps its nodes: where the subtree builds and lays out again
/// out of sight, as search results do once the search has closed, some of
/// them lose the geometry the next read asks for, which throws. Cleared, the
/// subtree waits as any blocked branch does, and is read whole as it shows.
@internal
class const GlassHiddenSubtree({
  /// Whether the subtree is out of sight.
  required final bool hidden,
  required Widget super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  /// Creates a subtree that is not read while it is [hidden].
  this;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHiddenSubtree(hidden);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderHiddenSubtree).hidden = hidden;
}

class _RenderHiddenSubtree(var bool _hidden) extends RenderProxyBox {
  bool get hidden => _hidden;
  set hidden(bool value) {
    if (value == _hidden) return;
    _hidden = value;
    if (!value || owner?.semanticsOwner == null) return;
    clearSemantics();
    markNeedsSemanticsUpdate();
  }
}

/// The columns that stand beside the one around [child] and lead to its pages,
/// as the list of a split view does: a page that opens leaves the focus with
/// the one that has it, so that the arrows go on in a list whose details show
/// beside it.
@internal
class const GlassColumnsBeside({
  /// The focus of each such column, those of the split views around included.
  required final List<FocusNode> columns,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Tells the navigators below which [columns] stand beside them.
  this;

  /// The columns beside the one [context] stands in, without a dependency.
  static List<FocusNode> of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<GlassColumnsBeside>()?.columns ??
      const [];

  @override
  bool updateShouldNotify(GlassColumnsBeside oldWidget) => false;
}
