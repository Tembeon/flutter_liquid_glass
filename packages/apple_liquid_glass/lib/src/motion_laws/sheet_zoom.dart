part of 'package:apple_liquid_glass/src/motion_laws/sheet_motion.dart';

/// A sheet's zoom out of its source or back into it, while the zoom draws
/// the sheet.
///
/// See also:
///
///  * [SheetMotion.zoom], which answers it.
@immutable
final class const SheetZoom({
  /// The container's frame, in the container's coordinates.
  required final Rect rect,

  /// How far the sheet has come out of its source, 0 to 1: the zoom's own
  /// course, which a finger that holds the sheet small leaves at 1.
  required final double reach,

  /// The size the source's look is laid out at: the source's own, however large
  /// it shows ([SourceGeometry.laidOutSize]). One the source takes while the
  /// look is drawn it has as the sheet is back in it.
  required final Size source,

  /// The radii of the container's corners as it is drawn, on their way between
  /// the source's and the sheet's own ([SheetMotion.borderRadius]).
  required final BorderRadius borderRadius,

  /// The opacity of the source's look over the container, 0 to 1.
  required final double look,

  /// The opacity of the whole sheet with all that its zoom draws, 0 to 1: the
  /// source's own at the source ([SourceGeometry.opacity]), and full on the
  /// sheet. One that sets off back with nothing at its source, and one whose
  /// glass source goes on the way, fades out. NEAR: none of it is captured on
  /// iOS.
  ///
  /// Under Reduce Motion a sheet fades out by it where it stands.
  final double opacity = 1,
}) {
  /// Creates the zoom.
  this;

  @override
  bool operator ==(Object other) =>
      other is SheetZoom &&
      other.rect == rect &&
      other.reach == reach &&
      other.source == source &&
      other.borderRadius == borderRadius &&
      other.look == look &&
      other.opacity == opacity;

  @override
  int get hashCode =>
      Object.hash(rect, reach, source, borderRadius, look, opacity);

  @override
  String toString() =>
      'SheetZoom($rect, reach: $reach, source: $source, '
      'borderRadius: $borderRadius, look: $look, opacity: $opacity)';
}

/// The glass of the source a sheet zooms out of
/// ([SheetMotionLiquid.glassSource]): where its body lies in the source's
/// box and how round its corners are.
@internal
final class const ZoomGlass({
  /// How far the body lies inside each side of the source's box.
  final EdgeInsets insets = EdgeInsets.zero,

  /// The radius of the body's corners, or null for a capsule's.
  final double? radius,

  /// The color of the body's glass at rest, or null for untinted glass.
  final Color? tint,

  /// Where a press draws the body now, or at a time still to come, in parts of
  /// the place it rests in ([ZoomFrame.pressed]). Null for a body that no press
  /// moves.
  final Rect Function({double? at})? pressed,
}) {
  /// Describes the glass body of a source.
  this;

  // [glass] where the press draws it: a finger that opens the sheet lets go of
  // a body that is lifted still, and one may press it as the sheet goes back.
  RRect _pressed(RRect glass, {double? at}) {
    final part = pressed?.call(at: at);
    if (part == null) return glass;
    final (:rect, :radius) = ZoomFrame.pressed(
      glass.outerRect,
      glass.tlRadiusX,
      part,
    );
    return RRect.fromRectAndRadius(rect, Radius.circular(radius));
  }
}

/// A frame of a sheet's liquid zoom out of a glass source
/// ([SheetMotionLiquid.liquid]), in its container's coordinates: the sheet's
/// frame, the source's glass, and the fusion that makes the two one body.
@internal
final class LiquidZoom._({
  /// The sheet's frame.
  required final Rect rect,

  /// How far the corners have rounded from
  /// [LiquidZoomTuning.virtualRadius] toward the sheet's own, 0 to 1.
  required final double rounding,

  /// The source's glass, at rest: what a press does to it, its content does
  /// too, and [outline] draws.
  required final RRect drop,

  /// Where the source's glass is, which its content is drawn scaled from to
  /// [drop]: at a size the source takes meanwhile as the sheet is back in it
  /// ([ZoomLookSize]).
  required final Rect source,

  /// The radius, in logical pixels, of the blur that fuses the sheet's
  /// glass and the source's ([MenuFusion.silhouette]).
  required final double fusion,

  /// The opacity of the source's look over its glass, 0 to 1; the sheet's
  /// content shows the rest.
  required final double look,
  required final _SheetZoom _zoom,
}) {
  /// The source's glass ([SheetMotionLiquid.glassSource]).
  ZoomGlass get glass => _zoom._glass!;

  /// The radius of corners that rest at [resting], in this frame: rounding
  /// from [LiquidZoomTuning.virtualRadius] toward it, held to half the
  /// sheet's shorter side.
  double radiusFor(double resting) => math.max(
    0,
    math.min(
      lerpDouble(LiquidZoomTuning.virtualRadius, resting, rounding)!,
      math.min(rect.width, rect.height) / 2,
    ),
  );

  /// The sheet's glass in this frame, of corners that rest at [corners].
  RRect sheet(BorderRadius corners) =>
      _eachCorner(corners, radiusFor).toRRect(rect);

  /// The sheet's glass ([sheet]) of corners that rest at [corners] and the
  /// source's fused into one body.
  GlassOutline outline(BorderRadius corners) {
    _zoom._resting = corners;
    return _zoom._fusion.silhouette(
      sheet(corners),
      glass._pressed(drop),
      fusion,
    );
  }
}

// [corners] with the radius of each put through [turn].
BorderRadius _eachCorner(
  BorderRadius corners,
  double Function(double radius) turn,
) => BorderRadius.only(
  topLeft: Radius.circular(turn(corners.topLeft.x)),
  topRight: Radius.circular(turn(corners.topRight.x)),
  bottomLeft: Radius.circular(turn(corners.bottomLeft.x)),
  bottomRight: Radius.circular(turn(corners.bottomRight.x)),
);

/// Where a zoom stands.
enum _ZoomPhase() {
  /// The sheet slides or rests, as one with no source does.
  none,

  /// The sheet comes out of its source, or goes back to its detent from under a
  /// finger, and is drawn by the zoom until it rests there.
  opening,

  /// A finger holds the sheet below its smallest detent.
  scrubbing,

  /// The sheet goes back into its source.
  closing,
}

/// A sheet's way out of its source and back into it, and under a finger that
/// pulls it down toward it.
///
/// While it [draws], the sheet is drawn at [frame] and laid out at [laid], and
/// the sheet's own height and offset, which the finger and the detents move,
/// stand where the zoom lands it. The sheet commands it: [open], [close],
/// [follow] and [scrub], [turnBack] and [land]; it reads where the sheet stands
/// ([_landing], [_standing]) and writes its fill, which turns to the source's
/// glass on the way.
///
/// Out of glass of the source's own the zoom is the liquid one ([_liquid]): the
/// sheet grows from a drop at the source's center, and the source's glass stays
/// fused with it. Out of any other source a sheet that rests floating goes, and
/// by itself comes back, on springs that pass where it rests, round on the way
/// ([FloatingZoomTuning]).
final class _SheetZoom(
  final SheetMotion _sheet,
  final P Function<P extends MotionPart>(P part) _own,
) {
  _ZoomPhase phase = _ZoomPhase.none;

  SourceGeometry? _source;

  /// Whether the source is known, which the sheet otherwise slides without.
  bool get hasSource => _source != null;

  // The container: out of the source toward where the sheet rests, or back into
  // the source from where the sheet stood.
  late final MotionRect _rect = _own(MotionRect(Rect.zero));
  // How far the zoom has come out from under the screen's dimming: the
  // shade starts where a drag left it, which the frame does not.
  late final MotionValue<double> _shade = _own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );
  // How far the sheet has come out of its source, on the spring its size is on
  // but back from under a finger ([ZoomTuning.interactiveReach]).
  late final MotionValue<double> _reach = _own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );
  // The corners of a sheet that goes back by itself.
  late final MotionValue<BorderRadius> _corners = _own(
    MotionValue<BorderRadius>(BorderRadius.zero),
  );
  bool _cornersBack = false;
  late final _cornersTurn = ZoomCornersTurn(_own);

  /// Whether the bottom corners of the docked sheet it draws are square, as
  /// where a finger took one that rests. One caught on its way keeps those it
  /// has.
  bool squareBelow = false;
  late final MotionValue<double> _look = _own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );
  late final _lookSize = ZoomLookSize(_own);

  /// Whether the sheet comes and goes where it stands, as under Reduce Motion
  /// without a finger, in place of zooming.
  bool get inPlace => _inPlace;
  bool _inPlace = false;

  // The spring a sheet fades out in place on, ahead of the dimming, which goes
  // on the zoom's. Fitted to the iOS 27.3 simulator.
  static const _fadeOut = Spring.response(0.3, dampingRatio: 0.85);
  // How much is left to see of a sheet that goes back with no look over it, as
  // nothing showed its source when it set off, or that fades where it stands;
  // null while neither ever was.
  MotionValue<double>? _remains;
  bool _goesBare = false;
  bool _sourceShows = true;
  // Whether another sheet came out of the source as this one went back, which
  // draws nothing since.
  bool _given = false;
  // Whether the screen's dimming goes on from the sheet that was gone as this
  // one came.
  bool _shadeGoesOn = false;
  RectAnimation _animation = const RectAnimation.all(ZoomTuning.zoomIn);

  /// Reads the glass of the source as each zoom starts
  /// ([SheetMotionLiquid.glassSource]).
  ValueGetter<ZoomGlass?>? glassSource;

  /// Reads what the look of the source is ([SheetMotionLiquid.lookOf]).
  ValueGetter<Object?>? lookOf;

  /// The look of a context menu's preview, where the sheet comes out of one
  /// ([SheetMotionLiquid.preview]).
  Object? preview;

  // The source's own, but for a preview's: it goes with its menu as something
  // opens out of it, and what does is whole over it, as a page is.
  double _sourceOpacity = 1;

  // The glass the zoom that draws the sheet grows out of, where it is the
  // liquid one.
  ZoomGlass? _glass;
  bool get _liquid => _glass != null;
  // When the close began, which its axes' delays count from.
  double _closeStart = 0;
  // The source's glass: out of the source and into the opening sheet, and
  // back.
  late final MotionRect _drop = _own(MotionRect(Rect.zero));
  // How far the corners have rounded from the virtual radius toward the
  // sheet's own, 0 to 1, where a zoom that does not round them has them.
  late final MotionValue<double> _rounding = _own(
    MotionValue<double>(1, converter: MotionConverter.opacity),
  );
  late final FusionTurns _fusions = FusionTurns(MenuTuning.standard);
  late final MenuFusion _fusion = MenuFusion();
  // The corners the view last fused the sheet with, at rest: what the
  // fusions computed ahead round the sheet with.
  BorderRadius _resting = BorderRadius.zero;
  // The height the sheet is laid out at while the zoom draws it: its detent's,
  // on the way there from the one before with the zoom's frame.
  late final MotionValue<double> _laid = _own(
    MotionValue<double>(0, converter: MotionConverter.length),
  );

  double get _now => _sheet.now;

  // The sheet's own unscaled height, which is its detent's while the zoom opens
  // or closes.
  double _heightAt(double t) => _sheet._height.valueAt(t);

  Rect get _sourceRect => _source!.rect.shift(-_sheet.origin);

  // Where the sheet stands as it slides.
  Rect get _standing => _sheet._sheetRect;

  // Where the zoom lands the sheet: where the sheet stands once what passes
  // has, a finger's lift and stretch say, so that the sheet takes over where
  // the zoom leaves it.
  Rect get _landing =>
      _sheet._slidRect(_sheet._layout!.size.height, resting: true);

  /// Whether the zoom draws the sheet: on its way back into the source, and
  /// on its way out until it and its shade rest where the sheet rests.
  bool get draws => switch (phase) {
    _ZoomPhase.none => false,
    _ZoomPhase.opening =>
      _sheet._pull != null ||
          !_rect.restsAt(_now) ||
          (!_liquid && !_rounding.restsAt(_now)) ||
          !_laid.restsAt(_now) ||
          !_shade.restsAt(_now) ||
          !_reach.restsAt(_now) ||
          !(_remains?.restsAt(_now) ?? true) ||
          (_liquid &&
              (!_drop.restsAt(_now) ||
                  !_rounding.restsAt(_now) ||
                  !_fusions.endedAt(_now))),
    _ZoomPhase.scrubbing || _ZoomPhase.closing => true,
  };

  /// Whether a liquid zoom still moves though no part of the motion does: it
  /// draws until its fusion's envelopes end.
  bool get holds =>
      _liquid && !_given && phase != _ZoomPhase.none && !_fusions.endedAt(_now);

  /// Whether a sheet that goes back into its source is in it, and still, or
  /// gone where it was.
  bool get isIn =>
      _given ||
      _rect.restsAt(_now, 0.5) &&
          (_remains?.restsAt(_now) ?? true) &&
          (!_inPlace || _shade.restsAt(_now)) &&
          (!_liquid || (_drop.restsAt(_now, 0.5) && _fusions.endedAt(_now)));

  /// How far the zoom has come out from under the screen's dimming, 0 to 1.
  double get shade => _given ? 0 : _shade.valueAt(_now).clamp(0.0, 1.0);

  /// What [shade] comes to rest at.
  double get shadeTarget => _given ? 0 : _shade.target.clamp(0.0, 1.0);

  /// The height the sheet is laid out at while the zoom draws it.
  double get laid => _laid.valueAt(_now);

  /// The zoom while it draws the sheet.
  SheetZoom? get frame {
    if (!draws) return null;
    final t = _now;
    final reach = _reach.valueAt(t).clamp(0.0, 1.0);
    return SheetZoom(
      rect: _rect.valueAt(t),
      reach: reach,
      source: _lookSize.valueAt(t),
      borderRadius: _cornersAt(t),
      look: _liquid ? 0 : _look.valueAt(t).clamp(0.0, 1.0),
      opacity: _given
          ? 0
          : lerpDouble(_sourceOpacity, 1, reach)! *
                (_remains?.valueAt(t).clamp(0.0, 1.0) ?? 1),
    );
  }

  /// The radius of the sheet's corners that rest in the window's, where the
  /// sheet is now.
  double get cornerInWindow => WindowCorner.radius(
    _apart,
    window: _sheet._windowRadiusInZoom,
    display: _sheet._displayRadiusInZoom,
  );

  double get _apart => WindowCorner.apart(_rect.valueAt(_now), _landing);

  double _cornerInWindowVelocity(double t) => WindowCorner.radiusVelocity(
    _apart,
    window: _sheet._windowRadiusInZoom,
    display: _sheet._displayRadiusInZoom,
    apartVelocity: WindowCorner.apartVelocity(
      _rect.valueAt(t),
      _landing,
      _rect.velocityAt(t),
    ),
  );

  double get _sourceRadius => _source!.borderRadius.topLeft.x;

  double _radiusFrom(double t) => _sourceRadius + _cornersTurn.valueAt(t);

  BorderRadius get _sourceCorners => BorderRadius.circular(_sourceRadius);

  // The corners as they are drawn. Those of a sheet that goes back by itself
  // turn from what they were into the source's on the spring of its frame, and
  // otherwise they are the sheet's own at the scale it is drawn at.
  //
  // Measured on iOS.
  BorderRadius _cornersAt(double t) {
    if (_liquid) {
      return _eachCorner(_sheet.borderRadius, _liquidAt(t).radiusFor);
    }
    if (_cornersBack) {
      return _eachCorner(_corners.valueAt(t), (radius) => math.max(0, radius));
    }
    final width = _sheet._layout!.size.width;
    final rect = _rect.valueAt(t);
    final reach = _reach.valueAt(t).clamp(0.0, 1.0);
    final rounding = _rounding.valueAt(t);
    final round = (reach / FloatingZoomTuning.roundAt).clamp(0.0, 1.0);
    return _eachCorner(_sheet.borderRadius, (radius) {
      final own = ZoomFrame.radius(
        _radiusFrom(t),
        radius,
        reach,
        scale: rect.width / width,
        sourceScale: _sourceRect.width / width,
      );
      final rounded = math.min(
        lerpDouble(LiquidZoomTuning.virtualRadius, own, rounding)!,
        math.max(own, rect.shortestSide / 2),
      );
      return math.max(0, lerpDouble(own, rounded, round)!);
    });
  }

  void _turnCorners(double t) {
    final width = _sheet._layout!.size.width;
    final reach = _reach.valueAt(t);
    final reachVelocity = _reach.velocityAt(t);
    final scale = _rect.valueAt(t).width / width;
    final scaleVelocity = _rect.velocityAt(t).size.width / width;
    final turned = _cornerInWindowVelocity(t);
    final above = _sheet._turnsAbove ? turned : 0.0;
    final below = _sheet._turnsBelow ? turned : 0.0;
    Radius velocityOf(Radius corner, double turned) => Radius.circular(
      ZoomFrame.radiusVelocity(
        _radiusFrom(t),
        corner.x,
        reach,
        scale: scale,
        sourceScale: _sourceRect.width / width,
        reachVelocity: reachVelocity,
        scaleVelocity: scaleVelocity,
        toVelocity: turned,
        fromVelocity: _cornersTurn.velocityAt(t),
      ),
    );
    final corners = _sheet.borderRadius;
    _corners
      ..snap(t, _cornersAt(t))
      ..setVelocity(
        t,
        BorderRadius.only(
          topLeft: velocityOf(corners.topLeft, above),
          topRight: velocityOf(corners.topRight, above),
          bottomLeft: velocityOf(corners.bottomLeft, below),
          bottomRight: velocityOf(corners.bottomRight, below),
        ),
      )
      ..retarget(t, _sourceCorners, spring: ZoomTuning.zoomOut);
    _cornersBack = true;
  }

  /// The liquid zoom while it draws the sheet.
  LiquidZoom? get liquid => _liquid && draws ? _liquidAt(_now) : null;

  LiquidZoom _liquidAt(double t) {
    final drop = _drop.valueAt(t);
    final round = math.min(drop.width, drop.height) / 2;
    return LiquidZoom._(
      rect: _rect.valueAt(t),
      rounding: _rounding.valueAt(t),
      drop: RRect.fromRectAndRadius(
        drop,
        Radius.circular(math.min(_glass!.radius ?? round, round)),
      ),
      source: _contentRect(t),
      fusion: _fusions.radiusAt(t),
      look: _look.valueAt(t).clamp(0.0, 1.0),
      zoom: this,
    );
  }

  /// The sheet's motion has come to [t].
  void advanced(double t) {
    _ride.advanced(t);
    if (!_liquid) return;
    if (!draws) {
      _fusion.settle();
    } else if (!_fusions.endedAt(t)) {
      _prefetch();
    }
  }

  // Computes ahead the fusions of the frames to come, as a menu does.
  void _prefetch() {
    if (!MenuFusion.prefetches || _resting == BorderRadius.zero) return;
    final period = _sheet.clock.framePeriod;
    final t = _now;
    for (var frame = 1; frame <= MenuFusion.prefetchFrames; frame++) {
      final ahead = t + period * frame;
      final radius = _fusions.radiusAt(ahead);
      if (radius < MenuFusion.minimumRadius) continue;
      final zoom = _liquidAt(ahead);
      _fusion.prefetch(
        zoom.sheet(_resting),
        zoom.glass._pressed(zoom.drop, at: ahead),
        radius,
        at: ahead,
      );
    }
  }

  /// The source is at [geometry] at [t], or shows no more
  /// ([SheetMotion.sourceMoved]).
  void sourceMoved(double t, SourceGeometry? geometry) {
    if (_sourceShows != (geometry != null)) {
      _sourceShows = geometry != null;
      if (phase == _ZoomPhase.closing && !_inPlace) {
        _sourceShows ? _comeBackTo(t) : _leaveWithSource(t);
      }
    }
    final look = lookOf?.call();
    final another = _ride.isAnother(look);
    final along = _ride.goesAlong(t, shows: geometry != null, look: look);
    if (geometry == null) return;
    final last = _source;
    if (last != null &&
        (another || geometry.laidOutSize != last.laidOutSize) &&
        draws &&
        !_liquid &&
        !_inPlace &&
        !_cornersBack) {
      _cornersTurn.turn(
        t,
        from: _sourceRadius,
        to: geometry.borderRadius.topLeft.x,
        was: last.rect.width,
        now: geometry.rect.width,
        animation: _animation.width,
      );
    }
    _source = geometry;
    _sourceOpacity = preview != null && look == preview ? 1 : geometry.opacity;
    _layLook(t);
    if (phase != _ZoomPhase.closing || _inPlace) return;
    if (along) {
      final resized = geometry.laidOutSize != last!.laidOutSize;
      for (final (part, to) in [
        if (_liquid) ...[(_rect, _dropOf(_glassRect)), (_drop, _glassRect)],
        if (!_liquid) (_rect, _sourceRect),
      ]) {
        part.shift(
          part.target,
          resized
              ? Rect.fromCenter(
                  center: to.center,
                  width: part.target.width,
                  height: part.target.height,
                )
              : to,
        );
      }
      if (_cornersBack && !resized) {
        _corners.shift(_corners.target, _sourceCorners);
      }
      if (!resized) return;
    }
    if (_cornersBack && _corners.target != _sourceCorners) {
      _corners.retarget(t, _sourceCorners);
    }
    if (_liquid) {
      // Each axis still waits what is left of its delay.
      final since = t - _closeStart;
      final glass = _glassRect;
      _rect.retarget(
        t,
        _dropOf(glass),
        animation: _delayedSince(_animation, since),
      );
      _drop.retarget(
        t,
        glass,
        animation: _delayedSince(LiquidZoomTuning.sourceBack, since),
      );
    } else {
      _rect.retarget(
        t,
        _sourceRect,
        animation: _delayedSince(_animation, t - _closeStart),
      );
    }
  }

  // The source is gone. It goes whole as its row is taken away, and the sheet
  // stays whole too; one that faded with the page it stood on fades on, and so
  // does a sheet that has no picture of its source, as glass has none.
  void _leaveWithSource(double t) {
    if (!_liquid && 1 - _sourceOpacity < MotionRest.opacity) return;
    _left.retarget(t, 0, spring: ZoomTuning.zoomOut);
  }

  // The source is there again: what is left of the sheet stays, and the look
  // comes over one that went back without it.
  void _comeBackTo(double t) {
    _remains?.retarget(t, 1, spring: ZoomTuning.zoomOut);
    if (!_goesBare) return;
    _goesBare = false;
    _lookBack(t);
  }

  MotionValue<double> get _left => _remains ??= _own(
    MotionValue<double>(1, converter: MotionConverter.opacity),
  );

  void _layLook(double t) => _lookSize.follow(
    t,
    _source!.laidOutSize,
    look: lookOf?.call(),
    drawn: switch (phase) {
      _ZoomPhase.none => false,
      _ZoomPhase.closing => _look.valueAt(t) > 0,
      _ => _look.valueAt(t) > 0 || _reach.valueAt(t) < 1,
    },
    back: phase != _ZoomPhase.closing
        ? null
        : _liquid
        ? LiquidZoomTuning.sourceBack.width
        : _animation.width,
  );

  final _ride = SourceRide();

  static RectAnimation _delayedSince(RectAnimation animation, double since) =>
      RectAnimation(
        center: animation.center,
        width: animation.width,
        height: animation.height,
        centerDelay: math.max(0, animation.centerDelay - since),
        widthDelay: math.max(0, animation.widthDelay - since),
        heightDelay: math.max(0, animation.heightDelay - since),
      );

  // The source's glass, in the container's coordinates.
  Rect get _glassRect => _glass!.insets.deflateRect(_sourceRect);

  // The source's glass, as large as the source is to its content at [t].
  Rect _contentRect(double t) {
    final glass = _glassRect;
    final (at, laidOut) = (_lookSize.valueAt(t), _source!.laidOutSize);
    if (at == laidOut || laidOut.isEmpty) return glass;
    return Rect.fromCenter(
      center: glass.center,
      width: glass.width * at.width / laidOut.width,
      height: glass.height * at.height / laidOut.height,
    );
  }

  // The circle at the center of [glass] a liquid zoom grows out of and
  // shrinks into.
  static Rect _dropOf(Rect glass) => Rect.fromCenter(
    center: glass.center,
    width: LiquidZoomTuning.drop,
    height: LiquidZoomTuning.drop,
  );

  // Where the source's glass rests inside a sheet at [sheet]: a small square
  // a third of the way from the source's center to the sheet's, kept deep
  // enough inside the sheet for the sheet's glass to cover it whole.
  Rect _dropRest(Rect sheet) {
    final source = _glassRect.center;
    final toward = source + (sheet.center - source) * LiquidZoomTuning.travel;
    final inside = sheet.deflate(2 * LiquidZoomTuning.rest);
    return Rect.fromCenter(
      center: inside.isEmpty
          ? sheet.center
          : Offset(
              toward.dx.clamp(inside.left, inside.right),
              toward.dy.clamp(inside.top, inside.bottom),
            ),
      width: LiquidZoomTuning.rest,
      height: LiquidZoomTuning.rest,
    );
  }

  /// Whether another sheet that comes out of the source now replaces this one.
  bool get isLanding =>
      phase == _ZoomPhase.closing && !_inPlace && !_given && !isIn;

  /// This sheet comes out of the source while [last] goes back into it: that is
  /// gone in the frame this one comes, as on iOS, and what lies below goes on
  /// from where that one has it.
  void replace(double t, _SheetZoom last) {
    _shadeGoesOn = true;
    _shade
      ..snap(t, last._shade.valueAt(t))
      ..setVelocity(t, last._shade.velocityAt(t))
      ..retarget(t, 0, spring: last._shade.spring);
    last._given = true;
  }

  /// The one that came in its place is gone before it was drawn: it goes on
  /// back.
  void takeBack() => _given = false;

  // Whether the sheet rests clear of the screen's edges, or came from there.
  bool get _floats => !_sheet._toDocked && !_sheet._layout!.form;

  /// Zooms the sheet out of its source from [t], or on from where a close or a
  /// drag has it.
  void open(double t) {
    final pull = _sheet._pull;
    final alone = pull == null && _floats;
    if (phase == _ZoomPhase.none) {
      _inPlace = _sheet.traits.reduceMotion && pull == null;
      if (_inPlace) return _cutIn(t);
      _glass = pull == null ? glassSource?.call() : null;
      _laid.snap(t, _heightAt(t));
      _rect.snap(t, _liquid ? _dropOf(_glassRect) : _sourceRect);
      if (!_shadeGoesOn) _shade.snap(t, 0);
      _reach.snap(t, 0);
      _look.snap(t, 1);
      _cornersTurn.end(t);
      squareBelow = false;
      if (_liquid) {
        _sheet._fill.snap(t, 0);
        _drop.snap(t, _glassRect);
        _fusions.clear();
      }
      if (_liquid || alone) _rounding.snap(t, 0);
    }
    phase = _ZoomPhase.opening;
    _shadeGoesOn = _goesBare = _cornersBack = false;
    _remains?.retarget(t, 1, spring: ZoomTuning.zoomOut);
    if (_liquid) {
      _animation = LiquidZoomTuning.open;
      _fusions.start(t, opening: true);
      _rounding.retarget(
        t,
        1,
        spring: LiquidZoomTuning.openCorners,
        delay: LiquidZoomTuning.openCornersDelay,
      );
      _look.retarget(t, 0, spring: LiquidZoomTuning.crossfade);
      _turnFill(t);
    } else {
      _animation = alone
          ? FloatingZoomTuning.open
          : const RectAnimation.all(ZoomTuning.zoomIn);
      _rounding.animate(t, 1, animation: _animation.width);
      _look.crossfade(t, show: false, spring: ZoomTuning.zoomIn);
    }
    land(t);
    _shade.retarget(t, 1, spring: ZoomTuning.zoomIn);
    _reach.animate(t, 1, animation: _animation.width);
    if (pull != null) follow(t, pull);
  }

  // The sheet stands where it is to rest from its first frame, and the dimming
  // whole under it.
  void _cutIn(double t) {
    phase = _ZoomPhase.opening;
    _standAt(t, _landing);
    squareBelow = _sheet._squareAtRest;
    _animation = const RectAnimation.all(ZoomTuning.zoomIn);
    _shade.snap(t, 1);
  }

  /// A finger takes the sheet from where the zoom has it.
  void takeUp(double t) {
    phase = _ZoomPhase.scrubbing;
    if (!_inPlace) return;
    _inPlace = false;
    _growOut(t, _rect.valueAt(t));
  }

  /// The opening zoom heads to where the sheet rests now, from where it is; the
  /// source's glass of a liquid one heads inside it.
  void land(double t) {
    final sheet = _landing;
    _rect.retarget(t, sheet, animation: _animation);
    if (_liquid) {
      _drop.retarget(
        t,
        _dropRest(sheet),
        animation: LiquidZoomTuning.sourceOut,
      );
    }
  }

  /// The sheet the zoom draws goes to a detent [height] tall.
  void layAt(double t, double height) =>
      _laid.animate(t, height, animation: _animation.height);

  // The law of the finger that pulls the sheet open, from its first layout on.
  ZoomPull _lawOf(_PullHold pull) {
    final source = pull.source ??= _sourceRect;
    return ZoomPull(
      source: source,
      target: _sheet.isLaidOut ? _landing : source,
      direction: pull.direction,
    );
  }

  /// Whether [pull], let go at [velocity], opens the sheet.
  bool opens(_PullHold pull, double velocity) =>
      !hasSource || _lawOf(pull).opens(pull.travel, velocity);

  /// The sheet that opens goes with the finger of [pull].
  void follow(double t, _PullHold pull) {
    final law = _lawOf(pull);
    const spring = ZoomTuning.dragSpring;
    final tracking = pull.tracks;
    pull.tracks = true;
    _animation = const RectAnimation.all(spring);
    _rect.retarget(
      t,
      law.frameAt(pull.travel),
      animation: _animation,
      tracking: tracking,
    );
    _look.retarget(
      t,
      ZoomPull.lookAt(pull.travel),
      spring: spring,
      tracking: tracking,
    );
    for (final part in [_shade, _reach]) {
      part.retarget(
        t,
        law.shareAt(pull.travel),
        spring: spring,
        tracking: tracking,
      );
    }
  }

  /// The finger that pulled the sheet open let it go: it comes the rest of the
  /// way.
  void letGo(double t) {
    turnBack(t);
    _look.retarget(t, 0, spring: ZoomTuning.returnSpring);
  }

  /// The finger of [drag] holds the sheet's top [below] points under its
  /// smallest detent (none above it): the zoom follows it there.
  void scrub(double t, _DragHold drag, double below) {
    final sheet = _standing;
    if (phase != _ZoomPhase.scrubbing) {
      _shade.snap(t, _sheet._lawEntry);
      _drawAt(t, sheet);
      squareBelow = true;
      phase = _ZoomPhase.scrubbing;
      drag.tracks = true;
    }
    drag.scrubbed = below;
    final grip = drag.grip ?? Offset(sheet.width / 2, 0);
    final frame = ZoomFrame.dragFrame(
      sheet,
      sheet.topLeft + grip,
      Offset(0, below),
    );
    const follow = RectAnimation.all(ZoomTuning.dragSpring);
    _rect.retarget(t, frame, animation: follow, tracking: drag.tracks);
    // Up past the smallest detent the sheet is laid out as tall as the finger
    // pulls it, what is left of a change of detent apart.
    _laid.shift(_laid.target, _heightAt(t));
    // The source's glass rides inside the frame the finger holds, on from
    // where it was where the finger caught a zoom in flight.
    if (_liquid) {
      _drop.retarget(
        t,
        _dropRest(frame),
        animation: follow,
        tracking: drag.tracks,
      );
    }
    drag.tracks = true;
  }

  // The zoom takes over a sheet that slides or rests at [sheet], as it is
  // drawn.
  void _drawAt(double t, Rect sheet) {
    _inPlace = false;
    _standAt(t, sheet);
    _growOut(t, sheet);
  }

  void _standAt(double t, Rect sheet) {
    _rect.snap(t, sheet);
    _laid.snap(t, _heightAt(t));
    _reach.snap(t, 1);
    _look.snap(t, 0);
    _glass = null;
  }

  // The sheet at [sheet] is out of the glass of its source, where that has any.
  void _growOut(double t, Rect sheet) {
    _glass = glassSource?.call();
    if (_liquid) {
      _drop.snap(t, _dropRest(sheet));
      _rounding.snap(t, 1);
      _fusions.clear();
    }
  }

  /// The finger let go short of a dismissal: the zoom carries the sheet back to
  /// where it rests.
  void turnBack(double t) {
    phase = _ZoomPhase.opening;
    _animation = const RectAnimation.all(ZoomTuning.returnSpring);
    land(t);
    _shade.retarget(t, 1, spring: ZoomTuning.returnSpring);
    _reach.retarget(t, 1, spring: ZoomTuning.returnSpring);
  }

  /// Zooms the sheet back into its source from [t], moving down at [velocity]
  /// where it slid until now, or fades it out where it rests under Reduce
  /// Motion, unless it goes [byHand].
  void close(double t, double velocity, {required bool byHand}) {
    if (phase == _ZoomPhase.closing) return;
    // The scrub's frame goes on at its own velocity.
    final scrubbed = phase == _ZoomPhase.scrubbing;
    final shown = _sheet._lawEntry;
    if (!draws) {
      if (_sheet.traits.reduceMotion && !byHand) {
        _standAt(t, _standing);
        _inPlace = true;
      } else {
        _drawAt(t, _standing);
      }
      squareBelow = _sheet._squareAtRest;
    }
    _shade.snap(t, shown);
    phase = _ZoomPhase.closing;
    if (_inPlace) {
      _left.retarget(t, 0, spring: _fadeOut);
      _shade.retarget(t, 0, spring: ZoomTuning.zoomOut);
      return;
    }
    _ride.setOff(t);
    _goesBare = !_sourceShows && _look.valueAt(t) < MotionRest.opacity;
    if (_goesBare || _remains != null) {
      _left.retarget(t, _goesBare ? 0 : 1, spring: ZoomTuning.zoomOut);
    }
    if (velocity != 0 && !scrubbed) {
      _rect.setVelocity(t, RectVelocity(center: Offset(0, velocity)));
    }
    final alone = velocity == 0 && !scrubbed;
    _closeStart = t;
    if (_liquid) {
      _closeLiquid(t);
    } else {
      if (!alone) {
        _animation = const RectAnimation(
          center: ZoomTuning.interactivePosition,
          width: ZoomTuning.interactiveTransform,
          height: ZoomTuning.interactiveTransform,
        );
      } else if (_floats) {
        _animation = FloatingZoomTuning.close;
        _rounding.animate(t, 0, animation: _animation.width);
      } else {
        _animation = const RectAnimation.all(ZoomTuning.zoomOut);
        _turnCorners(t);
      }
      _rect.retarget(t, _sourceRect, animation: _animation);
    }
    _shade.retarget(t, 0, spring: ZoomTuning.zoomOut);
    if (_liquid || alone) {
      _reach.animate(t, 0, animation: _animation.width);
    } else {
      _reach.retarget(t, 0, spring: ZoomTuning.interactiveReach);
    }
    _lookBack(t);
    _layLook(t);
  }

  // The look comes back over the sheet's content. A source that nothing shows
  // as the sheet sets off has none: what it was last shown as may be another
  // thing.
  //
  // NEAR: a page goes to the middle of the screen then; a sheet, which goes to
  // where its source last was, is not captured.
  void _lookBack(double t) {
    if (_goesBare) return;
    if (_liquid) {
      _look.retarget(t, 1, spring: LiquidZoomTuning.crossfade);
    } else {
      _look.crossfade(t, show: true, spring: _reach.spring);
    }
  }

  // The liquid close: the sheet shrinks into the circle at the source's
  // center, the source's glass travels back and regains its shape, the
  // corners round up, a fusion of its own fuses the two, and a docked
  // sheet's fill gives way to their glass with its content.
  void _closeLiquid(double t) {
    _animation = LiquidZoomTuning.close;
    final glass = _glassRect;
    _rect.retarget(t, _dropOf(glass), animation: _animation);
    _drop.retarget(t, glass, animation: LiquidZoomTuning.sourceBack);
    _rounding.retarget(
      t,
      LiquidZoomTuning.closeRounding,
      spring: LiquidZoomTuning.closeCorners,
    );
    _fusions.start(t, opening: false);
    _turnFill(t);
  }

  // The sheet's fill turns to the source's glass, or out of it.
  void _turnFill(double t) => _sheet._fill.retarget(
    t,
    _sheet._fillTarget,
    spring: LiquidZoomTuning.crossfade,
  );
}
