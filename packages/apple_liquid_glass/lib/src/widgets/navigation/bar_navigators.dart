import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// Whether the tab around [child] is the one its tab scaffold shows: the
/// bars of a tab left behind withdraw from the page's shared bar, and a
/// tab without bars of its own shows none.
@internal
class GlassTabShown extends InheritedWidget {
  /// Tells the bars below whether their tab shows.
  const GlassTabShown({required this.shown, required super.child, super.key});

  /// Whether the tab shows.
  final bool shown;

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
class GlassNestedPop extends StatelessWidget {
  /// Hands the system back to [navigator], the navigator in [child].
  const GlassNestedPop({
    required this.navigator,
    required this.child,
    this.active = true,
    super.key,
  });

  /// The navigator that pops.
  final GlobalKey<NavigatorState> navigator;

  /// Whether the back goes to [navigator] while its tab shows.
  final bool active;

  /// The content holding [navigator].
  final Widget child;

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

/// A subtree that its [GlobalKey] moves from one navigator to another,
/// keeping its state, from where it shows to under a page: the primary
/// column of a split view collapsing under the secondary, the root of a
/// list tab under the page open beside it.
///
/// It starts its semantics afresh in each new place. A semantics node that
/// moves keeps its old parent until its new one reads it again, and a page
/// covered by the page above is not read: the next layout under it then
/// sends the framework's geometry pass into the tree it left, which
/// asserts. Cleared, the subtree waits as any blocked branch does.
@internal
class GlassMovableSubtree extends SingleChildRenderObjectWidget {
  /// Creates a subtree that [key] moves.
  const GlassMovableSubtree({
    required GlobalKey super.key,
    required Widget super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMovableSubtree();
}

class _RenderMovableSubtree extends RenderProxyBox {
  bool _placed = false;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    if (_placed && owner.semanticsOwner != null) clearSemantics();
    _placed = true;
  }
}
