import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart' show InteractionSession;
import 'package:apple_liquid_glass/src/motion_laws/flex_integrator.dart';
import 'package:apple_liquid_glass/src/motion_laws/flex_interaction.dart';
import 'package:apple_liquid_glass/src/motion_laws/flex_spec.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_fusion.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_tuning.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_values.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_event.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_layout.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_tuning.dart';
import 'package:apple_liquid_glass/src/motion_laws/zoom_frame.dart';
import 'package:apple_liquid_glass/src/motion_laws/zoom_pull.dart';
import 'package:flutter/foundation.dart' show ValueGetter;
import 'package:flutter/painting.dart' show AxisDirection, EdgeInsets;
import 'package:meta/meta.dart';

export 'package:apple_liquid_glass/motion/animation.dart'
    show Projection, PulledOpen, Sourced;

part 'package:apple_liquid_glass/src/motion_laws/sheet_geometry.dart';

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

  /// How far the container has come from the source toward the sheet, 0 to
  /// 1.
  required final double reach,

  /// The source's size.
  required final Size source,

  /// The source's corner radius.
  required final double sourceRadius,

  /// The opacity of the source's look over the container, 0 to 1.
  required final double look,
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
      other.look == look;

  @override
  int get hashCode => Object.hash(rect, reach, source, sourceRadius, look);

  @override
  String toString() =>
      'SheetZoom($rect, reach: $reach, source: $source, '
      'sourceRadius: $sourceRadius, look: $look)';
}

/// The motion of an iOS 27 sheet: its height between detents, its
/// translation while presenting and dismissing, how far it docks to the
/// screen edges and how much it dims what is behind it.
///
/// Heights are the sheet's unscaled heights in pixels, bottom safe area
/// included; the translation moves the sheet down from its resting place.
/// Presenting, dismissing and moving between detents ride
/// [SheetTuning.spring] (a fast release [SheetTuning.flingSpring]), or the
/// springs it was made with, and carry velocity through every retarget. A
/// sheet resting below the large detent floats: it is the full-width sheet
/// scaled down so that it keeps [SheetMotion.floatingInset] from the sides
/// and the bottom. UIKit
/// docks it to the large detent as one transform interpolated by the
/// docking progress, the fraction of the height travelled between where
/// the transition started and the large detent (on the way back, between
/// the large detent and the floating one the sheet heads to); the scale,
/// the bottom corner radius ([bottomRadius]) and the opaque background
/// follow the same fraction. A move between two floating detents keeps the
/// sheet floating throughout. A sheet laid out clear of the window's edges
/// ([SheetLayout.edgeAttached] false) keeps its own width instead: it is
/// not scaled and never docks, its corners are
/// [SheetLayout.detachedRadius], and it hides below the bottom safe area it
/// stands on.
///
/// The opaque fill that replaces the glass at the large detent follows
/// the sheet's spring on its own toward the background of the detent
/// the sheet heads to: in a settle or a programmatic change it keeps pace
/// with the docking, while a drag switches it where the docking progress
/// crosses [SheetTuning.backgroundSwitch], so the glass gives way to
/// the fill at a point of the drag rather than along it.
///
/// A touch swells a floating sheet by the lift of the glass press of a
/// surface its unscaled size ([FlexSpec.liftScaleFor]): 1.0331 for a 70
/// point capsule on a 402 point screen, 1.0085 at the medium detent, on
/// the spec's tracking spring, and lets it go on its scale spring. The
/// swell holds through the drag the touch turns into. A drag moves
/// the sheet's top edge with the finger: between the smallest
/// and the largest detent the height follows it point for point, above
/// a floating largest detent it rubber-bands toward the maximum height
/// (at most [SheetTuning.stretchLimit]), a docked sheet does not
/// move up, and below the smallest the whole sheet slides down. A sheet
/// that floats when the drag begins stretches as UIKit's glass press
/// stretches a surface its size ([stretch]), and springs back on release.
/// A release settles on the detent nearest to where the velocity projects
/// the top ([dragEnd]), or leaves the screen where its bottom edge is
/// nearer. A tap on the drag handle band cycles to the next detent.
///
/// Height and offset rest within [MotionRest.length], the swell and the
/// stretch within [MotionRest.scale] of the sheet's longer side, the
/// sideways drift within [MotionRest.length] of the inset, the fill within
/// [MotionRest.opacity]: invisible, NEAR.
///
/// As a presentation's motion it is made before the sheet is laid out
/// ([SheetMotion.presented]) and learns its detents from [layout]: until
/// then it holds no heights, is opening once opened, and a leave ends the
/// presentation at once.
///
/// Presented with a source it heard of ([sourceMoved]), the sheet zooms out
/// of it and back into it, as UIKit's sheet with the zoom transition does:
/// a container that grows from the source's frame to the sheet's rect at
/// its detent on UIKit's zoom-in spring (0.34 s, critically damped) and
/// shrinks back on its zoom-out spring (0.34 s, damping 0.92) ([zoom]).
/// Dragged below its smallest detent it does not slide: the container
/// follows the finger as a zoomed page does, shrinking about where the
/// finger holds it ([dragStart]), 0.4 of its size per 0.6 of its height of
/// travel. A release whose projection passes 150 points sends it into the
/// source on UIKit's interactive springs, any other back to a detent on
/// UIKit's return spring (0.25 s, critically damped). A sheet that may
/// not go away by a drag ([dismissible]) slides and resists there as any
/// sheet does. A finger that catches the zoom on its way out takes it from
/// where it is; NEAR: one that may not go away it puts at once where a
/// sliding sheet would stand. Under Reduce Motion it slides and the source
/// stays in place.
///
/// A finger that pulls the source opens the sheet as it opens a zoomed page
/// ([PulledOpen]): the container keeps under it from the source, out of glass
/// as out of a card, and a release sends it on to its detent or back. Under
/// Reduce Motion the sheet slides in by itself as the pull begins.
///
/// Measured: the docking, the press swell and drag stretch of a floating sheet
/// and the release (sheets passport, "Spec - laws" and "Spec - release, checked
/// on every drag recording"); the zoom's springs and its drag law (sheets
/// passport, "Spec - zoom from a source"; navigation-pages passport for the
/// law), not checked on a device. Films of the native sheet fit its release at
/// 100 points or 1050 points a second and its return on a faster spring
/// (0.196 s); the measured values stand until a film of this sheet checks them.
///
/// See also:
///
///  * [SheetLayout], what a host tells the motion about the room it has.
///  * `GlassSheetDetent`, the heights it rests at.
///  * [SheetEvent], what the motion tells its host.
///  * `GlassSheet`, the widget that runs it.
final class SheetMotion extends Motion
    with Presented, PredictiveBack, Sourced, PulledOpen {
  /// Creates a motion with the given detent [heights] (ascending), resting
  /// hidden below the screen until [present].
  ///
  /// [fullHeight] is the height of a sheet at the maximum detent value,
  /// the room a drag up may stretch a floating sheet into; null takes the
  /// largest detent, which leaves no room.
  ///
  /// [spring], [flingSpring], [release] and [flingVelocity] replace the
  /// measured law's; null keeps it.
  SheetMotion({
    required List<double> heights,
    required this.width,
    required int initial,
    double? fullHeight,
    this._dockedIndex,
    this._undimmedIndex,
    this.dismissible = true,
    this.scalesOnTouch = true,
    this.inset = SheetMotion.floatingInset,
    this._displayRadius,
    Spring? spring,
    Spring? flingSpring,
    Projection? release,
    double? flingVelocity,
    super.clock,
  }) : _spring = spring ?? SheetTuning.spring,
       _flingSpring = flingSpring ?? SheetTuning.flingSpring,
       _release = release ?? SheetTuning.release,
       _flingVelocity = flingVelocity ?? SheetTuning.flingVelocity,
       _heights = List<double>.unmodifiable(heights),
       _capsules = List.filled(heights.length, false),
       _fullHeight = fullHeight ?? heights.last,
       _index = initial,
       _restingHeight = heights[initial],
       _restingFill = initial == _dockedIndex ? 1 : 0 {
    _restAt(0, initial);
  }

  /// Creates the motion of a presented sheet on [clock], hidden and holding
  /// no heights until its first [layout].
  ///
  /// [spring], [flingSpring], [release] and [flingVelocity] replace the
  /// measured law's; null keeps it.
  SheetMotion.presented({
    this.dismissible = true,
    this.scalesOnTouch = true,
    this.inset = SheetMotion.floatingInset,
    this._displayRadius,
    Spring? spring,
    Spring? flingSpring,
    Projection? release,
    double? flingVelocity,
    super.clock,
  }) : _spring = spring ?? SheetTuning.spring,
       _flingSpring = flingSpring ?? SheetTuning.flingSpring,
       _release = release ?? SheetTuning.release,
       _flingVelocity = flingVelocity ?? SheetTuning.flingVelocity,
       _heights = const [],
       _capsules = const [],
       width = 0,
       _fullHeight = 0,
       _index = 0,
       _restingHeight = 0,
       _restingFill = 0;

  /// The gap around a sheet resting below the large detent, in points:
  /// it floats this far from the sides and the bottom of the screen.
  ///
  /// Measured (sheets passport, "Spec - laws").
  static const double floatingInset = sheetFloatingInset;

  /// The gap around a capsule, a detent [SheetLayout.capsuleHeight] tall
  /// or less: this far, in points, from the sides and the bottom.
  ///
  /// Measured (sheets passport, "Spec - laws").
  static const double capsuleInset = 28;

  /// The band at the top of the sheet, in unscaled points, where a tap
  /// cycles the detents as a tap on the drag handle does.
  ///
  /// iOS cycled them on a tap 25 points below the top edge; how far down it
  /// reaches was not measured. NEAR, ours: UIKit gives the drag handle no hit
  /// band of its own.
  static const double dragHandleHitHeight = 40;

  @override
  bool get needsFullFrameRate => true;

  List<double> _heights;
  // Whether each of [_heights] is a capsule.
  List<bool> _capsules;
  double _fullHeight;

  /// The width of the container in pixels.
  double width;

  /// The corner radius of the display, or null where the platform reports none:
  /// the radius the bottom corners turn to as the sheet docks, less [inset]
  /// while it floats.
  ///
  /// The host updates it with every layout.
  double? get displayRadius => _displayRadius;
  set displayRadius(double? value) {
    if (value == _displayRadius) return;
    _displayRadius = value;
    changed();
  }

  double? _displayRadius;

  /// The index of the detent that docks the sheet edge to edge, or null
  /// when no detent does.
  int? get dockedIndex => _dockedIndex;
  int? _dockedIndex;

  /// The index of the largest detent that does not dim, or null when
  /// every detent dims.
  int? get undimmedIndex => _undimmedIndex;
  int? _undimmedIndex;

  /// Whether a drag down may dismiss the sheet; otherwise the pull below the
  /// smallest detent rubber-bands.
  ///
  /// The host updates it before each drag and again before its release (a
  /// PopScope may turn dismissal off, also under the finger).
  bool dismissible;

  /// Whether a floating sheet swells under a touch and stretches along a drag,
  /// as UIKit's sheets do (the glass press of any surface: [stretch]); false
  /// keeps it its size and shape under a finger.
  ///
  /// Under Reduce Motion it does neither, as UIKit's flex holds still.
  bool scalesOnTouch;

  /// The gap around the floating sheet in pixels.
  final double inset;

  // The spring it presents, dismisses and moves between detents on, the one
  // a fast release settles on, how far a release carries it and the speed
  // from which a release goes one detent on: the measured law's unless the
  // sheet was given its own.
  final Spring _spring;
  final Spring _flingSpring;
  final Projection _release;
  final double _flingVelocity;

  // Whether the sheet hangs from the container's bottom edge, and the
  // bottom safe area a sheet that does not stands on.
  bool _attached = true;
  // How far above the container's bottom a sheet that is not edge-attached
  // rests: the bottom safe area, or below a form sheet's card. It moves by
  // the height's rules ([layout]): on the keyboard spring where UIKit
  // announces the keyboard, at once where the keyboard comes unannounced,
  // otherwise on the spring it last moved on.
  late final MotionValue<double> _bottomLift = own(
    MotionValue<double>(
      0,
      spring: _spring,
      converter: MotionConverter.length,
    ),
  );

  // What holds the sheet in place of its springs, with all that a hold knows:
  // one thing at a time, and nothing of it once it let go.
  _Hold? _hold;
  _DragHold? get _drag => switch (_hold) {
    final _DragHold drag => drag,
    _ => null,
  };
  _PullHold? get _pull => switch (_hold) {
    final _PullHold pull => pull,
    _ => null,
  };

  final double _restingHeight;
  final double _restingFill;

  late final MotionValue<double> _height = own(
    MotionValue<double>(
      _restingHeight,
      spring: _spring,
      converter: MotionConverter.length,
    ),
  );
  late final MotionValue<double> _offset = own(
    MotionValue<double>(
      0,
      spring: _spring,
      converter: MotionConverter.length,
    ),
  );
  late final MotionValue<double> _fill = own(
    MotionValue<double>(
      _restingFill,
      spring: _spring,
      converter: MotionConverter.opacity,
    ),
  );
  // How far the touch's lift has come, 0 to 1: the swell is the flex lift
  // of the sheet's unscaled size times it ([_pressScaleAt]).
  late final MotionValue<double> _press = own(
    MotionValue<double>(
      0,
      restDistance: () => _scaleRest / math.max(_liftAt(now) - 1, 1e-3),
    ),
  );
  // The drag's flex: UIKit's glass press on the sheet's unscaled size,
  // without its lift (the swell is [_press]), the sheet's centre the
  // surface whose movement it takes ([_SheetFlexLoop]).
  late final _flex = FlexChannels(
    own,
    rest: () => MotionRest.length,
    extent: () => _unscaledAt(now).longestSide,
  );
  final _filter = FlexIntegrator();
  late final _flexLoop = own(_SheetFlexLoop(this));
  double? _previousCentre;
  late final MotionValue<double> _drift = own(
    MotionValue<double>(
      0,
      spring: _spring,
      restDistance: () => _driftRest,
    ),
  );

  /// Where the sheet's container stands on the screen: a source the sheet
  /// zooms out of is given in the screen's coordinates.
  Offset origin = Offset.zero;

  SourceGeometry? _source;
  // The zoom's frame: out of the source toward where the sheet rests, or
  // back into the source from where the sheet stood.
  late final MotionRect _zoom = own(MotionRect(Rect.zero));
  // How far the zoom has come out from under the screen's dimming: the
  // shade starts where a drag left it, which the frame does not.
  late final MotionValue<double> _zoomDim = own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );
  late final MotionValue<double> _look = own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );
  _ZoomPhase _zooming = _ZoomPhase.none;
  RectAnimation _zoomAnimation = const RectAnimation.all(ZoomTuning.zoomIn);

  ValueGetter<ZoomGlass?>? _glassSource;

  // The glass the zoom that draws the sheet grows out of, where it is the
  // liquid one.
  ZoomGlass? _glass;
  bool get _liquid => _glass != null;
  // When the liquid close began, which its axes' delays count from.
  double _closeStart = 0;
  // The source's glass: out of the source and into the opening sheet, and
  // back.
  late final MotionRect _drop = own(MotionRect(Rect.zero));
  // How far the corners have rounded from the virtual radius toward the
  // sheet's own, 0 to 1.
  late final MotionValue<double> _rounding = own(
    MotionValue<double>(1, converter: MotionConverter.opacity),
  );
  late final FusionTurns _fusions = FusionTurns(MenuTuning.standard);
  late final MenuFusion _fusion = MenuFusion();
  // The corners the view last fused the sheet with, at rest: what the
  // fusions computed ahead round the sheet with.
  double _restingTop = 0;
  double _restingBottom = 0;
  // The far end of the zoom from the source: where the sheet rests, or
  // where it stood as it began to zoom back.
  Rect _zoomSheet = Rect.zero;
  // The height the sheet is laid out at while a zoom draws it: its detent's,
  // on the way there from the one before with the zoom's frame.
  late final MotionValue<double> _laid = own(
    MotionValue<double>(0, converter: MotionConverter.length),
  );

  Rect get _sourceRect => _source!.rect.shift(-origin);

  // Where the sheet stands as it slides.
  Rect get _sheetRect => _slidRect(_layout!.size.height);

  // Where a zoom that draws the sheet lands it: where the sheet stands,
  // its lift and stretch under a finger let go, so that the sheet takes
  // over where the zoom leaves it once those have relaxed.
  Rect get _zoomLanding => _slidRect(_layout!.size.height, untouched: true);

  bool get _zooms => _source != null && !traits.reduceMotion && isLaidOut;

  // Whether a finger below the smallest detent scrubs the zoom, which may
  // take the sheet away.
  bool get _scrubs => _zooms && dismissible && !_fullScreen;

  // Whether the zoom draws the sheet: on its way back into the source, and
  // on its way out until it and its shade rest where the sheet rests.
  bool get _zoomDraws => switch (_zooming) {
    _ZoomPhase.none => false,
    _ZoomPhase.opening =>
      _pull != null ||
          !_zoom.restsAt(now) ||
          !_laid.restsAt(now) ||
          !_zoomDim.restsAt(now) ||
          (_liquid &&
              (!_drop.restsAt(now) ||
                  !_rounding.restsAt(now) ||
                  !_fusions.endedAt(now))),
    _ZoomPhase.scrubbing || _ZoomPhase.closing => true,
  };

  /// The zoom out of the source or back into it, while it draws the sheet;
  /// null while the sheet slides or rests as any sheet does.
  SheetZoom? get zoom {
    if (!_zoomDraws) return null;
    final t = now;
    final source = _sourceRect;
    final at = _zoom.valueAt(t);
    final rect = at.shift(_carried(at));
    final height = _height.valueAt(t);
    final laid = height > 0 ? _laid.valueAt(t) / height : 1.0;
    final reach = ZoomFrame.reach(
      rect,
      source.size,
      Size(_zoomSheet.width, _zoomSheet.height * laid),
    );
    return SheetZoom(
      rect: rect,
      reach: reach.clamp(0.0, 1.0),
      source: source.size,
      sourceRadius: _source!.borderRadius.topLeft.x,
      look: _liquid ? 0 : _look.valueAt(t).clamp(0.0, 1.0),
    );
  }

  LiquidZoom? get _liquidZoom {
    if (!_liquid || !_zoomDraws) return null;
    return _liquidAt(now);
  }

  LiquidZoom _liquidAt(double t) {
    final at = _zoom.valueAt(t);
    final carried = _carried(at);
    final rect = at.shift(carried);
    final drop = _drop.valueAt(t).shift(carried);
    final round = math.min(drop.width, drop.height) / 2;
    return LiquidZoom._(
      rect: rect,
      rounding: _rounding.valueAt(t),
      drop: RRect.fromRectAndRadius(
        drop,
        Radius.circular(math.min(_glass!.radius ?? round, round)),
      ),
      source: _glassRect,
      fusion: _fusions.radiusAt(t),
      look: _look.valueAt(t).clamp(0.0, 1.0),
      motion: this,
    );
  }

  // Computes ahead the fusions of the frames to come, as a menu does.
  void _prefetchLiquid() {
    if (!MenuFusion.prefetches || _restingBottom == 0) return;
    final period = clock.framePeriod;
    if (period == null) return;
    final t = now;
    for (var frame = 1; frame <= MenuFusion.prefetchFrames; frame++) {
      final ahead = t + period * frame;
      final radius = _fusions.radiusAt(ahead);
      if (radius < MenuFusion.minimumRadius) continue;
      final zoom = _liquidAt(ahead);
      _fusion.prefetch(
        zoom.sheet(_restingTop, _restingBottom),
        zoom.drop,
        radius,
      );
    }
  }

  @override
  void didAdvance(double t) {
    if (!_liquid) return;
    if (!_zoomDraws) {
      _fusion.settle();
    } else if (!_fusions.endedAt(t)) {
      _prefetchLiquid();
    }
  }

  @override
  bool get hidesSource => !traits.reduceMotion;

  /// The source is at [geometry] at [t]: a sheet zooming back into it
  /// is drawn moved along with it as far as it has shrunk into it
  /// ([_carried]), and heads to a size it takes; one gone keeps its last
  /// place.
  @override
  void sourceMoved(double t, SourceGeometry? geometry) {
    if (geometry == null || geometry == _source) return;
    advance(t);
    final size = _source?.rect.size;
    _source = geometry;
    if (_zooming != _ZoomPhase.closing || geometry.rect.size == size) return;
    final source = Rect.fromCenter(
      center: _closeSource!.center,
      width: _sourceRect.width,
      height: _sourceRect.height,
    );
    if (_liquid) {
      // Each axis still waits what is left of its delay.
      final since = t - _closeStart;
      final glass = _glass!.insets.deflateRect(source);
      _zoom.retarget(
        t,
        _dropOf(glass),
        animation: _delayedSince(_zoomAnimation, since),
      );
      _drop.retarget(
        t,
        glass,
        animation: _delayedSince(LiquidZoomTuning.sourceBack, since),
      );
    } else {
      _zoom.retarget(t, source, animation: _zoomAnimation);
    }
  }

  // Where the source stood as the close began, in the container's
  // coordinates: what the closing sheet heads to, drawn moved along with
  // the source since.
  Rect? _closeSource;

  // How far the closing sheet, drawn at [zoom], moves along with the source
  // ([ZoomFrame.carried]).
  Offset _carried(Rect zoom) => switch (_closeSource) {
    final from? when _zooming == _ZoomPhase.closing => ZoomFrame.carried(
      zoom,
      from,
      _sourceRect,
      _zoomSheet.size,
    ),
    _ => Offset.zero,
  };

  // The close ends where the sheet is drawn: its course takes the move it
  // was drawn with.
  void _endCarry(double t) {
    final zoom = _zoom.valueAt(t);
    final carried = _carried(zoom);
    _closeSource = null;
    if (carried == Offset.zero) return;
    _zoom.shift(zoom, zoom.shift(carried));
    if (_liquid) {
      final drop = _drop.valueAt(t);
      _drop.shift(drop, drop.shift(carried));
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

  void _zoomIn(double t) {
    _endCarry(t);
    _offset.snap(t, 0);
    _drift.snap(t, 0);
    if (_zooming == _ZoomPhase.none) {
      _glass = _pull == null ? _glassSource?.call() : null;
      _laid.snap(t, _height.valueAt(t));
      _zoom.snap(t, _liquid ? _dropOf(_glassRect) : _sourceRect);
      _zoomDim.snap(t, 0);
      _look.snap(t, 1);
      if (_liquid) {
        _fill.snap(t, 0);
        _drop.snap(t, _glassRect);
        _rounding.snap(t, 0);
        _fusions.clear();
      }
    }
    _zooming = _ZoomPhase.opening;
    if (_liquid) {
      _zoomAnimation = LiquidZoomTuning.open;
      _fusions.start(t, opening: true);
      _rounding.retarget(
        t,
        1,
        spring: LiquidZoomTuning.openCorners,
        delay: LiquidZoomTuning.openCornersDelay,
      );
      _look.retarget(t, 0, spring: LiquidZoomTuning.crossfade);
      _fill.retarget(t, _fillTarget, spring: LiquidZoomTuning.crossfade);
    } else {
      _zoomAnimation = const RectAnimation.all(ZoomTuning.zoomIn);
      _look.retarget(
        t,
        0,
        spring: ZoomTuning.crossfade,
        delay: ZoomTuning.crossfadeDelay,
      );
    }
    _zoomTo(t, _zoomLanding);
    _zoomDim.retarget(t, 1, spring: ZoomTuning.zoomIn);
    if (_pull case final pull?) _followPull(t, pull);
  }

  @override
  bool pullStarted(double t, AxisDirection direction) {
    if (traits.reduceMotion || isLaidOut) return false;
    advance(t);
    _hold = _PullHold(direction);
    changed();
    return true;
  }

  @override
  bool get isPulled => _pull != null;

  /// The finger that pulls the sheet open has gone [travel] at [t]: from its
  /// first layout on the zoom heads for the frame it holds on
  /// [ZoomTuning.dragSpring], and the source's look and the dimming come with
  /// it.
  @override
  void pullMoved(double t, double travel) {
    advance(t);
    final pull = _pull;
    if (pull == null) return;
    pull.travel = travel;
    if (_zooming == _ZoomPhase.opening) _followPull(t, pull);
  }

  ZoomPull _lawOf(_PullHold pull) {
    final source = pull.source ??= _sourceRect;
    return ZoomPull(
      source: source,
      target: isLaidOut ? _zoomLanding : source,
      direction: pull.direction,
    );
  }

  void _followPull(double t, _PullHold pull) {
    final law = _lawOf(pull);
    const follow = ZoomTuning.dragSpring;
    final tracking = pull.tracks;
    pull.tracks = true;
    _zoomAnimation = const RectAnimation.all(follow);
    _zoomSheet = law.target;
    _zoom.retarget(
      t,
      law.frameAt(pull.travel),
      animation: _zoomAnimation,
      tracking: tracking,
    );
    _look.retarget(
      t,
      ZoomPull.lookAt(pull.travel),
      spring: follow,
      tracking: tracking,
    );
    _zoomDim.retarget(
      t,
      law.shareAt(pull.travel),
      spring: follow,
      tracking: tracking,
    );
  }

  @override
  bool pullOpens(double velocity) => switch (_pull) {
    null => false,
    _ when _source == null => true,
    final pull => _lawOf(pull).opens(pull.travel, velocity),
  };

  @override
  void pullEnded(double t) {
    advance(t);
    if (_pull == null) return;
    _hold = null;
    changed();
    if (_zooming != _ZoomPhase.opening) return;
    _endScrub(t);
    _look.retarget(t, 0, spring: ZoomTuning.returnSpring);
  }

  // The zoom in heads to where the sheet rests, from where it is; the
  // source's glass of a liquid one heads inside it.
  void _zoomTo(double t, Rect sheet) {
    _zoomSheet = sheet;
    _zoom.retarget(t, sheet, animation: _zoomAnimation);
    if (_liquid) {
      _drop.retarget(
        t,
        _dropRest(sheet),
        animation: LiquidZoomTuning.sourceOut,
      );
    }
  }

  // The finger of [drag] holds the sheet's top [below] points under its
  // smallest detent (none above it): the zoom follows it there.
  void _scrub(double t, _DragHold drag, double below) {
    final sheet = _sheetRect;
    if (_zooming != _ZoomPhase.scrubbing) {
      _zoom.snap(t, sheet);
      _laid.snap(t, _height.valueAt(t));
      _zoomDim.snap(t, entry);
      _look.snap(t, 0);
      _glass = _glassSource?.call();
      if (_liquid) {
        _drop.snap(t, _dropRest(sheet));
        _rounding.snap(t, 1);
        _fusions.clear();
      }
      _zooming = _ZoomPhase.scrubbing;
      drag.tracks = true;
    }
    _zoomSheet = sheet;
    drag.scrubbed = below;
    final grip = drag.grip ?? Offset(sheet.width / 2, 0);
    final frame = ZoomFrame.dragFrame(
      sheet,
      sheet.topLeft + grip,
      Offset(0, below),
    );
    const follow = RectAnimation.all(ZoomTuning.dragSpring);
    _zoom.retarget(t, frame, animation: follow, tracking: drag.tracks);
    // Up past the smallest detent the sheet is laid out as tall as the finger
    // pulls it, what is left of a change of detent apart.
    _laid.shift(_laid.target, _height.valueAt(t));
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

  // The scrub ends short of a dismissal: the zoom carries the sheet back to
  // where it rests.
  void _endScrub(double t) {
    _zooming = _ZoomPhase.opening;
    _zoomAnimation = const RectAnimation.all(ZoomTuning.returnSpring);
    _zoomTo(t, _zoomLanding);
    _zoomDim.retarget(t, 1, spring: ZoomTuning.returnSpring);
  }

  void _zoomOut(double t, double velocity) {
    if (_zooming == _ZoomPhase.closing) return;
    // The scrub's frame goes on at its own velocity.
    final scrubbed = _zooming == _ZoomPhase.scrubbing;
    final shown = entry;
    if (!_zoomDraws) {
      _zoomSheet = _sheetRect;
      _zoom.snap(t, _zoomSheet);
      _laid.snap(t, _height.valueAt(t));
      _look.snap(t, 0);
      _glass = _glassSource?.call();
      if (_liquid) {
        _drop.snap(t, _dropRest(_zoomSheet));
        _rounding.snap(t, 1);
        _fusions.clear();
      }
    }
    _zoomDim.snap(t, shown);
    _zooming = _ZoomPhase.closing;
    _closeSource = _sourceRect;
    if (_liquid) {
      _closeLiquid(t, velocity, scrubbed: scrubbed);
      return;
    }
    _zoomAnimation = velocity == 0 && !scrubbed
        ? const RectAnimation.all(ZoomTuning.zoomOut)
        : const RectAnimation(
            center: ZoomTuning.interactivePosition,
            width: ZoomTuning.interactiveTransform,
            height: ZoomTuning.interactiveTransform,
          );
    if (velocity != 0 && !scrubbed) {
      _zoom.setVelocity(t, RectVelocity(center: Offset(0, velocity)));
    }
    _zoom.retarget(t, _sourceRect, animation: _zoomAnimation);
    _zoomDim.retarget(t, 0, spring: ZoomTuning.zoomOut);
    _look.retarget(t, 1, spring: ZoomTuning.crossfade);
  }

  // The liquid close: the sheet shrinks into the circle at the source's
  // center, the source's glass travels back and regains its shape, the
  // corners round up, a fusion of its own fuses the two, and a docked
  // sheet's fill gives way to their glass with its content.
  void _closeLiquid(double t, double velocity, {required bool scrubbed}) {
    _zoomAnimation = LiquidZoomTuning.close;
    _closeStart = t;
    if (velocity != 0 && !scrubbed) {
      _zoom.setVelocity(t, RectVelocity(center: Offset(0, velocity)));
    }
    final glass = _glassRect;
    _zoom.retarget(t, _dropOf(glass), animation: _zoomAnimation);
    _drop.retarget(t, glass, animation: LiquidZoomTuning.sourceBack);
    _rounding.retarget(
      t,
      LiquidZoomTuning.closeRounding,
      spring: LiquidZoomTuning.closeCorners,
    );
    _fusions.start(t, opening: false);
    _zoomDim.retarget(t, 0, spring: ZoomTuning.zoomOut);
    _look.retarget(t, 1, spring: LiquidZoomTuning.crossfade);
    _fill.retarget(t, _fillTarget, spring: LiquidZoomTuning.crossfade);
  }

  int _index;
  bool _dismissing = false;

  bool _toDocked = false;
  bool _fullScreen = false;
  double _dockStart = 0;
  double _radiusStart = 0;
  bool _squareAtRest = false;
  double _heightStart = 0;
  // The vertical shift of the frame a change between floating detents
  // started from, which the shift leaves in step with the height.
  double _shiftStart = 0;
  double _floating = 0;

  // Where the last drag left the sheet below: this sheet's depth then, how
  // far it pressed that one back, and the depth it heads to.
  ({double depth, double recede, double to})? _recedeFrom;

  /// The detent heights, ascending.
  List<double> get heights => _heights;

  /// The detent the sheet rests at or heads to.
  int get index => _index;

  final List<SheetEvent> _events = [];

  /// The events raised since the last call, oldest first.
  ///
  /// They wait for the host, as `MenuMotion.drainEvents`' do: take them after
  /// each command and from a listener of the motion.
  List<SheetEvent> drainEvents() {
    if (_events.isEmpty) return const [];
    final drained = List<SheetEvent>.of(_events);
    _events.clear();
    return drained;
  }

  /// Whether events wait for [drainEvents].
  bool get hasEvents => _events.isNotEmpty;

  /// Whether the sheet is being dismissed or has been.
  bool get isDismissing => _dismissing;

  /// Whether a drag holds the sheet.
  bool get isDragging => _drag != null;

  /// How much of the sheet's content, in its own unscaled points, a
  /// keyboard [keyboard] high over the bottom of the screen covers where
  /// the sheet rests or heads to: what lies below the keyboard's top once
  /// the sheet's gap to the bottom and its floating scale are taken out, as
  /// UIKit's keyboard layout guide reads in a transformed view.
  double keyboardOver(double keyboard) {
    if (_heights.isEmpty) return keyboard;
    return _keyboardOverAt(_index, keyboard, capsule: _capsules[_index]);
  }

  /// [keyboardOver] for a keyboard that comes to rest [rest] high: at the
  /// largest detent where that keyboard raises the sheet there and the
  /// keyboard in this frame does not yet, as when UIKit announces the
  /// keyboard before the view insets move.
  double keyboardOverAtRest(double rest) {
    final layout = _layout;
    if (layout == null ||
        rest <= 0 ||
        layout.fullScreen ||
        layout.keyboardOverSheet > 0) {
      return keyboardOver(rest);
    }
    final resting = layout.copyWith(keyboard: rest);
    if (resting.keyboardOverSheet <= 0) return keyboardOver(rest);
    final last = _heights.length - 1;
    return _keyboardOverAt(
      last,
      rest,
      capsule: resting.resolve().capsules[last],
    );
  }

  /// The translation that hides the sheet below the screen: its visible
  /// height and its gap to the bottom at the selected detent.
  double get hiddenOffset {
    final h = _heights[_index];
    final d = _docksAt(_index) ? 1.0 : 0.0;
    final inset = _capsules[_index] ? capsuleInset : _inset;
    final s = _scaleFor(d, inset);
    return h * s +
        h * (1 - s) / 2 -
        _shiftFor(h, d, inset) +
        _bottomLift.valueAt(now);
  }

  /// Whether the sheet is dismissed and still: its offset swings less
  /// than half a point about the hidden offset, where the sheet's top sits
  /// at the container's bottom edge.
  bool get isDismissed =>
      _dismissing &&
      (_zooming == _ZoomPhase.closing
          ? _zoom.restsAt(now, 0.5) &&
                (!_liquid || (_drop.restsAt(now, 0.5) && _fusions.endedAt(now)))
          : _offset.restsAt(now, 0.5)) &&
      _drag == null;

  // A liquid zoom draws until its fusion's envelopes end, which no part
  // of the motion moves with.
  @override
  bool get holds =>
      _hold != null ||
      (_liquid && _zooming != _ZoomPhase.none && !_fusions.endedAt(now));

  /// The unscaled height.
  double get height => _height.valueAt(now);

  /// The translation down from the resting place.
  double get offset => _offset.valueAt(now);

  /// The docking progress: 0 floating, 1 edge to edge.
  double get dock => _dockAt(now);

  /// How far the sheet has come up from below the screen to its detent: 0
  /// hidden or not laid out yet, 1 there.
  double get entry {
    if (!isLaidOut) return 0;
    if (_zoomDraws) return _zoomDim.valueAt(now).clamp(0.0, 1.0);
    final hidden = hiddenOffset;
    return hidden <= 0
        ? 1.0
        : (1 - _offset.valueAt(now) / hidden).clamp(0.0, 1.0);
  }

  /// How far the sheet presses a docked sheet below it back, from 0 to 1.
  ///
  /// While a drag holds it, [SheetLayout.perspective] of how far it has come
  /// in docked ([entry] times [dock]); let go, straight in that depth from
  /// there to where it comes to rest, as UIKit lays the sheet below out at
  /// both ends and animates between; otherwise that depth itself.
  ///
  /// Measured on the iOS 27.2 simulator, a drag and a fling of a sheet
  /// stacked on a large one (sheets passport, "Spec - sheet on sheet,
  /// dimming, Reduce Motion").
  double get recede {
    final depth = entry * dock;
    if (_drag != null) return SheetLayout.perspective(depth);
    final from = _recedeFrom;
    if (from == null ||
        (_restingDepth - from.to).abs() > 1e-6 ||
        (from.to - from.depth).abs() < 1e-6) {
      return depth;
    }
    final end = SheetLayout.perspective(from.to);
    return from.recede +
        (end - from.recede) * (depth - from.depth) / (from.to - from.depth);
  }

  // The depth the sheet's motion comes to rest at.
  double get _restingDepth {
    if (!isLaidOut) return 0;
    final double entry;
    if (_zoomDraws) {
      entry = _zoomDim.target.clamp(0.0, 1.0);
    } else {
      final hidden = hiddenOffset;
      entry = hidden <= 0 ? 1.0 : (1 - _offset.target / hidden).clamp(0.0, 1.0);
    }
    return entry * _dockFor(_height.target);
  }

  // A drag let go of the sheet, which pressed the sheet below back by
  // [held] as it did.
  void _leaveRecede(double held) {
    _recedeFrom = (depth: entry * dock, recede: held, to: _restingDepth);
  }

  /// The opacity of the opaque fill, 0 to 1: 0 shows the
  /// glass of a floating sheet, 1 the fill of a docked one, which hides
  /// the glass.
  ///
  /// A fill within its rest reads its target even while a drag holds the
  /// motion, so the glass gives way to the opaque fill as the drag docks.
  double get fill =>
      _fill.restsAt(now) ? _fill.target : _fill.valueAt(now).clamp(0.0, 1.0);

  /// The display corner radius a card or sheet assumes where the platform
  /// reports none: the iPhone 16 Pro's.
  ///
  /// Measured (sheets passport, "Spec - corners").
  static const double fallbackDisplayRadius = SheetTuning.fallbackDisplayRadius;

  /// The radius of the bottom corners of a floating sheet, in unscaled
  /// pixels: the display's less [inset] (62 - 8 = 54 on an iPhone 16 Pro),
  /// [fallbackDisplayRadius] less it where the platform reports none, and
  /// never under [minimumBottomRadius]; [SheetLayout.detachedRadius] for a
  /// sheet clear of the window's edges; [preferredRadius] instead, where
  /// the app gives one.
  ///
  /// Measured (sheets passport, "Corner radii: which corners the minimums apply
  /// to").
  double get floatingRadius =>
      preferredRadius ??
      (_attached
          ? math.max(
              minimumBottomRadius,
              (displayRadius ?? fallbackDisplayRadius) - inset,
            )
          : SheetLayout.detachedRadius);

  /// The radius the app prefers for a floating sheet's corners, all four
  /// (UIKit `preferredCornerRadius`), or null for the display's law.
  double? get preferredRadius => _preferredRadius;
  set preferredRadius(double? value) {
    if (value == _preferredRadius) return;
    _preferredRadius = value;
    changed();
  }

  double? _preferredRadius;

  /// The least radius of a sheet's bottom corners: what iOS gives the bottom
  /// corners of an edge-attached sheet, which every iPhone sheet is, the inset
  /// medium one included (iPad and other floating sheets take 32 on all four
  /// corners).
  ///
  /// A display of tighter corners than 28 points reaches it.
  ///
  /// Measured (sheets passport, "Corner radii: which corners the minimums apply
  /// to").
  static const double minimumBottomRadius = 20;

  /// The radius the bottom corners turn to as the sheet docks: the
  /// display's, 0 where the platform reports none.
  double get dockedRadius => displayRadius ?? 0;

  /// The radius of the bottom corners now, in unscaled pixels; the top
  /// corners keep their own radius.
  ///
  /// A programmatic docking turns it from [floatingRadius] to [dockedRadius]
  /// linearly in the docking progress `p`, and once the sheet rests docked
  /// it is 0, square under the display's own corner, which hides it.
  /// Undocking from there runs from 0 to [floatingRadius]. A transition that
  /// starts anywhere else runs from the radius it starts at. A drag sets it
  /// to `docked - (docked - floating) (1 - p)^2`, concentric with the
  /// shrinking gap to the screen edge; UIKit rounds that gap up to a third
  /// of a point and this curve is smooth (NEAR, under 0.2 points). A sheet
  /// presented docked that can undock rests square too, and a large-only
  /// sheet keeps [dockedRadius].
  ///
  /// Measured on the device's clip layer (sheets passport, "Spec - corners").
  double get bottomRadius {
    final t = now;
    final radius = _bottomRadiusAt(t);
    return radius + (_capsuleRadiusAt(t) - radius) * _capsuleAt(t);
  }

  /// How much of a capsule the sheet is, 0 to 1: 1 resting at a capsule
  /// detent, 0 at another, and in between the share of the way between
  /// the two detents its height stands at.
  double get capsule => _capsuleAt(now);

  /// The height of the capsule detent the sheet rests at or moves from, in
  /// unscaled points, or 0 without one.
  double get capsuleHeight => 2 * _capsuleRadiusAt(now);

  /// The radius of the top corners, [base] turning to the capsule's as the
  /// sheet becomes a capsule ([_capsuleRadiusAt]); in full screen the
  /// display's.
  double topRadiusFor(double base) {
    if (_fullScreen) return dockedRadius;
    final t = now;
    return base + (_capsuleRadiusAt(t) - base) * _capsuleAt(t);
  }

  /// The uniform scale of the sheet, the swell of a touch
  /// included.
  double get scale => _scaleAt(now);

  /// The ratio of the sheet's vertical to its horizontal scale: 1 at
  /// rest, above 1 while a drag stretches the sheet.
  ///
  /// A drag of a sheet that floated when it began stretches the sheet as
  /// UIKit's glass press stretches any surface its size
  /// ([FlexInteraction.dynamicTargets] without the lift): along the drag by
  /// the finger's travel past what it travelled on the sheet, about the
  /// sheet's centre drifted along the drag; and it grows along its motion
  /// as the sheet speeds up ([FlexInteraction.withMovement], the sheet's
  /// centre moving). The release lets it go on the press's spring.
  ///
  /// Measured (sheets passport, "Spec - laws").
  double get stretch => _stretchAt(now);

  FlexSpec get _flexSpec => _flexAt(now);

  void _retargetFlex(double t) {
    final flex = _drag?.flex;
    if (flex == null) return;
    final size = _unscaledAt(t);
    final spec = FlexSpec.forSize(size);
    final touch = FlexInteraction.dynamicTargets(
      spec: spec,
      size: size,
      translation: Offset(0, flex.travel),
      inBounds: Offset(0, flex.trail),
      lift: false,
    );
    final targets = FlexInteraction.withMovement(
      touch,
      spec: spec,
      size: size,
      acceleration: Offset(0, _filter.af),
      velocity: Offset(0, _filter.vf),
    );
    _flex.chase(t, targets, spec.channelSpring, tracking: true);
  }

  // The drag lets go of the sheet, whose stretch goes back.
  void _endDrag(double t) {
    final drag = _drag;
    if (drag == null) return;
    _hold = null;
    if (drag.flex == null) return;
    _flex.chase(t, FlexInteraction.rest, _flexSpec.channelSpring);
  }

  // One frame of the flex's movement filter: it reads where the sheet's
  // centre showed in the frame before.
  void _flexFrame(double t) {
    final centre = _centreAt(t);
    if (_filter.pf != null) {
      _filter.step(_previousCentre ?? centre, _flexLoop.framePeriod);
      _retargetFlex(t);
    }
    _previousCentre = centre;
  }

  /// How strongly the sheet dims what is behind it, 0 to 1;
  /// multiply by the opacity of the black dimming behind a dimmed detent,
  /// 0.2.
  ///
  /// Measured (sheets passport, "Spec - sheet on sheet, dimming, Reduce
  /// Motion").
  double get dimming {
    final t = now;
    final shown = entry;
    final undimmed = undimmedIndex;
    if (undimmed == null) return shown;
    if (undimmed >= _heights.length - 1) return 0;
    final lo = _heights[undimmed];
    final hi = _heights[undimmed + 1];
    final f = hi <= lo
        ? 1.0
        : ((_height.valueAt(t) - lo) / (hi - lo)).clamp(0.0, 1.0);
    return shown * f;
  }

  /// The opacity of the page's dim at full [dimming]: the appearance's
  /// (`GlassColors.dimmingOpacityOf`), which the sheet's view writes as the
  /// appearance changes, so the dim follows a switch to dark at once.
  double get dimOpacity => _dimOpacity;
  set dimOpacity(double value) {
    if (value == _dimOpacity) return;
    _dimOpacity = value;
    changed();
  }

  double _dimOpacity = 0;

  SheetLayout? _layout;
  List<int> _order = const [];
  bool _opened = false;
  bool _left = false;
  // The velocity, down in pixels per second, of a back gesture that
  // committed: the leave that follows continues from it.
  double? _backVelocity;

  /// Whether a [layout] or the constructor gave the sheet its heights.
  bool get isLaidOut => _heights.isNotEmpty;

  /// The latest [layout], null before the first.
  SheetLayout? get lastLayout => _layout;

  /// The position in the layout's detents of the detent at [index], the
  /// index of [heights] that [index] and [SheetDetentChanged] count in.
  int detentAt(int index) => _order[index];

  /// The index of [heights] of the layout's detent at position [detent],
  /// -1 before the first [layout].
  int indexOfDetent(int detent) => _order.indexOf(detent);

  /// Tells the sheet its [layout] at [t].
  ///
  /// The first rests the sheet hidden at the selected detent and presents
  /// it when it was opened and has not left. Each layout resolves the
  /// detents with the keyboard, as UIKit's sheet does: every detent
  /// grows by the keyboard's height up to the maximum, and the sheet moves
  /// to its largest detent while the keyboard shows and back to the
  /// selected one when it hides, neither reported as a [SheetDetentChanged].
  /// Otherwise a later layout keeps the detent the sheet rests at or heads
  /// to; one that changes nothing but the selected detent does nothing,
  /// unless [resolve] asks for the detents to be resolved again (a custom
  /// resolver that reads other state).
  ///
  /// A change of the keyboard moves the sheet on [keyboardSpring] where
  /// [keyboardSprings] says the keyboard moves as UIKit announces it
  /// (`GlassKeyboardGuide.springs`). Otherwise, with the keyboard's height in
  /// each frame, under a finger dragging it, or where nothing reports it, what
  /// the keyboard adds to a detent and to a form sheet's card comes at once,
  /// and the change of detent on the sheet's own spring: the sheet has the room
  /// it needs over the keyboard in every frame, and a medium one does not jump
  /// to its largest detent in the first (by 173 points on an iPhone). NEAR,
  /// ours: UIKit always announces its keyboard. Any other change moves it on
  /// its own spring, a form sheet's card included; the first layout puts it in
  /// place at once.
  void layout(
    double t,
    SheetLayout layout, {
    bool resolve = false,
    bool keyboardSprings = false,
  }) {
    final last = _layout;
    if (!resolve &&
        last != null &&
        layout.copyWith(selected: last.selected) == last) {
      return;
    }
    _layout = layout;
    _fullScreen = layout.fullScreen;
    _attached = layout.edgeAttached;
    final lift = _attached ? 0.0 : layout.padding.bottom;
    final keyboardMoved = last != null && layout.keyboard != last.keyboard;
    if (last == null || (keyboardMoved && !keyboardSprings)) {
      _bottomLift.snap(t, lift);
    } else if (lift != _bottomLift.target) {
      _bottomLift.retarget(
        t,
        lift,
        spring: keyboardMoved ? keyboardSpring : null,
      );
    }
    final raised = layout.raised;
    final resolved = layout.resolve();
    final heights = resolved.heights;
    final order = resolved.order;
    _order = order;
    _capsules = resolved.capsules;
    // A keyboard that raises a detent to the maximum ties it with the large
    // one; the detent that docks and the one that dims stay those of the
    // layout without it.
    final stable = layout.keyboardOverSheet > 0
        ? layout.copyWith(keyboard: 0).resolve()
        : resolved;
    _dockedIndex = stable.docked;
    _undimmedIndex = stable.undimmed;
    final index = raised
        ? order.length - 1
        : order.indexOf(math.max(0, layout.detents.indexOf(layout.selected)));
    if (last == null) {
      _heights = List.unmodifiable(heights);
      width = layout.size.width;
      _fullHeight = layout.fullHeight;
      _index = index;
      _restAt(t, index);
      _height.snap(t, heights[index]);
      _fill.snap(t, _toDocked ? 1 : 0);
      changed();
      if (_opened && !_left) present(t);
      return;
    }
    relayout(
      t,
      heights,
      layout.size.width,
      fullHeight: layout.fullHeight,
      // Under a finger the detent only takes its place among the new heights:
      // the release tells a change from it.
      index: raised != last.raised || !raised && isDragging ? index : null,
      keyboardSprings: keyboardMoved && keyboardSprings,
      atOnce: keyboardMoved && !keyboardSprings,
      least: raised
          ? heights[order.indexOf(
              math.max(0, layout.detents.indexOf(layout.selected)),
            )]
          : null,
    );
  }

  /// Replaces the detent [heights], the container [width] and the [fullHeight]
  /// after a layout change, keeping the selected detent, or moving to [index]
  /// without reporting a [SheetDetentChanged]: the detent a keyboard
  /// raises the sheet to is not a selection.
  ///
  /// The sheet moves there on its own spring, on [keyboardSpring] where
  /// [keyboardSprings], or [atOnce]: then a sheet that goes to another detent,
  /// or is still on its way to one, goes on there on its own spring, and only
  /// what its height there changed by comes at once, and as much as leaves it
  /// no lower than [least].
  void relayout(
    double t,
    List<double> heights,
    double width, {
    double? fullHeight,
    int? index,
    bool keyboardSprings = false,
    bool atOnce = false,
    double? least,
  }) {
    advance(t);
    this.width = width;
    final was = _index;
    _heights = List<double>.unmodifiable(heights);
    _fullHeight = fullHeight ?? heights.last;
    _index = (index ?? _index).clamp(0, heights.length - 1);
    if (_drag == null) {
      final goesOn = atOnce && (_index != was || !_height.settledAt(t));
      if (goesOn) {
        final to = _heights[_index];
        final carried =
            _height.valueAt(t) + (_index == was ? to - _height.target : 0);
        _height.setPresentation(
          t,
          math.max(carried, math.min(least ?? 0, to)),
          velocity: _height.velocityAt(t),
        );
      }
      _transition(
        t,
        _index,
        spring: keyboardSprings ? keyboardSpring : null,
        atOnce: atOnce && !goesOn,
      );
    }
  }

  @override
  PresenceStatus get presence {
    if (!isLaidOut) return _opened && !_left ? .opening : .hidden;
    return PresenceStatus.of(
      shown: !_dismissing,
      settled: _dismissing ? isDismissed : isSettled,
    );
  }

  @override
  void open(double t) {
    _opened = true;
    if (isLaidOut && !_left) present(t);
  }

  @override
  bool leave(double t) {
    _left = true;
    if (!isLaidOut) return false;
    final back = _backVelocity;
    _backVelocity = null;
    if (_pull != null) {
      _hold = null;
      // It goes back as from under a drag.
      if (_zooming == _ZoomPhase.opening) _zooming = _ZoomPhase.scrubbing;
    }
    if (back != null) {
      dismiss(t, velocity: back);
      return true;
    }
    if (isDragging) _dropDrag(t, _index);
    if (!_dismissing) dismiss(t);
    return true;
  }

  /// Slides the sheet in from below the screen to its detent.
  ///
  /// A floating sheet slides in with its frame at the container's leading
  /// edge and drifts sideways to its inset on the same spring, as UIKit's
  /// does. Measured (sheets passport, "Spec - motion").
  void present(double t) {
    advance(t);
    _dismissing = false;
    // Presented docked, a sheet that can undock rests square like any
    // docked sheet (iOS 27.2 simulator); a large-only one keeps the
    // display's radius (device).
    if (_toDocked && _heights.length > 1) _squareAtRest = true;
    // A sheet shown already, as after a drag ended the zoom, stays where it
    // is.
    if (_zooms && (_zooming != _ZoomPhase.none || entry == 0)) {
      _zoomIn(t);
      return;
    }
    // With no source to grow out of it comes in by itself.
    if (_pull != null) _hold = null;
    final hidden = hiddenOffset;
    if (hidden > 0) {
      _drift.snap(t, (_offset.valueAt(t) / hidden).clamp(0.0, 1.0));
      _drift.retarget(t, 0);
    }
    _offset.retarget(t, 0, spring: _spring);
  }

  /// Slides the sheet out below the screen, moving down at [velocity]
  /// pixels per second from where it is.
  void dismiss(double t, {double velocity = 0}) {
    advance(t);
    _dismissing = true;
    _endDrag(t);
    if (_zooms) {
      _zoomOut(t, velocity);
      return;
    }
    if (velocity != 0) _offset.setVelocity(t, velocity);
    _offset.retarget(t, hiddenOffset, spring: _spring);
  }

  /// Android's predictive back gesture starts at [t]: it drags the sheet
  /// down from where it rests, as a finger dragging it to its dismissal
  /// does, without the swell of a touch.
  ///
  /// It takes the sheet from a finger that drags it: the finger moves nothing
  /// from then on, until it drags the sheet anew.
  @override
  void backStarted(double t) {
    if (!isLaidOut || _pull != null) return;
    advance(t);
    dismissible = true;
    // From where it rests to below the screen.
    final range = math.max<double>(1, _top - _heights.first + hiddenOffset);
    _take(t, 0, range: range);
  }

  /// The back gesture stands at [progress], 0 where it started and 1 with
  /// the sheet below the screen.
  @override
  void backMoved(double t, double progress) {
    final back = _drag;
    if (back == null) return;
    if (back.range case final range?) {
      advance(t);
      _dragTo(t, back, progress.clamp(0.0, 1.0) * range);
    }
  }

  /// The back gesture ends: a commit's [velocity], its progress per
  /// second, carries the sheet down through the leave that follows; a
  /// cancel returns the sheet to its detent.
  @override
  void backEnded(double t, {required bool commits, required double velocity}) {
    if (_drag?.range case final range?) {
      if (commits) {
        _backVelocity = velocity * range;
      } else {
        advance(t);
        _dropDrag(t, _index);
      }
    }
  }

  /// Animates to detent [index], as UIKit's animateChanges does; a finger
  /// dragging the sheet loses it.
  void animateTo(double t, int index) {
    advance(t);
    final to = index.clamp(0, _heights.length - 1);
    if (isDragging) {
      _dropDrag(t, to);
    } else {
      _transition(t, to, byUser: false);
    }
  }

  /// Moves to detent [index] the user picked without a drag, from the
  /// keyboard or a screen reader: reported as a tap on the drag handle's is.
  void pick(double t, int index) {
    advance(t);
    if (_dismissing || _drag != null) return;
    _transition(t, index.clamp(0, _heights.length - 1));
  }

  void _transition(
    double t,
    int index, {
    double? velocity,
    bool byUser = true,
    Spring? spring,
    bool atOnce = false,
  }) {
    if (_zooming == _ZoomPhase.scrubbing) _endScrub(t);
    // While the zoom opens it draws the sheet, which stands at its new
    // detent at once; the zoom heads there from where it is, and the height
    // it lays the sheet out at with it.
    final opening = _zooming == _ZoomPhase.opening && _zoomDraws;
    final h = _height.valueAt(t);
    final d = _dockFor(h);
    final radius = _bottomRadiusAt(t);
    final shift = _heights.isEmpty ? 0.0 : _shiftAt(t);
    final dragged = _drag != null;
    _endDrag(t);
    final changed = index != _index;
    _index = index;
    _toDocked = _docksAt(index);
    _dockStart = d;
    _radiusStart = radius;
    if (changed || dragged) _squareAtRest = true;
    _heightStart = h;
    _shiftStart = shift;
    _fillToward(t, _fillTarget);
    if (!_toDocked) {
      _floating = _heights[index];
    } else if (d <= 0) {
      _floating = h;
    }
    if (velocity != null) _height.setPresentation(t, h, velocity: velocity);
    if (atOnce || opening) {
      _height.snap(t, _heights[index]);
    } else {
      _height.retarget(t, _heights[index], spring: spring);
    }
    if (_zoomDraws) {
      _laid.animate(
        t,
        _heights[index],
        animation: _zoomAnimation.height,
      );
    }
    if (opening) _zoomTo(t, _zoomLanding);
    if (_pull case final pull? when opening) {
      pull.source = null;
      _followPull(t, pull);
    }
    if (changed) _events.add(SheetDetentChanged(index, byUser: byUser));
  }

  // The fill of the sheet where it rests or heads to: a docked one's, and
  // none in a source's glass it shrinks into.
  double get _fillTarget => _toDocked && !(_dismissing && _liquid) ? 1 : 0;

  void _fillToward(double t, double target) {
    if (_fill.target != target) _fill.retarget(t, target);
  }

  /// A finger touched the sheet: a sheet floating at the touch swells,
  /// and keeps its swell through a drag the touch turns into; a sheet
  /// docked at the touch does not swell for it, even once a drag undocks
  /// it.
  void press(double t) {
    advance(t);
    _flex.holdsStill = traits.reduceMotion;
    if (!scalesOnTouch ||
        _flex.holdsStill ||
        _dockAt(t) >= 1 ||
        (_layout?.form ?? false)) {
      return;
    }
    _press.retarget(t, 1, spring: _flexAt(t).trackingSpring);
  }

  /// The touch ended without a drag: the swell goes.
  void unpress(double t) {
    advance(t);
    _letGo(t);
  }

  void _letGo(double t) {
    _press.retarget(t, 0, spring: _flexAt(t).scaleSpring);
  }

  /// A tap on the drag handle band: cycles to the next detent, back to the
  /// smallest after the largest.
  void tapDragHandle(double t) {
    advance(t);
    if (_fullScreen || _heights.length < 2 || _dismissing) return;
    at(t + SheetTuning.dragHandleTapDelay, (s) {
      if (_drag == null && !_dismissing) {
        _transition(s, (_index + 1) % _heights.length);
      }
    });
  }

  /// A finger started dragging the sheet at screen position [y].
  ///
  /// [at] is where the finger holds the sheet, in its container's
  /// coordinates: a zooming sheet shrinks about it, about the middle of its
  /// top edge when null.
  void dragStart(double t, double y, {Offset? at}) {
    advance(t);
    if (_pull != null || _backs) return;
    _take(t, y, at: at);
  }

  // Whether the back gesture holds the sheet.
  bool get _backs => _drag?.range != null;

  // A drag takes the sheet from whatever moved it: the back gesture's, whose
  // full progress goes [range] points, or a finger's.
  void _take(double t, double y, {Offset? at, double? range}) {
    Offset? grip;
    if (at != null && isLaidOut) {
      final shown = visibleRect(_layout!.size.height);
      final k = shown.width > 0 ? _sheetRect.width / shown.width : 1.0;
      grip = (at - shown.topLeft) * k;
    }
    final form = _layout?.form ?? false;
    // A finger that catches the zoom on its way out takes it from where it
    // is, where the scrub may take the sheet away.
    final caught =
        _scrubs && _zoomDraws && _zooming == _ZoomPhase.opening && !form;
    _zooming = caught ? _ZoomPhase.scrubbing : _ZoomPhase.none;
    _flex.holdsStill = traits.reduceMotion;
    final flexes = scalesOnTouch && _dockAt(t) < 1 && !form;
    if (flexes) {
      _previousCentre = _centreAt(t);
      _filter.reset(_previousCentre!);
      _flexLoop.wake(t);
    }
    _floating = _floatingBelowDocked;
    var top = _stretchBand.invert(_top);
    // No finger pulls the sheet past the screen's bottom edge, as one that
    // still opens may stand.
    if (!dismissible) top = math.max(0, _refusedBand.invert(top));
    _hold = _DragHold(
      from: y,
      top: top,
      grip: grip,
      range: range,
      onCard: form && range == null,
      flex: flexes ? (travel: 0, trail: 0) : null,
    );
    changed();
    _height.snap(t, _height.valueAt(t));
    _offset.snap(t, _offset.valueAt(t));
  }

  // What holds the sheet's top back above the largest detent.
  RubberBand get _stretchBand => RubberBand(
    double.negativeInfinity,
    _heights.last,
    dimension: _rubberRoom,
  );

  // What holds it back below the smallest, where the sheet may not leave.
  RubberBand get _refusedBand => RubberBand(
    _heights.first,
    double.infinity,
    dimension: SheetTuning.refusedPullExtent,
  );

  /// The finger moved to screen position [y].
  void dragUpdate(double t, double y) {
    advance(t);
    final drag = _drag;
    if (drag != null && !_backs) _dragTo(t, drag, y);
  }

  void _dragTo(double t, _DragHold drag, double y) {
    final moved = y - drag.from;
    drag.travel = moved;
    if (drag.onCard) return;
    final raw = drag.top - moved;
    final top = _stretchBand.apply(raw);
    drag.slope = _stretchBand.slopeAt(raw);
    final lowest = _heights.first;
    if (top >= lowest) {
      _height.snap(t, top);
      _offset.snap(t, 0);
      _fillToward(
        t,
        _dockFor(top) >= SheetTuning.backgroundSwitch ? 1 : 0,
      );
      if (_zooming == _ZoomPhase.scrubbing) _scrub(t, drag, 0);
    } else if (_scrubs) {
      _height.snap(t, lowest);
      _offset.snap(t, 0);
      _scrub(t, drag, lowest - top);
    } else {
      _height.snap(t, lowest);
      if (dismissible) {
        _offset.snap(t, lowest - top);
      } else {
        _offset.snap(t, -_refusedBand.overshoot(top));
        drag.slope = _refusedBand.slopeAt(top);
      }
    }
    if (drag.flex != null) {
      // The pan's translation is the finger's travel less the slop.
      final travel = moved + moved.sign * InteractionSession.panHysteresis;
      final shown = _zooming == _ZoomPhase.scrubbing
          ? top
          : _height.valueAt(t) - _offset.valueAt(t);
      final sheet = drag.top - shown;
      drag.flex = (travel: travel, trail: travel - sheet);
      _retargetFlex(t);
    }
  }

  /// The finger let go, moving at [velocity] pixels per second (positive
  /// down), the pan's speed at the lift (`PointerUpInput.velocity`).
  ///
  /// The sheet settles where its top lands ([SheetTuning.release], or the
  /// release it was made with): on the nearest detent, or off the screen
  /// where that is nearer and the sheet may go. From
  /// [SheetTuning.flingVelocity] (or its own) a release that would settle
  /// where it started goes one detent on in the velocity's direction, and
  /// settles on [SheetTuning.flingSpring] (or its own). The settle keeps the
  /// velocity of the release where it turns back or leaves the screen, and
  /// starts at rest where it goes on into a detent ahead.
  ///
  /// The velocity it keeps is the sheet's: out on a rubber band the finger's
  /// times the band's slope there ([RubberBand.slopeAt]). Measured below the
  /// smallest detent of a sheet that may not leave (presentation API passport,
  /// "Refused dismissal"). NEAR above the largest, which takes the same path:
  /// no throw from there was measured.
  ///
  /// Fitted to the device's flicks: the velocity the settle keeps, as UIKit's
  /// hand-off of it was not measured to the end (sheets passport, "Spec -
  /// release, checked on every drag recording").
  void dragEnd(double t, double velocity) {
    advance(t);
    final drag = _drag;
    if (drag == null || _backs) return;
    final held = recede;
    _letGo(t);
    if (drag.onCard) {
      _releaseCard(t, drag, velocity);
    } else {
      _settle(t, drag, velocity);
    }
    _leaveRecede(held);
  }

  void _releaseCard(double t, _DragHold drag, double velocity) {
    final dismisses = SheetLayout.formReleaseDismisses(
      travel: drag.travel,
      velocity: velocity,
    );
    if (dismisses && dismissible) {
      _endDrag(t);
      changed();
      // The presentation closes the card from rest speed, as its close does.
      _events.add(const SheetDismissed());
      return;
    }
    if (dismisses) _events.add(const SheetDismissRefused());
    // A card the drag caught below its rest goes back as a sheet let go
    // below its detent does: keeping a release's velocity down, which turns
    // back, and from rest speed up toward its rest; one at rest stays still.
    if (_offset.valueAt(t) > MotionRest.length && velocity > 0) {
      _offset.setVelocity(t, velocity);
    }
    _offset.retarget(t, 0, spring: _spring);
    _transition(t, _index);
    changed();
  }

  void _settle(double t, _DragHold drag, double velocity) {
    if (_zooming == _ZoomPhase.scrubbing) {
      _settleScrub(t, drag, velocity);
      return;
    }
    final below = _offset.valueAt(t);
    final top = _height.valueAt(t) - below;
    final leaves = dismissible;
    // The tops a release settles at, ascending: the screen's bottom edge
    // where the sheet may leave, then the detents'.
    final stops = [if (leaves) 0.0, ..._heights];
    final target = _release.stopIndexFor(
      top,
      -velocity,
      stops,
      stepVelocity: _flingVelocity,
    );
    final fling = velocity.abs() >= _flingVelocity;
    final spring = fling ? _flingSpring : _spring;
    final leaving = leaves && target == 0;
    // Into a detent ahead of the release the settle starts at rest; turning
    // back, or leaving the screen, it keeps the release's velocity.
    final goesOn = (stops[target] - top) * -velocity > 0;
    final carried = goesOn && !leaving ? 0.0 : velocity * drag.slope;
    if (leaving) {
      _endDrag(t);
      _dismissing = true;
      if (_zooms) {
        _zoomOut(t, carried);
      } else {
        if (_index != 0) {
          _index = 0;
          _height.retarget(t, _heights.first, spring: spring);
        }
        _offset.setVelocity(t, carried);
        _offset.retarget(t, hiddenOffset, spring: spring);
      }
      _events.add(const SheetDismissed());
      return;
    }
    final index = _fullScreen ? _index : target - (leaves ? 1 : 0);
    if (below > 0) {
      if (!dismissible &&
          below >
              SheetTuning.refusedPullExtent * SheetTuning.dismissAttemptShare) {
        _events.add(const SheetDismissRefused());
      }
      _offset.setVelocity(t, carried);
      _offset.retarget(t, 0, spring: spring);
      _transition(t, index, velocity: 0, spring: spring);
      return;
    }
    _offset.retarget(t, 0, spring: spring);
    _transition(t, index, velocity: -carried, spring: spring);
  }

  // A scrub's release dismisses where its projection passes UIKit's
  // threshold, as the zoomed page's does; any other settles on a detent as
  // a sliding sheet's release would, the zoom carrying the sheet there.
  void _settleScrub(double t, _DragHold drag, double velocity) {
    final leaves =
        !_fullScreen &&
        Projection.fast.exitFor(drag.scrubbed, velocity, _scrubExits) != null;
    if (leaves && dismissible) {
      _endDrag(t);
      _dismissing = true;
      _zoomOut(t, velocity);
      _events.add(const SheetDismissed());
      return;
    }
    if (leaves) _events.add(const SheetDismissRefused());
    final index = _fullScreen
        ? _index
        : _release.stopIndexFor(
            _height.valueAt(t) - drag.scrubbed,
            -velocity,
            _heights,
            stepVelocity: _flingVelocity,
          );
    _offset.retarget(t, 0, spring: _spring);
    _transition(t, index);
  }

  static const _scrubExits = [
    ProjectionExit(threshold: ZoomTuning.dismissThreshold),
  ];

  /// The drag was cancelled; the sheet returns to its detent.
  void dragCancel(double t) {
    advance(t);
    if (_drag != null && !_backs) _dropDrag(t, _index);
  }

  // The drag is over with no release: the sheet goes from where the finger
  // held it to detent [index].
  void _dropDrag(double t, int index, {bool byUser = false}) {
    final held = recede;
    _letGo(t);
    _offset.retarget(t, 0, spring: _spring);
    _transition(t, index, byUser: byUser);
    _leaveRecede(held);
  }

  /// The sheet's visible rect in a container [containerHeight]
  /// pixels tall, transforms applied: the zoom's frame while it draws.
  Rect visibleRect(double containerHeight) =>
      zoom?.rect ?? _slidRect(containerHeight);

  Rect _slidRect(double containerHeight, {bool untouched = false}) {
    final t = now;
    final h = _height.valueAt(t);
    final s = untouched ? _scaleFor(_dockAt(t), _insetAt(t)) : _scaleAt(t);
    final bottom =
        containerHeight -
        _bottomLift.valueAt(t) +
        (s - 1) * h / 2 +
        _shiftAt(t) +
        _offset.valueAt(t);
    final stretch = untouched ? FlexInteraction.rest : _flex.valuesAt(t);
    final centre = bottom - h * s / 2 + stretch.lean.dy * s;
    final w = width * s * stretch.scaleX;
    final drawn = h * s * stretch.scaleY;
    final x = -_driftAt(t);
    return Rect.fromLTRB(
      (width - w) / 2 + x,
      centre - drawn / 2,
      (width + w) / 2 + x,
      centre + drawn / 2,
    );
  }
}

/// Steps the movement filter of a sheet's flex at the frame rate while a
/// finger drags the sheet.
final class _SheetFlexLoop(final SheetMotion _sheet) extends MotionLoop {
  @override
  bool step(double t) {
    _sheet._flexFrame(t);
    return _sheet._drag?.flex != null;
  }
}

/// The spring a shown sheet follows the keyboard on as it rises or falls, and
/// what rides on the keyboard heads to its rest height on while the keyboard
/// moves as UIKit announces it: the keyboard's own, critically damped,
/// response 0.2667 s (stiffness 555, damping 47.1), laid out inside the
/// keyboard's animation.
///
/// Measured on a sheet following the keyboard on the iOS 27.2 simulator; no
/// bar has been measured on it.
@internal
const keyboardSpring = Spring.response(0.2667);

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

  /// The source's glass.
  required final RRect drop,

  /// Where the source is.
  required final Rect source,

  /// The radius, in logical pixels, of the blur that fuses the sheet's
  /// glass and the source's ([MenuFusion.silhouette]).
  required final double fusion,

  /// The opacity of the source's look over its glass, 0 to 1; the sheet's
  /// content shows the rest.
  required final double look,
  required final SheetMotion _motion,
}) {
  /// The source's glass ([SheetMotionLiquid.glassSource]).
  ZoomGlass get glass => _motion._glass!;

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
    _motion
      .._restingTop = top
      .._restingBottom = bottom;
    return _motion._fusion.silhouette(sheet(top, bottom), drop, fusion);
  }
}

/// Package-internal members of [SheetMotion].
@internal
extension SheetMotionDrags on SheetMotion {
  /// What carried the drag is gone while the finger still rests on the sheet,
  /// as a list the app scrolls or replaces: the sheet goes to the detent
  /// nearest to where it stands, which the finger picked as a release does,
  /// and never leaves, as no finger let it go.
  void dragLost(double t) {
    advance(t);
    if (_drag == null || _backs) return;
    final top = _height.valueAt(t) - _offset.valueAt(t);
    final index = _fullScreen
        ? _index
        : _release.stopIndexFor(top, 0, _heights);
    _dropDrag(t, index, byUser: true);
  }
}

/// What the package's sheet reaches of a [SheetMotion]: the liquid zoom
/// out of a glass source.
@internal
extension SheetMotionLiquid on SheetMotion {
  /// Reads the glass of the source, where it is glass of its own, as a
  /// glass button is: the sheet's glass then grows out of the source's as
  /// UIKit's liquid morph grows it ([liquid]), where it zooms out of the
  /// source's frame ([zoom]) out of a flat source, as a card. Called as
  /// each zoom starts, outside a build. The glass of a sheet that docks turns
  /// to its opaque fill as it opens, and back as it closes ([fill]).
  ValueGetter<ZoomGlass?>? get glassSource => _glassSource;
  set glassSource(ValueGetter<ZoomGlass?>? value) => _glassSource = value;

  /// The liquid zoom out of a glass source ([glassSource]) while it draws
  /// the sheet, in the container's coordinates; null while the sheet
  /// slides, rests, or zooms out of a flat source ([SheetMotion.zoom]).
  LiquidZoom? get liquid => _liquidZoom;

  /// The height the sheet is laid out at in this frame: [SheetMotion.height],
  /// or, while a zoom draws the sheet, the one on its way there.
  double get laidHeight => _zoomDraws ? _laid.valueAt(now) : height;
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
}) {
  /// Describes the glass body of a source.
  this;
}

/// What holds a sheet in place of its springs.
sealed class _Hold() {
  /// Whether the frame the zoom draws follows the finger closely: from the
  /// second move on, or from the first where it did already.
  bool tracks = false;
}

/// A finger that drags the sheet, or Android's back gesture, which moves it as
/// one.
final class _DragHold({
  /// Where on the screen the finger took the sheet.
  required final double from,

  /// Where it holds the sheet's top, before any band resists it.
  required final double top,

  /// Whether a finger holds a form sheet's card, which it does not move: the
  /// drag only measures how far it went, and its release dismisses the card or
  /// sends it back to its rest ([SheetLayout.formReleaseDismisses]). A drag
  /// keeps the rule of the placement it began on.
  required final bool onCard,

  /// Where it holds the sheet, from its top left as it rests; null for the
  /// middle of its top edge.
  final Offset? grip,

  /// How far down the back gesture's whole progress takes the sheet; null for a
  /// finger.
  final double? range,

  /// How far the finger that drags a sheet which floated at its touch has
  /// travelled since, the slop included, and how far of that it travelled on
  /// the sheet, down positive; null for a sheet that does not stretch.
  var ({double travel, double trail})? flex,
}) extends _Hold {
  /// How far the finger has gone.
  double travel = 0;

  /// How far the sheet moves for each point the finger does.
  double slope = 1;

  /// How far below its smallest detent the finger has a sheet that zooms.
  double scrubbed = 0;
}

/// A finger that pulls the sheet out of its source toward [direction].
final class _PullHold(final AxisDirection direction) extends _Hold {
  /// How far the finger has gone.
  double travel = 0;

  /// Where the source stood as the pull began: it recedes with the page below
  /// while the sheet comes.
  Rect? source;
}

enum _ZoomPhase() {
  none,
  opening,
  scrubbing,
  closing,
}
