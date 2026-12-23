import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:meta/meta.dart';

/// A side of a swiped row: the edge its actions stand at.
enum GlassSwipeSide() {
  /// The actions at the row's leading edge, which a swipe toward its
  /// trailing edge shows.
  leading,

  /// The actions at the row's trailing edge, which a swipe toward its
  /// leading edge shows.
  trailing,
}

/// Where a released swiped row goes.
enum SwipeRelease() {
  /// It closes.
  closes,

  /// It settles open on its actions.
  opens,

  /// Its first action runs, a full swipe: a destructive trailing one sweeps
  /// the row off, any other sends it home.
  performs,
}

/// Where a swiped row goes as the finger lets go, and the side it stood on.
///
/// See also:
///
///  * [SwipeActionsMotion.release], which answers it.
@immutable
final class const SwipeReleaseResult({
  /// Where the row goes.
  required final SwipeRelease release,

  /// The side whose actions the row showed as the finger let go:
  /// [GlassSwipeSide.trailing] for a row that had not moved.
  required final GlassSwipeSide side,
}) {
  /// Creates the result.
  this;

  @override
  bool operator ==(Object other) =>
      other is SwipeReleaseResult &&
      other.release == release &&
      other.side == side;

  @override
  int get hashCode => Object.hash(release, side);

  @override
  String toString() => 'SwipeReleaseResult(${release.name}, ${side.name})';
}

/// How far a swiped row is moved (negative toward its trailing edge, which
/// shows its trailing actions; positive toward its leading edge), where it
/// goes when the finger lets go, and where its action buttons stand.
///
/// UIKit 27.2's swipe actions:
/// - The row moves once the finger has gone [slop] points, then 1:1.
/// - With a full swipe on a side the row follows the finger past that
///   side's actions with no resistance, and the swipe commits only where
///   the row has moved its commit distance ([commitDistance]), whatever
///   the speed. A destructive trailing action then moves [commitStep]
///   further and keeps that step for the rest of the touch; past a leading
///   commit the row resists the finger, moving the excess to the power 0.7.
///   The commit is decided as the finger moves, never at the
///   release and never by speed.
/// - A release past the commit performs the first action. Otherwise a
///   finger faster than [releaseSpeed] at the release (the pan's velocity,
///   which keeps the speed of its last moves while the finger holds still)
///   opens the row when it moves the row open and closes it when it moves
///   it back; a slower one opens it when it stands more than half its strip
///   open, its stretch past the strip left out, and closes it short of
///   that. A full swipe brought back under its commit goes by the same
///   rule.
/// - The row settles on a critically damped spring of response 0.49,
///   carrying the release's velocity.
/// - The buttons ([buttonWidth]): while a finger pulls, a button stays 0
///   wide until the strip has opened 32 points past the buttons before it,
///   then grows to be whole as its slot opens. Buttons that open from
///   nothing stand whole and scale in on the row's spring at damping 0.71
///   ([appear]), fading in on the row's own; they scale and fade out the
///   same way when the row closes.
/// - A button that shows as the finger lets go or takes the row never jumps:
///   it grows on from the width it has.
/// - Past the strip of a side without a full swipe the content resists,
///   standing past the strip by the excess to the power 0.7.
/// - A full swipe commits as [commitDistance] says, by whether the side's
///   first action destroys.
///
/// Fidelity: a value from another source says so on itself.
///
/// Measured: the commit distances, the release rule and the resistance past the
/// strip (swipe-actions passport, "The swipe handler's rules" and "Release
/// velocity and the far-edge commit"). Fitted to the iOS 27.2 simulator: the
/// settle and button springs and the buttons' growth (the same passport,
/// "Springs and the presentation layer" and "The drag").
///
/// NEAR: UIKit's strip trails the row by a few points under the finger and
/// at a commit; here the strip is where the row is. How UIKit grows on a
/// button a finger let go of half grown is not measured: it widens on the
/// spring of the scale.
///
/// See also:
///
///  * [SwipeRelease], where a release sends the row.
///  * `GlassSwipeActions`, the widget that runs it.
final class SwipeActionsMotion({super.clock}) extends Motion {
  /// Creates the motion of a row at rest.
  this;

  static const _spring = Spring.response(0.49, dampingRatio: 1.02);
  static const _appearSpring = Spring.response(0.49, dampingRatio: 0.71);

  /// How far the finger goes before the row moves: the content offset is
  /// the travel less this.
  static const double slop = 25;

  /// How far short of the row's width a destructive first trailing action
  /// commits, past the row's insets ([commitDistance]).
  static const double destructiveTrailingReserve = 64;

  /// How far short of the row's width a destructive first leading action
  /// commits, past the row's insets ([commitDistance]).
  static const double destructiveLeadingReserve = 29;

  /// The row's insets a destructive commit also keeps clear of.
  ///
  /// Fitted to the iOS 27.2 simulator's commit on a 370 point row; the
  /// insets themselves are not read (swipe-actions passport, "The swipe
  /// handler's rules").
  static const double _commitInsets = 21.67;

  /// The share of the row's width a first action that does not destroy
  /// commits at.
  static const double commitShare = 0.525;

  /// How far past the open strip such an action commits at the least.
  static const double commitPastStrip = 20;

  /// The power the row resists by past a strip without full swipe or past a
  /// leading full-swipe commit (`powf(|excess|, 0.7f)`).
  ///
  /// Measured (swipe-actions passport, "Symmetric power-law resistance,
  /// far-edge fast commit & button layout").
  static const double _bandPower = 0.7;

  /// The divisor converting drag speed (pt/s) into the far-edge fast-commit
  /// fraction.
  ///
  /// Measured (swipe-actions passport, "Symmetric power-law resistance,
  /// far-edge fast commit & button layout").
  static const double _farEdgeVelocityDivisor = 2500;

  /// The most speed, in widths of the remaining distance a second, a row
  /// that opens on release starts with.
  static const double _openVelocityLimit = 200;

  /// The speed, in points a second, above which a release goes by its
  /// direction rather than by how far the row is open.
  static const double releaseSpeed = 50;

  /// How much further the row moves at a trailing commit.
  ///
  /// Measured on the iOS 27.2 simulator (swipe-actions passport, "Port
  /// status").
  static const double commitStep = 50.33;

  /// The strip's margin at each end and the gap between two buttons.
  ///
  /// Measured (swipe-actions passport, "Geometry").
  static const double gap = 10;

  /// How far past the buttons before it the strip opens before a button
  /// starts to grow.
  static const double _growLead = 32;

  /// How much wider than whole the buttons stretch past their strip
  /// without a full swipe.
  static const double _stretch = 1.1;

  /// How far the row is moved.
  late final offset = own(MotionValue<double>(0));

  /// How far the buttons are scaled in: 1 whole, 0 gone, past either on the
  /// spring's overshoot.
  late final appear = own(MotionValue<double>(0));

  late final _fade = own(MotionValue<double>(0));

  // How much of its width each button of a side stands beside what the
  // finger's pull gives it: under a finger what is left of the width it was
  // taken at, on its way to 0, and else all of it.
  final _trailingGrowth = <MotionValue<double>>[];
  final _leadingGrowth = <MotionValue<double>>[];

  /// The width of the row at the last layout.
  double rowWidth = 0;

  /// The whole width of each trailing button at the last layout, the
  /// first outermost: as wide as the widest where the row holds them all at
  /// that width, else each as wide as its own content.
  List<double> trailingButtons = const [];

  /// See [trailingButtons].
  List<double> leadingButtons = const [];

  /// The number of trailing and leading actions.
  int trailingCount = 0;

  /// See [trailingCount].
  int leadingCount = 0;

  /// Whether a full swipe performs the first trailing action.
  bool trailingFullSwipe = true;

  /// Whether a full swipe performs the first leading action.
  bool leadingFullSwipe = true;

  /// Whether the first trailing action destroys, as a delete does.
  bool trailingDestructive = false;

  /// Whether the first leading action destroys.
  bool leadingDestructive = false;

  /// How far the row moves toward the edge of [side], for a full swipe of
  /// its first action to commit, as UIKit's
  /// swipe handler sets it: a destructive action short of the row's width
  /// by its insets and [destructiveTrailingReserve] or
  /// [destructiveLeadingReserve]; another at [commitShare] of the row, at
  /// least [commitPastStrip] past the open strip, at most the row.
  double commitDistance({required GlassSwipeSide side}) {
    final (destructive, reserve) = switch (side) {
      GlassSwipeSide.leading => (leadingDestructive, destructiveLeadingReserve),
      GlassSwipeSide.trailing => (
        trailingDestructive,
        destructiveTrailingReserve,
      ),
    };
    if (destructive) return rowWidth - _commitInsets - reserve;
    return math.min(
      rowWidth,
      math.max(
        commitShare * rowWidth,
        stripWidth(side: side) + commitPastStrip,
      ),
    );
  }

  double _grab = 0;
  bool _stepped = false;
  bool _leadingCommitted = false;
  bool _performing = false;
  bool _held = false;

  /// The width the strip of [side] opens to: its buttons, the gaps between
  /// them and a margin at each end.
  double stripWidth({required GlassSwipeSide side}) {
    final count = _countOf(side);
    if (count == 0) return 0;
    return gap + _wholeBefore(count, side: side) + count * gap;
  }

  /// The whole width of button [index] of [side].
  double wholeWidth(int index, {required GlassSwipeSide side}) {
    final buttons = switch (side) {
      GlassSwipeSide.leading => leadingButtons,
      GlassSwipeSide.trailing => trailingButtons,
    };
    return index < buttons.length ? buttons[index] : 0;
  }

  int _countOf(GlassSwipeSide side) => switch (side) {
    GlassSwipeSide.leading => leadingCount,
    GlassSwipeSide.trailing => trailingCount,
  };

  bool _fullSwipeOf(GlassSwipeSide side) => switch (side) {
    GlassSwipeSide.leading => leadingFullSwipe,
    GlassSwipeSide.trailing => trailingFullSwipe,
  };

  /// The whole widths of the buttons of [side] before button [index].
  double _wholeBefore(int index, {required GlassSwipeSide side}) {
    var sum = 0.0;
    for (var i = 0; i < index; i++) {
      sum += wholeWidth(i, side: side);
    }
    return sum;
  }

  /// Whether a finger holds the row.
  bool get held => _held;

  // Past its limit the row resists, on each side apart: with a full swipe
  // on the scroll view's band past the row's width, without one on UIKit's
  // swipe law past the strip.
  double _bandApply(double raw) => raw < 0
      ? -_sideApply(-raw, GlassSwipeSide.trailing)
      : _sideApply(raw, GlassSwipeSide.leading);

  double _bandInvert(double value) => value < 0
      ? -_sideInvert(-value, GlassSwipeSide.trailing)
      : _sideInvert(value, GlassSwipeSide.leading);

  RubberBand get _rowBand =>
      RubberBand(-rowWidth, rowWidth, dimension: math.max(rowWidth, 1));

  double _sideApply(double reach, GlassSwipeSide side) {
    if (_fullSwipeOf(side)) return _rowBand.apply(reach);
    final strip = stripWidth(side: side);
    return reach <= strip
        ? reach
        : strip + math.pow(reach - strip, _bandPower).toDouble();
  }

  double _sideInvert(double shown, GlassSwipeSide side) {
    if (_fullSwipeOf(side)) return _rowBand.invert(shown);
    final strip = stripWidth(side: side);
    return shown <= strip
        ? shown
        : strip + math.pow(shown - strip, 1 / _bandPower).toDouble();
  }

  double get _commitAt => -commitDistance(side: GlassSwipeSide.trailing);
  double get _leadingCommitAt => commitDistance(side: GlassSwipeSide.leading);

  /// Whether the swipe has committed and the row stands past the commit, so
  /// that a release now performs a first action.
  bool get isCommitted {
    final value = offset.valueAt(now);
    return (_stepped && value <= _commitAt) ||
        (_leadingCommitted && value >= _leadingCommitAt);
  }

  /// Whether a full swipe stretches the first action of the side the row is
  /// moved toward: past the commit, or since a release that performs it, while
  /// the row stands past that side's strip.
  ///
  /// UIKit then stands a destructive first action's content at its edge toward
  /// the row.
  bool get fullSwipeStretches {
    final value = offset.valueAt(now);
    return (isCommitted || _performing) &&
        value.abs() > stripWidth(side: _sideAt(value));
  }

  /// A finger takes the row where it is shown at time [t].
  void grab(double t) {
    advance(t);
    _grab = _bandInvert(offset.valueAt(t));
    _stepped = false;
    _leadingCommitted = false;
    _performing = false;
    _hold(t);
  }

  List<MotionValue<double>> _growthOf(GlassSwipeSide side) => switch (side) {
    GlassSwipeSide.leading => _leadingGrowth,
    GlassSwipeSide.trailing => _trailingGrowth,
  };

  // One growth for each button of [side], a new one from nothing.
  void _countGrowth(GlassSwipeSide side) {
    final growth = _growthOf(side);
    while (growth.length < _countOf(side)) {
      growth.add(own(MotionValue<double>(0)));
    }
    while (growth.length > _countOf(side)) {
      disown(growth.removeLast());
    }
  }

  // Whether any button shows at time [t].
  bool _shows(double t) =>
      offset.valueAt(t) != 0 &&
      appear.valueAt(t) > 0 &&
      widths.any((width) => width > 0);

  // From time [t] the finger's pull grows the buttons, each from the width
  // it stands at.
  void _hold(double t) {
    if (_held) return;
    final shows = _shows(t);
    final value = offset.valueAt(t);
    _held = true;
    for (final side in GlassSwipeSide.values) {
      _countGrowth(side);
      for (final (i, growth) in _growthOf(side).indexed) {
        if (shows && side == _sideAt(value)) {
          growth
            ..shift(_pulled(i, side: side, pull: value.abs()), 0)
            ..retarget(t, 0, spring: _spring);
        } else {
          growth.snap(t, 0);
        }
      }
    }
    if (shows) {
      appear.retarget(t, 1, spring: _spring);
      _fade.retarget(t, 1, spring: _spring);
    } else {
      appear.snap(t, 1);
      _fade.snap(t, 1);
    }
  }

  // From time [t] no finger's pull grows the buttons: each keeps the width
  // it stands at.
  void _letGo(double t) {
    if (!_held) return;
    final value = offset.valueAt(t);
    final side = _sideAt(value);
    for (final (i, growth) in _growthOf(side).indexed) {
      growth.shift(0, _pulled(i, side: side, pull: value.abs()));
    }
    _held = false;
  }

  /// Far-edge zone width for fast destructive commits.
  double _farEdgeWidth() {
    if (rowWidth >= 414) return 90;
    if (rowWidth == 375) return 75;
    return 50;
  }

  /// Fraction of [commitDistance] required to commit inside the far-edge zone
  /// at drag speed [velocity].
  double _farEdgeFraction(double velocity) {
    final wide = rowWidth >= 414;
    final minFrac = wide ? 0.5 : 0.66;
    final maxFrac = wide ? 0.75 : 0.8;
    return (velocity.abs() / _farEdgeVelocityDivisor).clamp(minFrac, maxFrac);
  }

  /// The finger that took the row has moved [translation] along it by time
  /// [t], counted from past [slop].
  ///
  /// Passing [touchX] (in row coordinates) and [velocity] (pt/s) enables
  /// UIKit's far-edge fast-commit rule.
  void drag(
    double t,
    double translation, {
    double? touchX,
    double velocity = 0,
  }) {
    advance(t);
    final raw = _grab + translation;
    var value = _bandApply(raw - (_stepped ? commitStep : 0));
    final edge = touchX == null ? null : _farEdgeWidth();
    if (trailingFullSwipe && trailingCount > 0 && !_stepped) {
      final threshold = edge != null && touchX! < edge
          ? _commitAt * _farEdgeFraction(velocity)
          : _commitAt;
      if (value <= threshold) {
        _stepped = true;
        value = _bandApply(raw - commitStep);
      }
    }
    if (leadingFullSwipe && leadingCount > 0) {
      final at = _leadingCommitAt;
      final threshold = edge != null && touchX! > rowWidth - edge
          ? at * _farEdgeFraction(velocity)
          : at;
      _leadingCommitted = value >= threshold;
      if (_leadingCommitted && value > at) {
        value = at + math.pow(value - at, _bandPower).toDouble();
      }
    }
    // A side without actions does not move, as UIKit's pan does not start
    // toward it.
    if ((leadingCount == 0 && value > 0) || (trailingCount == 0 && value < 0)) {
      value = 0;
    }
    offset.snap(t, value);
  }

  /// The finger lets go at time [t] with [velocity], and the row goes where the
  /// swipe left it: past a commit it performs when [canPerform]; otherwise
  /// faster than [releaseSpeed] it follows the direction of [velocity], slower
  /// it opens past half its strip.
  ///
  /// The answer says which side the row stood on.
  SwipeReleaseResult release(
    double t,
    double velocity, {
    required bool canPerform,
  }) {
    advance(t);
    final value = offset.valueAt(t);
    final leading = value > 0;
    final strip = stripWidth(side: _sideAt(value));
    final opens = velocity.abs() > releaseSpeed
        ? (leading ? velocity > 0 : velocity < 0)
        : _bandInvert(value).abs() > strip / 2;
    final release = isCommitted
        ? (canPerform ? SwipeRelease.performs : SwipeRelease.closes)
        : value != 0 && opens
        ? SwipeRelease.opens
        : SwipeRelease.closes;
    _stepped = false;
    _leadingCommitted = false;
    switch (release) {
      case SwipeRelease.performs:
        if (!leading && trailingDestructive) {
          moveTo(t, -rowWidth, velocity: velocity);
        } else {
          moveTo(t, 0);
        }
        _performing = true;
      case SwipeRelease.opens:
        _show(t, _sideAt(value));
        final target = leading ? strip : -strip;
        moveTo(t, target, velocity: _openingVelocity(velocity, value, target));
      case SwipeRelease.closes:
        moveTo(t, 0, velocity: velocity);
    }
    return SwipeReleaseResult(
      release: release,
      side: leading ? GlassSwipeSide.leading : GlassSwipeSide.trailing,
    );
  }

  // UIKit starts the opening spring at the release velocity over the
  // distance left, between 0 and 200 of it a second: a finger moving back
  // gives it none.
  static double _openingVelocity(double velocity, double from, double to) {
    final distance = (to - from).abs();
    if (distance < 1e-6) return 0;
    final toward = velocity * (to - from).sign;
    return toward.clamp(0, _openVelocityLimit * distance) * (to - from).sign;
  }

  /// Opens the row from time [t] on the actions of [side], as the edit
  /// control's tap does.
  void open(double t, {GlassSwipeSide side = GlassSwipeSide.trailing}) {
    advance(t);
    _show(t, side);
    final strip = stripWidth(side: side);
    moveTo(t, side == GlassSwipeSide.leading ? strip : -strip);
  }

  // The buttons of [side] go whole from time [t]: from nothing they scale
  // in, and what shows of them grows on.
  void _show(double t, GlassSwipeSide side) {
    final scalesIn = !_shows(t);
    _letGo(t);
    _countGrowth(side);
    for (final growth in _growthOf(side)) {
      if (scalesIn) {
        growth.snap(t, 1);
      } else {
        growth.retarget(t, 1, spring: _appearSpring);
      }
    }
    if (scalesIn) {
      appear.snap(t, 0);
      _fade.snap(t, 0);
    }
    appear.retarget(t, 1, spring: _appearSpring);
    _fade.retarget(t, 1, spring: _spring);
  }

  /// The row settles at [value] from time [t], carrying [velocity]; at 0
  /// the buttons scale out.
  void moveTo(double t, double value, {double velocity = 0}) {
    advance(t);
    _letGo(t);
    _performing = false;
    if (velocity != 0) offset.setVelocity(t, velocity);
    offset.retarget(t, value, spring: _spring);
    if (value == 0) {
      appear.retarget(t, 0, spring: _appearSpring);
      _fade.retarget(t, 0, spring: _spring);
    }
  }

  /// How wide button [index] of [side] stands (0 the first, outermost),
  /// before [appear] scales it, with the row moved [pull] points toward the
  /// other side.
  double buttonWidth(
    int index, {
    required GlassSwipeSide side,
    required double pull,
  }) {
    final growths = _growthOf(side);
    if (index >= growths.length) return 0;
    final growth = growths[index].valueAt(now);
    final share = _held
        ? _pulled(index, side: side, pull: pull) + growth
        : growth;
    return math.max(0, _roomOf(index, side: side, pull: pull) * share);
  }

  // How wide button [index] of [side] stands once it is whole: past the strip
  // it stretches.
  double _roomOf(
    int index, {
    required GlassSwipeSide side,
    required double pull,
  }) {
    final whole = wholeWidth(index, side: side);
    final strip = stripWidth(side: side);
    if (pull <= strip) return whole;
    if (!_fullSwipeOf(side)) return whole * math.min(pull / strip, _stretch);
    if (side == GlassSwipeSide.leading && _leadingCommitted) {
      return index == 0 ? math.max(0, pull - 2 * gap) : 0;
    }
    return index == 0 ? pull - (strip - whole) : whole;
  }

  // The share of its width a finger's [pull] gives button [index] of [side].
  double _pulled(
    int index, {
    required GlassSwipeSide side,
    required double pull,
  }) {
    final before = _wholeBefore(index, side: side) + index * gap;
    final start = before + _growLead;
    final end = before + gap + wholeWidth(index, side: side);
    if (end <= start) return pull >= end ? 1 : 0;
    return ((pull - start) / (end - start)).clamp(0.0, 1.0);
  }

  /// Where the gaps stand with the row moved [pull] points: the margin at
  /// each end and between the buttons, wider when the row stretches past
  /// its strip without a full swipe.
  double gapAt({required GlassSwipeSide side, required double pull}) {
    final count = _countOf(side);
    final strip = stripWidth(side: side);
    if (count == 0 || _fullSwipeOf(side) || pull <= strip) return gap;
    var buttons = 0.0;
    for (var i = 0; i < count; i++) {
      buttons += _roomOf(i, side: side, pull: pull);
    }
    return (pull - buttons) / (count + 1);
  }
}

/// Package-internal members of [SwipeActionsMotion].
@internal
extension SwipeActionsMotionInternal on SwipeActionsMotion {
  /// How opaque the buttons are drawn: 1 whole, 0 gone.
  MotionValue<double> get fade => _fade;

  /// How wide each button of the side the row is moved toward stands now.
  List<double> get widths {
    final value = offset.valueAt(now);
    final side = _sideAt(value);
    return [
      for (var i = 0; i < _countOf(side); i++)
        buttonWidth(i, side: side, pull: value.abs()),
    ];
  }

  /// Takes the row's width and its buttons' whole widths at a layout. A row
  /// open on a strip that measures otherwise now moves to the strip's new
  /// width, so that no button is left under it.
  void layOut({
    required double rowWidth,
    required List<double> trailing,
    required List<double> leading,
  }) {
    this.rowWidth = rowWidth;
    trailingButtons = trailing;
    leadingButtons = leading;
    final open = offset.target;
    if (open == 0 || _held || _performing) return;
    final strip = stripWidth(side: _sideAt(open)) * open.sign;
    if (strip != open) moveTo(now, strip);
  }

  /// How wide the place of button [index] of [side] is, which it stands in
  /// the middle of: its whole width, wider as it stretches past the strip.
  double slotWidth(
    int index, {
    required GlassSwipeSide side,
    required double pull,
  }) => math.max(
    wholeWidth(index, side: side),
    _roomOf(index, side: side, pull: pull),
  );
}

GlassSwipeSide _sideAt(double offset) =>
    offset > 0 ? GlassSwipeSide.leading : GlassSwipeSide.trailing;
