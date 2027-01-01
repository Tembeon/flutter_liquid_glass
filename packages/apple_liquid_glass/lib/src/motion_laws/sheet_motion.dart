import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart' show InteractionSession;
import 'package:apple_liquid_glass/src/motion_laws/flex_integrator.dart';
import 'package:apple_liquid_glass/src/motion_laws/flex_interaction.dart';
import 'package:apple_liquid_glass/src/motion_laws/flex_spec.dart';
import 'package:apple_liquid_glass/src/motion_laws/followed.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_fusion.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_tuning.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_values.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_event.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_layout.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_tuning.dart';
import 'package:apple_liquid_glass/src/motion_laws/source_ride.dart';
import 'package:apple_liquid_glass/src/motion_laws/window_corner.dart';
import 'package:apple_liquid_glass/src/motion_laws/zoom_frame.dart';
import 'package:apple_liquid_glass/src/motion_laws/zoom_pull.dart';
import 'package:flutter/foundation.dart' show ValueGetter;
import 'package:flutter/painting.dart'
    show AxisDirection, BorderRadius, EdgeInsets;
import 'package:meta/meta.dart';

export 'package:apple_liquid_glass/motion/animation.dart'
    show Projection, PulledOpen, Sourced;

part 'package:apple_liquid_glass/src/motion_laws/sheet_geometry.dart';
part 'package:apple_liquid_glass/src/motion_laws/sheet_zoom.dart';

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
/// the radii of the bottom corners ([borderRadius]) and the opaque background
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
/// nearer. A tap on the drag handle band cycles to the next detent. What a
/// host acts on goes to [onEvent].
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
/// its detent and shrinks back ([zoom]). One that docks does so on UIKit's
/// zoom-in spring (0.34 s, critically damped) and its zoom-out spring (0.34 s,
/// damping 0.92); one that floats swings past where it rests, its center and
/// its size on springs of their own, and is a capsule while it is small.
/// Dragged below its smallest detent it does not slide: the container
/// follows the finger as a zoomed page does, shrinking about where the
/// finger holds it ([dragStart]), 0.4 of its size per 0.6 of its height of
/// travel. A release whose projection passes 150 points sends it into the
/// source on UIKit's interactive springs, any other back to a detent on
/// UIKit's return spring (0.25 s, critically damped). A sheet that may
/// not go away by a drag ([dismissible]) slides and resists there as any
/// sheet does. A finger that catches the zoom on its way out takes it from
/// where it is; NEAR: one that may not go away it puts at once where a
/// sliding sheet would stand.
///
/// Under Reduce Motion the sheet fades in and out where it rests, on the
/// springs of the zoom, and the source stays shown; a finger takes it and lets
/// it go as without the setting, the source hidden meanwhile. The setting as it
/// is when the sheet sets off says how it goes, whatever it came by, and one on
/// its way goes back as it came. Measured on the iOS 27.3 simulator: the way
/// out from code and under a finger. NEAR: the way in, which is the zoomed
/// page's, and the dimming, which fades with the sheet.
///
/// A finger that pulls the source opens the sheet as it opens a zoomed page
/// ([PulledOpen]): the container keeps under it from the source, out of glass
/// as out of a card, and a release sends it on to its detent or back, under
/// Reduce Motion too.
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
    this._displayRadius,
    Spring? spring,
    Spring? flingSpring,
    Projection? release,
    double? flingVelocity,
    this.onEvent,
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
    this._displayRadius,
    Spring? spring,
    Spring? flingSpring,
    Projection? release,
    double? flingVelocity,
    this.onEvent,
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

  /// The corner radius of the display, or null where the platform reports
  /// none: the radius the bottom corners turn to as the sheet docks, less
  /// [floatingInset] while it floats.
  ///
  /// The host updates it with every layout.
  double? get displayRadius => followed(_displayRadius);
  set displayRadius(double? value) {
    if (value == _displayRadius) return;
    _displayRadius = value;
    changed();
  }

  double? _displayRadius;

  // What the window cuts the corners of a sheet that fills it to, or null where
  // that is the display's.
  double? _windowRadius;

  /// The index of the detent that docks the sheet edge to edge, or null
  /// when no detent does.
  int? get dockedIndex => followed(_dockedIndex);
  int? _dockedIndex;

  /// The index of the largest detent that does not dim, or null when
  /// every detent dims.
  int? get undimmedIndex => followed(_undimmedIndex);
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

  // The spring it presents, dismisses and moves between detents on, the one
  // a fast release settles on, how far a release carries it and the speed
  // from which a release goes one detent on: the measured law's unless the
  // sheet was given its own.
  final Spring _spring;
  final Spring _flingSpring;
  final Projection _release;
  final double _flingVelocity;

  // Where the sheet stands: hung from the container's bottom edge until a
  // layout says.
  SheetStance get _stance => _layout?.stance ?? const EdgeAttachedSheetStance();
  bool get _attached => _stance.edgeAttached;
  bool get _fullScreen => _layout?.fullScreen ?? false;
  // How far above the container's bottom a sheet that is not edge-attached
  // rests: the bottom safe area, or below a form sheet's card. It moves by
  // the height's rules ([layout]): on the keyboard spring where UIKit
  // announces the keyboard, at once where the keyboard comes unannounced,
  // otherwise on the sheet's own spring.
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
  // How far the entry, the dimming, the press on a sheet below, the docking,
  // the shift and the share of a capsule still are from their laws, which
  // another detent, another layout or a finger that catches the sheet on its
  // way changes at once ([_keepingLook]).
  late final MotionValue<double> _entryHeld = own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );
  late final MotionValue<double> _dimHeld = own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );
  late final MotionValue<double> _recedeHeld = own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );
  late final MotionValue<double> _dockHeld = own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );
  late final MotionValue<double> _shiftHeld = own(
    MotionValue<double>(0, converter: MotionConverter.length),
  );
  late final MotionValue<double> _capsuleHeld = own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );
  late final MotionValue<double> _topGapHeld = own(
    MotionValue<double>(0, converter: MotionConverter.length),
  );
  double _heldCapsuleRadius = 0;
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

  // The way out of the source and back into it, which draws the sheet
  // meanwhile.
  late final _zoom = _SheetZoom(this, own);

  // Where the sheet stands as it slides.
  Rect get _sheetRect => _slidRect(_layout!.size.height);

  // Whether the sheet comes and goes by its source, which under Reduce Motion
  // is a fade where it stands.
  bool get _zooms => _zoom.hasSource && isLaidOut;

  // Whether a finger below the smallest detent scrubs the zoom, which may
  // take the sheet away.
  bool get _scrubs => _zooms && dismissible && !_fullScreen;

  /// The zoom out of the source or back into it, while it draws the sheet;
  /// null while the sheet slides or rests as any sheet does.
  SheetZoom? get zoom => followed(_zoom.frame);

  @override
  void didAdvance(double t) => _zoom.advanced(t);

  // Under Reduce Motion the source is hidden only while the zoom has the sheet
  // somewhere between the two.
  @override
  double get sourceShown => followed(
    (_zoom.draws ? _zoom.inPlace : traits.reduceMotion) ? 1 : 0,
  );

  /// The source is at [geometry] at [t]: a sheet zooming back into it goes
  /// along with it, whatever moves it, and heads to a size it takes
  /// ([SourceRide]). One that nothing shows any more, as a row taken out of its
  /// list, is null: the sheet goes to where it last was, whole, and is gone
  /// once it is there.
  ///
  /// Measured on iOS out of a card. NEAR: out of glass of its own it goes along
  /// the same, and fades out on its way where that is gone, as out of a card
  /// that is gone as the sheet sets off.
  @override
  void sourceMoved(double t, SourceGeometry? geometry) {
    if (geometry == (_zoom._sourceShows ? _zoom._source : null)) return;
    advance(t);
    _zoom.sourceMoved(t, geometry);
    changed();
  }

  @override
  bool pullStarted(double t, AxisDirection direction) {
    if (isLaidOut) return false;
    advance(t);
    _hold = _PullHold(direction);
    changed();
    return true;
  }

  @override
  bool get isPulled => followed(_pull != null);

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
    if (_zoom.phase == _ZoomPhase.opening) _zoom.follow(t, pull);
  }

  @override
  bool pullOpens(double velocity) => followed(switch (_pull) {
    null => false,
    final pull => _zoom.opens(pull, velocity),
  });

  @override
  void pullEnded(double t) {
    advance(t);
    if (_pull == null) return;
    _hold = null;
    changed();
    if (_zoom.phase == _ZoomPhase.opening) _zoom.letGo(t);
  }

  int _index;
  bool _dismissing = false;

  bool _toDocked = false;
  double _dockStart = 0;
  _Sides _radiiStart = (left: 0, right: 0);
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
  List<double> get heights => followed(_heights);

  /// The detent the sheet rests at or heads to.
  int get index => followed(_index);

  /// Called with each [SheetEvent], oldest first, as the command or the step
  /// that raises it runs: keep the event and act on it once the command has
  /// returned, or from a listener of the motion.
  final void Function(SheetEvent event)? onEvent;

  // What the sheet that shows the motion hears its events by.
  void Function(SheetEvent event)? _host;

  void _restacked() => changed();

  void _emit(SheetEvent event) {
    onEvent?.call(event);
    _host?.call(event);
  }

  /// Whether the sheet is being dismissed or has been.
  bool get isDismissing => followed(_dismissing);

  /// Whether a drag holds the sheet.
  bool get isDragging => followed(_drag != null);

  /// How much of the sheet's content, in its own unscaled points, a
  /// keyboard [keyboard] high over the bottom of the screen covers where
  /// the sheet rests or heads to: what lies below the keyboard's top once
  /// the sheet's gap to the bottom and its floating scale are taken out, as
  /// UIKit's keyboard layout guide reads in a transformed view.
  double keyboardOver(double keyboard) {
    final _ = now;
    if (_heights.isEmpty) return keyboard;
    return _keyboardOverAt(_index, keyboard, capsule: _capsules[_index]);
  }

  /// [keyboardOver] for a keyboard that comes to rest [rest] high: at the
  /// largest detent where that keyboard raises the sheet there and the
  /// keyboard in this frame does not yet, as when UIKit announces the
  /// keyboard before the view insets move.
  double keyboardOverAtRest(double rest) {
    final _ = now;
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
  bool get isDismissed => followed(
    _dismissing &&
        (_zoom.phase == _ZoomPhase.closing
            ? _zoom.isIn
            : _offset.restsAt(now, 0.5)) &&
        _drag == null,
  );

  @override
  bool get holds => _hold != null || _zoom.holds;

  @override
  bool get restsHeld => _hold != null && !_zoom.holds;

  /// The unscaled height.
  double get height => _height.valueAt(now);

  /// The translation down from the resting place.
  double get offset => _offset.valueAt(now);

  /// The docking progress: 0 floating, 1 edge to edge.
  double get dock => _dockAt(now);

  /// How far the sheet has come up from below the screen to its detent: 0
  /// hidden or not laid out yet, 1 there.
  double get entry =>
      isLaidOut ? (_lawEntry + _entryHeld.valueAt(now)).clamp(0.0, 1.0) : 0;

  double get _lawEntry {
    if (_zoom.draws) return _zoom.shade;
    final hidden = hiddenOffset;
    return hidden <= 0
        ? 1.0
        : (1 - _offset.valueAt(now) / hidden).clamp(0.0, 1.0);
  }

  // Runs [change], which takes the sheet to another detent or into a finger,
  // with what its laws read off its height and offset going on from where it
  // was at [t].
  void _keepingLook(double t, void Function() change) {
    if (!isLaidOut) return change();
    final look = _lookAt(t);
    change();
    _holdLook(t, look);
  }

  _Look _lookAt(double t) => (
    entry: entry,
    dimming: dimming,
    recede: recede,
    dock: _dockAt(t),
    shift: _shiftAt(t),
    bottom: _bottomRadiiAt(t),
    topGap: _topGapAt(t),
    capsule: _capsuleAt(t),
    capsuleRadius: _capsuleRadiusAt(t),
  );

  // The sheet goes on from [look] at [t].
  void _holdLook(double t, _Look look) {
    _lag(t, _entryHeld, look.entry - _lawEntry);
    _lag(t, _dimHeld, look.dimming - _lawDimming);
    _lag(t, _dockHeld, look.dock - _dockFor(_height.valueAt(t)));
    _lag(t, _recedeHeld, look.recede - _lawRecede);
    _heldCapsuleRadius = look.capsuleRadius;
    _lag(t, _capsuleHeld, look.capsule - _lawCapsuleAt(t));
    _lag(t, _shiftHeld, look.shift - _lawShiftAt(t), rest: MotionRest.length);
    _lag(t, _topGapHeld, look.topGap - _lawTopGap, rest: MotionRest.length);
  }

  // What [held] keeps back is [by] now and goes on the sheet's spring, at the
  // speed it went.
  void _lag(
    double t,
    MotionValue<double> held,
    double by, {
    double rest = MotionRest.opacity,
  }) {
    if (by.abs() < rest) return held.snap(t, 0);
    held
      ..setPresentation(t, by, velocity: held.velocityAt(t))
      ..retarget(t, 0, spring: _spring);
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
  double get recede => (_lawRecede + _recedeHeld.valueAt(now)).clamp(0.0, 1.0);

  double get _lawRecede {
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
    if (_zoom.draws) {
      entry = _zoom.shadeTarget;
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
    _lag(now, _recedeHeld, held - _lawRecede);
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

  // The radii of the bottom corners of a floating sheet, in unscaled pixels:
  // the display's less [floatingInset] (62 - 8 = 54 on an iPhone 16 Pro),
  // [fallbackDisplayRadius] less it where the platform reports none, and never
  // under 20 points; [SheetLayout.detachedRadius] for a sheet clear of the
  // window's edges, and on iPhone Duo each its own
  // ([SheetLayout.concentricRadius]); [preferredRadius] instead, where the app
  // gives one.
  //
  // Measured (sheets passport, "Corner radii: which corners the minimums apply
  // to").
  _Sides get _floatingRadii {
    if (preferredRadius case final preferred?) return _bothSides(preferred);
    return switch (_stance) {
      EdgeAttachedSheetStance() || FullScreenSheetStance() => _bothSides(
        math.max(
          _minimumBottomRadius,
          (displayRadius ?? fallbackDisplayRadius) - floatingInset,
        ),
      ),
      InsetSheetStance(:final frame, :final displayCorners) => _concentric(
        displayCorners.bottomLeft,
        displayCorners.bottomRight,
        math.max(frame.left, floatingInset),
      ),
      FloatingSheetStance() ||
      FormSheetStance() => _bothSides(SheetLayout.detachedRadius),
    };
  }

  static _Sides _bothSides(double radius) => (left: radius, right: radius);

  static _Sides _concentric(Radius left, Radius right, double gap) => (
    left: SheetLayout.concentricRadius(left.x, gap),
    right: SheetLayout.concentricRadius(right.x, gap),
  );

  /// The radius the app prefers for the top corners, and for the bottom ones of
  /// a floating sheet (UIKit `preferredCornerRadius`), or null for iOS's own:
  /// [borderRadius] has them.
  double? get preferredRadius => followed(_preferredRadius);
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
  static const double _minimumBottomRadius = 20;

  // The radius the bottom corners turn to as the sheet docks: the
  // display's, 0 where the platform reports none, and on iPhone Duo, whose
  // sheet docks beside the display's corners.
  //
  // The Duo's is measured on both displays on the iOS 27.3 simulator.
  double get _dockedRadius =>
      _stance is InsetSheetStance ? 0 : displayRadius ?? 0;

  // [_dockedRadius] of a sheet that a zoom draws clear of the display's
  // corners, where one that is square would show it: a phone's where the
  // platform reports none, as a page that zooms has.
  double get _displayRadiusInZoom =>
      _stance is InsetSheetStance ? 0 : displayRadius ?? fallbackDisplayRadius;

  // The radius of the corners in the window's of a sheet that a zoom draws.
  double get _windowRadiusInZoom =>
      _stance is InsetSheetStance ? 0 : _windowRadius ?? _displayRadiusInZoom;

  /// The radii of the corners now, in unscaled pixels.
  ///
  /// The top ones are [preferredRadius], or iOS's own where the app gives
  /// none: [SheetLayout.attachedTopRadius], and for a sheet clear of the
  /// window's edges [SheetLayout.detachedRadius]. On iPhone Duo they are
  /// [SheetLayout.insetRadius], and where the sheet docks in a corner of the
  /// display they turn concentric with it as it does
  /// ([SheetLayout.concentricRadius]). In full screen they are the display's.
  ///
  /// The bottom ones of a sheet that floats are the display's less
  /// [floatingInset] (62 - 8 = 54 on an iPhone 16 Pro), 20 points at least,
  /// and turn to the display's as it docks: linearly in the docking progress
  /// `p` in a programmatic docking, and once the sheet rests docked they are
  /// 0, square under the display's own corner, which hides them. Undocking
  /// from there runs back from 0. A transition that starts anywhere else runs
  /// from the radii it starts at. A drag sets them to `docked - (docked -
  /// floating) (1 - p)^2`, concentric with the shrinking gap to the screen
  /// edge; UIKit rounds that gap up to a third of a point and this curve is
  /// smooth (NEAR, under 0.2 points). A sheet presented docked that can undock
  /// rests square too, and a large-only sheet keeps the display's. A docked
  /// one that a [zoom] draws has the display's as well, [fallbackDisplayRadius]
  /// where the platform reports none, and is square where a finger took it at
  /// rest. They turn from the window's own over the last of its way in, where
  /// those are not the display's. On iPhone Duo they are square wherever the
  /// sheet is docked, and turn so in step with the docking progress under a
  /// finger too.
  ///
  /// All four turn to the capsule's as the sheet becomes one ([capsule]).
  ///
  /// Measured on the device's clip layer (sheets passport, "Spec - corners"),
  /// the Duo's on the iOS 27.3 simulator, at its detents and under a finger on
  /// both displays.
  BorderRadius get borderRadius {
    final t = now;
    final top = _topRadiiAt(t);
    final bottom = _bottomRadiiAt(t);
    final capsule = _capsuleAt(t);
    final round = _capsuleRadiusAt(t);
    Radius corner(double radius) =>
        Radius.circular(radius + (round - radius) * capsule);
    return BorderRadius.only(
      topLeft: corner(top.left),
      topRight: corner(top.right),
      bottomLeft: corner(bottom.left),
      bottomRight: corner(bottom.right),
    );
  }

  /// How much of a capsule the sheet is, 0 to 1: 1 resting at a capsule
  /// detent, 0 at another, and in between the share of the way between
  /// the two detents its height stands at.
  double get capsule => _capsuleAt(now);

  /// The height of the capsule detent the sheet rests at or moves from, in
  /// unscaled points, or 0 without one.
  double get capsuleHeight => 2 * _capsuleRadiusAt(now);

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
  double get dimming => (_lawDimming + _dimHeld.valueAt(now)).clamp(0.0, 1.0);

  double get _lawDimming {
    final t = now;
    final shown = isLaidOut ? _lawEntry : 0.0;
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
  double get dimOpacity => followed(_dimOpacity);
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
  bool get isLaidOut => followed(_heights.isNotEmpty);

  /// The latest [layout], null before the first.
  SheetLayout? get lastLayout => followed(_layout);

  /// The position in the layout's detents of the detent at [index], the
  /// index of [heights] that [index] and [SheetDetentChanged] count in.
  int detentAt(int index) => followed(_order[index]);

  /// The index of [heights] of the layout's detent at position [detent],
  /// -1 before the first [layout].
  int indexOfDetent(int detent) => followed(_order.indexOf(detent));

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
  /// ours: UIKit always announces its keyboard. A window that changes its size
  /// takes a sheet at rest to its place there at once, also where the sheet
  /// stands otherwise in it, as UIKit animates nothing while a window is
  /// resized: a large sheet stays below its top in every frame, as the page
  /// under it stays in it. One on its way goes on from as many points from its
  /// place there as it was from the last, on the springs it was on: on the iOS
  /// 27.3 simulator the way of a phone that turns and the sheet's own add up
  /// so. NEAR, ours: it stays below the window's top and no lower than its
  /// smallest detent, as the window here takes its size in one frame, where the
  /// phone turns for 0.3 s; and one under a finger is as high in the window as
  /// it was held. Any other change moves it on its own spring, a form sheet's
  /// card included; the first layout puts it in place at once.
  ///
  /// [fittedOver] is the height of the keyboard in this frame, where it is what
  /// the content changed its [SheetLayout.fittedHeight] for, as content that
  /// folds under the keyboard or pads for it does. The sheet then goes at once
  /// toward the height it needs over that keyboard, by no more than the content
  /// changed, and the rest of the way on its spring: content that gives the
  /// keyboard its room leaves the sheet where it stands. Left null, the change
  /// of the content moves the sheet on its spring alone.
  void layout(
    double t,
    SheetLayout layout, {
    bool resolve = false,
    bool keyboardSprings = false,
    double? fittedOver,
  }) {
    final last = _layout;
    if (!resolve &&
        last != null &&
        layout.copyWith(selected: last.selected) == last) {
      return;
    }
    final resized = last != null && _resizes(last, layout);
    // Room that the sheet leaves above it or gets back in the frame that the
    // keyboard moves in, as the one below docks or leaves, is none that the
    // keyboard takes: that comes first, at once, and the room on the spring.
    if (last != null &&
        !resized &&
        !keyboardSprings &&
        layout.keyboard != last.keyboard &&
        layout.padding != last.padding &&
        layout.stance == last.stance) {
      this.layout(
        t,
        layout.copyWith(padding: last.padding),
        resolve: resolve,
        fittedOver: fittedOver,
      );
      return this.layout(t, layout);
    }
    advance(t);
    // Read against the detents and the width the sheet was drawn with.
    final look = isLaidOut ? _lookAt(t) : null;
    // How far the sheet still is below the detent it was told to rest at.
    final selected = last?.detents.indexOf(layout.selected) ?? -1;
    final at = selected < 0 ? -1 : _order.indexOf(selected);
    final short = at < 0
        ? 0.0
        : math.max<double>(0, _heights[at] - _height.valueAt(t));
    final refit = last != null && layout.fittedHeight != last.fittedHeight;
    if (fittedOver != null && refit && isLaidOut && !isDragging) {
      _followContent(t, last, layout, fittedOver);
    }
    final keyboardMoved = last != null && layout.keyboard != last.keyboard;
    final _Relayout way;
    if (resized) {
      way = .resized;
    } else if (keyboardSprings && (keyboardMoved || refit)) {
      way = .withKeyboard;
    } else if (last == null || keyboardMoved) {
      way = .atOnce;
    } else {
      way = .onSpring;
    }
    _layout = layout;
    final lift = _attached ? 0.0 : layout.padding.bottom;
    if (way.movesAtOnce) {
      _bottomLift.snap(t, lift);
    } else if (lift != _bottomLift.target) {
      _bottomLift.retarget(
        t,
        lift,
        spring: way == .withKeyboard ? keyboardSpring : _spring,
      );
    }
    final raised = layout.raised;
    final resolved = layout.resolve();
    final heights = List<double>.unmodifiable(resolved.heights);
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
    final wasFull = _fullHeight;
    _heights = heights;
    width = layout.size.width;
    _fullHeight = layout.fullHeight;
    if (last == null) {
      _index = index;
      _restAt(t, index);
      _height.snap(t, heights[index]);
      _fill.snap(t, _toDocked ? 1 : 0);
      changed();
      _landing = null;
      if (_opened && !_left) present(t);
      return;
    }
    final stands = _relayout(
      t,
      way,
      from: look,
      // Under a finger the detent only takes its place among the new heights:
      // the release tells a change from it.
      index: raised != last.raised || !raised && isDragging ? index : null,
      share: resized && wasFull > 0 ? _fullHeight / wasFull : 1,
      least: raised
          ? heights[order.indexOf(
                  math.max(0, layout.detents.indexOf(layout.selected)),
                )] -
                short
          : null,
    );
    if (resized && stands) {
      // What rests in a window that is resized stands at its new place whole.
      _fill.snap(t, _fill.target);
    } else {
      _holdLook(t, look!);
    }
  }

  // Whether the window of [last] has another size in [layout]: a sheet that
  // stands clear of its sides may keep its own size, and goes across with them.
  static bool _resizes(SheetLayout last, SheetLayout layout) =>
      layout.size != last.size ||
      (layout.stance.frame?.left ?? 0) != (last.stance.frame?.left ?? 0);

  // The content takes its height in [layout] from the keyboard, which stands
  // [keyboard] tall in this frame: the sheet goes with it toward the height its
  // detent has over that keyboard, by no more than the content changes the
  // detent by.
  void _followContent(
    double t,
    SheetLayout last,
    SheetLayout layout,
    double keyboard,
  ) {
    final detent = _order[_index];
    double? over(SheetLayout layout, double keyboard) {
      final resolved = layout.copyWith(keyboard: keyboard).resolve();
      final at = resolved.order.indexOf(detent);
      return at < 0 ? null : resolved.heights[at];
    }

    final was = over(last, 0);
    final by = over(layout, 0);
    final needs = over(layout, keyboard);
    if (was == null || by == null || needs == null) return;
    final change = by - was;
    final height = _height.valueAt(t);
    final moved = (needs - height).clamp(
      math.min<double>(change, 0),
      math.max<double>(change, 0),
    );
    if (moved == 0) return;
    _height.setPresentation(
      t,
      height + moved,
      velocity: _height.velocityAt(t),
    );
  }

  // The sheet, drawn as [from] until now, goes [way] to the heights it has now,
  // at the detent [index] or the one it had; whether it stands where it belongs
  // at once.
  //
  // At once, a sheet that goes to another detent, or is still on its way to
  // one, goes on there on its own spring, and only what its height there
  // changed by comes at once, and as much as leaves it no lower than [least].
  // One on its way whose height stays what it was goes on as it did. In a
  // window that changed its size the sheet on its way is as many points from
  // there as it was, and in one of [share] of the height that was a sheet under
  // a finger as high as it was held.
  bool _relayout(
    double t,
    _Relayout way, {
    required _Look? from,
    required int? index,
    required double share,
    required double? least,
  }) {
    final was = _index;
    _index = (index ?? _index).clamp(0, _heights.length - 1);
    if (_drag case final drag?) {
      if (way == .resized) {
        _holdIn(t, drag, share);
        return true;
      }
      // The finger's next move is read against the new heights.
      drag.catches = true;
      return false;
    }
    final to = _heights[_index];
    final away = _height.valueAt(t) - (_index == was ? _height.target : to);
    // No higher than the window it is in now, and no lower than its smallest
    // detent: where that leaves it no way to go the sheet stands.
    final kept = way == .resized && away != 0
        ? away.clamp(
                math.min(0, _heights.first - to),
                math.max(0, _fullHeight - to),
              ) /
              away
        : 1.0;
    final goesOn =
        way.movesAtOnce && kept > 0 && (_index != was || !_height.settledAt(t));
    if (goesOn) {
      _height.setPresentation(
        t,
        math.max(to + away * kept, math.min(least ?? 0, to)),
        velocity: _height.velocityAt(t) * kept,
      );
    }
    final stands = way.movesAtOnce && !goesOn;
    _transition(
      t,
      _index,
      spring: way == .withKeyboard ? keyboardSpring : null,
      atOnce: stands,
      from: from,
    );
    if (_zoom.draws || _offset.target == 0) return stands;
    if (way == .resized) {
      // One that is off the screen stays there, and one that leaves is as far
      // from there as it was, or where it stood.
      _offset.shift(_offset.target, hiddenOffset);
      if (_offset.valueAt(t) < 0) {
        _offset.setPresentation(t, 0, velocity: _offset.velocityAt(t));
      }
    } else if (_dismissing && _offset.target != hiddenOffset) {
      // One that leaves goes off the screen at the height it has now.
      _offset.retarget(t, hiddenOffset);
    }
    return stands;
  }

  @override
  PresenceStatus get presence {
    final _ = now;
    if (!isLaidOut) return _opened && !_left ? .opening : .hidden;
    return PresenceStatus.of(
      shown: !_dismissing,
      settled: _dismissing ? isDismissed : isSettled,
    );
  }

  // The sheet that may still go back into the same source as this one opens,
  // and then, until this one is laid out, the one it came in place of; and
  // whether nothing draws this one any more, which goes before it rests where
  // the app stills it.
  SheetMotion? _landing;
  bool _gone = false;

  @override
  void open(double t) {
    _opened = true;
    if (isLaidOut) {
      if (!_left) present(t);
      return;
    }
    if (_landing case final landing? when _takes(landing)) {
      advance(t);
      landing.advance(t);
      _zoom.replace(t, landing._zoom);
      landing.changed();
    } else {
      _landing = null;
    }
  }

  bool _takes(SheetMotion from) =>
      !traits.reduceMotion &&
      _zoom.hasSource &&
      from._zoom.isLanding &&
      !from._gone &&
      identical(from.clock, clock);

  @override
  bool leave(double t) {
    _left = true;
    if (!isLaidOut) {
      if (_landing case final landing? when !landing._gone) {
        landing
          ..advance(t)
          .._zoom.takeBack()
          ..changed();
      }
      _landing = null;
      return false;
    }
    final back = _backVelocity;
    _backVelocity = null;
    if (_pull != null) {
      _hold = null;
      // It goes back as from under a drag.
      if (_zoom.phase == _ZoomPhase.opening) {
        _zoom.phase = _ZoomPhase.scrubbing;
      }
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
    if (_zooms && (_zoom.phase != _ZoomPhase.none || entry == 0)) {
      _offset.snap(t, 0);
      _drift.snap(t, 0);
      _zoom.open(t);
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
  void dismiss(double t, {double velocity = 0}) =>
      _dismiss(t, velocity: velocity, byHand: false);

  void _dismiss(double t, {required double velocity, required bool byHand}) {
    advance(t);
    _dismissing = true;
    final from = _lookAt(t);
    _keepingLook(t, () {
      if (_drag != null) _depart(t, _index, from);
      if (_zooms) return _zoom.close(t, velocity, byHand: byHand);
      if (velocity != 0) _offset.setVelocity(t, velocity);
      _offset.retarget(t, hiddenOffset, spring: _spring);
    });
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
    _Look? from,
  }) {
    void head() => _head(
      t,
      index,
      velocity: velocity,
      byUser: byUser,
      spring: spring,
      atOnce: atOnce,
      from: from ?? _lookAt(t),
    );
    atOnce ? head() : _keepingLook(t, head);
  }

  void _head(
    double t,
    int index, {
    required double? velocity,
    required bool byUser,
    required Spring? spring,
    required bool atOnce,
    required _Look from,
  }) {
    if (_zoom.phase == _ZoomPhase.scrubbing) _zoom.turnBack(t);
    // While the zoom opens it draws the sheet, which stands at its new
    // detent at once; the zoom heads there from where it is, and the height
    // it lays the sheet out at with it.
    final opening = _zoom.phase == _ZoomPhase.opening && _zoom.draws;
    // One that fades out keeps to its place, wherever that goes.
    final stays = opening || _zoom.phase == _ZoomPhase.closing && _zoom.inPlace;
    final h = _height.valueAt(t);
    final changed = _depart(t, index, from);
    _fillToward(t, _fillTarget);
    if (velocity != null) _height.setPresentation(t, h, velocity: velocity);
    if (atOnce || opening) {
      _height.snap(t, _heights[index]);
    } else {
      final to = _heights[index];
      // One that heads there already goes on as it does, off a fling or with
      // the keyboard.
      final goesOn = to == _height.target;
      _height.retarget(t, to, spring: spring ?? (goesOn ? null : _spring));
    }
    if (_zoom.draws) _zoom.layAt(t, _heights[index]);
    if (stays) _zoom.land(t);
    if (_pull case final pull? when opening) {
      pull.source = null;
      _zoom.follow(t, pull);
    }
    if (changed) _emit(SheetDetentChanged(index, byUser: byUser));
  }

  // The window changes its height to [share] of it under the finger of [drag]:
  // a card stands at its new place, and a sheet as high in it as it was held.
  void _holdIn(double t, _DragHold drag, double share) {
    if (drag.onCard) {
      _height.snap(t, _heights[_index]);
      return;
    }
    if (drag.comesIn) {
      _height.setPresentation(
        t,
        _height.valueAt(t) * share,
        velocity: _height.velocityAt(t) * share,
      );
    }
    final top = (drag.top - drag.travel) * share;
    drag.top = top + drag.travel;
    drag.slope = _stretchBand.slopeAt(top);
    _drawTo(t, drag, _stretchBand.apply(top));
  }

  // The sheet leaves [from] for detent [index], out of any drag; whether that
  // is another one than before.
  bool _depart(double t, int index, _Look from) {
    final h = _height.valueAt(t);
    final dragged = _drag != null;
    _endDrag(t);
    final changed = index != _index;
    _index = index;
    _toDocked = _docksAt(index);
    _dockStart = from.dock;
    _radiiStart = from.bottom;
    if (changed || dragged) _squareAtRest = true;
    _heightStart = h;
    _shiftStart = from.shift;
    if (!_toDocked) {
      _floating = _heights[index];
    } else if (from.dock <= 0) {
      _floating = h;
    }
    return changed;
  }

  // The fill of the sheet where it rests or heads to: a docked one's, and
  // none in a source's glass it shrinks into.
  double get _fillTarget =>
      _toDocked && !(_dismissing && _zoom._liquid) ? 1 : 0;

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
  void _take(double t, double y, {Offset? at, double? range}) =>
      _keepingLook(t, () => _grab(t, y, at: at, range: range));

  void _grab(double t, double y, {Offset? at, double? range}) {
    Offset? grip;
    if (at != null && isLaidOut) {
      final shown = visibleRect(_layout!.size.height);
      final k = shown.width > 0 ? _sheetRect.width / shown.width : 1.0;
      grip = (at - shown.topLeft) * k;
    }
    final form = _layout?.form ?? false;
    // A finger that catches the zoom on its way out takes it from where it
    // is, where the scrub may take the sheet away, as the back gesture takes
    // one a finger scrubs.
    final caught =
        _scrubs && _zoom.draws && _zoom.phase != _ZoomPhase.closing && !form;
    final scrubbed = caught ? _drag?.scrubbed ?? 0 : 0;
    caught ? _zoom.takeUp(t) : _zoom.phase = _ZoomPhase.none;
    _flex.holdsStill = traits.reduceMotion;
    final flexes = scalesOnTouch && _dockAt(t) < 1 && !form;
    if (flexes) {
      _previousCentre = _centreAt(t);
      _filter.reset(_previousCentre!);
      _flexLoop.wake(t);
    }
    _floating = _floatingBelowDocked;
    var top = _stretchBand.invert(_top - scrubbed);
    // No finger pulls the sheet past the screen's edges, or makes it shorter
    // than its smallest detent. One that is, as one still opening or one a
    // keyboard has just raised or let go, goes on to its detent, and the finger
    // holds it from there.
    if (!dismissible) top = _refusedBand.invert(top);
    final tall = top > _fullHeight + 0.5;
    final comesIn =
        tall ||
        !dismissible && top < 0 ||
        _height.valueAt(t) < _heights.first - 0.5;
    if (comesIn) top = tall ? _heights.last : _heights.first;
    _hold = _DragHold(
      catches: caught || isLaidOut && _offset.valueAt(t) > 0,
      comesIn: comesIn,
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
    if (drag.catches) {
      // It goes on by its height among these detents from now on.
      drag.catches = false;
      _keepingLook(t, () => _drawTo(t, drag, top));
    } else {
      _drawTo(t, drag, top);
    }
    if (drag.flex != null) {
      // The pan's translation is the finger's travel less the slop.
      final travel = moved + moved.sign * InteractionSession.panHysteresis;
      final shown = _zoom.phase == _ZoomPhase.scrubbing
          ? top
          : _height.target - _offset.target;
      final sheet = drag.top - shown;
      drag.flex = (travel: travel, trail: travel - sheet);
      _retargetFlex(t);
    }
  }

  // [drag] has the sheet's top at [top], after the bands that hold it.
  void _drawTo(double t, _DragHold drag, double top) {
    final lowest = _heights.first;
    if (top >= lowest) {
      _stand(t, drag, height: top);
      _fillToward(
        t,
        _dockFor(top) >= SheetTuning.backgroundSwitch ? 1 : 0,
      );
      if (_zoom.phase == _ZoomPhase.scrubbing) _zoom.scrub(t, drag, 0);
    } else if (_scrubs) {
      _stand(t, drag, height: lowest);
      _zoom.scrub(t, drag, lowest - top);
    } else if (dismissible) {
      _stand(t, drag, height: lowest, offset: lowest - top);
    } else {
      _stand(
        t,
        drag,
        height: lowest,
        offset: -_refusedBand.overshoot(top),
      );
      drag.slope = _refusedBand.slopeAt(top);
    }
  }

  // [drag] has the sheet at [height] and [offset] below its place, where one
  // that still comes in heads on its own spring.
  void _stand(
    double t,
    _DragHold drag, {
    required double height,
    double offset = 0,
  }) {
    if (drag.comesIn) {
      _height.retarget(t, height, spring: _spring);
      _offset.retarget(t, offset, spring: _spring);
      drag.comesIn = !_height.settledAt(t) || !_offset.settledAt(t);
    }
    if (drag.comesIn) return;
    _height.snap(t, height);
    _offset.snap(t, offset);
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
      _emit(const SheetDismissed());
      return;
    }
    if (dismisses) _emit(const SheetDismissRefused());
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
    if (_zoom.phase == _ZoomPhase.scrubbing) {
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
      if (_zooms) {
        _dismiss(t, velocity: carried, byHand: true);
      } else {
        _dismissing = true;
        final from = _lookAt(t);
        _keepingLook(t, () => _depart(t, _fullScreen ? _index : 0, from));
        _height.retarget(t, _heights[_index], spring: spring);
        _offset.setVelocity(t, carried);
        _offset.retarget(t, hiddenOffset, spring: spring);
      }
      _emit(const SheetDismissed());
      return;
    }
    final index = _fullScreen ? _index : target - (leaves ? 1 : 0);
    if (below > 0) {
      // A sheet caught lower than that was still coming in: only as far as the
      // finger itself pulls one at rest does it try to dismiss it.
      final pulled = -_refusedBand.overshoot(_heights.first - drag.travel);
      if (!dismissible &&
          math.min(below, pulled) >
              SheetTuning.refusedPullExtent * SheetTuning.dismissAttemptShare) {
        _emit(const SheetDismissRefused());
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
      dismiss(t, velocity: velocity);
      _emit(const SheetDismissed());
      return;
    }
    if (leaves) _emit(const SheetDismissRefused());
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
      followed(zoom?.rect ?? _slidRect(containerHeight));

  // The sheet as it slides, at [height], or at the height it has now. [resting]
  // leaves out what passes: a finger's lift and stretch, and what is still held
  // of the sheet's last look.
  Rect _slidRect(
    double containerHeight, {
    double? height,
    bool resting = false,
  }) {
    final t = now;
    final h = height ?? _height.valueAt(t);
    final s = resting
        ? _scaleFor(_dockFor(h), _insetOf(_lawCapsuleAt(t)))
        : _scaleAt(t);
    final bottom =
        containerHeight -
        _bottomLift.valueAt(t) +
        (s - 1) * h / 2 +
        (resting ? _lawShiftAt(t) : _shiftAt(t)) +
        _offset.valueAt(t);
    final stretch = resting ? FlexInteraction.rest : _flex.valuesAt(t);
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

/// Package-internal members of [SheetMotion].
@internal
extension SheetMotionDrags on SheetMotion {
  /// What hears the motion's events beside [SheetMotion.onEvent]: the sheet
  /// that shows a motion the app made.
  void Function(SheetEvent event)? get host => followed(_host);
  set host(void Function(SheetEvent event)? host) => _host = host;

  /// The spring the sheet comes in, leaves and goes between its places on.
  Spring get ownSpring => _spring;

  /// What the sheet was shown from stands otherwise under it, which what draws
  /// its [dimming] over the page reads anew.
  void restacked() => _restacked();

  /// How far up a finger takes the sheet until it stands at its largest detent:
  /// 0 there, and without end while the sheet still comes to where the finger
  /// holds it.
  double get toLargest => followed(switch (_drag) {
    _DragHold(comesIn: true) => double.infinity,
    final drag? => math.max(0, _heights.last - drag.top + drag.travel),
    null => math.max(0, _heights.last - _top),
  });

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
/// out of a glass source, and the look of one that is none.
@internal
extension SheetMotionLiquid on SheetMotion {
  /// Reads the glass of the source, where it is glass of its own, as a
  /// glass button is: the sheet's glass then grows out of the source's as
  /// UIKit's liquid morph grows it ([liquid]), where it zooms out of the
  /// source's frame ([zoom]) out of a flat source, as a card. Called as
  /// each zoom starts, outside a build. The glass of a sheet that docks turns
  /// to its opaque fill as it opens, and back as it closes ([fill]).
  ValueGetter<ZoomGlass?>? get glassSource => followed(_zoom.glassSource);
  set glassSource(ValueGetter<ZoomGlass?>? value) => _zoom.glassSource = value;

  /// Reads what the look of the source is, one for as long as it is the same
  /// ([ZoomLookSize]).
  set lookOf(ValueGetter<Object?>? value) => _zoom.lookOf = value;

  /// What the look of the source is as the sheet comes out of a context menu's
  /// preview: that goes with its menu, and leaves the sheet whole
  /// ([SheetZoom.opacity]) for as long as the source shows it.
  set preview(Object? value) => _zoom.preview = value;

  /// The sheet that last left the same source: gone as this one opens, where it
  /// still zooms back then.
  set landing(SheetMotion? value) => _landing = value;

  /// What the window cuts the corners of a sheet that lies in its own to, which
  /// those of the display turn from and back into while a zoom draws the sheet
  /// ([WindowCorner]), or null where the two are one.
  set windowRadius(double? value) => _windowRadius = value;

  /// Nothing draws the sheet any more: no other goes on from it.
  void sheetGone() => _gone = true;

  /// The liquid zoom out of a glass source ([glassSource]) while it draws
  /// the sheet, in the container's coordinates; null while the sheet
  /// slides, rests, or zooms out of a flat source ([SheetMotion.zoom]).
  LiquidZoom? get liquid => followed(_zoom.liquid);

  /// [corners], which the sheet draws in this frame, as a sheet that docks over
  /// it has come [depth] of its way in, 0 to 1, and presses it back: the top
  /// ones round to the display's. On iPhone Duo, whose docked sheet stands
  /// square on the window's bottom edge, the bottom ones round back to those it
  /// floats with.
  ///
  /// Measured on a phone (sheets passport, "Spec - sheet on sheet, dimming,
  /// Reduce Motion"), and at rest on the Duo, on the iOS 27.3 simulator. NEAR:
  /// the Duo's on their way.
  BorderRadius cornersUnder(BorderRadius corners, double depth) {
    final _ = now;
    Radius toward(Radius from, double to) =>
        Radius.lerp(from, Radius.circular(to), depth)!;
    if (_stance is InsetSheetStance) {
      final (:left, :right) = _floatingRadii;
      return corners.copyWith(
        bottomLeft: toward(corners.bottomLeft, left),
        bottomRight: toward(corners.bottomRight, right),
      );
    }
    return corners.copyWith(
      topLeft: toward(corners.topLeft, _dockedRadius),
      topRight: toward(corners.topRight, _dockedRadius),
    );
  }

  /// The height the sheet is laid out at in this frame: [SheetMotion.height],
  /// or, while a zoom draws the sheet, the one on its way there.
  double get laidHeight => _zoom.draws ? _zoom.laid : height;

  /// Where the sheet stands in its container once it is all the way in, as tall
  /// as it is laid out in this frame ([laidHeight]): [SheetMotion.visibleRect]
  /// without its way in and out. Null before the first [SheetMotion.layout].
  Rect? get place => switch (followed(_layout)) {
    null => null,
    final layout => _slidRect(
      layout.size.height,
      height: laidHeight,
    ).translate(_driftAt(now), -_offset.valueAt(now)),
  };
}

/// What a sheet's laws read off its height and offset: how far it is in, how
/// much it dims, how far it presses a sheet below it back, how far it is docked
/// and shifted, the radii of its bottom corners, how far from the window's top
/// it docks, and how much of a capsule it is, of what radius.
typedef _Look = ({
  double entry,
  double dimming,
  double recede,
  double dock,
  double shift,
  _Sides bottom,
  double topGap,
  double capsule,
  double capsuleRadius,
});

/// The radii of the two corners at a sheet's top or at its bottom.
typedef _Sides = ({double left, double right});

// How a sheet goes where a new layout puts it.
enum _Relayout() {
  // On its own spring.
  onSpring,

  // On the spring of the keyboard that moves it.
  withKeyboard,

  // At once, as far as its place moved: the keyboard's height comes in each
  // frame.
  atOnce,

  // At once, in a window that changed its size.
  resized;

  bool get movesAtOnce => this == atOnce || this == resized;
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
  required var double top,

  /// Whether its next move takes the sheet from where the finger did not have
  /// it: from its way in, or from other detents.
  required var bool catches,

  /// Whether the sheet is still on its way to where the finger holds it, one
  /// caught further out than a finger pulls it.
  required var bool comesIn,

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
