import 'package:apple_liquid_glass/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/rendering.dart';
import 'package:liquid_glass_renderer/widgets.dart';

/// How a lifted lens shows what it selects, as iOS 27 does.
///
/// As on the lifted tab bar and segmented control lenses of iOS 27.2: iOS draws
/// the selected look of the items over the lens's glass and moves it away from
/// the rim twice, each time along a quarter circle that is strongest at the
/// rim: first by the bend the lens gives its content, 0.2 of its short side
/// over 0.16 of it ([contentBend]), then by the bend the lift
/// adds, [liftBend] over [liftBendDepth] on every lens. So the rim of a tab
/// bar's lens shows what lies 14 points inside it, 4.2 points deep shows what
/// lies 8.4 points deep, the nearest to the rim that ever shows, and from 11.2
/// points deep everything shows in place. Both bends grow with the lift. Under
/// Reduce Transparency UIKit takes the lift's bend away and keeps the content's
/// own (iOS 27.2 simulator).
///
/// What the bends show is parted with the glass under it: the lens parts
/// the colors of everything inside its rim by the renderer's one law for
/// its glass (`LiquidGlassSettings.ios27Lens`), so a label that reaches the
/// rim spreads into its colors there the way the page behind the glass
/// does.
///
/// A renderer of an app's own reads it to bend what a lifted lens selects as
/// the package's renderers do; [LiquidLensContent] draws it with liquid
/// glass.
///
/// See also:
///
///  * [LiquidLensContent], which draws the bends over a lifted lens.
///  * `GlassLensShadowLaw`, the shadows of a lifted lens.
abstract final class GlassLensContentLaw() {
  /// How far the lift moves the content away from the rim, at the rim.
  static const double liftBend = 17.5;

  /// How deep from the rim [liftBend] reaches.
  static const double liftBendDepth = 11.2;

  /// How a lens of short side [shortSide], lifted by [lift], bends
  /// what it selects. A small lens bends none.
  static LiquidGlassContentBend contentBend(
    double shortSide, {
    required bool small,
    double lift = 1,
  }) => small
      ? const LiquidGlassContentBend(amount: 0, depth: 0)
      : LiquidGlassContentBend(
          amount: 0.2 * shortSide * lift,
          depth: 0.16 * shortSide,
        );

  /// The bends of a lens of short side [shortSide] lifted by
  /// [lift], from the one nearest the eye, under Reduce Transparency where
  /// [reduceTransparency] says so.
  static List<LiquidGlassContentBend> bends(
    double shortSide, {
    double lift = 1,
    bool reduceTransparency = false,
  }) {
    return [
      contentBend(shortSide, small: false, lift: lift),
      if (!reduceTransparency)
        LiquidGlassContentBend(amount: liftBend * lift, depth: liftBendDepth),
    ];
  }

  /// How deep from the rim lies what a lens of short side [shortSide],
  /// lifted by [lift], shows [depth] from its rim.
  static double shownDepth(
    double depth, {
    required double shortSide,
    double lift = 1,
    bool reduceTransparency = false,
  }) {
    var shown = depth;
    for (final bend in bends(
      shortSide,
      lift: lift,
      reduceTransparency: reduceTransparency,
    )) {
      shown = bend.shownDepth(shown);
    }
    return shown;
  }
}

/// Shows the content a control draws over a lifted lens by
/// [GlassLensContentLaw], through the renderer's [LiquidGlassBentContent]: one
/// offscreen pass the size of the lens while it is lifted, none at rest,
/// where the content is painted as it is.
///
/// Fidelity. The bend and the parting are iOS 27's laws, NEAR: both follow an
/// outline with circular corners, and the content is parted in a picture of its
/// own, every color covering the glass by what its own reads hold, where iOS
/// parts the content and the glass as one picture. The two agree wherever the
/// lens draws onto an opaque page; inside a layer that holds nothing under the
/// lens the content covers by its widest color. NEAR: UIKit lays the rim's
/// light and the inner shadow over the content; here the content lies over
/// them, which shows only where content reaches the rim.
///
/// A renderer reports it through `GlassSurfaceDetails.lensContent` while it
/// draws a selection lens's glass, and the control paints what it selects
/// through it; `LiquidGlassRenderer` does so for every lens that is not
/// small, wherever it draws full glass. Set [devicePixelRatio] and
/// [reduceTransparency] from the traits where the lens builds, and
/// [dispose] it with the lens.
///
/// See also:
///
///  * [GlassLensContentLaw], the bends it draws.
///  * [GlassLensContent], the seam a control paints its content through.
final class LiquidLensContent() implements GlassLensContent {
  /// Creates the content of one lens; it keeps a picture while the lens is
  /// lifted.
  this;

  /// The device pixels per logical pixel the content is drawn at.
  double devicePixelRatio = 1;

  /// Whether the content is bent as under Reduce Transparency.
  bool reduceTransparency = false;

  final _bent = LiquidGlassBentContent();

  /// Releases the last picture.
  void dispose() => _bent.dispose();

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required GlassFrame frame,
    required Size size,
    required PaintingContextCallback content,
  }) {
    final placed = frame.bodyIn(size);
    final body = placed.drawnRect;
    if (frame.lift <= GlassFrame.restingLift ||
        frame.outline != null ||
        body.isEmpty) {
      // A resting lens keeps no picture.
      _bent.dispose();
      return content(context, offset);
    }
    final lift = frame.drawnLift;
    final drawn = body.shift(offset);
    _bent.paint(
      context,
      offset,
      rect: drawn,
      radius: placed.drawnRadius,
      clip: placed.edgeInBox.shift(offset),
      bends: GlassLensContentLaw.bends(
        body.shortestSide,
        lift: lift,
        reduceTransparency: reduceTransparency,
      ),
      parting: liquidGlassLensOf(
        LiquidGlassSettings.ios27Lens(lift: lift),
        shortSide: drawn.shortestSide,
      ),
      devicePixelRatio: devicePixelRatio,
      content: content,
    );
  }
}
