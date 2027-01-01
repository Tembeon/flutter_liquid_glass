part of 'package:apple_liquid_glass/src/motion_laws/sheet_motion.dart';

/// What a sheet draws at a time: its dock, capsule, corner radii, scale,
/// shift, stretch and insets, and the rests they settle within.
extension _SheetGeometry on SheetMotion {
  double get _inset => _attached ? SheetMotion.floatingInset : 0;

  double get _floatingBelowDocked {
    final docked = dockedIndex;
    if (docked == null) return _heights.first;
    return docked > 0 ? _heights[docked - 1] : _heights[docked];
  }

  // Against the sheet's rest at [index], as a card's lift heads there.
  double _keyboardOverAt(
    int index,
    double keyboard, {
    required bool capsule,
  }) {
    final dock = _docksAt(index) ? 1.0 : 0.0;
    final inset = capsule ? SheetMotion.capsuleInset : _inset;
    final gap = inset * (1 - dock) + _bottomLift.target;
    return math.max(0, (keyboard - gap) / _scaleFor(dock, inset));
  }

  double get _driftRest => _inset <= 0 ? 1 : MotionRest.scale(_inset);

  double get _scaleRest => MotionRest.scale(
    _heights.isEmpty ? width : math.max(width, _heights[_index]),
  );

  double _dockAt(double t) =>
      (_dockFor(_height.valueAt(t)) + _dockHeld.valueAt(t)).clamp(0.0, 1.0);

  _Sides _bottomRadiiAt(double t) {
    final floating = _floatingRadii;
    final start = _radiiStart;
    final d = _dockAt(t);
    return (
      left: _bottomRadiusAt(t, d, floating.left, start.left),
      right: _bottomRadiusAt(t, d, floating.right, start.right),
    );
  }

  // The radius of a bottom corner of [floating] in a sheet docked to [d], which
  // set out with [start].
  double _bottomRadiusAt(double t, double d, double floating, double start) {
    final docked = _dockedRadius;
    final double radius;
    if (d >= 1 && _zoom.draws) {
      radius = _turnsBelow ? _zoom.cornerInWindow : 0;
    } else if (_drag != null) {
      final left = _stance is InsetSheetStance ? 1 - d : (1 - d) * (1 - d);
      radius = docked - (docked - floating) * left;
    } else if (_toDocked) {
      if (_height.restsAt(t)) {
        radius = _squareAtRest && _offset.restsAt(t) ? 0 : docked;
      } else {
        final span = 1 - _dockStart;
        final p = span <= 1e-9
            ? 1.0
            : ((d - _dockStart) / span).clamp(0.0, 1.0);
        radius = start + (docked - start) * p;
      }
    } else if (_dockStart <= 1e-9) {
      radius = floating;
    } else {
      radius = floating + (start - floating) * (d / _dockStart).clamp(0.0, 1.0);
    }
    return math.max(0, radius);
  }

  // Whether the corners at the top, and those at the bottom, of a sheet that
  // its zoom draws turn from the window's into the display's.
  bool get _turnsAbove => _fullScreen;
  bool get _turnsBelow => _dockAt(now) >= 1 && !_zoom.squareBelow;

  _Sides _topRadiiAt(double t) {
    if (_fullScreen) {
      return SheetMotion._bothSides(
        _zoom.draws ? _zoom.cornerInWindow : _dockedRadius,
      );
    }
    if (preferredRadius case final preferred?) {
      return SheetMotion._bothSides(preferred);
    }
    switch (_stance) {
      case EdgeAttachedSheetStance() || FullScreenSheetStance():
        return SheetMotion._bothSides(SheetLayout.attachedTopRadius);
      case FloatingSheetStance() || FormSheetStance():
        return SheetMotion._bothSides(SheetLayout.detachedRadius);
      case InsetSheetStance(:final frame, :final displayCorners):
        final docked = SheetMotion._concentric(
          displayCorners.topLeft,
          displayCorners.topRight,
          math.max(frame.left, _topGapAt(t)),
        );
        final d = _dockAt(t);
        return (
          left: lerpDouble(SheetLayout.insetRadius, docked.left, d)!,
          right: lerpDouble(SheetLayout.insetRadius, docked.right, d)!,
        );
    }
  }

  // How far a docked sheet stands from the window's top, which a sheet below
  // that docks, or leaves its dock, moves with the sheet.
  double _topGapAt(double t) => _lawTopGap + _topGapHeld.valueAt(t);

  double get _lawTopGap => _layout?.padding.top ?? 0;

  double get _rubberRoom =>
      (_fullHeight - _heights.last).clamp(0.0, SheetTuning.stretchLimit);

  double _dockFor(double h) {
    if (_fullScreen) return 1;
    final docked = dockedIndex;
    if (docked == null) return 0;
    final top = _heights[docked];
    if (_drag != null) {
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
      // From its end, so that a sheet at its largest docks whole: a last bit
      // short of 1 is not docked, and a sheet stacked on it leaves no band.
      return (1 - (1 - _dockStart) * (top - h) / span).clamp(0.0, 1.0);
    }
    final span = _heightStart - _heights[_index];
    if (span.abs() <= 1e-6) return 0;
    return (_dockStart * (h - _heights[_index]) / span).clamp(0.0, 1.0);
  }

  double _scaleFor(double dock, double inset) =>
      1 - (1 - _stance.scaleIn(width, inset)) * (1 - dock);

  // The translation that keeps the floating sheet's bottom gap [inset]:
  // under a finger from the height the sheet has, as UIKit's does at
  // every frame; in a settle that docks or undocks it from the floating
  // height, whose rest frame the change runs from or to.
  double _shiftFor(double h, double dock, double inset) {
    if (!_stance.fitsIn(width, inset)) return 0;
    final reference = dock > 0 && _drag == null ? _floating : h;
    return (_stance.sideInsetOf(inset) * reference / width - inset) *
        (1 - dock);
  }

  double _capsuleAt(double t) =>
      (_lawCapsuleAt(t) + _capsuleHeld.valueAt(t)).clamp(0.0, 1.0);

  double _lawCapsuleAt(double t) {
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

  double _insetAt(double t) => _insetOf(_capsuleAt(t));

  double _insetOf(double capsule) =>
      _inset + (SheetMotion.capsuleInset - _inset) * capsule;

  // The corners of the capsule the sheet rests at or moves from: half the
  // height of that capsule detent, which every corner heads to in step
  // with the capsule share, linearly, as iOS 27.2 turns them (70 to
  // medium: bottom 35 to 54, top 35 to 38, 42.6 and 36.2 at 40 percent of
  // the way), never half of the height the sheet passes through.
  double _capsuleRadiusAt(double t) {
    final h = _height.valueAt(t);
    var radius = _heldCapsuleRadius;
    for (var i = 0; i < _heights.length; i++) {
      if (!_capsules[i]) continue;
      radius = _heights[i] / 2;
      if (_heights[i] >= h) break;
    }
    return radius;
  }

  double _scaleAt(double t) =>
      _scaleFor(_dockAt(t), _insetAt(t)) * _pressScaleAt(t);

  double _stretchAt(double t) => _flex.scaleYAt(t) / _flex.scaleXAt(t);

  // The visible centre of the sheet, down positive, in unscaled points:
  // what the flex's movement follows.
  double _centreAt(double t) => _offset.valueAt(t) - _height.valueAt(t) / 2;

  // One that stands in from the window's sides rises straight up, its capsule
  // on iPhone Duo's cover display too (iOS 27.2 simulator).
  double _driftAt(double t) => _stance is InsetSheetStance
      ? 0
      : _insetAt(t) * (1 - _dockAt(t)) * _drift.valueAt(t);

  // Under a finger the shift follows the height's law; in a change between
  // two floating detents it runs from the frame the change started from to
  // the target's rest in step with the height, as iOS 27.2 runs the rest
  // transforms on one spring: from a 70 point capsule to medium the bottom
  // gap stands at 26.6 points where the height is 173.6, against the 22.8
  // the height's law gives (simulator, within 1.1 points of the model).
  double _shiftAt(double t) => _lawShiftAt(t) + _shiftHeld.valueAt(t);

  double _lawShiftAt(double t) {
    final h = _height.valueAt(t);
    final d = _dockFor(h);
    if (_drag == null && !_toDocked && d <= 0) {
      final target = _heights[_index];
      final span = target - _heightStart;
      if (span.abs() > 1e-6) {
        final end = _shiftFor(
          target,
          0,
          _capsules[_index] ? SheetMotion.capsuleInset : _inset,
        );
        return _shiftStart + (end - _shiftStart) * (h - _heightStart) / span;
      }
    }
    return _shiftFor(h, d, _insetOf(_lawCapsuleAt(t)));
  }

  bool _docksAt(int index) => _fullScreen || index == dockedIndex;

  void _restAt(double t, int index) {
    _toDocked = _docksAt(index);
    _dockStart = _toDocked ? 1 : 0;
    _radiiStart = _toDocked
        ? SheetMotion._bothSides(_dockedRadius)
        : _floatingRadii;
    _heightStart = _heights[index];
    _floating = _toDocked ? _floatingBelowDocked : _heights[index];
    _offset.snap(t, hiddenOffset);
  }

  double get _top => _height.valueAt(now) - _offset.valueAt(now);

  // The flex of the sheet's unscaled size at time [t], the spec the glass
  // press of any surface that size takes: its lift, and the springs the
  // lift rides, the tracking one on a touch and the scale one on release.
  FlexSpec _flexAt(double t) => FlexSpec.forSize(_unscaledAt(t));

  Size _unscaledAt(double t) =>
      Size(width, _heights.isEmpty ? width : _height.valueAt(t));

  double _liftAt(double t) => _flexAt(t).liftScaleFor(_unscaledAt(t));

  // The swell: the lift of the sheet's size, on the share of it the touch
  // has reached, fading as the sheet docks.
  double _pressScaleAt(double t) =>
      1 + (_liftAt(t) - 1) * _press.valueAt(t) * math.sqrt(1 - _dockAt(t));
}
