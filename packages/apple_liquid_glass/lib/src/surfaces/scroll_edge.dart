import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:apple_liquid_glass/src/surfaces/renderer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

export 'package:apple_liquid_glass/motion/widgets.dart'
    show RenderMotionFollowMixin;
export 'package:liquid_glass_renderer/painting.dart'
    show
        LiquidGlassFrostBand,
        LiquidGlassHardFrostBand,
        LiquidGlassSoftFrostBand;

/// The numbers of iOS 27's scroll edge effect.
///
/// Radii come to Gaussian sigmas by [blurSigmaOf].
///
/// Measured layer by layer on the iOS 27.2 simulator (bars passport, "Scroll
/// edge pocket: how UIKit's pocket settings produce the measured bands" and
/// "Scroll edge pocket, measured layer by layer").
@internal
abstract final class ScrollEdgeTuning() {
  /// The longest the soft band dissolves over past the system's own inset
  /// at its edge, in points.
  static const double softPocket = 120;

  /// Where a soft band [frame] points long, over [system] points of the
  /// system's own inset at its edge, starts to dissolve and is gone, as
  /// fractions of the band from its edge.
  ///
  /// It dissolves over a pocket of min(system + 120, frame), whole for system /
  /// (system + 120) of it, on the ease its frost dissolves by.
  static ({double start, double end}) softFade(
    double frame, {
    required double system,
  }) {
    if (frame <= 0) return (start: 0, end: 1);
    final pocket = math.min(system + softPocket, frame);
    final whole = pocket * system / (system + softPocket);
    return (start: whole / frame, end: pocket / frame);
  }

  /// The sigma, in points, of UIKit's scroll edge blur of [radius]: the
  /// spread of its kernel, linear between radii a quarter apart, from 0 to
  /// 2.5.
  ///
  /// UIKit's blur mixes two levels of a pyramid by the radius, so the sigma
  /// does not follow the radius in proportion, and no one Gaussian matches
  /// it: the spread, which a mix of levels holds by its variance, is fitted
  /// to a step under the blur on the iOS 27.2 simulator, less the capture's
  /// own 0.44 point. Fine texture keeps more contrast under the mix than
  /// under a Gaussian of this sigma: stripes of 12 points keep 0.17 of theirs
  /// under radius 2, where the Gaussian leaves 0.12.
  static double blurSigmaOf(double radius) {
    final along = radius.clamp(0.0, 2.5) * 4;
    final stop = math.min(along.floor(), _sigmas.length - 2);
    return _sigmas[stop] + (_sigmas[stop + 1] - _sigmas[stop]) * (along - stop);
  }

  static const _sigmas = [
    0, 0.620, 1.041, 1.346, 1.776, 2.359, //
    2.866, 3.321, 3.835, 4.388, 4.940,
  ];

  /// How the blur of [radius] narrows as the band's mask scales its radius
  /// down: the sigma at the radius times the mask, over the sigma at the
  /// radius.
  static LiquidGlassFrostTaper taperOf(double radius) {
    final whole = blurSigmaOf(radius);
    double at(double mask) => blurSigmaOf(radius * mask) / whole;
    return LiquidGlassFrostTaper(
      atZero: at(0),
      atQuarter: at(0.25),
      atHalf: at(0.5),
      atThreeQuarters: at(0.75),
    );
  }

  /// The blur radius of the soft band.
  static const double softBlur = 1.5;

  /// The wide blur both bands mix into their own: 30.2 points, which each
  /// channel moves toward by 0.6 where it is lighter and by 0.4 where it is
  /// darker, then covers 0.25 of. It holds all across a hard band and falls
  /// with a soft band's mask.
  ///
  /// Under a hard band whose mask is whole, 12 point stripes keep 0.034 of
  /// their contrast where the blur alone leaves 0.086, and a step lightens by
  /// 0.075 of its height. The fill reads nothing past the band and weighs
  /// what it reads inside as a whole. Measured on the iOS 27.2 simulator.
  static const fill = LiquidGlassFrostFill(
    sigma: 30.2,
    lighten: 0.6,
    darken: 0.4,
    cover: 0.25,
  );

  /// The blur radius of a hard band whose bar, past the system's own (the
  /// status bar at a full-screen top), is [bar] long: 2 + (b - 54) / 88, from
  /// 2 to 2.5, at either edge.
  static double hardBlurOf(double bar) => (2 + (bar - 54) / 88).clamp(2.0, 2.5);

  /// How far from its inner side a hard band's mask falls, in points.
  static const double hardRamp = 64;

  /// What a hard band's mask falls to at its inner side: UIKit's eases down
  /// to 63 / 255 there.
  static const double hardFloor = 0.25;

  /// Where the mask of a hard band [pocket] points long, over [system] points
  /// of the system's own inset at its edge, starts to fall, as a fraction of
  /// the band from its edge: whole down to max(system, pocket - 64) / pocket,
  /// then down to [hardFloor] at the inner side. The mask scales the blur's
  /// radius ([taperOf]); the [fill], the saturation, the added brightness and
  /// the fade hold all across.
  ///
  /// A pocket no longer than the system's inset stays whole.
  ///
  /// NEAR: UIKit's mask eases in and out as Core Animation does; the mask
  /// falls on the ease of the soft band's ([LiquidGlassFrostBand.soft]),
  /// within 6.5 of 255. Where shader filters do not run, the mask is how
  /// much of one blur shows over the sharp content under it.
  static double hardFrostStart(double pocket, {required double system}) =>
      pocket <= 0
      ? 1
      : math.min(1, math.max(system, pocket - hardRamp) / pocket);

  /// The saturation of the content under the hard band.
  static const double hardSaturation = 1.25;

  /// The brightness added under the hard band, as a share of full
  /// intensity.
  static const double hardLighten = 0.03;

  /// How far the content fades toward the background: 0.5 in light and 0.6 in
  /// dark.
  static double fade(Brightness brightness) =>
      brightness == Brightness.dark ? 0.6 : 0.5;

  /// The hairline of the hard band: black or white at 10 percent.
  static Color hairline(Brightness brightness) => brightness == Brightness.dark
      ? const Color(0x1AFFFFFF)
      : const Color(0x1A000000);
}

/// The band of a scroll edge effect as [details] describe it, laid out at its
/// edge of the scroll view: the bar's extent, and for the soft effect
/// [softReach] past it, no farther than [ScrollEdgeTuning.softPocket] past the
/// system's own inset, but under Reduce Transparency, where both effects cover
/// the bar alone.
///
/// [paint] draws the band.
///
/// See also:
///
///  * [GlassScrollEdgeDetails], the effect it lays out.
///  * [RenderGlassScrollEdge], the render object that draws its fade.
class const GlassScrollEdgeBand({
  /// What to draw.
  required final GlassScrollEdgeDetails details,

  /// The render object widget that draws the band.
  required final Widget paint,
  super.key,
}) extends StatelessWidget {
  /// Lays [paint] out where the band of [details] lies.
  this;

  /// How far the soft band reaches past its bar, as on iOS 27, for content
  /// that must stand clear of it, such as a banner scrolled into view below
  /// the status bar.
  ///
  /// The band ends there or [ScrollEdgeTuning.softPocket] past the system's
  /// own inset, whichever comes first: 156 points inline and 182 under a bar
  /// with a prompt at the top of a full-screen scroll view, 120 over a
  /// floating toolbar or tab bar at the bottom.
  ///
  /// Measured on the iOS 27.2 simulator (bars passport, "Scroll edge pocket,
  /// measured layer by layer").
  static const double softReach = 40;

  @override
  Widget build(BuildContext context) {
    final top = details.edge == AxisDirection.up;
    final overhangs =
        !details.hard && !GlassTraits.of(context).reduceTransparency;
    return IgnorePointer(
      child: Align(
        alignment: top ? Alignment.topCenter : Alignment.bottomCenter,
        child: SizedBox(
          height: overhangs
              ? math.min(
                  details.extent + softReach,
                  details.systemExtent + ScrollEdgeTuning.softPocket,
                )
              : details.extent,
          width: double.infinity,
          child: paint,
        ),
      ),
    );
  }
}

/// The flat scroll edge effect: the content under the band dissolves toward the
/// background, and the hard effect draws its hairline, with no blur; under
/// Reduce Transparency the background covers the band whole over its hairline,
/// as UIKit draws both effects there.
///
/// Every renderer draws it unless it draws its own.
@internal
class const FlatScrollEdge({
  /// What to draw.
  required final GlassScrollEdgeDetails details,
  super.key,
}) extends StatelessWidget {
  /// Creates the effect [details] describe.
  this;

  @override
  Widget build(BuildContext context) {
    final traits = GlassTraits.of(context);
    return GlassScrollEdgeBand(
      details: details,
      paint: _FlatEdgePaint(
        details: details,
        brightness: traits.brightness,
        devicePixelRatio: traits.viewPixelRatio,
        reduceTransparency: traits.reduceTransparency,
      ),
    );
  }
}

class const _FlatEdgePaint({
  required final GlassScrollEdgeDetails details,
  required final Brightness brightness,
  required final double devicePixelRatio,
  required final bool reduceTransparency,
}) extends LeafRenderObjectWidget {
  @override
  RenderGlassScrollEdge createRenderObject(BuildContext context) =>
      RenderGlassScrollEdge(
        details: details,
        brightness: brightness,
        devicePixelRatio: devicePixelRatio,
        reduceTransparency: reduceTransparency,
      )..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderGlassScrollEdge renderObject,
  ) {
    renderObject.details = details;
    renderObject.brightness = brightness;
    renderObject.devicePixelRatio = devicePixelRatio;
    renderObject.reduceTransparency = reduceTransparency;
    renderObject.following = followsMotion(context);
  }
}

/// The fade toward the background and the hairline of a scroll edge effect,
/// faded as one by its presence through an opacity layer.
///
/// A renderer that blurs the band extends it, drawing the fade inside its blur
/// ([paintBand]) and updating its own layers in place ([updateBand]).
///
/// See also:
///
///  * [GlassScrollEdgeBand], the widget that lays its band out.
///  * [GlassScrollEdgeDetails], what it draws.
class RenderGlassScrollEdge({
  required var GlassScrollEdgeDetails _details,
  required var Brightness _brightness,
  required var double _devicePixelRatio,
  var bool _reduceTransparency = false,
}) extends RenderBox with RenderMotionFollowMixin {
  /// Creates the band.
  this {
    _hear();
  }

  final _fade = LayerHandle<OpacityLayer>();
  double? _painted;

  /// What to draw.
  GlassScrollEdgeDetails get details => _details;
  set details(GlassScrollEdgeDetails value) {
    if (value == _details) return;
    if (attached && value.mask != _details.mask) {
      _details.mask?._leave(this);
      value.mask?._join(this);
    }
    _details = value;
    value.mask?._changed();
    _hear();
    markNeedsPaint();
  }

  /// The brightness the fade and hairline follow.
  Brightness get brightness => _brightness;
  set brightness(Brightness value) {
    if (value == _brightness) return;
    _brightness = value;
    _details.mask?._changed();
    markNeedsPaint();
  }

  /// The device pixels per logical pixel of the view, which the hairline
  /// is one of.
  double get devicePixelRatio => _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  /// Whether the band is drawn as under Reduce Transparency ([bandAt]).
  bool get reduceTransparency => _reduceTransparency;
  set reduceTransparency(bool value) {
    if (value == _reduceTransparency) return;
    _reduceTransparency = value;
    _details.mask?._changed();
    markNeedsPaint();
  }

  /// How present the effect is now, 0 to 1.
  double get presence => _details.presence.value.clamp(0.0, 1.0);

  /// The band as it paints now: its box, grown past its far edge by the
  /// details' reach.
  @protected
  Size get bandSize => Size(
    size.width,
    size.height + math.max(0, _details.reach?.value ?? 0),
  );

  /// The band at [presence] as the glass renderer's values describe it: the
  /// blur of the content under it (UIKit's hard or soft radius as a Gaussian
  /// sigma, narrowing as the band's mask scales the radius down), the
  /// saturation and added brightness under the hard band, the color the
  /// content fades toward (the background at UIKit's fade for the
  /// brightness), the hard band's hairline, where along the soft band its
  /// mask starts to fall and where the hard band's mask starts to fall to its
  /// floor ([ScrollEdgeTuning.hardFrostStart]).
  ///
  /// The flat effect paints its fade and hairline; a renderer that blurs the
  /// band draws all of it.
  ///
  /// Under Reduce Transparency UIKit draws either effect as the hard band with
  /// no blur, the background whole over it and the hairline at its side.
  ///
  /// Measured on the iOS 27.2 simulator under Reduce Transparency: white or
  /// black to the bar's edge, then one pixel at 230 or 25.
  @protected
  LiquidGlassFrostBand bandAt(double presence) => _reduceTransparency
      ? LiquidGlassFrostBand.hard(
          sigma: 0,
          edge: _details.edge,
          fadeColor: _details.background,
          lineColor: ScrollEdgeTuning.hairline(_brightness),
          saturation: 1,
          lighten: 0,
          presence: presence,
        )
      : _details.hard
      ? _hard(presence)
      : _soft(presence);

  LiquidGlassFrostBand _hard(double presence) {
    final radius = ScrollEdgeTuning.hardBlurOf(
      bandSize.height - _details.systemExtent,
    );
    return LiquidGlassFrostBand.hard(
      sigma: ScrollEdgeTuning.blurSigmaOf(radius),
      taper: ScrollEdgeTuning.taperOf(radius),
      fill: ScrollEdgeTuning.fill,
      edge: _details.edge,
      fadeColor: _fadeColor,
      lineColor: ScrollEdgeTuning.hairline(_brightness),
      saturation: ScrollEdgeTuning.hardSaturation,
      lighten: ScrollEdgeTuning.hardLighten,
      frostStart: ScrollEdgeTuning.hardFrostStart(
        bandSize.height,
        system: _details.systemExtent,
      ),
      frostFloor: ScrollEdgeTuning.hardFloor,
      presence: presence,
    );
  }

  LiquidGlassFrostBand _soft(double presence) {
    final fade = ScrollEdgeTuning.softFade(
      bandSize.height,
      system: _details.systemExtent,
    );
    return LiquidGlassFrostBand.soft(
      sigma: ScrollEdgeTuning.blurSigmaOf(ScrollEdgeTuning.softBlur),
      taper: ScrollEdgeTuning.taperOf(ScrollEdgeTuning.softBlur),
      fill: ScrollEdgeTuning.fill,
      edge: _details.edge,
      fadeColor: _fadeColor,
      fadeStart: fade.start,
      fadeEnd: fade.end,
      presence: presence,
    );
  }

  /// How much of the content the band takes at its edge while the effect is
  /// [presence] present, 0 to 1: UIKit's half in light and 0.6 in dark, which
  /// leave the rest to show under the bar, and all of it under Reduce
  /// Transparency.
  ///
  /// The background covers that much of the content, and on glass
  /// ([GlassScrollEdgeDetails.mask]) the content itself fades by it. [bandAt]
  /// says where along the band it falls.
  @protected
  double fadeAt(double presence) => _reduceTransparency
      ? presence
      : ScrollEdgeTuning.fade(_brightness) * presence;

  Color get _fadeColor {
    final background = _details.background;
    return background.withValues(alpha: background.a * fadeAt(1));
  }

  // A presence change between two visible values updates the layers it
  // already has, without painting; appearing or vanishing paints.
  void _presenceChanged() {
    final presence = this.presence;
    final painted = _painted;
    if (presence == painted) return;
    _details.mask?._changed();
    final fade = _fade.layer;
    if (painted == null ||
        painted <= 0.001 ||
        presence <= 0.001 ||
        fade == null ||
        !updateBand(presence)) {
      markNeedsPaint();
      return;
    }
    _painted = presence;
    fade.alpha = Color.getAlphaFromOpacity(presence);
    markNeedsCompositedLayerUpdate();
  }

  /// Updates the layers a subclass drew around the fade to [presence], and
  /// says whether it could without painting.
  @protected
  bool updateBand(double presence) => true;

  /// Drops the layers a subclass drew around the fade.
  @protected
  void dropBand() {}

  void _hear() => motionFollow.hear([
    (_details.presence, _presenceChanged),
    if (_details.reach case final reach?) (reach, markNeedsPaint),
  ]);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _details.mask?._join(this);
  }

  @override
  void detach() {
    _details.mask?._leave(this);
    super.detach();
  }

  @override
  void dispose() {
    _drop();
    super.dispose();
  }

  // The fade this band lays over the content of its details' mask: where, in
  // [content]'s coordinates, and the shader that fades the content there by
  // the band's fade at its presence; null while the band does not show.
  ({Rect rect, Shader shader})? _contentFade(RenderObject content) {
    final presence = this.presence;
    if (presence <= 0.001 || !hasSize) return null;
    final rect = MatrixUtils.transformRect(
      transformBetween(this, content),
      Offset.zero & bandSize,
    );
    return (
      rect: rect,
      shader: bandAt(presence).fadeShader(
        Offset.zero & rect.size,
        Color.fromRGBO(0, 0, 0, fadeAt(presence)),
      ),
    );
  }

  void _drop() {
    dropBand();
    _fade.layer = null;
  }

  @override
  bool get sizedByParent => true;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  bool get isRepaintBoundary => true;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.biggest;

  @override
  bool hitTestSelf(Offset position) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    final presence = this.presence;
    _painted = presence;
    if (presence <= 0.001) {
      _drop();
      return;
    }
    paintBand(context, offset, presence, paintFade);
  }

  /// Paints the band at [presence]: by default only [fade], the fade and
  /// hairline.
  @protected
  void paintBand(
    PaintingContext context,
    Offset offset,
    double presence,
    PaintingContextCallback fade,
  ) {
    dropBand();
    fade(context, offset);
  }

  /// Paints the fade and the hairline in an opacity layer of the effect's
  /// presence.
  @protected
  void paintFade(PaintingContext context, Offset offset) {
    final box = offset & bandSize;
    _fade.layer = context.pushOpacity(
      offset,
      Color.getAlphaFromOpacity(presence),
      (context, _) => bandAt(presence).paintOver(
        context.canvas,
        box,
        devicePixelRatio: _devicePixelRatio,
      ),
      oldLayer: _fade.layer,
    );
  }
}

/// The content a scroll view's bands lie over on glass, faded by each band
/// toward what lies under the content rather than toward a color: a floating
/// sheet's pocket shows the sheet's glass through the content scrolled under
/// its bar (iOS 27.2, the sheet passport).
///
/// A scroll view on glass makes one, hands it to its bands through
/// [GlassScrollEdgeDetails.mask] and wraps its content in a
/// [GlassScrollEdgeMasked] of it. Each band a [RenderGlassScrollEdge] draws
/// then fades the content under it by its own fade
/// ([LiquidGlassFrostBand.fadeShader]), asked for in the frame the content
/// paints.
final class GlassScrollEdgeMask() extends ChangeNotifier {
  /// Creates a mask no band has joined.
  this;

  final _edges = <RenderGlassScrollEdge>{};

  void _join(RenderGlassScrollEdge edge) {
    if (_edges.add(edge)) notifyListeners();
  }

  void _leave(RenderGlassScrollEdge edge) {
    if (_edges.remove(edge)) notifyListeners();
  }

  void _changed() => notifyListeners();
}

/// Paints [child] faded by the bands of [mask] that show over it, and dissolved
/// toward its [above] and [below] ends; plainly without any of them, so
/// content keeps its place whether it lies on glass.
///
/// A bar covers what a band leaves of the content at its edge. With no bar
/// there, as at the rim of a panel of glass around a list, rows would be cut at
/// what the band leaves: [above] and [below] dissolve them whole.
class const GlassScrollEdgeMasked({
  /// The bands' mask, or null for no band.
  required final GlassScrollEdgeMask? mask,

  /// How much of the content has scrolled past the top of [child], in points;
  /// null for a top the content does not dissolve toward.
  ///
  /// The content dissolves over as many points as have gone past, at most
  /// [GlassScrollEdgeBand.softReach], to nothing at the top. So nothing is cut
  /// there from the first point it scrolls, and content at its start shows
  /// whole.
  ///
  /// NEAR: the reach and the ease are those of iOS 27's soft band where no bar
  /// adds to it; iOS leaves half of the content at the end of the band, and
  /// what it draws at a rim with no bar is not measured.
  final ValueListenable<double>? above,

  /// How much of the content is left past the bottom of [child], in points, as
  /// [above] says for its top.
  final ValueListenable<double>? below,
  super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  /// Creates the masked content.
  this;

  @override
  RenderGlassScrollEdgeMasked createRenderObject(BuildContext context) =>
      RenderGlassScrollEdgeMasked(mask: mask, above: above, below: below);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderGlassScrollEdgeMasked renderObject,
  ) {
    renderObject
      ..mask = mask
      ..above = above
      ..below = below;
  }
}

/// Makes the layer a [RenderGlassScrollEdgeMasked] fades its content in: [old],
/// the layer it made the last frame, or a new one, holding the [fades] of
/// every band that shows over content clipped to [bounds].
@internal
typedef ScrollEdgeMaskLayer = ContainerLayer Function(
  ContainerLayer? old,
  List<({Rect rect, Shader shader})> fades,
  Rect bounds,
);

/// Makes the one layer every band's fade lies in
/// ([RenderGlassScrollEdgeMasked]), where the liquid renderers' composer is
/// installed: a shader mask starts its pass empty, so a fill inside it that
/// reads its backdrop draws nothing, and the composer's layer reads the
/// backdrop into the pass while one does.
@internal
ScrollEdgeMaskLayer? layerOfScrollEdgeFades;

/// The render object of [GlassScrollEdgeMasked]: its child in one shader mask
/// layer for each band of [mask] that shows and each end the content dissolves
/// toward, each erasing the child as far as it fades it, or in one layer of
/// every fade where a renderer whose fills read the backdrop under the bands
/// made one ([layerOfScrollEdgeFades]).
class RenderGlassScrollEdgeMasked({
  required var GlassScrollEdgeMask? _mask,
  var ValueListenable<double>? _above,
  var ValueListenable<double>? _below,
}) extends RenderProxyBox with RenderMotionFollowMixin {
  /// Creates the masked content.
  this {
    _hear();
  }

  void _hear() => motionFollow.hear([
    if (_mask case final mask?) (mask, markNeedsPaint),
    if (_above case final above?) (above, _scrolled),
    if (_below case final below?) (below, _scrolled),
  ]);

  // How far the content dissolves from its top and its bottom, as painted.
  (double, double)? _dissolved;

  // Past its reach a dissolve stands still under a scroll.
  void _scrolled() {
    if (_dissolves != _dissolved) markNeedsPaint();
  }

  (double, double) get _dissolves => (_reachOf(_above), _reachOf(_below));

  // Content within half a point of its end is at it, as for the bands.
  static double _reachOf(ValueListenable<double>? past) {
    final points = past?.value ?? 0;
    return points > 0.5 ? math.min(points, GlassScrollEdgeBand.softReach) : 0;
  }

  final _layers = <LayerHandle<ShaderMaskLayer>>[];
  final _faded = LayerHandle<ContainerLayer>();

  /// The bands' mask, or null for no band.
  GlassScrollEdgeMask? get mask => _mask;
  set mask(GlassScrollEdgeMask? value) {
    if (identical(value, _mask)) return;
    _changed(() => _mask = value);
  }

  /// How much of the content has scrolled past the top, or null for a top it
  /// does not dissolve toward ([GlassScrollEdgeMasked.above]).
  ValueListenable<double>? get above => _above;
  set above(ValueListenable<double>? value) {
    if (value == _above) return;
    _changed(() => _above = value);
  }

  /// How much of the content is left past the bottom, or null for a bottom it
  /// does not dissolve toward ([GlassScrollEdgeMasked.below]).
  ValueListenable<double>? get below => _below;
  set below(ValueListenable<double>? value) {
    if (value == _below) return;
    _changed(() => _below = value);
  }

  void _changed(VoidCallback change) {
    final composited = _fades;
    change();
    if (_fades != composited) markNeedsCompositingBitsUpdate();
    _hear();
    markNeedsPaint();
  }

  bool get _fades => _mask != null || _above != null || _below != null;

  @override
  bool get alwaysNeedsCompositing => child != null && _fades;

  // Where the content dissolves [reach] points toward its end at [edge], and
  // the shader that erases it there; null while nothing has gone past it.
  ({Rect rect, Shader shader})? _dissolve(AxisDirection edge, double reach) {
    if (reach <= 0 || size.isEmpty) return null;
    final long = Size(size.width, math.min(reach, size.height));
    const erased = Color(0xFF000000);
    return (
      rect: edge == AxisDirection.up
          ? Offset.zero & long
          : Offset(0, size.height - long.height) & long,
      shader: LiquidGlassFrostBand.soft(
        sigma: 0,
        edge: edge,
        fadeColor: erased,
        fadeStart: 0,
      ).fadeShader(Offset.zero & long, erased),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final mask = _mask;
    final (above, below) = _dissolved = _dissolves;
    final fades = [
      if (mask != null)
        for (final edge in mask._edges)
          if (edge.attached) ?edge._contentFade(this),
      ?_dissolve(AxisDirection.up, above),
      ?_dissolve(AxisDirection.down, below),
    ];
    if (layerOfScrollEdgeFades case final make? when fades.isNotEmpty) {
      for (final handle in _layers) {
        handle.layer = null;
      }
      final layer = _faded.layer = make(
        _faded.layer,
        [
          for (final fade in fades)
            (rect: fade.rect.shift(offset), shader: fade.shader),
        ],
        offset & size,
      );
      context.pushLayer(
        layer,
        (context, offset) => super.paint(context, offset),
        offset,
      );
      return;
    }
    _faded.layer = null;
    for (var i = fades.length; i < _layers.length; i++) {
      _layers[i].layer = null;
    }
    _paintFrom(context, offset, fades, 0);
  }

  void _paintFrom(
    PaintingContext context,
    Offset offset,
    List<({Rect rect, Shader shader})> fades,
    int index,
  ) {
    if (index == fades.length) {
      super.paint(context, offset);
      return;
    }
    if (_layers.length == index) _layers.add(LayerHandle());
    final fade = fades[index];
    final layer = (_layers[index].layer ??= ShaderMaskLayer())
      ..shader = fade.shader
      ..maskRect = fade.rect.shift(offset)
      ..blendMode = BlendMode.dstOut;
    context.pushLayer(
      layer,
      (context, offset) => _paintFrom(context, offset, fades, index + 1),
      offset,
    );
  }

  @override
  void dispose() {
    for (final handle in _layers) {
      handle.layer = null;
    }
    _faded.layer = null;
    super.dispose();
  }
}
