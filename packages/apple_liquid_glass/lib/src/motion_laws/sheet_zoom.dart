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

  /// The source's corner radius.
  required final double sourceRadius,

  /// The opacity of the source's look over the container, 0 to 1.
  required final double look,

  /// The opacity of the whole sheet with all that its zoom draws, 0 to 1: the
  /// source's own at the source ([SourceGeometry.opacity]), and full on the
  /// sheet. A sheet that goes back while nothing shows its source any more
  /// fades out on its way.
  ///
  /// NEAR: neither is captured on iOS.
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
      other.sourceRadius == sourceRadius &&
      other.look == look &&
      other.opacity == opacity;

  @override
  int get hashCode =>
      Object.hash(rect, reach, source, sourceRadius, look, opacity);

  @override
  String toString() =>
      'SheetZoom($rect, reach: $reach, source: $source, '
      'sourceRadius: $sourceRadius, look: $look, opacity: $opacity)';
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

  /// The sheet's glass in this frame, of corners that rest at [top] and
  /// [bottom].
  RRect sheet(double top, double bottom) {
    final upper = Radius.circular(radiusFor(top));
    final lower = Radius.circular(radiusFor(bottom));
    return RRect.fromRectAndCorners(
      rect,
      topLeft: upper,
      topRight: upper,
      bottomLeft: lower,
      bottomRight: lower,
    );
  }

  /// The sheet's glass ([sheet]) of corners that rest at [top] and
  /// [bottom] and the source's fused into one body.
  GlassOutline outline(double top, double bottom) {
    _zoom
      .._restingTop = top
      .._restingBottom = bottom;
    return _zoom._fusion.silhouette(
      sheet(top, bottom),
      glass._pressed(drop),
      fusion,
    );
  }
}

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
/// fused with it.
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
  // How far the sheet has come out of its source, on the spring its size is on.
  late final MotionValue<double> _reach = _own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );
  late final MotionValue<double> _look = _own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );
  late final _lookSize = ZoomLookSize(_own);
  // How much is left to see of a sheet that goes back while nothing shows its
  // source any more, or null while that never was.
  MotionValue<double>? _remains;
  bool _sourceShows = true;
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
  // When the liquid close began, which its axes' delays count from.
  double _closeStart = 0;
  // The source's glass: out of the source and into the opening sheet, and
  // back.
  late final MotionRect _drop = _own(MotionRect(Rect.zero));
  // How far the corners have rounded from the virtual radius toward the
  // sheet's own, 0 to 1.
  late final MotionValue<double> _rounding = _own(
    MotionValue<double>(1, converter: MotionConverter.opacity),
  );
  late final FusionTurns _fusions = FusionTurns(MenuTuning.standard);
  late final MenuFusion _fusion = MenuFusion();
  // The corners the view last fused the sheet with, at rest: what the
  // fusions computed ahead round the sheet with.
  double _restingTop = 0;
  double _restingBottom = 0;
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
          !_laid.restsAt(_now) ||
          !_shade.restsAt(_now) ||
          !_reach.restsAt(_now) ||
          (_liquid &&
              (!_drop.restsAt(_now) ||
                  !_rounding.restsAt(_now) ||
                  !_fusions.endedAt(_now))),
    _ZoomPhase.scrubbing || _ZoomPhase.closing => true,
  };

  /// Whether a liquid zoom still moves though no part of the motion does: it
  /// draws until its fusion's envelopes end.
  bool get holds =>
      _liquid && phase != _ZoomPhase.none && !_fusions.endedAt(_now);

  /// Whether a sheet that goes back into its source is in it, and still, or
  /// gone where it was.
  bool get isIn =>
      _rect.restsAt(_now, 0.5) &&
      (_remains?.restsAt(_now) ?? true) &&
      (!_liquid || (_drop.restsAt(_now, 0.5) && _fusions.endedAt(_now)));

  /// How far the zoom has come out from under the screen's dimming, 0 to 1.
  double get shade => _shade.valueAt(_now).clamp(0.0, 1.0);

  /// What [shade] comes to rest at.
  double get shadeTarget => _shade.target.clamp(0.0, 1.0);

  /// The height the sheet is laid out at while the zoom draws it.
  double get laid => _laid.valueAt(_now);

  /// The zoom while it draws the sheet.
  SheetZoom? get frame {
    if (!draws) return null;
    final t = _now;
    final reach = _reach.valueAt(t).clamp(0.0, 1.0);
    return SheetZoom(
      rect: _rect.valueAt(t).shift(_carriedAt(t)),
      reach: reach,
      source: _lookSize.valueAt(t),
      sourceRadius: _source!.borderRadius.topLeft.x,
      look: _liquid ? 0 : _look.valueAt(t).clamp(0.0, 1.0),
      opacity:
          lerpDouble(_sourceOpacity, 1, reach)! *
          (_remains?.valueAt(t).clamp(0.0, 1.0) ?? 1),
    );
  }

  /// The liquid zoom while it draws the sheet.
  LiquidZoom? get liquid => _liquid && draws ? _liquidAt(_now) : null;

  LiquidZoom _liquidAt(double t) {
    final carried = _carriedAt(t);
    final rect = _rect.valueAt(t).shift(carried);
    final drop = _drop.valueAt(t).shift(carried);
    final round = math.min(drop.width, drop.height) / 2;
    return LiquidZoom._(
      rect: rect,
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
    if (!_liquid) return;
    if (!draws) {
      _fusion.settle();
    } else if (!_fusions.endedAt(t)) {
      _prefetch();
    }
  }

  // Computes ahead the fusions of the frames to come, as a menu does.
  void _prefetch() {
    if (!MenuFusion.prefetches || _restingBottom == 0) return;
    final period = _sheet.clock.framePeriod;
    final t = _now;
    for (var frame = 1; frame <= MenuFusion.prefetchFrames; frame++) {
      final ahead = t + period * frame;
      final radius = _fusions.radiusAt(ahead);
      if (radius < MenuFusion.minimumRadius) continue;
      final zoom = _liquidAt(ahead);
      _fusion.prefetch(
        zoom.sheet(_restingTop, _restingBottom),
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
      if (phase == _ZoomPhase.closing) {
        _fadeOut(t);
        _lookBack(t);
      }
    }
    final left = _ride.leftBy(t, geometry);
    if (geometry == null) return;
    final size = _source?.rect.size;
    _source = geometry;
    _sourceOpacity = preview != null && lookOf?.call() == preview
        ? 1
        : geometry.opacity;
    _layLook(t);
    if (phase != _ZoomPhase.closing) return;
    if (geometry.rect.size == size && left == Offset.zero) return;
    _closeSource = _closeSource!.shift(left);
    final source = Rect.fromCenter(
      center: _closeSource!.center,
      width: _sourceRect.width,
      height: _sourceRect.height,
    );
    if (_liquid) {
      // Each axis still waits what is left of its delay.
      final since = t - _closeStart;
      final glass = _glass!.insets.deflateRect(source);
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
      _rect.retarget(t, source, animation: _animation);
    }
  }

  // Fades a sheet out that has no source to go back into, and in again where
  // the source is back or the sheet comes out once more.
  void _fadeOut(double t) {
    final shows = _sourceShows || phase != _ZoomPhase.closing;
    if (shows && _remains == null) return;
    _left.retarget(t, shows ? 1 : 0, spring: ZoomTuning.zoomOut);
  }

  MotionValue<double> get _left => _remains ??= _own(
    MotionValue<double>(1, converter: MotionConverter.opacity),
  );

  void _layLook(double t) => _lookSize.follow(
    t,
    _source!.laidOutSize,
    look: lookOf?.call(),
    drawn: phase != _ZoomPhase.none && _look.valueAt(t) > 0,
    back: phase != _ZoomPhase.closing
        ? null
        : _liquid
        ? LiquidZoomTuning.sourceBack.width
        : _animation.width,
  );

  // Where the source stood as the close began, in the container's coordinates,
  // and wherever it was placed at once since: what the closing sheet heads to,
  // drawn moved along with the rest of the source's way ([SourceRide]).
  Rect? _closeSource;
  final _ride = SourceRide();

  // How far the closing sheet is drawn moved along with the source at [t]
  // ([ZoomFrame.carried]).
  Offset _carriedAt(double t) => switch (_closeSource) {
    final from? when phase == _ZoomPhase.closing => ZoomFrame.carried(
      from,
      _sourceRect,
      _reach.valueAt(t),
    ),
    _ => Offset.zero,
  };

  // The close ends where the sheet is drawn, and as fast: its course takes the
  // move it was drawn with.
  void _endCarry(double t) {
    final from = _closeSource;
    if (from == null) return;
    final carried = _carriedAt(t);
    _closeSource = null;
    if (carried == Offset.zero) return;
    final along = ZoomFrame.carriedVelocity(
      from,
      _sourceRect,
      _reach.valueAt(t),
      _reach.velocityAt(t),
    );
    for (final part in [_rect, if (_liquid) _drop]) {
      final at = part.valueAt(t);
      final RectVelocity(:center, :size) = part.velocityAt(t);
      part
        ..shift(at, at.shift(carried))
        ..setVelocity(t, RectVelocity(center: center + along, size: size));
    }
  }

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

  // The origin of the zoom this one goes back as, until it opens, and whether
  // another went on from this one, which draws nothing since.
  Offset? _takenAt;
  bool _given = false;

  /// Whether it goes on from where another zoom had the sheet, and has not
  /// opened since.
  bool get goesOn => _takenAt != null;

  /// Whether another zoom out of the source may go on from this one.
  bool get isLanding => phase == _ZoomPhase.closing && !_given && !isIn;

  /// Goes on back into the source as [from] does at [t], from where it is
  /// drawn, until it opens; [from] draws nothing any more.
  ///
  /// NEAR, as a page pushed again does: a sheet shown again meanwhile is not
  /// captured on iOS.
  void takeOver(double t, _SheetZoom from) {
    _takenAt = _sheet.origin = from._sheet.origin;
    _given = false;
    phase = _ZoomPhase.closing;
    _glass = from._glass;
    _animation = from._animation;
    _closeStart = from._closeStart;
    _closeSource = from._closeSource;
    for (final (part, last) in [
      (_laid, from._laid),
      (_shade, from._shade),
      (_reach, from._reach),
      (_look, from._look),
      (_sheet._fill, from._sheet._fill),
      (_left, from._left),
      if (_liquid) (_rounding, from._rounding),
    ]) {
      part
        ..snap(t, last.valueAt(t))
        ..setVelocity(t, last.velocityAt(t))
        ..retarget(t, last.target, spring: last.spring);
    }
    final since = t - _closeStart;
    for (final (part, last, animation) in [
      (_rect, from._rect, _animation),
      if (_liquid) (_drop, from._drop, LiquidZoomTuning.sourceBack),
    ]) {
      part
        ..snap(t, last.valueAt(t))
        ..setVelocity(t, last.velocityAt(t))
        ..retarget(
          t,
          last.target,
          animation: _delayedSince(animation, since),
        );
    }
    if (_liquid) _fusions.goOnFrom(from._fusions);
    _lookSize.follow(
      t,
      from._lookSize.valueAt(t),
      look: lookOf?.call(),
      drawn: false,
    );
    _layLook(t);
    from._give(t);
  }

  void _give(double t) {
    _given = true;
    _rect.snap(t, _rect.target);
    _shade.snap(t, 0);
    _left.snap(t, 0);
    if (_liquid) {
      _drop.snap(t, _drop.target);
      _fusions.clear();
    }
  }

  // The sheet that goes on from another's zoom stands in a place of its own, of
  // its own height, and reads the source's glass itself.
  void _settleIn(double t, Offset origin) {
    _takenAt = null;
    final by = origin - _sheet.origin;
    if (by != Offset.zero) {
      _closeSource = _closeSource?.shift(by);
      for (final part in [_rect, if (_liquid) _drop]) {
        final at = part.valueAt(t);
        part.shift(at, at.shift(by));
      }
    }
    if (_liquid) _glass = glassSource?.call();
  }

  /// Zooms the sheet out of its source from [t], or on from where a close, a
  /// drag or the zoom before it has it.
  void open(double t) {
    final taken = _takenAt;
    if (taken != null) _settleIn(t, taken);
    _endCarry(t);
    final pull = _sheet._pull;
    if (phase == _ZoomPhase.none) {
      _glass = pull == null ? glassSource?.call() : null;
      _laid.snap(t, _heightAt(t));
      _rect.snap(t, _liquid ? _dropOf(_glassRect) : _sourceRect);
      _shade.snap(t, 0);
      _reach.snap(t, 0);
      _look.snap(t, 1);
      if (_liquid) {
        _sheet._fill.snap(t, 0);
        _drop.snap(t, _glassRect);
        _rounding.snap(t, 0);
        _fusions.clear();
      }
    }
    phase = _ZoomPhase.opening;
    _fadeOut(t);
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
      _animation = const RectAnimation.all(ZoomTuning.zoomIn);
      _look.retarget(
        t,
        0,
        spring: ZoomTuning.crossfade,
        delay: ZoomTuning.crossfadeDelay,
      );
    }
    if (taken != null) {
      layAt(t, _heightAt(t));
      _turnFill(t);
    }
    land(t);
    _shade.retarget(t, 1, spring: ZoomTuning.zoomIn);
    _reach.animate(t, 1, animation: _animation.width);
    if (pull != null) follow(t, pull);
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
    _rect.snap(t, sheet);
    _laid.snap(t, _heightAt(t));
    _reach.snap(t, 1);
    _look.snap(t, 0);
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
  /// where it slid until now.
  void close(double t, double velocity) {
    if (phase == _ZoomPhase.closing) return;
    // The scrub's frame goes on at its own velocity.
    final scrubbed = phase == _ZoomPhase.scrubbing;
    final shown = _sheet._lawEntry;
    if (!draws) _drawAt(t, _standing);
    _shade.snap(t, shown);
    phase = _ZoomPhase.closing;
    _closeSource = _sourceRect;
    _fadeOut(t);
    if (velocity != 0 && !scrubbed) {
      _rect.setVelocity(t, RectVelocity(center: Offset(0, velocity)));
    }
    if (_liquid) {
      _closeLiquid(t);
    } else {
      _animation = velocity == 0 && !scrubbed
          ? const RectAnimation.all(ZoomTuning.zoomOut)
          : const RectAnimation(
              center: ZoomTuning.interactivePosition,
              width: ZoomTuning.interactiveTransform,
              height: ZoomTuning.interactiveTransform,
            );
      _rect.retarget(t, _sourceRect, animation: _animation);
    }
    _lookBack(t);
    _shade.retarget(t, 0, spring: ZoomTuning.zoomOut);
    _reach.animate(t, 0, animation: _animation.width);
    _layLook(t);
  }

  // The look comes back over the sheet's content. A source that nothing shows
  // as the sheet sets off has none: what it was last shown as may be another
  // thing.
  void _lookBack(double t) {
    if (!_sourceShows) return;
    _look.retarget(
      t,
      1,
      spring: _liquid ? LiquidZoomTuning.crossfade : ZoomTuning.crossfade,
    );
  }

  // The liquid close: the sheet shrinks into the circle at the source's
  // center, the source's glass travels back and regains its shape, the
  // corners round up, a fusion of its own fuses the two, and a docked
  // sheet's fill gives way to their glass with its content.
  void _closeLiquid(double t) {
    _animation = LiquidZoomTuning.close;
    _closeStart = t;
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
