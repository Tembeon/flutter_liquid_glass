import 'dart:math' as math;

import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// [child], a text of one line, which larger text does not cut: wider than
/// its room it draws smaller, down to [least] of its size, and is cut as its
/// overflow says only where it does not fit there either.
///
/// UIKit: a label's `minimumScaleFactor`.
@internal
class const LargeTextFit({
  /// The scale [child] draws at.
  required final GlassTextScale scale,
  required super.child,

  /// The least share of its size [child] draws at, or null for the one that
  /// gives it its size at the default text size.
  ///
  /// NEAR, ours: null stands where UIKit's own share is not measured, so that
  /// no title gets smaller than a reader sees it who left the text size alone.
  final double? least,
  super.key,
}) extends SingleChildRenderObjectWidget {
  /// Keeps [child] whole at large text sizes.
  this;

  double get _least {
    final size = GlassTextRole.body.size;
    return least ?? math.min(1, size / scale.scaler.scale(size));
  }

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLargeTextFit(_least);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderLargeTextFit).least = _least;
}

class _RenderLargeTextFit(var double _least) extends RenderProxyBox {
  // The child lays out in as much more room than there is as this shrinks it.
  double get least => _least;
  set least(double value) {
    if (value == _least) return;
    _least = value;
    markNeedsLayout();
  }

  double _scale = 1;

  BoxConstraints _roomOf(BoxConstraints constraints) => constraints.copyWith(
    minWidth: 0,
    maxWidth: constraints.maxWidth / _least,
    minHeight: 0,
  );

  static double _scaleOf(Size child, BoxConstraints constraints) =>
      child.width > constraints.maxWidth
      ? constraints.maxWidth / child.width
      : 1;

  @override
  double computeMinIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final size = child!.getDryLayout(_roomOf(constraints));
    return constraints.constrain(size * _scaleOf(size, constraints));
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final child = this.child!;
    final room = _roomOf(constraints);
    final line = child.getDryBaseline(room, baseline);
    if (line == null) return null;
    return line * _scaleOf(child.getDryLayout(room), constraints);
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final line = child!.getDistanceToActualBaseline(baseline);
    return line == null ? null : line * _scale;
  }

  @override
  void performLayout() {
    final child = this.child!
      ..layout(_roomOf(constraints), parentUsesSize: true);
    _scale = _scaleOf(child.size, constraints);
    size = constraints.constrain(child.size * _scale);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: Matrix4.diagonal3Values(_scale, _scale, 1),
        position: position,
        hitTest: (result, position) =>
            super.hitTestChildren(result, position: position),
      );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.scaleByDouble(_scale, _scale, 1, 1);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_scale == 1) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      Matrix4.diagonal3Values(_scale, _scale, 1),
      super.paint,
      oldLayer: layer as TransformLayer?,
    );
  }
}
