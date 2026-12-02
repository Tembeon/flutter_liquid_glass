import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/kinesis/input.dart' show DragInteraction;
import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/src/motions/flex_integrator.dart';
import 'package:apple_liquid_glass/src/motions/flex_interaction.dart';
import 'package:apple_liquid_glass/src/motions/flex_spec.dart';
import 'package:apple_liquid_glass/src/motions/sheet_event.dart';
import 'package:apple_liquid_glass/src/motions/sheet_layout.dart';
import 'package:apple_liquid_glass/src/motions/sheet_tuning.dart';
import 'package:meta/meta.dart';

/// The motion of an iOS 27 sheet: its height between detents, its
/// translation while presenting and dismissing, how far it docks to the
/// screen edges and how much it dims what is behind it.
///
/// Heights are the sheet's unscaled heights in pixels, bottom safe area
/// included; the translation moves the sheet down from its resting place.
/// Presenting, dismissing and moving between detents ride
/// [SheetTuning.spring] (a fast release [SheetTuning.flingSpring]) and
/// carry velocity through every retarget. A sheet resting below the large
/// detent floats: it is the full-width sheet scaled down so that it keeps
/// [SheetMotion.floatingInset] from the sides and the bottom. UIKit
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
/// its own [SheetTuning.spring] toward the background of the detent
/// the sheet heads to: in a settle or a programmatic change it keeps pace
/// with the docking, while a drag switches it where the docking progress
/// crosses [SheetTuning.backgroundSwitch], so the glass gives way to
/// the fill at a point of the drag rather than along it.
///
/// A touch swells a floating sheet by the lift of the glass press of a
/// surface its unscaled size ([FlexSpec.liftScaleFor]): 1.0331 for a 70
/// point capsule on a 402 point screen, 1.0085 at the medium detent, on
/// the spec's tracking spring, and lets it go on its scale spring (iOS
/// 27.2 simulator: 346 to 357.46 and 386 to 389.29 points wide at rest).
/// The swell holds through the drag the touch turns into. A drag moves
/// the sheet's top edge with the finger: between the smallest
/// and the largest detent the height follows it point for point, above
/// a floating largest detent it rubber-bands toward the maximum height
/// (at most [SheetTuning.stretchLimit]), a docked sheet does not
/// move up, and below the smallest the whole sheet slides down. A sheet
/// that floats when the drag begins stretches as UIKit's glass press
/// stretches a surface its size ([stretch]), and springs back on release.
/// A release settles on the detent nearest to where the velocity projects
/// the top ([dragEnd]), or leaves the screen where its bottom edge is
/// nearer. A tap on the grabber band cycles to the next detent.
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
final class SheetMotion extends Motion with Presented, PredictiveBack {
  /// Creates a motion with the given detent [heights] (ascending), resting
  /// hidden below the screen until [present].
  ///
  /// [fullHeight] is the height of a sheet at the maximum detent value,
  /// the room a drag up may stretch a floating sheet into; null takes the
  /// largest detent, which leaves no room.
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
    this.displayRadius,
    super.clock,
  }) : _heights = List<double>.of(heights),
       _capsules = List.filled(heights.length, false),
       _fullHeight = fullHeight ?? heights.last,
       _index = initial,
       _restingHeight = heights[initial],
       _restingFill = initial == _dockedIndex ? 1 : 0 {
    _restAt(0, initial);
  }

  /// Creates the motion of a presented sheet on [clock], hidden and holding
  /// no heights until its first [layout].
  SheetMotion.presented({
    this.dismissible = true,
    this.scalesOnTouch = true,
    this.inset = SheetMotion.floatingInset,
    this.displayRadius,
    super.clock,
  }) : _heights = const [],
       _capsules = const [],
       width = 0,
       _fullHeight = 0,
       _index = 0,
       _restingHeight = 0,
       _restingFill = 0;

  /// The gap around a sheet resting below the large detent, in points:
  /// it floats 8 points from the sides and the bottom of the screen.
  static const double floatingInset = 8;

  /// The gap around a capsule, a detent [SheetLayout.capsuleHeight] tall
  /// or less: 28 points from the sides and the bottom (sheets passport).
  static const double capsuleInset = 28;

  /// The band at the top of the sheet, in unscaled points, where a tap
  /// cycles the detents as a tap on the grabber does; a tap 25 points
  /// below the top edge cycled them, 40 is not measured.
  static const double grabberHitHeight = 40;

  /// The spring a shown sheet follows the keyboard on as it rises or falls:
  /// the keyboard's own, critically damped, response 0.2667 s (stiffness
  /// 555, damping 47.1; iOS 27.2 simulator), the sheet laid out inside the
  /// keyboard's animation. The bars that ride on the keyboard move on it
  /// too, as UIKit lays them out inside the same animation.
  @internal
  static const keyboardSpring = Spring.response(0.2667);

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
  /// [inset] while it floats. The host updates it with every layout.
  double? displayRadius;

  /// The index of the detent that docks the sheet edge to edge, or null
  /// when no detent does.
  int? get dockedIndex => _dockedIndex;
  int? _dockedIndex;

  /// The index of the largest detent that does not dim, or null when
  /// every detent dims.
  int? get undimmedIndex => _undimmedIndex;
  int? _undimmedIndex;

  /// Whether a drag down may dismiss the sheet; otherwise the pull below
  /// the smallest detent rubber-bands. The host updates it before each
  /// drag (a PopScope may turn dismissal off).
  bool dismissible;

  /// Whether a floating sheet swells under a touch and stretches along a
  /// drag, as UIKit's sheets do (the glass press of any surface: [stretch]);
  /// false keeps it its size and shape under a finger. Under Reduce Motion
  /// it does neither, as UIKit's flex holds still.
  bool scalesOnTouch;

  /// The gap around the floating sheet in pixels.
  final double inset;

  double get _inset => _attached ? inset : 0;

  // Whether the sheet hangs from the container's bottom edge, and the
  // bottom safe area a sheet that does not stands on.
  bool _attached = true;
  double _lift = 0;

  final double _restingHeight;
  final double _restingFill;

  late final MotionValue<double> _height = own(
    MotionValue<double>(
      _restingHeight,
      spring: SheetTuning.spring,
      restDistance: () => MotionRest.length,
    ),
  );
  late final MotionValue<double> _offset = own(
    MotionValue<double>(
      0,
      spring: SheetTuning.spring,
      restDistance: () => MotionRest.length,
    ),
  );
  late final MotionValue<double> _fill = own(
    MotionValue<double>(
      _restingFill,
      spring: SheetTuning.spring,
      restDistance: () => MotionRest.opacity,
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
      spring: SheetTuning.spring,
      restDistance: () => _driftRest,
    ),
  );
  // While a finger drags a sheet that floated when the drag began: how far
  // the finger has travelled since the touch, the slop included, and how
  // far of that it travelled on the sheet, down positive.
  ({double travel, double trail})? _flexDrag;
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

  double? _dragFrom;
  double _dragTop = 0;

  /// The detent heights, ascending.
  List<double> get heights => _heights;

  /// The detent the sheet rests at or heads to.
  int get index => _index;

  final List<SheetEvent> _events = [];

  /// The events raised since the last call, oldest first.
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
  bool get isDragging => _dragFrom != null;

  double get _floatingBelowDocked {
    final docked = dockedIndex;
    if (docked == null) return _heights.first;
    return docked > 0 ? _heights[docked - 1] : _heights[docked];
  }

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

  double _keyboardOverAt(
    int index,
    double keyboard, {
    required bool capsule,
  }) {
    final dock = _docksAt(index) ? 1.0 : 0.0;
    final inset = capsule ? capsuleInset : _inset;
    final gap = inset * (1 - dock) + _lift;
    return math.max(0, (keyboard - gap) / _scaleFor(dock, inset));
  }

  /// The translation that hides the sheet below the screen: its visible
  /// height and its gap to the bottom at the selected detent.
  double get hiddenOffset {
    final h = _heights[_index];
    final d = _docksAt(_index) ? 1.0 : 0.0;
    final inset = _capsules[_index] ? capsuleInset : _inset;
    final s = _scaleFor(d, inset);
    return h * s + h * (1 - s) / 2 - _shiftFor(h, d, inset) + _lift;
  }

  /// Whether the sheet is dismissed and still: its offset swings less
  /// than half a point about the hidden offset, where the sheet's top sits
  /// at the container's bottom edge.
  bool get isDismissed =>
      _dismissing && _offset.restsAt(now, 0.5) && _dragFrom == null;

  @override
  bool get holds => _dragFrom != null;

  double get _driftRest => _inset <= 0 ? 1 : MotionRest.scale(_inset);

  double get _scaleRest => MotionRest.scale(
    _heights.isEmpty ? width : math.max(width, _heights[_index]),
  );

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
    final hidden = hiddenOffset;
    return hidden <= 0
        ? 1.0
        : (1 - _offset.valueAt(now) / hidden).clamp(0.0, 1.0);
  }

  double _dockAt(double t) => _dockFor(_height.valueAt(t));

  /// The opacity of the opaque fill, 0 to 1: 0 shows the
  /// glass of a floating sheet, 1 the fill of a docked one, which hides
  /// the glass.
  ///
  /// A fill within its rest reads its target even while a drag holds the
  /// motion, so the glass gives way to the opaque fill as the drag docks.
  double get fill =>
      _fill.restsAt(now) ? _fill.target : _fill.valueAt(now).clamp(0.0, 1.0);

  /// The display corner radius a card or sheet assumes where the platform
  /// reports none (62, the iPhone 16 Pro's).
  static const double fallbackDisplayRadius = SheetTuning.fallbackDisplayRadius;

  /// The radius of the bottom corners of a floating sheet, in unscaled
  /// pixels: the display's less [inset] (62 - 8 = 54 on an iPhone 16 Pro),
  /// [fallbackDisplayRadius] less it where the platform reports none, and
  /// never under [minimumBottomRadius]; [SheetLayout.detachedRadius] for a
  /// sheet clear of the window's edges; [preferredRadius] instead, where
  /// the app gives one.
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
  double? preferredRadius;

  /// The least radius of a sheet's bottom corners: 20, the minimum iOS gives
  /// the bottom corners of an edge-attached sheet, which every iPhone sheet is,
  /// the inset medium one included (iPad and other floating sheets take 32 on
  /// all four corners). A display of tighter corners than 28 points reaches it.
  static const double minimumBottomRadius = 20;

  /// The radius the bottom corners turn to as the sheet docks: the
  /// display's, 0 where the platform reports none.
  double get dockedRadius => displayRadius ?? 0;

  /// The radius of the bottom corners now, in unscaled pixels; the top
  /// corners keep their own radius.
  ///
  /// Device clip layer, every frame (test/fixtures/ios27-device/sheet):
  /// a programmatic docking turns it from [floatingRadius] to
  /// [dockedRadius] in step with the docking progress `p`, linear in `p`
  /// (54 + 8 p), and once the sheet rests docked it is 0, square under the
  /// display's own corner, which hides it. Undocking from there runs from
  /// 0 to [floatingRadius] as `54 (1 - p)`. A transition that starts
  /// anywhere else runs from the radius it starts at, in step with the
  /// docking. A drag sets it from the docking progress as
  /// `docked - (docked - floating) (1 - p)^2`, concentric with the
  /// shrinking gap to the screen edge (simulator: 58.44 at `p` 0.333; UIKit
  /// rounds the gap up to a third of a point, this curve is smooth: NEAR). A
  /// sheet presented docked that can undock rests square too, and a
  /// large-only sheet keeps [dockedRadius] (62 through its present and
  /// dismissal).
  double get bottomRadius {
    final t = now;
    final radius = _bottomRadiusAt(t);
    return radius + (_capsuleRadiusAt(t) - radius) * _capsuleAt(t);
  }

  double _bottomRadiusAt(double t) {
    final floating = floatingRadius;
    final docked = dockedRadius;
    final d = _dockAt(t);
    final double radius;
    if (_dragFrom != null) {
      radius = docked - (docked - floating) * (1 - d) * (1 - d);
    } else if (_toDocked) {
      if (_height.restsAt(t)) {
        radius = _squareAtRest && _offset.restsAt(t) ? 0 : docked;
      } else {
        final span = 1 - _dockStart;
        final p = span <= 1e-9
            ? 1.0
            : ((d - _dockStart) / span).clamp(0.0, 1.0);
        radius = _radiusStart + (docked - _radiusStart) * p;
      }
    } else if (_dockStart <= 1e-9) {
      radius = floating;
    } else {
      radius =
          floating +
          (_radiusStart - floating) * (d / _dockStart).clamp(0.0, 1.0);
    }
    return math.max(0, radius);
  }

  double get _rubberRoom =>
      (_fullHeight - _heights.last).clamp(0.0, SheetTuning.stretchLimit);

  double _dockFor(double h) {
    if (_fullScreen) return 1;
    final docked = dockedIndex;
    if (docked == null) return 0;
    final top = _heights[docked];
    if (_dragFrom != null) {
      final ref = _floatingBelowDocked;
      if (top <= ref) return 1;
      // During a drag the docking runs to the large detent less the top
      // offset (768 of 778 on a 402 x 874 phone in every simulator row); a
      // settle docks over the whole way.
      final shortened =
          top - (_layout?.topOffset ?? SheetLayout.phoneTopOffset);
      final end = shortened > ref ? shortened : top;
      return ((h - ref) / (end - ref)).clamp(0.0, 1.0);
    }
    if (_toDocked) {
      final span = top - _heightStart;
      if (span <= 1e-6) return 1;
      return (_dockStart + (1 - _dockStart) * (h - _heightStart) / span).clamp(
        0.0,
        1.0,
      );
    }
    final span = _heightStart - _heights[_index];
    if (span.abs() <= 1e-6) return 0;
    return (_dockStart * (h - _heights[_index]) / span).clamp(0.0, 1.0);
  }

  double _scaleFor(double dock, double inset) =>
      1 - 2 * inset / width * (1 - dock);

  // The translation that keeps the floating sheet's bottom gap the side
  // inset: under a finger from the height the sheet has, as UIKit's does at
  // every frame; in a settle that docks or undocks it from the floating
  // height, whose rest frame the change runs from or to.
  double _shiftFor(double h, double dock, double inset) {
    final reference = dock > 0 && _dragFrom == null ? _floating : h;
    return inset * (reference / width - 1) * (1 - dock);
  }

  /// How much of a capsule the sheet is, 0 to 1: 1 resting at a capsule
  /// detent, 0 at another, and in between the share of the way between
  /// the two detents its height stands at.
  double get capsule => _capsuleAt(now);

  /// The height of the capsule detent the sheet rests at or moves from, in
  /// unscaled points, or 0 without one.
  double get capsuleHeight => 2 * _capsuleRadiusAt(now);

  double _capsuleAt(double t) {
    if (!_capsules.contains(true)) return 0;
    final h = _height.valueAt(t);
    double of(int i) => _capsules[i] ? 1 : 0;
    if (h <= _heights.first) return of(0);
    for (var i = 1; i < _heights.length; i++) {
      if (h > _heights[i]) continue;
      final span = _heights[i] - _heights[i - 1];
      final a = of(i - 1);
      return span <= 0 ? of(i) : a + (of(i) - a) * (h - _heights[i - 1]) / span;
    }
    return of(_heights.length - 1);
  }

  double _insetAt(double t) => _inset + (capsuleInset - _inset) * _capsuleAt(t);

  // The corners of the capsule the sheet rests at or moves from: half the
  // height of that capsule detent, which every corner heads to in step
  // with the capsule share, linearly, as iOS 27.2 turns them (70 to
  // medium: bottom 35 to 54, top 35 to 38, 42.6 and 36.2 at 40 percent of
  // the way), never half of the height the sheet passes through.
  double _capsuleRadiusAt(double t) {
    final h = _height.valueAt(t);
    var radius = 0.0;
    for (var i = 0; i < _heights.length; i++) {
      if (!_capsules[i]) continue;
      radius = _heights[i] / 2;
      if (_heights[i] >= h) break;
    }
    return radius;
  }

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

  double _scaleAt(double t) =>
      _scaleFor(_dockAt(t), _insetAt(t)) * _pressScaleAt(t);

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
  double get stretch => _stretchAt(now);

  double _stretchAt(double t) => _flex.scaleYAt(t) / _flex.scaleXAt(t);

  // The visible centre of the sheet, down positive, in unscaled points:
  // what the flex's movement follows.
  double _centreAt(double t) => _offset.valueAt(t) - _height.valueAt(t) / 2;

  FlexSpec get _flexSpec => _flexAt(now);

  void _retargetFlex(double t) {
    final drag = _flexDrag;
    if (drag == null) return;
    final size = _unscaledAt(t);
    final spec = FlexSpec.forSize(size);
    final touch = traits.reduceMotion
        ? FlexInteraction.rest
        : FlexInteraction.dynamicTargets(
            spec: spec,
            size: size,
            translation: Offset(0, drag.travel),
            inBounds: Offset(0, drag.trail),
            lift: false,
          );
    final targets = traits.reduceMotion
        ? touch
        : FlexInteraction.withMovement(
            touch,
            spec: spec,
            size: size,
            acceleration: Offset(0, _filter.af),
            velocity: Offset(0, _filter.vf),
          );
    _flex.chase(t, targets, spec.channelSpring, tracking: true);
  }

  void _releaseStretch(double t) {
    if (_flexDrag == null) return;
    _flexDrag = null;
    _flex.chase(t, FlexInteraction.rest, _flexSpec.channelSpring);
  }

  // One frame of the flex's movement filter: it reads where the sheet's
  // centre showed in the frame before.
  void _flexFrame(double t) {
    final centre = _centreAt(t);
    if (_filter.pf != null) {
      _filter.step(_previousCentre ?? centre, _flexLoop.frame);
      _retargetFlex(t);
    }
    _previousCentre = centre;
  }

  double _driftAt(double t) =>
      _insetAt(t) * (1 - _dockAt(t)) * _drift.valueAt(t);

  // Under a finger the shift follows the height's law; in a change between
  // two floating detents it runs from the frame the change started from to
  // the target's rest in step with the height, as iOS 27.2 runs the rest
  // transforms on one spring: from a 70 point capsule to medium the bottom
  // gap stands at 26.6 points where the height is 173.6, against the 22.8
  // the height's law gives (simulator, within 1.1 points of the model).
  double _shiftAt(double t) {
    final h = _height.valueAt(t);
    final d = _dockAt(t);
    if (_dragFrom == null && !_toDocked && d <= 0) {
      final target = _heights[_index];
      final span = target - _heightStart;
      if (span.abs() > 1e-6) {
        final end = _shiftFor(
          target,
          0,
          _capsules[_index] ? capsuleInset : _inset,
        );
        return _shiftStart + (end - _shiftStart) * (h - _heightStart) / span;
      }
    }
    return _shiftFor(h, d, _insetAt(t));
  }

  /// How strongly the sheet dims what is behind it, 0 to 1;
  /// multiply by the opacity of the black dimming behind a dimmed detent
  /// (0.2).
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

  SheetLayout? _layout;
  List<int> _order = const [];
  bool _opened = false;
  bool _left = false;
  // The velocity, down in pixels per second, of a back gesture that
  // committed: the leave that follows continues from it.
  double? _backVelocity;

  bool _docksAt(int index) => _fullScreen || index == dockedIndex;

  void _restAt(double t, int index) {
    _toDocked = _docksAt(index);
    _dockStart = _toDocked ? 1 : 0;
    _radiusStart = _toDocked ? dockedRadius : floatingRadius;
    _heightStart = _heights[index];
    _floating = _toDocked ? _floatingBelowDocked : _heights[index];
    _offset.snap(t, hiddenOffset);
  }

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
  /// detents with the keyboard (UIKit's, simulator capture): every detent
  /// grows by the keyboard's height up to the maximum, and the sheet moves
  /// to its largest detent while the keyboard shows and back to the
  /// selected one when it hides, neither reported as a [SheetDetentChanged].
  /// Otherwise a later layout keeps the detent the sheet rests at or heads
  /// to; one that changes nothing but the selected detent does nothing,
  /// unless [resolve] asks for the detents to be resolved again (a custom
  /// resolver that reads other state).
  void layout(double t, SheetLayout layout, {bool resolve = false}) {
    final last = _layout;
    if (!resolve &&
        last != null &&
        layout.copyWith(selected: last.selected) == last) {
      return;
    }
    _layout = layout;
    _fullScreen = layout.fullScreen;
    _attached = layout.edgeAttached;
    _lift = _attached ? 0 : layout.padding.bottom;
    final raised = layout.keyboardOverSheet > 0 && !layout.fullScreen;
    final (:heights, :capsules, :order, :docked, :undimmed) = layout.resolve();
    _order = order;
    _capsules = capsules;
    // A keyboard that raises a detent to the maximum ties it with the large
    // one; the detent that docks and the one that dims stay those of the
    // layout without it.
    if (last == null || last.edgeAttached != layout.edgeAttached) {
      _dockedIndex = docked;
      _undimmedIndex = undimmed;
    }
    final index = raised
        ? order.length - 1
        : order.indexOf(math.max(0, layout.detents.indexOf(layout.selected)));
    if (last == null) {
      _heights = heights;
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
      index: raised == last.keyboardOverSheet > 0 ? null : index,
      followsKeyboard: layout.keyboard != last.keyboard,
    );
  }

  /// Replaces the detent [heights], the container [width] and the
  /// [fullHeight] after a layout change, keeping the selected detent, or
  /// moving to [index] without reporting it through `onDetentChanged`: the
  /// detent a keyboard raises the sheet to is not a selection.
  /// A change that [followsKeyboard] moves on the keyboard's own spring.
  void relayout(
    double t,
    List<double> heights,
    double width, {
    double? fullHeight,
    int? index,
    bool followsKeyboard = false,
  }) {
    advance(t);
    this.width = width;
    _heights = List<double>.of(heights);
    _fullHeight = fullHeight ?? heights.last;
    _index = (index ?? _index).clamp(0, heights.length - 1);
    if (_dragFrom == null) {
      _transition(
        t,
        _index,
        spring: followsKeyboard ? keyboardSpring : null,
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
    if (back != null) {
      dismiss(t, velocity: back);
      return true;
    }
    if (isDragging) dragCancel(t);
    if (!_dismissing) dismiss(t);
    return true;
  }

  /// Slides the sheet in from below the screen to its detent.
  ///
  /// A floating sheet slides in with its frame at the container's leading
  /// edge and drifts sideways to its inset on the same spring, as UIKit's
  /// does.
  void present(double t) {
    advance(t);
    _dismissing = false;
    // Presented docked, a sheet that can undock rests square like any
    // docked sheet (iOS 27.2 simulator); a large-only one keeps the
    // display's radius (device).
    if (_toDocked && _heights.length > 1) _squareAtRest = true;
    final hidden = hiddenOffset;
    if (hidden > 0) {
      _drift.snap(t, (_offset.valueAt(t) / hidden).clamp(0.0, 1.0));
      _drift.retarget(t, 0);
    }
    _offset.retarget(t, 0, spring: SheetTuning.spring);
  }

  /// Slides the sheet out below the screen, moving down at [velocity]
  /// pixels per second from where it is.
  void dismiss(double t, {double velocity = 0}) {
    advance(t);
    _dragFrom = null;
    _dismissing = true;
    _releaseStretch(t);
    if (velocity != 0) _offset.setVelocity(t, velocity);
    _offset.retarget(t, hiddenOffset, spring: SheetTuning.spring);
  }

  // How far down the back gesture's full progress takes the sheet: from
  // where it rests to below the screen.
  double _backRange = 0;

  /// Android's predictive back gesture starts at [t]: it drags the sheet
  /// down from where it rests, as a finger dragging it to its dismissal
  /// does, without the swell of a touch.
  @override
  void backStarted(double t) {
    if (!isLaidOut) return;
    advance(t);
    dismissible = true;
    _backRange = math.max(1, _top - _heights.first + hiddenOffset);
    dragStart(t, 0);
  }

  /// The back gesture stands at [progress], 0 where it started and 1 with
  /// the sheet below the screen.
  @override
  void backMoved(double t, double progress) {
    if (!isLaidOut) return;
    dragUpdate(t, progress.clamp(0.0, 1.0) * _backRange);
  }

  /// The back gesture ends: a commit's [velocity], its progress per
  /// second, carries the sheet down through the leave that follows; a
  /// cancel returns the sheet to its detent.
  @override
  void backEnded(double t, {required bool commits, required double velocity}) {
    if (!isLaidOut) return;
    if (commits) {
      _backVelocity = velocity * _backRange;
    } else {
      dragCancel(t);
    }
  }

  /// Animates to detent [index], as UIKit's animateChanges does.
  void animateTo(double t, int index) {
    advance(t);
    _transition(t, index.clamp(0, _heights.length - 1), byUser: false);
  }

  /// Moves to detent [index] the user picked without a drag, from the
  /// keyboard or a screen reader: reported as a tap on the grabber's is.
  void pick(double t, int index) {
    advance(t);
    if (_dismissing || _dragFrom != null) return;
    _transition(t, index.clamp(0, _heights.length - 1));
  }

  void _transition(
    double t,
    int index, {
    double? velocity,
    bool byUser = true,
    Spring? spring,
  }) {
    final h = _height.valueAt(t);
    final d = _dockFor(h);
    final radius = _bottomRadiusAt(t);
    final shift = _heights.isEmpty ? 0.0 : _shiftAt(t);
    final dragged = _dragFrom != null;
    _dragFrom = null;
    _releaseStretch(t);
    final changed = index != _index;
    _index = index;
    _toDocked = _docksAt(index);
    _dockStart = d;
    _radiusStart = radius;
    if (changed || dragged) _squareAtRest = true;
    _heightStart = h;
    _shiftStart = shift;
    _fillToward(t, _toDocked ? 1 : 0);
    if (!_toDocked) {
      _floating = _heights[index];
    } else if (d <= 0) {
      _floating = h;
    }
    if (velocity != null) _height.setPresentation(t, h, velocity: velocity);
    _height.retarget(t, _heights[index], spring: spring);
    if (changed) _events.add(SheetDetentChanged(index, byUser: byUser));
  }

  double get _top => _height.valueAt(now) - _offset.valueAt(now);

  void _fillToward(double t, double target) {
    if (_fill.target != target) _fill.retarget(t, target);
  }

  /// A finger touched the sheet: a sheet floating at the touch swells,
  /// and keeps its swell through a drag the touch turns into; a sheet
  /// docked at the touch does not swell for it, even once a drag undocks
  /// it.
  void press(double t) {
    advance(t);
    if (!scalesOnTouch || traits.reduceMotion || _dockAt(t) >= 1) return;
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

  // The flex of the sheet's unscaled size at time [t], the spec the glass
  // press of any surface that size takes: its lift, and the springs the
  // lift rides, the tracking one on a touch and the scale one on release.
  FlexSpec _flexAt(double t) => FlexSpec.forSize(_unscaledAt(t));

  Size _unscaledAt(double t) =>
      Size(width, _heights.isEmpty ? width : _height.valueAt(t));

  double _liftAt(double t) => _flexAt(t).liftScaleFor(_unscaledAt(t));

  /// A tap on the grabber band: cycles to the next detent, back to the
  /// smallest after the largest.
  void tapGrabber(double t) {
    advance(t);
    if (_fullScreen || _heights.length < 2 || _dismissing) return;
    at(t + SheetTuning.grabberTapDelay, (s) {
      if (_dragFrom == null && !_dismissing) {
        _transition(s, (_index + 1) % _heights.length);
      }
    });
  }

  // The swell: the lift of the sheet's size, on the share of it the touch
  // has reached, fading as the sheet docks.
  double _pressScaleAt(double t) =>
      1 + (_liftAt(t) - 1) * _press.valueAt(t) * math.sqrt(1 - _dockAt(t));

  /// A finger started dragging the sheet at screen position [y].
  void dragStart(double t, double y) {
    advance(t);
    if (scalesOnTouch && _dockAt(t) < 1) {
      _flexDrag = (travel: 0, trail: 0);
      _previousCentre = _centreAt(t);
      _filter.reset(_previousCentre!);
      _flexLoop.wake(t);
    }
    _floating = _floatingBelowDocked;
    _dragFrom = y;
    final top = _top;
    final largest = _heights.last;
    final room = _rubberRoom;
    _dragTop = room > 0
        ? RubberBand(
            double.negativeInfinity,
            largest,
            dimension: room,
          ).invert(top)
        : top;
    changed();
    _height.snap(t, _height.valueAt(t));
    _offset.snap(t, _offset.valueAt(t));
  }

  /// The finger moved to screen position [y].
  void dragUpdate(double t, double y) {
    advance(t);
    final from = _dragFrom;
    if (from == null) return;
    final raw = _dragTop - (y - from);
    final largest = _heights.last;
    final top = RubberBand(
      double.negativeInfinity,
      largest,
      dimension: _rubberRoom,
    ).apply(raw);
    final lowest = _heights.first;
    if (top >= lowest) {
      _height.snap(t, top);
      _offset.snap(t, 0);
      _fillToward(
        t,
        _dockFor(top) >= SheetTuning.backgroundSwitch ? 1 : 0,
      );
    } else {
      final below = lowest - top;
      _height.snap(t, lowest);
      _offset.snap(
        t,
        dismissible
            ? below
            : -RubberBand(
                lowest,
                double.infinity,
                dimension: SheetTuning.refusedPullExtent,
              ).overshoot(top),
      );
    }
    if (_flexDrag != null) {
      // The pan's translation is the finger's travel less the slop.
      final moved = y - from;
      final travel = moved + moved.sign * DragInteraction.panHysteresis;
      final sheet = _dragTop - (_height.valueAt(t) - _offset.valueAt(t));
      _flexDrag = (travel: travel, trail: travel - sheet);
      _retargetFlex(t);
    }
  }

  /// The finger let go, moving at [velocity] pixels per second (positive
  /// down), the pan's speed at the lift (`PointerUpInput.velocity`).
  ///
  /// The sheet settles where its top lands moved on by the velocity for
  /// [SheetTuning.projection] (from [SheetTuning.projectionFloor]): on the
  /// nearest detent, or off the screen where that is nearer and the sheet
  /// may go. From [SheetTuning.flingVelocity] a release that would settle
  /// where it started goes one detent on in the velocity's direction, and
  /// settles on [SheetTuning.flingSpring]. The settle keeps the velocity
  /// of the release where it turns back or leaves the screen, and starts at
  /// rest where it goes on into a detent ahead (fitted to the device's
  /// flicks; UIKit's hand-off of the velocity was not read to the end).
  void dragEnd(double t, double velocity) {
    advance(t);
    if (_dragFrom == null) return;
    _letGo(t);
    _settle(t, velocity);
  }

  void _settle(double t, double velocity) {
    _releaseStretch(t);
    final below = _offset.valueAt(t);
    final top = _height.valueAt(t) - below;
    final leaves = dismissible && !_fullScreen;
    // The tops a release settles at, ascending: the screen's bottom edge
    // where the sheet may leave, then the detents'.
    final stops = [if (leaves) 0.0, ..._heights];
    int nearest(double to) {
      var best = 0;
      for (var i = 1; i < stops.length; i++) {
        if ((stops[i] - to).abs() < (stops[best] - to).abs()) best = i;
      }
      return best;
    }

    final projected = velocity.abs() < SheetTuning.projectionFloor
        ? top
        : top - velocity * SheetTuning.projection;
    var target = nearest(projected);
    final fling = velocity.abs() >= SheetTuning.flingVelocity;
    final from = nearest(top);
    if (fling && target == from) {
      final down = velocity > 0;
      final away = down ? top <= stops[from] : top >= stops[from];
      final next = from + (down ? -1 : 1);
      if (away && next >= 0 && next < stops.length) target = next;
    }
    final spring = fling ? SheetTuning.flingSpring : SheetTuning.spring;
    final leaving = leaves && target == 0;
    // Into a detent ahead of the release the settle starts at rest; turning
    // back, or leaving the screen, it keeps the release's velocity.
    final goesOn = (stops[target] - top) * -velocity > 0;
    final carried = goesOn && !leaving ? 0.0 : velocity;
    if (leaving) {
      _dragFrom = null;
      _dismissing = true;
      if (_index != 0) {
        _index = 0;
        _height.retarget(t, _heights.first, spring: spring);
      }
      _offset.setVelocity(t, carried);
      _offset.retarget(t, hiddenOffset, spring: spring);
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

  /// The drag was cancelled; the sheet returns to its detent.
  void dragCancel(double t) {
    advance(t);
    if (_dragFrom == null) return;
    _releaseStretch(t);
    _offset.retarget(t, 0, spring: SheetTuning.spring);
    _transition(t, _index);
  }

  /// The sheet's visible rect in a container [containerHeight]
  /// pixels tall, transforms applied.
  Rect visibleRect(double containerHeight) {
    final t = now;
    final h = _height.valueAt(t);
    final s = _scaleAt(t);
    final bottom =
        containerHeight -
        _lift +
        (s - 1) * h / 2 +
        _shiftAt(t) +
        _offset.valueAt(t);
    final flex = _flex.valuesAt(t);
    final centre = bottom - h * s / 2 + flex.lean.dy * s;
    final w = width * s * flex.scaleX;
    final drawn = h * s * flex.scaleY;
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
final class _SheetFlexLoop extends MotionLoop {
  _SheetFlexLoop(this._sheet);

  final SheetMotion _sheet;

  @override
  bool step(double t) {
    _sheet._flexFrame(t);
    return _sheet._flexDrag != null;
  }
}
