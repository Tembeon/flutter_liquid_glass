import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/in_place.dart';
import 'package:apple_liquid_glass/src/foundation/touch_glow.dart';
import 'package:apple_liquid_glass/src/surfaces/body_content.dart';
import 'package:apple_liquid_glass/src/surfaces/press_dim.dart';
import 'package:apple_liquid_glass/src/surfaces/renderer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

export 'package:liquid_glass_renderer/painting.dart'
    show debugPaintFlatGlassApart;

part 'package:apple_liquid_glass/src/surfaces/flat_group.dart';

/// The flat renderer: a fill per role and glass, a hairline rim on all but a
/// track and a resting lens or knob, a soft shadow under floating roles; no
/// backdrop reads.
///
/// A finger's glow ([GlassFrame.glow]) lights a control, a panel or a bar by
/// the law of glass: the wash on all of the body, the spot on its fill alone,
/// not on what shows through. An opaque white body has no room for it, as on
/// iOS under Reduce Transparency. A track, a lens and a knob do not glow.
///
/// A lens or knob is a platter that rests on the shadow its control gives it
/// ([GlassLens.restingShadow]), and fades and gains a rim as it lifts. Untinted
/// it is white, and a selection in the dark UIKit's translucent gray.
///
/// The fills, rims and shadows are an approximation of the glass's average
/// look, not a measurement. A track is a plain fill on every renderer;
/// untinted, it takes iOS systemFill, a default no control measured.
///
/// Under Reduce Transparency the body of a control, panel or bar is opaque:
/// the renderer's own fill at full alpha, with a tint, the glass's or a
/// frame's, laid over it at its own alpha. That is a rule, not a
/// measurement: liquid glass under the setting shades a wide blur of what
/// lies under it, which no flat color stands for, and clear glass keeps a
/// quarter of a fill there where flat glass has nothing to blur. A track
/// keeps its fill, and a lens or knob its look, as liquid glass keeps a
/// lifted lens under the setting.
///
/// Increase Contrast leaves the fills, rims and shadows as they are: no
/// measured border under the setting is recorded. The flat renderer
/// answers it through the colors that hold contrast values: the text and
/// symbols on its bodies, an untinted track's systemFill and the focus
/// ring, which turns opaque.
///
/// A shadow is Impeller's analytic blur of the body's shape, clipped to the
/// outside of the body so a translucent body shows what is under it. It takes
/// no offscreen passes, and differs from a Gaussian blur of the body's path by
/// at most 6 of 255 levels, 2 on average, at 2.625 and 3 device pixels per
/// point. A body with an outline blurs its path offscreen.
///
/// The bodies of a `GlassGroup` that merges fuse where liquid glass fuses them,
/// into one of the same outline: its fill, its rim and its shadow are drawn in
/// one piece. Bodies of one color, tinted or not, take no offscreen pass for
/// it; where they differ, the fill mixes across the neck, in a pass for each
/// of the three that differs. A lens and a track fuse with none, nor does a
/// body with an outline of its own, or one that blurs. Under an opacity, a
/// [MotionVeil] or a clip they fuse with those in the same one. Bodies of such
/// a group that lie over each other and do not fuse, as clear glass and regular
/// do not, lie under the content of both.
///
/// A body whose control is focused from the keyboard draws Flutter's
/// Cupertino focus ring outside its shape, and a hovered one a pressed
/// body's wash at half strength over it
/// ([GlassSurfaceDetails.statesListenable]).
///
/// It is the renderer of glass with no `GlassRendererScope` above, and it
/// draws without liquid glass: no shader, no backdrop read.
///
/// See also:
///
///  * [GlassRenderer], the seam it fills.
///  * `LiquidGlassRenderer`, which draws liquid glass.
///  * `FakeGlassRenderer`, which blurs and lights without bending.
final class const FlatGlassRenderer() extends GlassRenderer {
  /// Creates the flat renderer.
  this;

  @override
  Widget buildSurface(BuildContext context, GlassSurfaceDetails details) =>
      buildHighlights(context, details, FlatGlassSurface(details: details));

  @override
  Widget buildGroup(BuildContext context, GlassGroupDetails details) =>
      _FlatGroup(
        spacing: details.spacing,
        child: _FlatGroupScope(child: details.child),
      );

  @override
  bool operator ==(Object other) => other is FlatGlassRenderer;

  @override
  int get hashCode => (FlatGlassRenderer).hashCode;

  @override
  String toString() => 'FlatGlassRenderer()';
}

/// The flat body of a surface, as [FlatGlassRenderer] draws it: a fill, a
/// hairline and a shadow in the colors of its role and glass, which follow
/// the traits, under [GlassSurfaceDetails.child] where
/// [GlassSurfaceDetails.frame] draws the body.
///
/// A renderer of an app's own builds it where it draws no glass, as the
/// package's renderers do for a track and for a body whose outline the glass
/// shader cannot draw.
///
/// See also:
///
///  * [FlatGlassRenderer], which draws every surface with it.
///  * [GlassRenderer.buildHighlights], which adds the focus ring and the
///    hover over it.
class FlatGlassSurface extends StatelessWidget {
  /// Creates the flat body of [details].
  const FlatGlassSurface({required this.details, super.key})
    : _underGlass = false;

  const FlatGlassSurface._underGlass({required this.details})
    : _underGlass = true;

  /// The surface to draw.
  final GlassSurfaceDetails details;

  final bool _underGlass;

  @override
  Widget build(BuildContext context) => _FlatSurface(
    frame: details.frame,
    look: FlatGlassLook.of(
      details.role,
      details.glass,
      GlassTraits.of(context),
      lens: details.lens,
      underGlass: _underGlass,
    ),
    joins: _FlatGroupScope.holds(context)
        ? _FlatJoins.of(details.role, details.glass)
        : _FlatJoins.none,
    child: details.child,
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      DiagnosticsProperty<GlassSurfaceDetails>('details', details),
    );
  }
}

/// Package-internal members of [FlatGlassSurface].
@internal
extension FlatGlassSurfaceInternal on FlatGlassSurface {
  /// The flat body of the lens or knob [details] describes, under the
  /// liquid glass that covers it while it is lifted: it draws only its
  /// resting look.
  static Widget underGlass(GlassSurfaceDetails details) =>
      FlatGlassSurface._underGlass(details: details);
}

/// How the flat renderer paints one surface.
@internal
@immutable
final class const FlatGlassLook({
  /// The fill of the body.
  required final Color fill,

  /// The fill of the same body with no tint, from which a tint comes in and
  /// into which it goes ([fillUnder]), or null where [fill] is it.
  final Color? untinted,

  /// The hairline along the outline, or null for none.
  final Color? rim,

  /// The color of the shadow under a body that does not lift, or null for
  /// none.
  final Color? shadow,

  /// The shadow under a lifting body at rest, or null for none.
  ///
  /// As the body lifts its shadow darkens by a tenth and spreads, from this one
  /// or from none.
  final BoxShadow? restingShadow,

  /// The rim of a fully lifted lens or knob, or null for a surface that
  /// does not lift.
  ///
  /// A lifting look fades its fill to a fifth of its opacity as the frame
  /// lifts ([liftedOpacity]), this rim fades in, and the shadow darkens and
  /// spreads. Not measured.
  final Color? liftRim,

  /// Whether liquid glass covers this lifting body while it is lifted: its
  /// fill and shadow then fade as the glass appears
  /// ([GlassFrame.glassnessAt]), and the glass draws the rim.
  final bool underGlass = false,

  /// The opaque color under the body, as under Reduce Transparency, or null
  /// where the body shows what lies under it: [fill], and the tint a frame
  /// lerps it to ([GlassFrame.tint]), lie over it at their own alpha.
  final Color? backing,

  /// How much the spot of a whole touch glow brightens its center
  /// ([TouchGlowGain.spotGainFor]), or null for a body that does not glow.
  final double? glowGain,
}) {
  /// Creates a look.
  this;

  /// The look of a surface of [role] made of [glass] under [traits]: the
  /// glass's tint, else the renderer's own fill.
  ///
  /// A lens rests on the shadow of its [lens].
  factory FlatGlassLook.of(
    GlassRole role,
    Glass glass,
    GlassTraits traits, {
    GlassLens lens = const GlassLens.selection(),
    bool underGlass = false,
  }) {
    final tint = glass.tint;
    switch (role) {
      case GlassRole.lens:
        final platter = lens.kind == GlassLensKind.selection
            ? selectionPlatter
            : _platter;
        return FlatGlassLook(
          fill: GlassDynamicColor.resolveWith(
            tint ?? platter,
            traits,
          ),
          untinted: tint == null
              ? null
              : GlassDynamicColor.resolveWith(platter, traits),
          restingShadow: lens.restingShadow,
          liftRim: GlassDynamicColor.resolveWith(_liftRim, traits),
          underGlass: underGlass,
        );
      case GlassRole.track:
        return FlatGlassLook(
          fill: GlassDynamicColor.resolveWith(
            tint ?? GlassColors.systemFill,
            traits,
          ),
          untinted: tint == null
              ? null
              : GlassDynamicColor.resolveWith(GlassColors.systemFill, traits),
        );
      case GlassRole.control || GlassRole.panel || GlassRole.bar:
        final floating = role != GlassRole.bar;
        final own = GlassDynamicColor.resolveWith(
          glass.isClear ? _clear : _fill,
          traits,
        );
        final fill = tint == null
            ? own
            : GlassDynamicColor.resolveWith(tint, traits);
        final backing = traits.reduceTransparency
            ? own.withValues(alpha: 1)
            : null;
        return FlatGlassLook(
          fill: backing == null ? fill : Color.alphaBlend(fill, backing),
          untinted: tint == null ? null : own,
          backing: backing,
          rim: _rimOver(
            tint == null ? null : fill,
            own: own,
            rim: GlassDynamicColor.resolveWith(_rim, traits),
          ),
          shadow: floating
              ? GlassDynamicColor.resolveWith(_shadow, traits)
              : null,
          glowGain: traits.reduceHighlighting
              ? null
              : TouchGlowGain.spotGainFor(
                  traits.brightness,
                  tint: tint,
                  clear: glass.isClear,
                ),
        );
    }
  }

  // Nothing blurs what lies under a flat body, so its text has to stay out of
  // the way of the body's own: black on white under the one fill, white on
  // black under the other, keep 1.4:1.
  static const _fill = GlassDynamicColor.withBrightness(
    color: Color(0xD9FFFFFF),
    darkColor: Color(0xEB2C2C2E),
  );
  static const _clear = GlassDynamicColor.withBrightness(
    color: Color(0x40FFFFFF),
    darkColor: Color(0x402C2C2E),
  );
  static const _rim = GlassDynamicColor.withBrightness(
    color: Color(0x1F000000),
    darkColor: Color(0x33FFFFFF),
  );
  static const _tintedRim = Color(0x33FFFFFF);

  // The hairline of a body filled with [tint], whose [own] fill has [rim]. A
  // tint as light as that fill is lost on a light page as the fill would be,
  // and keeps its hairline; one that is darker by half parts the body by itself
  // and has the light one. The renderer's flat glass turns it the same way
  // (`flatGlassColors`).
  static Color _rimOver(Color? tint, {required Color own, required Color rim}) {
    if (tint == null) return rim;
    final ground = own.withValues(alpha: 1);
    final darker =
        ground.computeLuminance() -
        Color.alphaBlend(tint, ground).computeLuminance();
    return Color.lerp(rim, _tintedRim, (2 * darker).clamp(0.0, 1.0))!;
  }

  static const _platter = Color(0xFFFFFFFF);

  /// The platter of a selection lens with no tint, UIKit's: white, and in the
  /// dark a translucent gray, a stronger one under Increase Contrast.
  static const selectionPlatter = GlassDynamicColor.withBrightnessAndContrast(
    color: Color(0xFFFFFFFF),
    darkColor: Color(0x4CEBEBF5),
    highContrastColor: Color(0xFFFFFFFF),
    darkHighContrastColor: Color(0x60EBEBF5),
  );

  static const _liftRim = GlassDynamicColor.withBrightness(
    color: Color(0x2E000000),
    darkColor: Color(0x47FFFFFF),
  );
  static const _shadow = GlassDynamicColor.withBrightness(
    color: Color(0x1A000000),
    darkColor: Color(0x40000000),
  );

  /// The fill under [tint], a frame's ([GlassFrame.tint]), or [fill] with
  /// none; [from] is the tint the body had before this look, while it turns
  /// from it.
  ///
  /// A tint that comes or goes does so by its alpha, against the whole tint's
  /// own: the body turns from its untinted fill to the tint, or back, and does
  /// not thin out with it. One that turns into another is drawn as it is.
  Color fillUnder(Color? tint, {Color? from}) {
    if (tint == null) return fill;
    if (untinted != null && from != null) return tint;
    final full = untinted == null ? from?.a ?? 1.0 : fill.a;
    if (tint.a >= full) return tint;
    return Color.lerp(
      untinted ?? fill,
      tint.withValues(alpha: full),
      tint.a / full,
    )!;
  }

  /// The share of its opacity a lens's fill keeps at [lift]: all at rest, a
  /// fifth fully lifted.
  static double liftedOpacity(double lift) => 1 - 0.8 * lift.clamp(0.0, 1.0);

  @override
  bool operator ==(Object other) =>
      other is FlatGlassLook &&
      other.fill == fill &&
      other.untinted == untinted &&
      other.rim == rim &&
      other.shadow == shadow &&
      other.restingShadow == restingShadow &&
      other.liftRim == liftRim &&
      other.underGlass == underGlass &&
      other.backing == backing &&
      other.glowGain == glowGain;

  @override
  int get hashCode => Object.hash(
    fill,
    untinted,
    rim,
    shadow,
    restingShadow,
    liftRim,
    underGlass,
    backing,
    glowGain,
  );
}

class const _FlatSurface({
  required final ValueListenable<GlassFrame> frame,
  required final FlatGlassLook look,
  required final _FlatJoins joins,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderFlatGlass createRenderObject(BuildContext context) => RenderFlatGlass(
    frame: frame,
    look: look,
    joins: joins,
  )..following = followsMotion(context);

  @override
  void updateRenderObject(BuildContext context, RenderFlatGlass renderObject) {
    renderObject.frame = frame;
    renderObject.look = look;
    renderObject._joins = joins;
    renderObject.following = followsMotion(context);
  }
}

/// Paints a flat glass body under its child where the frame draws it.
@internal
class RenderFlatGlass({
  required var ValueListenable<GlassFrame> _frame,
  required var FlatGlassLook _look,
  required var _FlatJoins _joins,
}) extends RenderProxyBox
    with RenderMotionFollowMixin, RenderGlassBodyContent, _FlatLayer
    implements PressDimBody {
  /// Creates a body that follows [frame].
  this {
    _hear();
  }

  // The offset and blur sigma of the shadow under a body that does not
  // lift. Not measured.
  static const Offset _shadowOffset = Offset(0, 2);
  static const double _shadowSigma = 6;

  // The width of the rim, stroked just inside the outline.
  static const double _rimWidth = 0.5;

  // A lifting body's shadow darkens by this much of the lift over the
  // resting one and blurs this many points more; a body with no resting
  // shadow starts from the blur and offset below. Not measured.
  static const double _liftDarkening = 0.1;
  static const double _liftBlur = 4;
  static const double _liftBaseBlur = 2;
  static const Offset _liftBaseOffset = Offset(0, 1.5);

  // The rim of a lifted body: drawn once the lift passes the first value,
  // stroked at the width given, inset by the last. Not measured.
  static const double _liftRimFrom = 0.01;
  static const double _liftRimWidth = 0.75;
  static const double _liftRimInset = 0.4;

  @override
  GlassFrame get bodyFrame => _frame.value;

  /// The frames the body follows.
  ValueListenable<GlassFrame> get frame => _frame;
  set frame(ValueListenable<GlassFrame> value) {
    if (value == _frame) return;
    _frame = value;
    _hear();
    _framed();
  }

  void _hear() => motionFollow.hear([(_frame, _framed)]);

  int _dimsHeld = 0;

  @override
  void holdForDim() {
    _dimsHeld++;
    _relayer();
  }

  @override
  void letGoOfDim() {
    _dimsHeld--;
    _relayer();
  }

  void _relayer() {
    _takeLayer();
    _drawer?._takeLayer();
    _markPaint();
  }

  // Whether its frame moves, lights, fades or blurs it, or what it holds is
  // dimmed. A lens stands off its box at rest too, and moves in the layer of
  // its control.
  bool get _moves {
    if (_dimsHeld > 0) return true;
    final frame = _frame.value;
    final stands = frame.rect == null && frame.scaleX == 1 && frame.scaleY == 1;
    return (!stands || frame.glow != null) && _look.liftRim == null ||
        frame.opacity < 1 ||
        GlassFrame.visibleBlur(frame.blur) > 0 ||
        GlassFrame.visibleBlur(frame.contentBlur) > 0;
  }

  @override
  bool get _wantsLayer =>
      _moves || (identical(_drawer, this) && _shared!.moves);

  void _framed() {
    _relayer();
    bodyFramed();
  }

  void _markPaint() {
    markNeedsPaint();
    _drawer?.markNeedsPaint();
  }

  // The group of surfaces it belongs to, and the body it has there, with others
  // or under their content, or null while it draws its own.
  _RenderFlatGroup? _group;
  _GroupedBody? _shared;

  // What draws the body it has in the group.
  _FlatLayer? get _drawer => switch (_shared) {
    null => null,
    final shared => shared.painter ?? _group,
  };

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _takeLayer();
    _group = _RenderFlatGroup.around(this)?..members.add(this);
  }

  @override
  void detach() {
    _group?.members.remove(this);
    _group = null;
    _share(null);
    super.detach();
  }

  // Whether the body, as its frame has it, runs together with its neighbours,
  // as liquid glass has it: one that comes or goes, or has an edge of its own,
  // does not.
  bool get _canShare {
    final frame = _frame.value;
    return _joins != _FlatJoins.none &&
        hasSize &&
        !frame.apart &&
        frame.opacity > 0 &&
        frame.outline == null &&
        GlassFrame.visibleBlur(frame.blur) <= 0;
  }

  _GroupedBody? get _drawsAs => debugPaintFlatGlassApart ? null : _shared;

  void _share(_GroupedBody? value) {
    final last = _shared;
    if (identical(value, last)) return;
    _shared = value;
    _takeLayer();
    if (last == null ||
        value == null ||
        identical(last.painter, this) ||
        identical(value.painter, this)) {
      markNeedsPaint();
    }
  }

  /// How the body is painted.
  FlatGlassLook get look => _look;
  set look(FlatGlassLook value) {
    if (value == _look) return;
    if (value.fill != _look.fill) {
      _turnsFrom = _look.untinted == null ? null : _look.fill;
    }
    _look = value;
    _takeLayer();
    _markPaint();
  }

  // The tint of the look before this one, until the frames have turned from it.
  Color? _turnsFrom;

  final _clip = LayerHandle<ClipPathLayer>();
  final _blur = LayerHandle<ImageFilterLayer>();
  late final _content = GlassContentLayers(this);

  // Made once, so a paint allocates no closure to hand the content's layers.
  late final PaintingContextCallback _surfacePainter = _paintSurface;
  late final PaintingContextCallback _childPainter = _paintChild;

  @override
  void dispose() {
    _clip.layer = null;
    _blur.layer = null;
    _content.dispose();
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_drawsAs case final shared? when identical(shared.painter, this)) {
      shared.paint(context.canvas, offset);
    }
    final blur = GlassFrame.visibleBlur(_frame.value.blur);
    if (blur <= 0) {
      _blur.layer = null;
      _paintFaded(context, offset);
      return;
    }
    final layer = (_blur.layer ??= ImageFilterLayer())
      ..imageFilter = GlassContentLayers.blurOf(blur);
    context.pushLayer(layer, _paintFaded, offset);
  }

  void _paintFaded(PaintingContext context, Offset offset) {
    final opacity = _frame.value.opacity;
    if (opacity <= 0) _clip.layer = null;
    _content.paintFaded(context, offset, opacity, _surfacePainter);
  }

  // The color of the body's fill in this frame.
  Color _fillNow() {
    final frame = _frame.value;
    final tint = frame.tint;
    if (tint == null || tint == _look.fill) _turnsFrom = null;
    final lerped = tint == null
        ? _look.fill
        : Color.lerp(
            _look.fill,
            _look.fillUnder(tint, from: _turnsFrom),
            frame.drawnTintAmount,
          )!;
    final backing = _look.backing;
    return backing == null ? lerped : Color.alphaBlend(lerped, backing);
  }

  void _paintSurface(PaintingContext context, Offset offset) {
    if (_drawsAs == null) _paintBodyIn(context.canvas, offset);
    final child = this.child;
    if (child == null) return;
    final body = GlassBody.of(_frame.value, size);
    _clip.layer = context.pushClipPath(
      needsCompositing,
      offset,
      Offset.zero & size,
      body.edgeInBox,
      (context, offset) =>
          _content.paintContent(context, offset, body, _childPainter),
      oldLayer: _clip.layer,
    );
  }

  // Paints the body itself, its box's top left at [offset].
  void _paintBodyIn(Canvas canvas, Offset offset) {
    final frame = _frame.value;
    final body = GlassBody.of(frame, size);
    final color = _fillNow();
    final liftRim = _look.liftRim;
    body.paintIn(canvas, offset, (canvas) {
      if (liftRim != null) {
        _paintLifting(canvas, frame, body, color, liftRim);
      } else {
        _paintBody(canvas, body, color);
      }
    });
  }

  void _paintLifting(
    Canvas canvas,
    GlassFrame frame,
    GlassBody body,
    Color color,
    Color liftRim,
  ) {
    final lift = frame.drawnLift;
    final shown = _look.underGlass ? 1 - GlassFrame.glassnessAt(lift) : 1.0;
    if (shown <= 0) return;
    final resting = _look.restingShadow;
    final darkness = ((resting?.color.a ?? 0) + _liftDarkening * lift) * shown;
    if (darkness > 0) {
      _drawShadow(
        canvas,
        body.silhouette,
        (resting?.color ?? const Color(0xFF000000)).withValues(
          alpha: darkness,
        ),
        sigma: (resting?.blurSigma ?? _liftBaseBlur) + _liftBlur * lift,
        shift: resting?.offset ?? _liftBaseOffset,
        spread: resting?.spreadRadius ?? 0,
      );
    }
    final fill = Paint();
    fill.color = color.withValues(
      alpha: color.a * FlatGlassLook.liftedOpacity(lift) * shown,
    );
    body.silhouette.fill(canvas, fill);
    if (_look.underGlass || lift <= _liftRimFrom) return;
    final rim = Paint();
    rim.style = PaintingStyle.stroke;
    rim.strokeWidth = _liftRimWidth;
    rim.color = liftRim.withValues(alpha: liftRim.a * lift);
    canvas.drawPath(_rimPath(body, _liftRimInset), rim);
  }

  void _paintBody(Canvas canvas, GlassBody body, Color color) {
    if (_look.shadow case final shadow?) {
      _drawShadow(
        canvas,
        body.silhouette,
        shadow,
        sigma: _shadowSigma,
        shift: _shadowOffset,
      );
    }
    final fill = Paint();
    fill.color = color;
    body.silhouette.fill(canvas, fill);
    if (_look.rim case final rim?) {
      final stroke = Paint();
      stroke.style = PaintingStyle.stroke;
      stroke.strokeWidth = _rimWidth;
      stroke.color = rim;
      canvas.drawPath(_rimPath(body, _rimWidth / 2), stroke);
    }
    _paintGlow(canvas, body.silhouette, color);
  }

  // Lights the fill of [silhouette], of [color], under the finger.
  void _paintGlow(
    Canvas canvas,
    LiquidGlassSilhouette silhouette,
    Color color,
  ) {
    final glow = _frame.value.glow;
    final gain = _look.glowGain;
    if (glow == null || gain == null) return;
    final light = LiquidGlassGlow(
      center: glow.center,
      sigma: glow.sigma,
      gain: glow.spot * gain,
      wash: glow.wash,
    ).lightOver(color);
    if (light != null) silhouette.fill(canvas, light);
  }

  // A shadow takes the radius Flutter turns into this sigma
  // (Shadow.convertRadiusToSigma).
  static void _drawShadow(
    Canvas canvas,
    LiquidGlassSilhouette silhouette,
    Color color, {
    required double sigma,
    required Offset shift,
    double spread = 0,
  }) => silhouette.paintShadows(canvas, [
    LiquidGlassShadow(
      color: color,
      offset: shift,
      // A sharp shadow has a sigma of 0, short of any radius's.
      blurRadius: math.max((sigma - 0.5) / 0.57735, 0),
      spreadRadius: spread,
    ),
  ]);

  // An outline body and one of a path stroke their own edge: the rim is too
  // thin for the stroke's straddle of the edge to show.
  static Path _rimPath(GlassBody body, double inset) =>
      body.outline != null || body.shape is LiquidPathShape
      ? body.edge
      : body.shape.getOuterPath(body.bounds.deflate(inset));

  void _paintChild(PaintingContext context, Offset offset) =>
      context.paintChild(child!, offset);
}
