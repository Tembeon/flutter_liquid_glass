import 'package:flutter/foundation.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';

/// The optics of a lens iOS lifts out of a held control, [lift] of the way
/// lifted, over [resting], the optics of the glass it rests as, as on iOS 27.2.
///
/// At rest a small lens (a switch's or a slider's thumb) bends what lies
/// under it by 50 and blurs it by 6, and a large lens rests clear. Lifted, a
/// lens's edge bends by a share of its short side over a bevel of another
/// share, a lens that [pulls] reads its surroundings in by up to 9 points
/// over 36, and a large lens parts colours at its rim ([lensParting]). A lens
/// of no known short side keeps the bevel of the glass it rests as.
@internal
@immutable
final class GlassLensLaw implements GlassOpticsLaw {
  /// The law of a lens [lift] of the way lifted over [resting].
  const GlassLensLaw({
    required this.lift,
    required this.small,
    required this.pulls,
    required this.resting,
  });

  /// How far the lens is lifted, from 0 at rest to 1.
  final double lift;

  /// Whether the lens is a switch's or a slider's thumb.
  final bool small;

  /// Whether the lens pulls in its surroundings as it lifts.
  final bool pulls;

  /// The optics of the glass the lens rests as.
  final GlassOptics resting;

  /// How far a lifted lens reads its surroundings in at its edge, and how
  /// deep from the edge the pull reaches, in logical pixels.
  static const lensPull = (amount: 9.0, depth: 36.0);

  @override
  GlassOptics opticsAt(double? shortSide) {
    final l = lift.clamp(0.0, 1.0);
    final base = resting.copyWith(
      blur: small ? 6 * (1 - l) : 0,
      lens: resting.lens.copyWith(
        pull: pulls ? lensPull.amount * l : 0,
        pullDepth: pulls ? lensPull.depth : 0,
        dispersion: 0,
      ),
    );
    if (shortSide == null) {
      return small ? base.copyWith(refractionAmount: 50 * (1 - l)) : base;
    }
    final lifted = (small ? 0.3 : 0.15) * shortSide;
    final bevel = (small ? 0.18 : 0.1) * shortSide;
    final parting = small ? null : lensParting(shortSide, lift: l);
    return base.copyWith(
      refractionAmount: small ? 50 + (lifted - 50) * l : lifted * l,
      refractionHeight: small
          ? resting.refractionHeight + (bevel - resting.refractionHeight) * l
          : bevel,
      lens: base.lens.copyWith(
        aberration: parting?.amount ?? 0,
        aberrationDepth: lensParting(shortSide).depth,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GlassLensLaw &&
      other.lift == lift &&
      other.small == small &&
      other.pulls == pulls &&
      other.resting == resting;

  @override
  int get hashCode => Object.hash(lift, small, pulls, resting);
}

/// How far a lifted lens of short side [shortSide], lifted by [lift], parts
/// colours at its rim, in logical pixels (1/19 of the short side), and how
/// deep from the rim the parting fades to nothing (0.2 of it): the glass's
/// own and the content drawn over it alike.
@internal
({double amount, double depth}) lensParting(
  double shortSide, {
  double lift = 1,
}) => (amount: shortSide / 19 * lift, depth: 0.2 * shortSide);
