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
class const GlassScrollIndicator({
  /// The indicator's opacity and direct-manipulation expansion motion.
  required final ScrollIndicatorMotion motion,

  /// Normalized scroll position (`0.0` at start, `1.0` at end; outside
  /// `0...1` during overscroll rubber-banding).
  required final ValueListenable<double> fraction,

  /// Visible viewport fraction of total content extent (`0...1`).
  required final ValueListenable<double> viewportFraction,

  /// Scroll axis (`Axis.vertical` draws on the trailing edge;
  /// `Axis.horizontal` draws on the bottom edge).
  final Axis axis = Axis.vertical,

  /// Standard indicator style when [luma] is null.
  final GlassScrollIndicatorStyle style = GlassScrollIndicatorStyle.automatic,

  /// Optional backdrop luma (`0...1`); when non-null, drives UIKit's
  /// continuous Wolf luma-reactive color law instead of [style].
  final ValueListenable<double>? luma,

  /// Edge margin in points from the container edge.
  final double margin = 3,
  super.key,
}) extends LeafRenderObjectWidget {
  /// Creates a scroll indicator for [motion].
  this;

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
class RenderGlassScrollIndicator({
  required var ScrollIndicatorMotion _motion,
  required var ValueListenable<double> _fraction,
  required var ValueListenable<double> _viewportFraction,
  required var Axis _axis,
  required var GlassScrollIndicatorStyle _style,
  required var Brightness _brightness,
  required var TextDirection _textDirection,
  required var ValueListenable<double>? _luma,
  required var double _margin,
}) extends RenderBox {
  /// Creates the scroll indicator render object.
  this;

  late MotionSelection<(double, double)> _selection = _select(_motion);

  static MotionSelection<(double, double)> _select(ScrollIndicatorMotion m) =>
      m.select((s) => (s.opacity, s.expansion));

  /// The opacity and expansion motion ([GlassScrollIndicator.motion]).
  ScrollIndicatorMotion get motion => _motion;
  set motion(ScrollIndicatorMotion value) {
    if (identical(_motion, value)) return;
    if (attached) _selection.removeRenderListener(_tick);
    _motion = value;
    _selection = _select(value);
    if (attached) _selection.addRenderListener(_tick);
    markNeedsPaint();
  }

  /// The normalized scroll position ([GlassScrollIndicator.fraction]).
  ValueListenable<double> get fraction => _fraction;
  set fraction(ValueListenable<double> value) {
    if (identical(_fraction, value)) return;
    if (attached) _fraction.removeListener(markNeedsPaint);
    _fraction = value;
    if (attached) _fraction.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  /// The visible viewport fraction ([GlassScrollIndicator.viewportFraction]).
  ValueListenable<double> get viewportFraction => _viewportFraction;
  set viewportFraction(ValueListenable<double> value) {
    if (identical(_viewportFraction, value)) return;
    if (attached) _viewportFraction.removeListener(markNeedsPaint);
    _viewportFraction = value;
    if (attached) _viewportFraction.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  /// The scroll axis ([GlassScrollIndicator.axis]).
  Axis get axis => _axis;
  set axis(Axis value) {
    if (_axis == value) return;
    _axis = value;
    markNeedsPaint();
  }

  /// The standard style when [luma] is null ([GlassScrollIndicator.style]).
  GlassScrollIndicatorStyle get style => _style;
  set style(GlassScrollIndicatorStyle value) {
    if (_style == value) return;
    _style = value;
    markNeedsPaint();
  }

  /// The brightness of the surrounding `GlassTraits`.
  Brightness get brightness => _brightness;
  set brightness(Brightness value) {
    if (_brightness == value) return;
    _brightness = value;
    markNeedsPaint();
  }

  /// The ambient text direction.
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsPaint();
  }

  /// The backdrop luma, or null ([GlassScrollIndicator.luma]).
  ValueListenable<double>? get luma => _luma;
  set luma(ValueListenable<double>? value) {
    if (identical(_luma, value)) return;
    if (attached) _luma?.removeListener(markNeedsPaint);
    _luma = value;
    if (attached) _luma?.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  /// The edge margin in points ([GlassScrollIndicator.margin]).
  double get margin => _margin;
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

  Rect? _thumbRect(Size box) => ScrollIndicatorMotion.thumbRect(
    box: box,
    vertical: _axis == Axis.vertical,
    fraction: _fraction.value,
    viewportFraction: _viewportFraction.value,
    thickness: _motion.thickness,
    margin: _margin,
    rtl: _textDirection == TextDirection.rtl,
  );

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
