import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Two children laid out by an arrangement: side by side, stacked, one
/// alone, or one over the other.
///
/// UIKit: `UIArrangementViewController` (iOS 27.1). SwiftUI: none. Flutter:
/// none.
///
/// ```dart
/// GlassArrangement(
///   layout: const GlassArrangementLayout.split(
///     primary: GlassSplitProperties(
///       width: GlassDimensionRange(
///         preferred: GlassDimension.fractional(0.4),
///         minimum: GlassDimension.absolute(320),
///       ),
///     ),
///   ),
///   primary: const Inbox(),
///   secondary: const Message(),
/// )
/// ```
///
/// A split follows the window's horizontal size class
/// ([GlassEnvironment.horizontalSizeClass]), not the arrangement's width,
/// as UIKit's does ([resolveGlassArrangement]): a compact window shows one
/// child over the whole arrangement and hides the other. A hidden child
/// keeps its state, paints nothing, takes no touch and is not read by
/// screen readers. The arrangement draws nothing of its own: no divider,
/// no background, no glass. A new [layout] takes effect at once, as
/// UIKit's does: it does not animate a switch between split and overlay.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the frames, on an iPhone 16
/// Pro and the Duo unfolded (arrangement passport, "Split, horizontal axis" and
/// "Overlay"). UIKit animates no switch between split and overlay there, so
/// there is none to port (arrangement passport, "Split and overlay animation").
/// Not read: the Duo's cover, where a default split stacked its children.
///
/// See also:
///
///  * `GlassSplitView`, two columns with bars of their own.
///  * [GlassArrangementLayout], the layouts it takes.
///  * [resolveGlassArrangement], the law that places the two children.
class GlassArrangement extends StatelessWidget {
  /// Arranges [primary] and [secondary] by [layout].
  const GlassArrangement({
    required this.primary,
    required this.secondary,
    this.layout = const GlassArrangementLayout.split(),
    super.key,
  });

  /// The child that leads, on top in an overlay.
  final Widget primary;

  /// The other child.
  final Widget secondary;

  /// How the children are placed.
  final GlassArrangementLayout layout;

  @override
  Widget build(BuildContext context) => _Arrangement(
    layout: layout,
    regularWidth: GlassEnvironment.of(context).isRegularWidth,
    rtl: Directionality.of(context) == TextDirection.rtl,
    children: [primary, secondary],
  );
}

class _Arrangement extends MultiChildRenderObjectWidget {
  const _Arrangement({
    required this.layout,
    required this.regularWidth,
    required this.rtl,
    required super.children,
  });

  final GlassArrangementLayout layout;
  final bool regularWidth;
  final bool rtl;

  @override
  _RenderArrangement createRenderObject(BuildContext context) =>
      _RenderArrangement(
        arrangement: layout,
        regularWidth: regularWidth,
        rtl: rtl,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderArrangement renderObject,
  ) {
    renderObject
      ..arrangement = layout
      ..regularWidth = regularWidth
      ..rtl = rtl;
  }
}

class _ArrangementParentData extends ContainerBoxParentData<RenderBox> {
  // Whether the child shows: a hidden one is laid out at nothing.
  bool shown = true;
}

class _RenderArrangement extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ArrangementParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ArrangementParentData> {
  _RenderArrangement({
    required this._arrangement,
    required this._regularWidth,
    required this._rtl,
  });

  GlassArrangementLayout _arrangement;
  GlassArrangementLayout get arrangement => _arrangement;
  set arrangement(GlassArrangementLayout value) {
    if (value == _arrangement) return;
    _arrangement = value;
    markNeedsLayout();
  }

  bool _regularWidth;
  bool get regularWidth => _regularWidth;
  set regularWidth(bool value) {
    if (value == _regularWidth) return;
    _regularWidth = value;
    markNeedsLayout();
  }

  bool _rtl;
  bool get rtl => _rtl;
  set rtl(bool value) {
    if (value == _rtl) return;
    _rtl = value;
    markNeedsLayout();
  }

  bool _primaryOnTop = false;

  RenderBox get _primary => firstChild!;
  RenderBox get _secondary => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ArrangementParentData) {
      child.parentData = _ArrangementParentData();
    }
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    final frames = resolveGlassArrangement(
      _arrangement,
      size: size,
      regularWidth: _regularWidth,
      rtl: _rtl,
      intrinsic: (placement, axis) {
        final child = placement == GlassArrangementPlacement.primary
            ? _primary
            : _secondary;
        return axis == Axis.horizontal
            ? child.getMaxIntrinsicWidth(size.height)
            : child.getMaxIntrinsicHeight(size.width);
      },
    );
    _primaryOnTop = frames.primaryOnTop;
    for (final (child, frame) in [
      (_primary, frames.primary),
      (_secondary, frames.secondary),
    ]) {
      final data = child.parentData! as _ArrangementParentData;
      if (data.shown != (frame != null)) markNeedsSemanticsUpdate();
      data.shown = frame != null;
      child.layout(BoxConstraints.tight(frame?.size ?? Size.zero));
      data.offset = frame?.topLeft ?? Offset.zero;
    }
  }

  // The children from the bottom up.
  List<RenderBox> get _drawOrder => [
    if (_primaryOnTop) ...[_secondary, _primary] else ...[_primary, _secondary],
  ];

  bool _shows(RenderBox child) =>
      (child.parentData! as _ArrangementParentData).shown;

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in _drawOrder) {
      if (!_shows(child)) continue;
      final data = child.parentData! as _ArrangementParentData;
      context.paintChild(child, offset + data.offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in _drawOrder.reversed) {
      if (!_shows(child)) continue;
      final data = child.parentData! as _ArrangementParentData;
      final hit = result.addWithPaintOffset(
        offset: data.offset,
        position: position,
        hitTest: (result, transformed) =>
            child.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final child in _drawOrder) {
      if (_shows(child)) visitor(child);
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final data = child.parentData! as _ArrangementParentData;
    transform.translateByDouble(data.offset.dx, data.offset.dy, 0, 1);
  }
}
