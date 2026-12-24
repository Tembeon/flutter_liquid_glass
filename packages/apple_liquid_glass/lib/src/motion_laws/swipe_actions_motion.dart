import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/list_row_animation.dart'
    show ListRowPlannerInternal;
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
///   side's actions with no resistance, and the swipe commits where the row
///   has moved its commit distance ([commitDistance]), whatever the speed.
///   Past it the row resists the finger, moving the excess to the power 0.7.
/// - A first action that destroys commits sooner under a finger that comes
///   near the far edge of the list, so a swipe that starts in the middle of a
///   row commits too: within 50 points of that edge (75 in a list 375
///   points wide, 90 in one of 414 or wider), once the row stands past its
///   strip and has moved two thirds of the commit distance, half in a list of
///   414 or wider, and more under a faster finger ([drag]).
/// - A destructive commit takes the row [commitStep] past its commit distance
///   at once, on a spring, and the row keeps that step for the rest of the
///   touch. A trailing one then follows the finger 1:1, a leading one resists
///   it as past any commit.
/// - The commit is decided as the finger moves, never at the release.
/// - A release past the commit performs the first action; a row it sends home
///   waits about two frames before it slides. Otherwise a finger faster than 50
///   points a second at the release (the pan's velocity, which keeps the speed
///   of its last moves while the finger holds still) opens the row when it
///   moves the row open and closes it when it moves it back; a slower one opens
///   it when it stands more than half its strip open, its stretch past the
///   strip left out, and closes it short of that. A full swipe brought back
///   under its commit goes by the same rule.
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
/// - A row that leaves its list off its place goes on that way on the spring
///   the list's rows move on, and the first button stretches over the row
///   behind it while the rows below close up.
///
/// An app's own [spring], [actionSpring] and [stagger] take the place of the
/// measured settle and of the buttons' way in, unless Reduce Motion is on;
/// what a finger, a commit and a deletion do stays measured.
///
/// Fidelity: a value from another source says so on itself.
///
/// Measured: the commit distances, the release rule and the resistance past the
/// strip (swipe-actions passport, "The swipe handler's rules" and "Release
/// velocity and the far-edge commit"). Fitted to the iOS 27.2 simulator: the
/// settle and button springs and the buttons' growth (the same passport,
/// "Springs and the presentation layer" and "The drag").
///
/// NEAR: UIKit's strip trails the row by a few points under the finger and at a
/// commit; here the strip is where the row is. How UIKit grows on a button a
/// finger let go of half grown is not measured: it widens on the spring of the
/// scale. That a commit near the far edge waits for the strip to open is ours,
/// so that a row with wide actions is not deleted before they all show. How
/// long the row and its first action take at a commit is read off a film, not
/// fitted. That a leading destructive commit steps on is ours too: only a
/// trailing one is measured, and a commit that stood on its own threshold would
/// come and go under a finger that trembles. UIKit takes the content of a
/// deleted row away at once and stretches the button into the empty row; here
/// the content goes ahead of the button.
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

  // A destructive commit takes the row on in about 0.2 s, and past a leading
  // commit the first action covers the others in about 0.1 s.
  static const _stepSpring = Spring.response(0.3, dampingRatio: 1);
  static const _coverSpring = Spring.response(0.17, dampingRatio: 1);

  /// How far the finger goes before the row moves: the content offset is
  /// the travel less this.
  static const double slop = 25;

  /// How far short of the row's width a destructive first trailing action
  /// commits, past the row's insets ([commitDistance]).
  static const double _destructiveTrailingReserve = 64;

  /// How far short of the row's width a destructive first leading action
  /// commits, past the row's insets ([commitDistance]).
  static const double _destructiveLeadingReserve = 29;

  /// The row's insets a destructive commit also keeps clear of.
  ///
  /// Fitted to the iOS 27.2 simulator's commit on a 370 point row; the
  /// insets themselves were not measured (swipe-actions passport, "The swipe
  /// handler's rules").
  static const double _commitInsets = 21.67;

  /// The share of the row's width a first action that does not destroy
  /// commits at.
  static const double commitShare = 0.525;

  /// How far past the open strip an action commits at the least.
  static const double _commitPastStrip = 20;

  /// The power the row resists by past the strip of a side without a full
  /// swipe, and past the commit of one with it.
  ///
  /// Measured (swipe-actions passport, "Symmetric power-law resistance,
  /// far-edge fast commit & button layout").
  static const double _bandPower = 0.7;

  /// The speed, in points a second, at which a finger near the far edge
  /// would commit only at the whole [commitDistance].
  ///
  /// Measured (swipe-actions passport, "Symmetric power-law resistance,
  /// far-edge fast commit & button layout").
  static const double _edgeVelocityDivisor = 2500;

  /// The most speed, in widths of the remaining distance a second, a row
  /// that opens on release starts with.
  static const double _openVelocityLimit = 200;

  /// The speed, in points a second, above which a release goes by its
  /// direction rather than by how far the row is open.
  static const double _releaseSpeed = 50;

  /// How long a row that an action sends home stands, on its own ground
  /// already, before it slides.
  ///
  /// Measured for a full swipe: 0.030 to 0.035 s. NEAR: a pressed action
  /// waits the same.
  static const double _performWait = 0.033;

  /// How much further than its commit distance a destructive commit takes the
  /// row.
  ///
  /// Measured on the iOS 27.2 simulator for a trailing action (swipe-actions
  /// passport, "Port status"). NEAR: for a leading one it is ours.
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
  double get offset => _offset.valueAt(now);
  late final _offset = own(MotionValue<double>(0));

  /// How far the buttons are scaled in: 1 whole, 0 gone, past either on the
  /// spring's overshoot.
  double get appear => _appear.valueAt(now);
  late final _appear = own(MotionValue<double>(0));

  late final _fade = own(MotionValue<double>(0));

  // How far each button of the side that opened last has come of a [stagger],
  // the outermost first; none where they all come at once, on [_appear].
  final _entries = <MotionValue<double>>[];

  // Scales the buttons to [value] from time [t], each after its own wait where
  // they come one after another.
  void _scale(double t, double value, Spring spring, {double delay = 0}) {
    _appear.retarget(t, value, spring: spring, delay: delay);
    for (final entry in _entries) {
      entry.retarget(t, value, spring: spring, delay: delay);
    }
  }

  void _enter(double t, GlassSwipeSide side) {
    _entries
      ..forEach(disown)
      ..clear();
    final apart = traits.reduceMotion ? 0.0 : stagger;
    _appear
      ..snap(t, 0)
      ..retarget(t, 1, spring: _appearing);
    if (apart <= 0) return;
    for (var i = 0; i < _countOf(side); i++) {
      _entries.add(
        own(MotionValue<double>(0))
          ..retarget(t, 1, spring: _appearing, delay: apart * i),
      );
    }
  }

  /// How far button [index] of the side the row is moved toward is scaled in:
  /// [appear], or its own where the buttons come one after another
  /// ([stagger]).
  double appearOf(int index) =>
      index < _entries.length ? _entries[index].valueAt(now) : appear;

  // How much further than its strip a row still stands open whose actions
  // changed under it, on its way to the strip they make now.
  late final _lag = own(MotionValue<double>(0));

  // How far the first leading action covers the others, past the commit.
  late final _cover = own(MotionValue<double>(0));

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

  /// The spring the row settles on, open or closed, in place of the measured
  /// one; null for that.
  Spring? spring;

  /// The spring the buttons scale in and out on in place of the measured one;
  /// null for that.
  Spring? actionSpring;

  /// The seconds between two buttons that scale in as the row opens, the
  /// outermost first; 0 for all at once, as measured.
  double stagger = 0;

  Spring get _settling => traits.reduceMotion ? _spring : spring ?? _spring;

  Spring get _appearing =>
      traits.reduceMotion ? _appearSpring : actionSpring ?? _appearSpring;

  /// How far the row moves toward the edge of [side], for a full swipe of its
  /// first action to commit, as UIKit's swipe handler sets it: a destructive
  /// action short of the row's width by its insets and 64 points, 29 at the
  /// leading side; another at [commitShare] of the row. Either at least 20
  /// points past the open strip, at most the row.
  ///
  /// NEAR: UIKit is known to keep an action that does not destroy that far past
  /// the strip; one that destroys keeps it here too, so that a narrow row does
  /// not delete where it opens.
  double commitDistance({required GlassSwipeSide side}) {
    final (destructive, reserve) = switch (side) {
      GlassSwipeSide.leading => (
        leadingDestructive,
        _destructiveLeadingReserve,
      ),
      GlassSwipeSide.trailing => (
        trailingDestructive,
        _destructiveTrailingReserve,
      ),
    };
    return math.min(
      rowWidth,
      math.max(
        destructive
            ? rowWidth - _commitInsets - reserve
            : commitShare * rowWidth,
        stripWidth(side: side) + _commitPastStrip,
      ),
    );
  }

  _Phase _phase = const _Free();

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

  bool _destroysOf(GlassSwipeSide side) => switch (side) {
    GlassSwipeSide.leading => leadingDestructive,
    GlassSwipeSide.trailing => trailingDestructive,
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
  bool get held => _phase is _Held;

  // Past its limit the row resists, on each side apart: a trailing side that
  // destroys on the scroll view's band past the row's width, another on UIKit's
  // swipe law past its commit, or past its strip without a full swipe.
  double _bandApply(double raw) => raw < 0
      ? -_sideApply(-raw, GlassSwipeSide.trailing)
      : _sideApply(raw, GlassSwipeSide.leading);

  double _bandInvert(double value) => value < 0
      ? -_sideInvert(-value, GlassSwipeSide.trailing)
      : _sideInvert(value, GlassSwipeSide.leading);

  RubberBand get _rowBand =>
      RubberBand(-rowWidth, rowWidth, dimension: math.max(rowWidth, 1));

  bool _followsOf(GlassSwipeSide side) =>
      side == GlassSwipeSide.trailing && trailingFullSwipe && _destroysOf(side);

  double _limitOf(GlassSwipeSide side) =>
      _fullSwipeOf(side) ? commitDistance(side: side) : stripWidth(side: side);

  double _sideApply(double reach, GlassSwipeSide side) {
    if (_followsOf(side)) return _rowBand.apply(reach);
    final limit = _limitOf(side);
    return reach <= limit
        ? reach
        : limit + math.pow(reach - limit, _bandPower).toDouble();
  }

  double _sideInvert(double shown, GlassSwipeSide side) {
    if (_followsOf(side)) return _rowBand.invert(shown);
    final limit = _limitOf(side);
    return shown <= limit
        ? shown
        : limit + math.pow(shown - limit, 1 / _bandPower).toDouble();
  }

  /// Whether the swipe has committed and the row stands past the commit, so
  /// that a release now performs a first action.
  bool get isCommitted => switch (_phase) {
    _Held(:final committed) => committed,
    _Free() => false,
  };

  /// Whether a full swipe stretches the first action of the side the row is
  /// moved toward: from the commit on, also once no finger holds the row,
  /// while the row stands past that side's strip.
  ///
  /// UIKit then stands a destructive first action's content at its edge toward
  /// the row.
  bool get fullSwipeStretches {
    final value = _offset.valueAt(now);
    return _phase.stretched && value.abs() > stripWidth(side: _sideAt(value));
  }

  /// A finger takes the row where it is shown at time [t].
  ///
  /// A row on a side without actions, where a bouncy spring took it past its
  /// place, goes on home under the finger, which pulls it from there.
  void grab(double t) {
    advance(t);
    final value = _offset.valueAt(t);
    _offset.snap(t, value);
    final holds = _countOf(_sideAt(value)) > 0;
    if (!holds) _offset.retarget(t, 0, spring: _settling);
    _hold(
      t,
      _Held(holds ? _bandInvert(value) : 0, stretches: fullSwipeStretches),
    );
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
      _offset.valueAt(t) != 0 &&
      strip.buttons.indexed.any(
        (button) => button.$2.width > 0 && appearOf(button.$1) > 0,
      );

  // From time [t] the finger's pull grows the buttons, each from the width
  // it stands at.
  void _hold(double t, _Held next) {
    final from = _phase;
    if (from is _Held) {
      _phase = next;
      return;
    }
    final shows = _shows(t);
    final value = _offset.valueAt(t);
    _phase = next;
    for (final side in GlassSwipeSide.values) {
      _countGrowth(side);
      final pulls = side == _sideAt(value);
      for (final (i, growth) in _growthOf(side).indexed) {
        if (!shows || !pulls) growth.snap(t, 0);
        if (!pulls) continue;
        growth
          ..shift(_pulled(i, side: side, pull: value.abs()), 0)
          ..retarget(t, 0, spring: _spring);
      }
    }
    if (shows) {
      _scale(t, 1, _spring);
      _fade.retarget(t, 1, spring: _spring);
    } else {
      _entries
        ..forEach(disown)
        ..clear();
      _appear.snap(t, 1);
      _fade.snap(t, 1);
      _cover.snap(t, 0);
    }
  }

  // From time [t] no finger's pull grows the buttons: each keeps the width
  // it stands at.
  void _letGo(double t) {
    final held = _phase;
    if (held is! _Held) return;
    final value = _offset.valueAt(t);
    final side = _sideAt(value);
    for (final (i, growth) in _growthOf(side).indexed) {
      growth.shift(0, _pulled(i, side: side, pull: value.abs()));
    }
    _phase = _Free(stretched: held.stretched);
  }

  // How near the far edge of a list [width] wide the finger commits sooner.
  static double _edgeWidthIn(double width) => switch (width) {
    >= 414 => 90,
    375 => 75,
    _ => 50,
  };

  // The share of [commitDistance] at which it does, at [velocity].
  static double _edgeShareIn(double width, double velocity) {
    final (least, most) = width >= 414 ? (0.5, 0.75) : (0.66, 0.8);
    return (velocity.abs() / _edgeVelocityDivisor).clamp(least, most);
  }

  /// The finger that took the row has moved [translation] along it by time
  /// [t], counted from past [slop].
  ///
  /// With [touchX], how far the finger is from the leading edge of the list
  /// the row stands in, a destructive swipe commits sooner near the list's far
  /// edge, by the finger's [velocity] in points a second. [listWidth] is how
  /// wide that list is, or null for the row's width.
  ///
  /// The row's whole way from its place counts toward a commit, the strip it
  /// was taken open on with it, so an open row commits on a shorter pull
  /// (swipe-actions passport, "The swipe handler's rules").
  void drag(
    double t,
    double translation, {
    double? touchX,
    double? listWidth,
    double velocity = 0,
  }) {
    final held = _phase;
    assert(
      held is _Held,
      'SwipeActionsMotion.drag before grab: take the row as the finger '
      'lands, then drag it.',
    );
    if (held is! _Held) return;
    advance(t);
    final raw = held.grab + translation;
    var step = held.step;
    var position = raw + step;
    final side = _sideAt(position);
    final fullSwipe = _countOf(side) > 0 && _fullSwipeOf(side);
    var steps = false;
    final commit = commitDistance(side: side);
    if (fullSwipe && _destroysOf(side) && step == 0) {
      final list = listWidth ?? rowWidth;
      final nearEdge =
          touchX != null &&
          switch (side) {
            GlassSwipeSide.trailing => touchX < _edgeWidthIn(list),
            GlassSwipeSide.leading => touchX > list - _edgeWidthIn(list),
          };
      final reach = position.abs();
      final from = nearEdge
          ? math.max(
              commit * _edgeShareIn(list, velocity),
              stripWidth(side: side),
            )
          : commit;
      if (reach >= from) {
        position = (math.max(reach, commit) + commitStep) * position.sign;
        step = position - raw;
        steps = true;
      }
    }
    final committed = fullSwipe && position.abs() >= commit;
    _phase = _Held(
      held.grab,
      step: step,
      committed: committed,
      stretches:
          held.stretches &&
          !committed &&
          position.abs() > stripWidth(side: side),
    );
    final covers = committed && side == GlassSwipeSide.leading ? 1.0 : 0.0;
    if (covers != _cover.target) {
      _cover.retarget(t, covers, spring: _coverSpring);
    }
    // A side without actions does not move, as UIKit's pan does not start
    // toward it.
    final value = _countOf(side) == 0 ? 0.0 : _bandApply(position);
    if (steps) {
      _offset
        ..snap(t, _bandApply(raw))
        ..retarget(t, value, spring: _stepSpring);
    } else if (_offset.restsAt(t)) {
      _offset.snap(t, value);
    } else {
      // The finger moves what is left of the step along.
      _offset.shift(_offset.target, value);
    }
  }

  /// The finger lets go at time [t] with [velocity], and the row goes where the
  /// swipe left it: past a commit it performs when [canPerform]; otherwise
  /// faster than 50 points a second it follows the direction of [velocity],
  /// slower it opens past half its strip.
  ///
  /// The answer says which side the row stood on.
  SwipeReleaseResult release(
    double t,
    double velocity, {
    required bool canPerform,
  }) {
    advance(t);
    // Where the finger has the row, which a commit's step may still be on its
    // way to.
    final position = _offset.target;
    final leading = position > 0;
    final strip = stripWidth(side: _sideAt(position));
    final opens = velocity.abs() > _releaseSpeed
        ? (leading ? velocity > 0 : velocity < 0)
        : position.abs() > strip / 2;
    final release = isCommitted
        ? (canPerform ? SwipeRelease.performs : SwipeRelease.closes)
        : position != 0 && opens
        ? SwipeRelease.opens
        : SwipeRelease.closes;
    switch (release) {
      case SwipeRelease.performs:
        if (!leading && trailingDestructive) {
          moveTo(t, -rowWidth, velocity: velocity);
          _phase = const _Free(off: _Off.swept, stretched: true);
        } else {
          performed(t);
          _phase = const _Free(stretched: true);
        }
      case SwipeRelease.opens:
        _show(t, _sideAt(position));
        final target = leading ? strip : -strip;
        moveTo(
          t,
          target,
          velocity: _openingVelocity(velocity, _offset.valueAt(t), target),
        );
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
        growth.retarget(t, 1, spring: _appearing);
      }
    }
    if (scalesIn) {
      _enter(t, side);
      _fade.snap(t, 0);
    } else {
      _scale(t, 1, _appearing);
    }
    _cover.retarget(t, 0, spring: _coverSpring);
    _fade.retarget(t, 1, spring: _settling);
  }

  /// The row settles at [value] from time [t], carrying [velocity]; at 0
  /// the buttons scale out.
  void moveTo(double t, double value, {double velocity = 0}) =>
      _moveTo(t, value, velocity: velocity);

  /// An action of the row ran at time [t]: the row closes, but stands a moment
  /// first, so that one its app takes out of its list in answer [leave]s from
  /// where it stood.
  void performed(double t) => _moveTo(t, 0, delay: _performWait);

  void _moveTo(
    double t,
    double value, {
    double velocity = 0,
    double delay = 0,
  }) {
    advance(t);
    _letGo(t);
    // A row that opens as it comes home from a full swipe keeps its first
    // action's stretch until it stands on its strip.
    if (value != 0) _phase = _Free(stretched: fullSwipeStretches);
    if (velocity != 0) _offset.setVelocity(t, velocity);
    _offset.retarget(t, value, spring: _settling, delay: delay);
    if (value == 0) {
      _scale(t, 0, _appearing, delay: delay);
      _fade.retarget(t, 0, spring: _settling, delay: delay);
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
    final share = held
        ? _pulled(index, side: side, pull: pull) + growth
        : growth;
    return math.max(0, _roomOf(index, side: side, pull: pull) * share);
  }

  // How wide button [index] of [side] stands once it is whole: past the strip
  // it stretches, and past a leading commit the first covers the others.
  double _roomOf(
    int index, {
    required GlassSwipeSide side,
    required double pull,
  }) {
    final room = _stretchedOf(index, side: side, pull: pull);
    if (side == GlassSwipeSide.trailing) return room;
    final all = index == 0 ? math.max(0, pull - 2 * gap) : 0;
    return room + (all - room) * _cover.valueAt(now);
  }

  double _stretchedOf(
    int index, {
    required GlassSwipeSide side,
    required double pull,
  }) {
    final whole = wholeWidth(index, side: side);
    final strip = _openAt(side);
    if (pull <= strip) return whole;
    if (!_stretchesOf(side)) return whole * math.min(pull / strip, _stretch);
    return index == 0 ? pull - (strip - whole) : whole;
  }

  // How far open the actions of [side] stand whole, neither short of their
  // room nor past it.
  double _openAt(GlassSwipeSide side) =>
      stripWidth(side: side) + _lag.valueAt(now);

  // Whether the first button of [side] takes all the room past the strip.
  bool _stretchesOf(GlassSwipeSide side) =>
      _phase.off == _Off.left || _fullSwipeOf(side);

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
    if (count == 0 || _stretchesOf(side) || pull <= _openAt(side)) return gap;
    var buttons = 0.0;
    for (var i = 0; i < count; i++) {
      buttons += _roomOf(i, side: side, pull: pull);
    }
    return (pull - buttons) / (count + 1);
  }
}

/// Who moves the row, and what of a full swipe its buttons still show.
@immutable
sealed class const _Phase() {
  /// Whether the first action stretches past the others, as long as the row
  /// stands past its strip.
  bool get stretched;

  /// How the row last went off its place without a finger.
  _Off get off;
}

/// A finger that took the row [grab] points off its place, its band taken out.
final class const _Held(
  final double grab, {

  /// What a destructive commit adds to the finger's pull.
  final double step = 0,

  /// Whether a release now performs the first action.
  final bool committed = false,

  /// Whether the finger took the row with its first action stretched, and has
  /// neither committed since nor brought the row back to its strip.
  final bool stretches = false,
}) extends _Phase {
  @override
  bool get stretched => committed || stretches;

  @override
  _Off get off => _Off.open;
}

/// No finger holds the row: it stands, or goes where its last call sent it.
///
/// On its way home it keeps what it went off with, and closes under the button
/// that stretched.
final class const _Free({
  @override final _Off off = _Off.open,
  @override final bool stretched = false,
}) extends _Phase {}

/// How a row goes off its place.
enum _Off() {
  /// Open on its strip.
  open,

  /// Swept off by its full swipe.
  swept,

  /// Out of its list, its first button over it.
  left,
}

/// Package-internal members of [SwipeActionsMotion].
@internal
extension SwipeActionsMotionInternal on SwipeActionsMotion {
  /// What [SwipeActionsMotion.offset] is read from.
  MotionValue<double> get offsetValue => _offset;

  /// How opaque the buttons are drawn: 1 whole, 0 gone.
  double get fade => _fade.valueAt(now);

  /// How far each button of the side the row is moved toward is scaled in, the
  /// outermost first ([SwipeActionsMotion.appearOf]).
  List<double> get appears => [
    for (var i = 0; i < _countOf(_sideAt(_offset.valueAt(now))); i++)
      appearOf(i),
  ];

  /// How much of button [index] of [side] shows: the share of its whole width
  /// it stands at under a finger, times how far it is scaled in.
  double shownOf(int index, {required GlassSwipeSide side}) {
    final value = _offset.valueAt(now);
    final whole = wholeWidth(index, side: side);
    if (value == 0 || whole == 0 || side != _sideAt(value)) return 0;
    final width = buttonWidth(index, side: side, pull: value.abs());
    return math.min(width / whole, 1) * math.max(0, appearOf(index));
  }

  /// Whether the row stands off its place under a finger, or on its way to a
  /// stop off it: a row on its way home is swiped no more.
  bool get swiped => _offset.valueAt(now) != 0 && (held || _offset.target != 0);

  /// The row stands [width] wide from time [t], and its buttons are whole at
  /// the widths in [trailing] and [leading]. A row open on its buttons settles
  /// on the strip they make now, and one swept off its place stays off it.
  void layOut(
    double t, {
    required double width,
    required List<double> trailing,
    required List<double> leading,
  }) {
    rowWidth = width;
    trailingButtons = trailing;
    leadingButtons = leading;
    GlassSwipeSide.values.forEach(_countGrowth);
    final target = _offset.target;
    if (held || target == 0) return;
    advance(t);
    final side = _sideAt(target);
    for (final growth in _growthOf(side)) {
      if (growth.target != 1) {
        growth.retarget(t, 1, spring: _appearing);
      }
    }
    final open = _phase.off == _Off.open;
    final to = (open ? stripWidth(side: side) : width) * target.sign;
    if (to == target) return;
    if (!open) {
      _offset.shift(target, to);
    } else {
      _offset.retarget(t, to, spring: _settling);
      _lag
        ..shift(to.abs(), target.abs())
        ..retarget(t, 0, spring: _settling);
    }
  }

  /// The row, moved off its place, leaves its list from time [t]: it goes on
  /// that way until it is gone, and the first button of that side covers it.
  void leave(double t) {
    advance(t);
    final value = _offset.valueAt(t);
    _show(t, _sideAt(value));
    _phase = _Free(off: _Off.left, stretched: _phase.stretched);
    _cover.retarget(t, 1, spring: SwipeActionsMotion._coverSpring);
    _offset.retarget(
      t,
      rowWidth * value.sign,
      spring: ListRowPlannerInternal.tableSpring,
    );
  }

  /// The row that [leave]s goes on [animation] from time [t], after [delay]
  /// seconds: that of what closes up behind it, which the list plans once the
  /// row has set out.
  void leaveOn(double t, MotionAnimation animation, {double delay = 0}) {
    if (_phase.off != _Off.left || _offset.target == 0) return;
    advance(t);
    _offset.animate(t, _offset.target, animation: animation, delay: delay);
  }

  /// The buttons of the side the row is moved toward, as they stand now: none
  /// while the row is in its place.
  SwipeStrip get strip {
    final value = _offset.valueAt(now);
    final side = _sideAt(value);
    // A row that goes on past its own width uncovers no more.
    final pull = math.min(value.abs(), rowWidth);
    final buttons = <SwipeButton>[];
    if (pull > 0) {
      final space = gapAt(side: side, pull: pull);
      var from = space;
      for (var i = 0; i < _countOf(side); i++) {
        final slot = math.max(
          wholeWidth(i, side: side),
          _roomOf(i, side: side, pull: pull),
        );
        buttons.add((
          center: from + slot / 2,
          width: buttonWidth(i, side: side, pull: pull),
        ));
        from += slot + space;
      }
    }
    return (side: side, buttons: buttons);
  }
}

/// A button of a swiped row: how far its middle stands in from the edge of its
/// side, and how wide it is.
@internal
typedef SwipeButton = ({double center, double width});

/// The buttons of a side of a swiped row.
@internal
typedef SwipeStrip = ({GlassSwipeSide side, List<SwipeButton> buttons});

GlassSwipeSide _sideAt(double offset) =>
    offset > 0 ? GlassSwipeSide.leading : GlassSwipeSide.trailing;
