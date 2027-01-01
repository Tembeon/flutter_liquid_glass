import 'package:apple_liquid_glass/src/motion/presentation/page_watch.dart'
    show isPushed;
import 'package:apple_liquid_glass/src/motion/presentation/shell.dart'
    show topRouteOf;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Shows [child], all that a portal shows, and takes it under a sheet, an alert
/// or another route that is presented over its page, once it leaves.
///
/// The portal shows over all pages of a navigator inside the one of its
/// overlay, as each tab has one. What comes over the page there would play
/// under the close of a menu. So the child goes on where it would be had the
/// portal shown on the overlay of that navigator, and the route lies over it
/// with its dim and its glass.
///
/// Not under a page that is pushed: what shows stays above that one, as on iOS,
/// and fades out there.
///
/// NEAR: from then on the bars around the navigator are over the child, and its
/// edges cut it, as they do the route; such a bar loses the dim at once. iOS
/// presents over all of it.
@internal
class const UnderRoutes({
  /// Whether what the portal shows leaves, or is about to: until then it takes
  /// every touch, and stays over what comes.
  required final ValueListenable<bool> leaves,

  /// The overlay the portal shows on, in whose coordinates [child] is laid out
  /// and drawn wherever it goes.
  required final ValueGetter<OverlayState?> overlay,

  /// What shows; its state goes along with it.
  required final Widget child,
  super.key,
}) extends StatefulWidget {
  /// Shows [child], under what comes over its page once it [leaves].
  this;

  @override
  State<UnderRoutes> createState() => _UnderRoutesState();
}

class _UnderRoutesState() extends State<UnderRoutes> {
  final _below = OverlayPortalController()..show();
  final _child = GlobalKey(debugLabel: 'UnderRoutes');

  // It stays there until the portal presents again: the route may be popped
  // before the content is gone, and leaves over it.
  bool _isUnder = false;

  // Whether a route is presented over the page of the portal, in a navigator
  // below the portal's overlay.
  bool _comesOver(BuildContext context) {
    final page = ModalRoute.of(context);
    final navigator = page?.navigator;
    if (page == null || navigator == null) return false;
    if (page.isCurrent || !page.isActive) return false;
    final overlay = navigator.overlay;
    if (identical(overlay, widget.overlay())) return false;
    if (!identical(overlay, Overlay.maybeOf(context))) return false;
    final top = topRouteOf(navigator);
    return top != null && !isPushed(top);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.leaves,
    builder: (context, leaves, child) {
      _isUnder = leaves && (_isUnder || _comesOver(context));
      if (!_isUnder) return child!;
      return OverlayPortal(
        controller: _below,
        overlayChildBuilder: (_) => _OnStage(
          stage: () =>
              widget.overlay()?.context.findRenderObject() as RenderBox?,
          child: child,
        ),
      );
    },
    child: KeyedSubtree(key: _child, child: widget.child),
  );
}

/// Lays [child] out as large as [stage] and draws it where that stands.
class const _OnStage({
  required final ValueGetter<RenderBox?> stage,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderOnStage(stage);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderOnStage).stage = stage;
}

class _RenderOnStage(var ValueGetter<RenderBox?> stage) extends RenderProxyBox {
  // The stage holds this, as it holds the overlay this shows on.
  Matrix4 get _placed {
    final stage = this.stage();
    if (stage == null || !stage.attached) return Matrix4.identity();
    return Matrix4.tryInvert(getTransformTo(stage)) ?? Matrix4.identity();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  // By the constraints of the stage, which fills them: its size is no one's to
  // read but its parent's.
  @override
  void performLayout() => child?.layout(
    BoxConstraints.tight(stage()?.constraints.biggest ?? size),
  );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_placed);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _placed,
        position: position,
        hitTest: (result, position) =>
            super.hitTestChildren(result, position: position),
      );

  @override
  void paint(PaintingContext context, Offset offset) {
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _placed,
      super.paint,
      oldLayer: layer as TransformLayer?,
    );
  }
}
