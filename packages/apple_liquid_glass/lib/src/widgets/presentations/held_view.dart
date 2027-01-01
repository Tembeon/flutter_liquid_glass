import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart' show ContextHoldMotion;
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/held_ground.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Draws [child] as the finger of a [hold] grows it, about its middle.
///
/// While a [HeldOnTop] draws it on an overlay, it draws nothing here.
@internal
class const HeldView({
  /// The hold.
  required final ContextHoldMotion hold,

  /// What lies under [child] and is lifted with it, or null.
  required final HeldGround? ground,
  required super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderHeldView createRenderObject(BuildContext context) =>
      RenderHeldView(hold, ground)..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderHeldView renderObject,
  ) => renderObject
    ..ground = ground
    ..following = followsMotion(context);
}

/// The render object of a [HeldView].
@internal
class RenderHeldView(final ContextHoldMotion _hold, var HeldGround? _ground)
    extends RenderProxyBox
    with RenderMotionFollowMixin {
  this {
    motionFollow.hear([(_hold.select((hold) => hold.growth), _grew)]);
  }

  /// What is lifted with the view, or null.
  HeldGround? get ground => _ground;
  set ground(HeldGround? value) {
    _ground = value;
    _onTop?.markNeedsPaint();
  }

  _RenderHeldOnTop? _onTop;

  void _drawOn(_RenderHeldOnTop? top) {
    if (identical(top, _onTop)) return;
    _onTop = top;
    markNeedsPaint();
  }

  void _grew() {
    if (_onTop == null) markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  final _layer = LayerHandle<TransformLayer>();

  // In a layer of its own: the page around it stays as it was painted while
  // the view grows.
  @override
  bool get isRepaintBoundary => true;

  double get _scale {
    final longest = size.longestSide;
    return longest <= 0 ? 1 : 1 + _hold.growth / longest;
  }

  Matrix4? get _growth {
    final scale = _scale;
    if (scale == 1) return null;
    final middle = size.center(Offset.zero);
    return Matrix4.translationValues(middle.dx, middle.dy, 0)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-middle.dx, -middle.dy, 0, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final growth = _onTop == null ? _growth : null;
    if (growth != null) {
      _layer.layer = context.pushTransform(
        needsCompositing,
        offset,
        growth,
        super.paint,
        oldLayer: _layer.layer,
      );
      return;
    }
    _layer.layer = null;
    if (_onTop == null) super.paint(context, offset);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_growth case final growth?) transform.multiply(growth);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      hitTestChildren(result, position: position);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _growth,
        position: position,
        hitTest: (result, position) =>
            super.hitTestChildren(result, position: position),
      );

  @override
  void dispose() {
    _onTop = null;
    _layer.layer = null;
    super.dispose();
  }
}

/// Draws the [view], as it stands in its page, above all that lies there: a
/// lifted row on its piece of the card, with a shadow.
@internal
class const HeldOnTop({
  /// What is lifted.
  required final RenderHeldView view,
  super.key,
}) extends LeafRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHeldOnTop(view);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<RenderHeldView>('view', view));
  }
}

class _RenderHeldOnTop(final RenderHeldView _view)
    extends RenderBox
    with RenderMotionFollowMixin {
  this {
    following = true;
    // Each frame of the hold paints: the page may move under the finger, and
    // what changes in the child marks the view in the page.
    motionFollow.hear([(_view._hold.select((hold) => hold.now), _held)]);
  }

  void _held() => markNeedsPaint();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _view._drawOn(this);
  }

  @override
  void detach() {
    if (identical(_view._onTop, this)) _view._drawOn(null);
    super.detach();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;

  final _place = LayerHandle<TransformLayer>();
  final _clip = LayerHandle<ClipPathLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    final ground = _view._ground;
    final child = _view.child;
    if (ground == null || child == null || !_view.attached) return;
    final place = transformBetween(_view, this);
    if (_view._growth case final growth?) place.multiply(growth);
    // A row that its list only keeps alive has no place.
    if (Matrix4.tryInvert(place) == null) return;
    final held = Offset.zero & _view.size;
    final outline = RoundedSuperellipseBorder(
      borderRadius: ground.corners,
    ).getOuterPath(held);
    _place.layer = context.pushTransform(
      true,
      offset,
      place,
      (context, offset) {
        final canvas = context.canvas
          ..save()
          ..translate(offset.dx, offset.dy);
        HeldShadow(
          corners: ground.corners,
          strength: _view._hold.shadow,
          scale: place.getMaxScaleOnAxis(),
        ).paint(canvas, held.size);
        canvas
          ..drawPath(
            outline,
            Paint()..color = ground.colorAt(0, hold: _view._hold.shadow),
          )
          ..restore();
        _clip.layer = context.pushClipPath(
          true,
          offset,
          held,
          outline,
          (context, offset) => context.paintChild(child, offset),
          oldLayer: _clip.layer,
        );
      },
      oldLayer: _place.layer,
    );
  }

  @override
  void dispose() {
    _place.layer = null;
    _clip.layer = null;
    super.dispose();
  }
}
