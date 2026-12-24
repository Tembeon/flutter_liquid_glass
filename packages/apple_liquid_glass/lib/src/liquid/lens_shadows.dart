import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/liquid/lens_content.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

export 'package:apple_liquid_glass/surfaces.dart'
    show GlassLensKind, GlassSurfaceDetails;

/// The shadows iOS 27 gives a lifted lens: a ring shadow and a weak inner
/// shadow, and no drop shadow.
///
/// As on the lifted lenses of iOS 27.2 (tab bar, segmented control, switch,
/// slider); the lengths are the same on all four.
///
/// The ring shadow is black over the lens's glass and around it. It is a
/// band [ringWidth] wide just inside the lens's outline moved [ringDrop]
/// down, with a Gaussian edge of [sigma]: 2 pt inside the moved outline it
/// reaches 0.495 of its opacity. So it darkens the lens 10 pt under its top
/// and the page 6 pt under its bottom. Its opacity is [largeRing] on a
/// selection, and on a switch's or slider's thumb [smallRingDark] in dark
/// mode and [smallRingLight] in light mode. On the iPhone 16 Pro references
/// a slider's thumb over black shows 20 of 255 under the ring and 25 beside
/// it, and this law gives 20.4.
///
/// The inner shadow is black at [inner] inside the lens: the shadow the lens's
/// surroundings cast onto it from [innerDrop] above, with a Gaussian edge of
/// [sigma]. A selection bends it at the rim with what it selects
/// ([GlassLensContentLaw.contentBend]), which leaves a crescent under the top
/// that peaks 4 pt deep at 0.028. Its opacity, blur and offset are iOS
/// 27's; the shape it is cast from is our own.
///
/// A text field's loupe ([GlassLensKind.loupe]) has no ring here, since its
/// glass draws one of its own, and an inner shadow of [loupeInner] cast from
/// [loupeInnerDrop] above with a Gaussian edge of [loupeSigma], over its
/// glass and unbent, as on the iOS 27.2 simulator.
///
/// Both follow the lens's glass as it appears.
///
/// Fidelity. Both are near UIKit's, not identical. They shade by the
/// distance to an outline with circular corners, as UIKit does, between
/// points at most 1 pt apart in depth. UIKit draws the ring under what a
/// selection selects and under the rim light; here it lies over the glass,
/// which changes the rim by less than a level of 255. Approximation: UIKit
/// keeps a light bar over a white page brighter than white, so its shadows
/// change nothing there; here they darken it by up to 5 %.
///
/// See also:
///
///  * [GlassLensShadows], which draws them over a lens's glass.
///  * [GlassLensContentLaw], how a lifted lens shows what it selects.
abstract final class GlassLensShadowLaw() {
  /// How far down the outline the ring shadow follows is moved.
  static const double ringDrop = 8;

  /// The width of the ring shadow's band inside the moved outline.
  static const double ringWidth = 4;

  /// The Gaussian sigma of both shadows' edges.
  static const double sigma = 3;

  /// The ring shadow's opacity on a large lens, a selection.
  static const double largeRing = 0.1;

  /// The ring shadow's opacity on a small lens in dark mode.
  static const double smallRingDark = 0.4;

  /// The ring shadow's opacity on a small lens in light mode.
  static const double smallRingLight = 0.15;

  /// The inner shadow's opacity.
  static const double inner = 0.06;

  /// How far down the inner shadow is cast.
  static const double innerDrop = 7;

  /// The opacity of a loupe's inner shadow.
  static const double loupeInner = 0.065;

  /// How far down a loupe's inner shadow is cast.
  static const double loupeInnerDrop = 11 / 3;

  /// The Gaussian sigma of a loupe's inner shadow's edge.
  static const double loupeSigma = 20 / 3;

  /// The ring shadow's opacity on a lens of [kind] in [brightness]: none on
  /// a loupe.
  static double ringOpacity({
    required GlassLensKind kind,
    required Brightness brightness,
  }) => switch (kind) {
    GlassLensKind.selection => largeRing,
    GlassLensKind.switchThumb || GlassLensKind.sliderThumb =>
      brightness == Brightness.dark ? smallRingDark : smallRingLight,
    GlassLensKind.loupe => 0,
  };

  /// How much of the ring shadow's opacity shows [depth] inside the moved
  /// outline (negative outside it).
  static double ringAt(double depth) =>
      _phi(depth / sigma) - _phi((depth - ringWidth) / sigma);

  /// How much of the inner shadow's opacity shows where the lens's outline
  /// moved down by [innerDrop] is [depth] inside (negative outside), with an
  /// edge of [sigma].
  @pragma('vm:prefer-inline')
  static double innerAt(double depth, {double sigma = sigma}) =>
      _phi(-depth / sigma);
}

// The standard normal distribution function, by Abramowitz and Stegun's
// formula 7.1.26 for the error function (error under 1.5e-7). Inlined, as is
// [_depthIn]: a lens that grows asks them at some thousand points a frame,
// and a double that crosses a call is boxed.
@pragma('vm:prefer-inline')
double _phi(double x) {
  final z = x.abs() / math.sqrt2;
  final t = 1 / (1 + 0.3275911 * z);
  final poly =
      t *
      (0.254829592 +
          t *
              (-0.284496736 +
                  t * (1.421413741 + t * (-1.453152027 + t * 1.061405429))));
  final erf = 1 - poly * math.exp(-z * z);
  return x >= 0 ? 0.5 * (1 + erf) : 0.5 * (1 - erf);
}

// How deep the point [x], [y] lies inside a box [halfWidth] and [halfHeight]
// from its middle to its edges, at the origin, with circular corners of
// [radius]; negative outside.
@pragma('vm:prefer-inline')
double _depthIn(
  double halfWidth,
  double halfHeight,
  double radius,
  double x,
  double y,
) {
  final qx = (x - halfWidth).abs() - halfWidth + radius;
  final qy = (y - halfHeight).abs() - halfHeight + radius;
  // Past both centers of a corner it is a distance, else the nearer edge's.
  if (qx <= 0) return qy <= 0 ? radius - (qx > qy ? qx : qy) : radius - qy;
  if (qy <= 0) return radius - qx;
  return radius - math.sqrt(qx * qx + qy * qy);
}

/// Draws the shadows of the lifted lens [details] describes over its glass
/// ([GlassLensShadowLaw]), in the brightness of the [GlassTraits] where it
/// builds. It paints nothing at rest.
///
/// A renderer of an app's own stacks it over a lens's lifted glass, as
/// `LiquidGlassRenderer` does, so its lenses shade as the package's
/// ([LiquidLensContent] shows an example).
class const GlassLensShadows({
  /// The lens body whose shadows it draws: its frame, and what lens it is
  /// ([GlassLens.kind]).
  required final GlassSurfaceDetails details,
  super.key,
}) extends LeafRenderObjectWidget {
  /// Creates the shadows of the lens [details] describes.
  this;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderGlassLensShadows(
        frame: details.frame,
        kind: details.lens.kind,
        brightness: GlassTraits.of(context).brightness,
      )..following = followsMotion(context);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as RenderGlassLensShadows)
      ..frame = details.frame
      ..kind = details.lens.kind
      ..brightness = GlassTraits.of(context).brightness
      ..following = followsMotion(context);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      DiagnosticsProperty<GlassSurfaceDetails>('details', details),
    );
  }
}

/// Paints [GlassLensShadows].
@internal
class RenderGlassLensShadows({
  required var ValueListenable<GlassFrame> _frame,
  required var GlassLensKind _kind,
  required var Brightness _brightness,
}) extends RenderBox with RenderMotionFollowMixin {
  /// Creates the render object of [GlassLensShadows].
  this {
    _hear();
  }

  /// The lens's frame.
  ValueListenable<GlassFrame> get frame => _frame;
  set frame(ValueListenable<GlassFrame> value) {
    if (identical(value, _frame)) return;
    _frame = value;
    _hear();
    markNeedsPaint();
  }

  /// What lens it is.
  GlassLensKind get kind => _kind;
  set kind(GlassLensKind value) {
    if (value == _kind) return;
    _kind = value;
    // The inner shadow's bend, edge and drop are inputs its mesh does not
    // key on.
    _inner?.dispose();
    _inner = null;
    markNeedsPaint();
  }

  /// The appearance the lens is drawn in.
  Brightness get brightness => _brightness;
  set brightness(Brightness value) {
    if (value == _brightness) return;
    _brightness = value;
    markNeedsPaint();
  }

  void _hear() => motionFollow.hear([(_frame, _changed)]);

  bool _painted = false;
  _Shade? _ring;
  _Shade? _inner;

  static double _shownOf(GlassFrame frame) =>
      frame.outline != null || frame.shape is LiquidPathShape
      ? 0
      : frame.lensVisibility;

  void _changed() {
    if (_painted || _shownOf(_frame.value) > 0) markNeedsPaint();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  // Three sigma past the band on either side: under 0.2 % of the opacity.
  static const double _ringOutside = 3 * GlassLensShadowLaw.sigma;
  static const double _ringInside =
      GlassLensShadowLaw.ringWidth + 3 * GlassLensShadowLaw.sigma;

  @override
  Rect get paintBounds {
    final bounds = Offset.zero & size;
    final frame = _frame.value;
    if (_shownOf(frame) <= 0 || _kind == GlassLensKind.loupe) return bounds;
    return bounds.expandToInclude(
      GlassBody.of(frame, size).drawnRect
          .shift(const Offset(0, GlassLensShadowLaw.ringDrop))
          .inflate(_ringOutside),
    );
  }

  @override
  void dispose() {
    _ring?.dispose();
    _inner?.dispose();
    _ring = _inner = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final frame = _frame.value;
    final shown = _shownOf(frame);
    _painted = shown > 0;
    if (!_painted) return;
    final placed = GlassBody.of(frame, size);
    final body = placed.drawnRect;
    if (body.isEmpty) return;
    final box = body.size;
    final half = box.shortestSide / 2;
    final radius = placed.drawnRadius;
    final canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);

    final ringOpacity =
        GlassLensShadowLaw.ringOpacity(kind: _kind, brightness: _brightness) *
        shown;
    if (ringOpacity > 0) {
      _paintRing(canvas, body, box, radius, half, ringOpacity);
    }

    final loupe = _kind == GlassLensKind.loupe;
    final innerOpacity =
        (loupe ? GlassLensShadowLaw.loupeInner : GlassLensShadowLaw.inner) *
        shown;
    var inner = _inner;
    if (inner == null || !inner.fits(box, radius, innerOpacity)) {
      inner?.dispose();
      final sigma = loupe
          ? GlassLensShadowLaw.loupeSigma
          : GlassLensShadowLaw.sigma;
      final drop = loupe
          ? GlassLensShadowLaw.loupeInnerDrop
          : GlassLensShadowLaw.innerDrop;
      final bend = loupe
          ? null
          : GlassLensContentLaw.contentBend(
              box.shortestSide,
              small: _kind.small,
            );
      final deepest = math.min(
        half,
        math.max(drop + 3 * sigma, bend?.depth ?? 0),
      );
      inner = _inner = _Shade(
        box,
        radius,
        opacity: innerOpacity,
        depths: [
          // One ring outside, so the clip and not the mesh draws the edge.
          -1,
          // The bend is steep at the rim.
          for (var d = 0.0; d < 3 && d < deepest; d += 0.5) d,
          for (var d = 3.0; d < deepest; d++) d,
          deepest,
        ],
        shade: (ring, depth, shares) {
          final inside = math.max<double>(depth, 0);
          final bent = bend == null ? 0.0 : bend.shownDepth(inside) - inside;
          final LiquidGlassOutlineRings(:x, :y, :normalX, :normalY) = ring;
          final halfWidth = box.width / 2;
          final halfHeight = box.height / 2;
          for (var c = 0; c < shares.length; c++) {
            shares[c] = GlassLensShadowLaw.innerAt(
              _depthIn(
                halfWidth,
                halfHeight,
                radius,
                x[c] - normalX[c] * bent,
                y[c] - normalY[c] * bent - drop,
              ),
              sigma: sigma,
            );
          }
        },
      );
    }
    canvas.clipPath(placed.edgeInBox);
    inner.paint(canvas, body.topLeft);
    canvas.restore();
  }

  void _paintRing(
    Canvas canvas,
    Rect body,
    Size box,
    double radius,
    double half,
    double ringOpacity,
  ) {
    var ring = _ring;
    if (ring == null || !ring.fits(box, radius, ringOpacity)) {
      ring?.dispose();
      ring = _ring = _Shade(
        box,
        radius,
        opacity: ringOpacity,
        depths: [
          for (var d = -_ringOutside; d < _ringInside && d < half; d++) d,
          math.min(_ringInside, half),
        ],
        shade: (ring, depth, shares) => shares.fillRange(
          0,
          shares.length,
          GlassLensShadowLaw.ringAt(depth),
        ),
      );
    }
    ring.paint(
      canvas,
      body.topLeft + const Offset(0, GlassLensShadowLaw.ringDrop),
    );
  }
}

/// A black shade over rings at fixed depths from the outline of a rounded
/// box, as one mesh colored at its vertices: no blur and no layer.
final class _Shade._(
  final Size _size,
  final double _radius,
  final double _opacity,
  final ui.Vertices _vertices,
) {
  /// The shade of a box of [size] with circular corners of [radius], whose
  /// share of [opacity] at each point of a ring [shade] writes into the
  /// shares, given the ring and its depth inside the outline (negative
  /// outside). It is sampled on rings at [depths], which rise and stay
  /// within half the box's short side.
  factory _Shade(
    Size size,
    double radius, {
    required double opacity,
    required List<double> depths,
    required void Function(
      LiquidGlassOutlineRings ring,
      double depth,
      Float64List shares,
    )
    shade,
  }) {
    final outline = LiquidGlassOutlineRings(size, radius);
    final columns = outline.columns;
    final shares = Float64List(columns);
    final rings = depths.length;
    final positions = Float32List(columns * rings * 2);
    final colors = Int32List(columns * rings);
    final LiquidGlassOutlineRings(:x, :y) = outline;
    var vertex = 0;
    for (final depth in depths) {
      outline.moveTo(depth);
      shade(outline, depth, shares);
      for (var c = 0; c < columns; c++, vertex++) {
        positions[vertex * 2] = x[c];
        positions[vertex * 2 + 1] = y[c];
        // A share of an opacity lies between 0 and 1.
        colors[vertex] = (shares[c] * opacity * 255 + 0.5).toInt() << 24;
      }
    }
    return _Shade._(
      size,
      radius,
      opacity,
      ui.Vertices.raw(
        ui.VertexMode.triangles,
        positions,
        colors: colors,
        indices: outline.indices(rings),
      ),
    );
  }

  /// Whether this is the shade of a box of [size] with corners of [radius]
  /// at [opacity].
  bool fits(Size size, double radius, double opacity) =>
      size == _size && radius == _radius && opacity == _opacity;

  void dispose() => _vertices.dispose();

  /// Paints the shade of a box whose top left is [origin].
  void paint(Canvas canvas, Offset origin) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.drawVertices(_vertices, BlendMode.dst, Paint());
    canvas.restore();
  }
}
