import 'package:apple_liquid_glass/foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

/// How the rows of picker wheels fade toward the wheels' top and bottom:
/// pairs of a distance from the middle and an alpha, linear between them,
/// over the rows' own opacity.
///
/// See also:
///
///  * [GlassWheelFrame], which fades a group of wheels by one.
@immutable
final class const GlassWheelFade(
  /// The pairs of a distance from the middle in points and an alpha, by
  /// growing distance, at least one: the rows are opaque within the first
  /// distance and take the last alpha past the last.
  final List<(double, double)> stops,
) {
  /// A fade by [stops].
  this;

  /// The alpha [y] points above or below the middle.
  double at(double y) {
    final d = y.abs();
    if (d <= stops.first.$1) return 1;
    for (var i = 1; i < stops.length; i++) {
      final (x1, a1) = stops[i];
      if (d <= x1) {
        final (x0, a0) = stops[i - 1];
        return a0 + (a1 - a0) * (d - x0) / (x1 - x0);
      }
    }
    return stops.last.$2;
  }

  /// The mask over a box of [rect], opaque in its middle, one gradient stop
  /// a point from the middle to either edge.
  Shader shader(Rect rect) {
    final half = rect.height / 2;
    final steps = half.ceil();
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        for (var i = 0; i <= steps; i++)
          Color.fromRGBO(0, 0, 0, at((i / steps * 2 - 1) * half)),
      ],
      stops: [for (var i = 0; i <= steps; i++) i / steps],
    ).createShader(rect);
  }

  @override
  bool operator ==(Object other) =>
      other is GlassWheelFade && listEquals(other.stops, stops);

  @override
  int get hashCode => Object.hashAll(stops);

  @override
  String toString() => 'GlassWheelFade($stops)';
}

/// The band and the fade of a group of picker wheels: a continuous capsule
/// behind the selected rows, centered on the frame's height and [bandInset]
/// in from either side, and [child], the wheels, faded by [fade] toward the
/// top and bottom over it.
///
/// UIKit: the selection band and the wheels' mask of `UIPickerView`. Wheels
/// an app builds from `RawGlassWheel`s inside one draw as a `GlassPicker`'s.
///
/// ```dart
/// GlassWheelFrame(
///   bandColor: GlassColors.quaternarySystemFill,
///   bandHeight: 34,
///   bandInset: 9,
///   fade: const GlassWheelFade([(17, 1), (58, 0.8), (96, 0)]),
///   child: Row(children: wheels),
/// )
/// ```
///
/// See also:
///
///  * [GlassWheelFade], the fade.
///  * `GlassPicker`, the wheels it frames.
class const GlassWheelFrame({
  /// The band's color; a dynamic color resolves at the frame's context.
  required final Color bandColor,

  /// The band's height, the row's and 2 points in a picker.
  required final double bandHeight,

  /// How [child] fades toward the top and bottom.
  required final GlassWheelFade fade,

  /// How far in the band sits from either side.
  final double bandInset = 0,

  /// The wheels.
  super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  /// Frames [child].
  this
    : assert(bandHeight >= 0, 'bandHeight must not be negative.'),
      assert(bandInset >= 0, 'bandInset must not be negative.');

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderWheelFrame(
    _FadeShader(fade),
    GlassDynamicColor.resolve(bandColor, context),
    bandHeight,
    bandInset,
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderWheelFrame)
      ..bandColor = GlassDynamicColor.resolve(bandColor, context)
      ..bandHeight = bandHeight
      ..bandInset = bandInset
      ..fade = fade;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ColorProperty('bandColor', bandColor))
      ..add(DoubleProperty('bandHeight', bandHeight))
      ..add(DoubleProperty('bandInset', bandInset, defaultValue: 0))
      ..add(DiagnosticsProperty<GlassWheelFade>('fade', fade));
  }
}

/// A fade's mask over the last box it was asked for, made again only when
/// the box or the fade changes.
final class _FadeShader(var GlassWheelFade _fade) {
  Rect? _rect;
  Shader? _shader;

  GlassWheelFade get fade => _fade;
  set fade(GlassWheelFade value) {
    _fade = value;
    _shader = null;
  }

  Shader shade(Rect rect) {
    final shader = _shader;
    if (shader != null && rect == _rect) return shader;
    _rect = rect;
    return _shader = _fade.shader(rect);
  }
}

class _RenderWheelFrame(
  final _FadeShader _shades,
  var Color _bandColor,
  var double _bandHeight,
  var double _bandInset,
) extends RenderShaderMask {
  this : super(shaderCallback: _shades.shade, blendMode: BlendMode.dstIn);

  Color get bandColor => _bandColor;
  set bandColor(Color value) {
    if (value == _bandColor) return;
    _bandColor = value;
    markNeedsPaint();
  }

  double get bandHeight => _bandHeight;
  set bandHeight(double value) {
    if (value == _bandHeight) return;
    _bandHeight = value;
    markNeedsPaint();
  }

  double get bandInset => _bandInset;
  set bandInset(double value) {
    if (value == _bandInset) return;
    _bandInset = value;
    markNeedsPaint();
  }

  GlassWheelFade get fade => _shades.fade;
  set fade(GlassWheelFade value) {
    if (value == _shades.fade) return;
    _shades.fade = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final width = size.width - 2 * _bandInset;
    if (_bandHeight > 0 && width > 0) {
      LiquidRoundedSuperellipse.capsule.paintInterior(
        context.canvas,
        Rect.fromLTWH(
          offset.dx + _bandInset,
          offset.dy + (size.height - _bandHeight) / 2,
          width,
          _bandHeight,
        ),
        Paint()..color = _bandColor,
      );
    }
    super.paint(context, offset);
  }
}
