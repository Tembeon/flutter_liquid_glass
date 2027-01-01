import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

/// The glow a finger raises on one glass shape, for
/// `LiquidGlassShapeFrame.glow`, in the shape's own space: the body the frame
/// draws, from its top left corner, so it moves and scales with the body.
///
/// A wash adds [wash] to every color channel and a spot multiplies the
/// channels by `1 + gain * exp(-0.5 * (r / sigma)^2)` at distance `r` from
/// [center], clamped at white. Both act on everything the glass shows,
/// inside its silhouette, and stay under the content painted after it, as
/// iOS lights a pressed glass surface: color matrices over the backdrop, the
/// spot equal to a color dodge whose white level is `1 - 1 / m` for its
/// multiplier `m`. The widget that owns the glass decides where and how
/// strongly it glows, frame by frame.
///
/// A glow draws when it has a wash, or a spot with a gain and a sigma; one
/// with neither is drawn as none. Each shape of a layer glows by its own
/// glow, cut to its own silhouette and faded by its visibility, so two
/// fingers on two shapes of one layer light both.
///
/// Flat glass, which reads nothing of what lies under it, adds its light to
/// its fill ([lightOver]): the spot does not brighten what shows through.
@immutable
final class LiquidGlassGlow {
  /// Creates a glow: a spot of [gain] and [sigma] at [center], a [wash], or
  /// both.
  const LiquidGlassGlow({
    this.center = Offset.zero,
    this.sigma = 0,
    this.gain = 0,
    this.wash = 0,
  });

  /// The center of the spot.
  final Offset center;

  /// The standard deviation of the spot's falloff.
  final double sigma;

  /// How much the spot brightens its center: there the channels are
  /// multiplied by `1 + gain`.
  final double gain;

  /// How much every color channel rises, in `[0, 1]` units.
  final double wash;

  /// What a flat body filled with [fill] is painted with once more to glow, in
  /// the body's own coordinates, or null where the glow adds nothing to it, as
  /// to opaque white.
  ///
  /// It adds the wash and what the spot makes of it and of [fill], at the
  /// body's [visibility], and reads nothing of what is drawn: the spot does not
  /// brighten what shows through a translucent [fill].
  Paint? lightOver(Color fill, {double visibility = 1}) {
    Color added(double gain) =>
        _addedTo(fill, gain: gain, wash: drawsWash ? wash * visibility : 0);
    final colors = [
      if (drawsSpot)
        for (var ring = 0; ring < _rings; ring++)
          added(gain * _spotAt(ring / _rings * _reach)),
      added(0),
    ];
    if (colors.every((color) => color.a == 0)) return null;
    final light = Paint()..blendMode = BlendMode.plus;
    if (drawsSpot) {
      light.shader = ui.Gradient.radial(center, sigma * _reach, colors, _stops);
    } else {
      light.color = colors.single;
    }
    return light;
  }

  // What the wash and a spot that multiplies by `1 + gain` add to [fill], its
  // alpha no more than the channels need.
  static Color _addedTo(
    Color fill, {
    required double gain,
    required double wash,
  }) {
    double by(double channel) {
      final shown = fill.a * channel;
      return math.min(wash * (1 + gain) + shown * gain, 1 - shown);
    }

    final (red, green, blue) = (by(fill.r), by(fill.g), by(fill.b));
    final most = math.max(red, math.max(green, blue));
    if (most <= 0) return fill.withValues(alpha: 0);
    return Color.from(
      alpha: most,
      red: red / most,
      green: green / most,
      blue: blue / most,
      colorSpace: fill.colorSpace,
    );
  }

  // How much of a spot is left [away] sigmas from its center.
  static double _spotAt(double away) => math.exp(-0.5 * away * away);

  // Past this many sigmas a spot lifts a channel by less than a level.
  static const double _reach = 3.5;

  // Between this many even rings a gradient holds a spot within a level.
  static const int _rings = 16;
  static final List<double> _stops = [
    for (var ring = 0; ring <= _rings; ring++) ring / _rings,
  ];

  @override
  bool operator ==(Object other) =>
      other is LiquidGlassGlow &&
      other.center == center &&
      other.sigma == sigma &&
      other.gain == gain &&
      other.wash == wash;

  @override
  int get hashCode => Object.hash(center, sigma, gain, wash);

  @override
  String toString() =>
      'LiquidGlassGlow(center: $center, sigma: $sigma, gain: $gain, '
      'wash: $wash)';
}

/// What of a [LiquidGlassGlow] draws.
@internal
extension DrawnGlowParts on LiquidGlassGlow {
  /// Whether the spot brightens anything: it has a gain and a sigma.
  bool get drawsSpot => gain > 0 && sigma > 0;

  /// Whether the wash raises the channels.
  bool get drawsWash => wash > 0;
}
