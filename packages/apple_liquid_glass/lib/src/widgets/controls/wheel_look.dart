import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

/// The type and depth of an iOS picker wheel's rows, the date picker's
/// and `UIPickerView`'s alike.
@internal
abstract final class WheelLook {
  /// The size of a row's title.
  static const double titleSize = 21;

  /// The size of the title in the band.
  static const double selectedTitleSize = 23.5;

  /// How strongly the cylinder recedes from the viewer: nearly flat, which
  /// holds the rows' centers on UIKit's cylinder.
  static const double perspective = 0.0001;
}

/// A part of a picker that shows the keyboard focus and the pointer over it
/// in [highlights]: the ring inside its [shape], the hover's wash over it.
@internal
Widget glassPickerHighlight(
  GlassHighlightLook highlights, {
  required ValueListenable<Set<WidgetState>> states,
  required Widget child,
  LiquidShape shape = LiquidRoundedSuperellipse.capsule,
}) => GlassHighlightPaint(
  look: highlights,
  states: states,
  shape: shape,
  inside: true,
  wash: true,
  child: child,
);

/// How an iOS picker wheel's rows fade toward the top and bottom of the
/// wheel: (distance from the middle, alpha) pairs, linear between them, on
/// top of the rows' own faded opacity.
@internal
@immutable
final class WheelFade {
  /// Fades the rows by [stops].
  const WheelFade(this.stops);

  /// A 216 point picker's, read from lossless screenshots of the calendar's
  /// month and year wheels on an iPhone 16 Pro (light and dark agree within
  /// 0.01): the darkest pixel of each row against the platter over the
  /// band's, 0.36, 0.324, 0.19 and 0.092 at the rows' distances, over the
  /// rows' faded opacity of 0.4. A `UIPickerView` fades by the same mask,
  /// over its own faded opacity of 0.447 (picker passport).
  static const picker = WheelFade([
    (17, 1),
    (31.3, 0.9),
    (58.3, 0.81),
    (77.6, 0.475),
    (87.1, 0.23),
    (96, 0),
  ]);

  /// The pairs, by growing distance.
  final List<(double, double)> stops;

  /// The alpha at [y] from the middle.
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

  static final Map<WheelFade, (Rect, Shader)> _shades = {};

  /// The mask over a wheel's box [rect], opaque in its middle.
  Shader shade(Rect rect) {
    final cached = _shades[this];
    if (cached != null && cached.$1 == rect) return cached.$2;
    final half = rect.height / 2;
    final steps = half.ceil();
    final shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        for (var i = 0; i <= steps; i++)
          Color.fromRGBO(0, 0, 0, at((i / steps * 2 - 1) * half)),
      ],
      stops: [for (var i = 0; i <= steps; i++) i / steps],
    ).createShader(rect);
    _shades[this] = (rect, shader);
    return shader;
  }

  @override
  bool operator ==(Object other) =>
      other is WheelFade && listEquals(other.stops, stops);

  @override
  int get hashCode => Object.hashAll(stops);
}
