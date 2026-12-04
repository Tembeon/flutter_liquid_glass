import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// An iOS 27 scroll indicator driven by [ScrollIndicatorMotion], supporting
/// standard indicator styles and optional continuous luma-reactive coloring
/// (`scroll-indicator` passport).
///
/// Renders directly in a single `RenderBox` with zero per-frame widget
/// rebuilds.
class GlassScrollIndicator extends LeafRenderObjectWidget {
  /// Creates a scroll indicator for [motion].
  const GlassScrollIndicator({
    required this.motion,
    required this.fraction,
    required this.viewportFraction,
    this.axis = Axis.vertical,
    this.style = GlassScrollIndicatorStyle.automatic,
    this.luma,
    this.margin = 3,
    super.key,
  });

  /// The indicator's opacity and direct-manipulation expansion motion.
  final ScrollIndicatorMotion motion;

  /// Normalized scroll position (`0.0` at start, `1.0` at end; outside
  /// `0...1` during overscroll rubber-banding).
  final ValueListenable<double> fraction;

  /// Visible viewport fraction of total content extent (`0...1`).
  final ValueListenable<double> viewportFraction;

  /// Scroll axis (`Axis.vertical` draws on the trailing edge;
  /// `Axis.horizontal` draws on the bottom edge).
  final Axis axis;

  /// Standard indicator style when [luma] is null.
  final GlassScrollIndicatorStyle style;

  /// Optional backdrop luma (`0...1`); when non-null, drives UIKit's
  /// continuous Wolf luma-reactive color law instead of [style].
  final ValueListenable<double>? luma;

  /// Edge margin in points from the container edge.
  final double margin;

  @override
  RenderGlassScrollIndicator createRenderObject(BuildContext context) =>
      RenderGlassScrollIndicator(
        motion: motion,
        fraction: fraction,
        viewportFraction: viewportFraction,
        axis: axis,
        style: style,
        brightness: GlassTraits.of(context).brightness,
        textDirection: Directionality.of(context),
        luma: luma,
        margin: margin,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderGlassScrollIndicator renderObject,
  ) {
    renderObject
      ..motion = motion
      ..fraction = fraction
      ..viewportFraction = viewportFraction
      ..axis = axis
      ..style = style
      ..brightness = GlassTraits.of(context).brightness
      ..textDirection = Directionality.of(context)
      ..luma = luma
      ..margin = margin;
  }
}

/// Render object for [GlassScrollIndicator].
class RenderGlassScrollIndicator extends RenderBox {
  /// Creates the scroll indicator render object.
  RenderGlassScrollIndicator({
    required ScrollIndicatorMotion motion,
    required ValueListenable<double> fraction,
    required ValueListenable<double> viewportFraction,
    required Axis axis,
    required GlassScrollIndicatorStyle style,
    required Brightness brightness,
    required TextDirection textDirection,
    required ValueListenable<double>? luma,
    required double margin,
  }) : _motion = motion,
       _fraction = fraction,
       _viewportFraction = viewportFraction,
       _axis = axis,
       _style = style,
       _brightness = brightness,
       _textDirection = textDirection,
       _luma = luma,
       _margin = margin;

  ScrollIndicatorMotion _motion;
  late MotionSelection<(double, double)> _selection = _select(_motion);

  static MotionSelection<(double, double)> _select(ScrollIndicatorMotion m) =>
      m.select((s) => (s.opacity, s.expansion));

  set motion(ScrollIndicatorMotion value) {
    if (identical(_motion, value)) return;
    if (attached) _selection.removeRenderListener(_tick);
    _motion = value;
    _selection = _select(value);
    if (attached) _selection.addRenderListener(_tick);
    markNeedsPaint();
  }

  ValueListenable<double> _fraction;
  set fraction(ValueListenable<double> value) {
    if (identical(_fraction, value)) return;
    if (attached) _fraction.removeListener(markNeedsPaint);
    _fraction = value;
    if (attached) _fraction.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  ValueListenable<double> _viewportFraction;
  set viewportFraction(ValueListenable<double> value) {
    if (identical(_viewportFraction, value)) return;
    if (attached) _viewportFraction.removeListener(markNeedsPaint);
    _viewportFraction = value;
    if (attached) _viewportFraction.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  Axis _axis;
  set axis(Axis value) {
    if (_axis == value) return;
    _axis = value;
    markNeedsPaint();
  }

  GlassScrollIndicatorStyle _style;
  set style(GlassScrollIndicatorStyle value) {
    if (_style == value) return;
    _style = value;
    markNeedsPaint();
  }

  Brightness _brightness;
  set brightness(Brightness value) {
    if (_brightness == value) return;
    _brightness = value;
    markNeedsPaint();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsPaint();
  }

  ValueListenable<double>? _luma;
  set luma(ValueListenable<double>? value) {
    if (identical(_luma, value)) return;
    if (attached) _luma?.removeListener(markNeedsPaint);
    _luma = value;
    if (attached) _luma?.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  double _margin;
  set margin(double value) {
    if (_margin == value) return;
    _margin = value;
    markNeedsPaint();
  }

  void _tick() => markNeedsPaint();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _selection.addRenderListener(_tick);
    _fraction.addListener(markNeedsPaint);
    _viewportFraction.addListener(markNeedsPaint);
    _luma?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _selection.removeRenderListener(_tick);
    _fraction.removeListener(markNeedsPaint);
    _viewportFraction.removeListener(markNeedsPaint);
    _luma?.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool hitTestSelf(Offset position) {
    if (_motion.opacity <= 0) return false;
    final rect = _thumbRect(size);
    if (rect == null) return false;
    final hit = Rect.fromLTRB(
      rect.left - ScrollIndicatorMotion.hitHorizontalOutset,
      rect.top - ScrollIndicatorMotion.hitVerticalOutset,
      rect.right + ScrollIndicatorMotion.hitHorizontalOutset,
      rect.bottom + ScrollIndicatorMotion.hitVerticalOutset,
    );
    return hit.contains(position);
  }

  Rect? _thumbRect(Size box) {
    final track = (_axis == Axis.vertical ? box.height : box.width) -
        _margin * 2;
    if (track <= 0) return null;
    final vp = _viewportFraction.value.clamp(0.0, 1.0);
    if (vp >= 1.0) return null;
    var length = math.max(ScrollIndicatorMotion.minLength, track * vp);
    final f = _fraction.value;
    if (f < 0) {
      length = math.max(
        ScrollIndicatorMotion.minOverscrollLength,
        length + f * track,
      );
    } else if (f > 1) {
      length = math.max(
        ScrollIndicatorMotion.minOverscrollLength,
        length - (f - 1) * track,
      );
    }
    length = math.min(length, track);
    final travel = track - length;
    final pos = _margin + travel * f.clamp(0.0, 1.0);
    final thickness = _motion.thickness;
    if (_axis == Axis.vertical) {
      final rtl = _textDirection == TextDirection.rtl;
      final left = rtl ? _margin : box.width - _margin - thickness;
      return Rect.fromLTWH(left, pos, thickness, length);
    }
    final top = box.height - _margin - thickness;
    return Rect.fromLTWH(pos, top, length, thickness);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final opacity = _motion.opacity;
    if (opacity <= 0) return;
    final rect = _thumbRect(size);
    if (rect == null) return;
    final base = _luma != null
        ? ScrollIndicatorMotion.lumaColor(_luma!.value)
        : ScrollIndicatorMotion.colorForStyle(_style, _brightness);
    final color = base.withValues(alpha: base.a * opacity);
    final rrect = RRect.fromRectAndRadius(
      rect.shift(offset),
      Radius.circular(_motion.cornerRadius),
    );
    context.canvas.drawRRect(rrect, Paint()..color = color);
  }
}
