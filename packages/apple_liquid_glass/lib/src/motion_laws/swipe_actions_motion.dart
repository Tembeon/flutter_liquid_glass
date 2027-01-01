import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/followed.dart';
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

/// Where a button of a swiped row stands, and how much of it shows.
///
/// See also:
///
///  * [SwipeActionsMotion.buttons], which places them in every frame.
@immutable
final class const SwipeButtonPlacement({
  /// How far the button's middle stands in from the edge of its side.
  required final double center,

  /// How wide the button is laid out, before its [scale].
  required final double width,

  /// How far the button is scaled about its middle: 1 whole, 0 gone, past
  /// either on a spring's overshoot, and up to 1.1 on a row pulled past its
  /// buttons without a full swipe.
  required final double scale,

  /// How opaque the button is, from 0 to 1.
  required final double opacity,
}) {
  /// Creates a placement.
  this;

  /// Whether anything of the button shows.
  bool get shows => scale > 0 && opacity > 0;

  @override
  bool operator ==(Object other) =>
      other is SwipeButtonPlacement &&
      other.center == center &&
      other.width == width &&
      other.scale == scale &&
      other.opacity == opacity;

  @override
  int get hashCode => Object.hash(center, width, scale, opacity);

  @override
  String toString() =>
      'SwipeButtonPlacement(center: $center, width: $width, scale: $scale, '
      'opacity: $opacity)';
}

/// How far a swiped row is moved (negative toward its trailing edge, which
/// shows its trailing actions; positive toward its leading edge), where it
/// goes when the finger lets go, and how its action buttons come and go.
///
/// UIKit 27.3's swipe actions:
/// - The row moves once the finger has gone [slop] points, then as far as the
///   finger, a moment behind it on a spring of response 0.15. Several fingers
///   move it as far as the middle between them goes, also as one of them lifts.
/// - A button always stands at its whole width in its own place, its label
///   never cut, and scales about its middle ([buttons]). Under a finger the
///   row asks each for a scale: 0 until the row has moved the button's place
///   and 30 points into it, 1 once the place and the margin after it are open.
///   The button follows on a spring of its own that overshoots a little, and
///   fades in with it from a scale of 0.3 on.
/// - With a full swipe on a side the row follows the finger past that side's
///   actions with no resistance, its first button stretching with it while the
///   others fade, to 0.3 at the commit. The swipe commits where the row has
///   moved its commit distance ([commitDistance]), whatever the speed, and a
///   finger that moves back takes it back at the same place. Past it the row
///   resists the finger, moving the excess to the power 0.7.
/// - A commit of an action that does not destroy has the first button cover
///   the others, which scale away under it.
/// - A first action that destroys commits sooner under a finger that comes
///   near the far edge of the list, so a swipe that starts in the middle of a
///   row commits too: within 50 points of that edge (75 in a list 375
///   points wide, 90 in one of 414 or wider), once the row stands past its
///   strip and has moved two thirds of the commit distance, half in a list of
///   414 or wider, and more under a faster finger ([drag]). The row then goes
///   to its commit distance, once a touch, and keeps what that added. A finger
///   that moves back takes the swipe back as it leaves the edge.
/// - The commit is decided as the finger moves, never at the release.
/// - A release past the commit performs the first action: a trailing one that
///   destroys sweeps the row off its place on a spring of response 0.27, and
///   so does a tap on it; any other sends the row home, which waits about two
///   frames before it slides. Otherwise a finger faster than 50
///   points a second at the release (the pan's velocity, which keeps the speed
///   of its last moves while the finger holds still) opens the row when it
///   moves the row open and closes it when it moves it back; a slower one opens
///   it when it stands more than half its strip open, one wider than the row
///   too, its stretch past the strip left out, and closes it short of that. A
///   full swipe brought back under its commit goes by the same rule.
/// - The row settles on a critically damped spring of response 0.49,
///   carrying the release's velocity. The buttons fade on the same spring and
///   scale on one of damping 0.71, each from where it stands.
/// - Past the strip of a side without a full swipe the content resists,
///   standing past the strip by the excess to the power 0.7, and the buttons
///   scale up with it, to 1.1 at most.
/// - A row that leaves its list off its place goes on that way on the spring
///   the list's rows move on, and the first button stretches over the row
///   behind it while the rows below close up.
///
/// An app's own [spring], [actionSpring] and [stagger] take the place of the
/// measured settle and of the springs the buttons scale on, unless Reduce
/// Motion is on; what a finger, a commit and a deletion do stays measured.
///
/// Fidelity: a value from another source says so on itself.
///
/// Measured: the release rule and the resistance past the strip (swipe-actions
/// passport, "The swipe handler's rules" and "Release velocity and the far-edge
/// commit"). Measured on the iOS 27.3 simulator, on table rows 370 points wide:
/// where the buttons stand, their scales and opacities, and the commit
/// distances. Fitted to the same frames: the springs.
///
/// Ours, and not what iOS 27.3 does: the commit near the far edge waits for the
/// strip to open, so that a row with wide actions is not deleted before they
/// all show. There a row 370 points wide, under a strip of 422, commits as the
/// finger comes near the edge, 310 points off its place.
///
/// NEAR: UIKit holds every release for about two frames, here only an action
/// does. A stretched button goes home at its edge, where UIKit's shrinks about
/// its middle, under the row. UIKit takes the content of a deleted row away at
/// once and stretches the button into the empty row; here the content goes
/// ahead of the button.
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

  // Under a finger: what keeps up with it (the row, how opaque the buttons
  // are, the first covering the others, its content at its edge), and the scale
  // of the buttons.
  static const _trackSpring = Spring.response(0.15, dampingRatio: 0.91);
  static const _growSpring = Spring.response(0.57, dampingRatio: 0.7);

  // A row that its destructive action sweeps off its place.
  static const _sweepSpring = Spring.response(0.27, dampingRatio: 1);

  /// How far the finger goes before the row moves: the content offset is
  /// the travel less this.
  static const double slop = 25;

  /// How far short of the row's width a destructive first trailing action
  /// commits.
  static const double _destructiveTrailingReserve = 29;

  /// How far short of the row's width a destructive first leading action
  /// commits.
  static const double _destructiveLeadingReserve = 64;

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

  /// How long after its answer a row that an action swept off, or one whose
  /// action was refused, sets out for home.
  ///
  /// Measured on the iOS 27.3 simulator: 0.045 to 0.055 s, whether the answer
  /// comes at once, while the row still goes out, or a second later.
  static const double _answerWait = 0.05;

  /// The strip's margin at each end and the gap between two buttons.
  ///
  /// Measured (swipe-actions passport, "Geometry").
  static const double gap = 10;

  /// The scale a finger has to ask of a button for it to show, and how opaque
  /// a full swipe leaves the buttons beside the first.
  static const double _leastOpacity = 0.3;

  /// How far the buttons scale up at most past their strip without a full
  /// swipe.
  static const double _stretch = 1.1;

  /// How far the row is moved.
  double get offset => _offset.valueAt(now);
  late final _offset = own(MotionValue<double>(0));

  // How each button of a side shows, the outermost first: none until the row
  // first shows them.
  final _trailingLooks = <_Look>[];
  final _leadingLooks = <_Look>[];

  // How much further than its strip a row still stands open whose actions
  // changed under it, on its way to the strip they make now.
  late final _lag = own(MotionValue<double>(0));

  // How far the first button covers the others: past a commit that does not
  // destroy, and over a row that leaves its list.
  late final _cover = own(MotionValue<double>(0));

  /// The width of the row at the last layout.
  double rowWidth = 0;

  /// The whole width of each trailing button at the last layout, the
  /// first outermost: as wide as the widest where the row holds them all at
  /// that width, else each as wide as its own content.
  List<double> trailingButtons = const [];

  /// See [trailingButtons].
  List<double> leadingButtons = const [];

  /// How far in from the row's trailing edge its strip begins: what a notch or
  /// another bar covers of a row that runs under it.
  ///
  /// NEAR: where iOS puts the buttons of such a row is not measured.
  double trailingInset = 0;

  /// See [trailingInset].
  double leadingInset = 0;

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

  /// The spring the buttons scale on, under a finger and as the row opens and
  /// closes, in place of the measured ones; null for those.
  Spring? actionSpring;

  /// The seconds between two buttons that come in as the row opens, the
  /// outermost first; 0 for all at once, as measured.
  double stagger = 0;

  Spring get _settling => traits.reduceMotion ? _spring : spring ?? _spring;

  Spring get _appearing =>
      traits.reduceMotion ? _appearSpring : actionSpring ?? _appearSpring;

  Spring get _growing =>
      traits.reduceMotion ? _growSpring : actionSpring ?? _growSpring;

  /// How far the row moves toward the edge of [side], for a full swipe of its
  /// first action to commit: a destructive action 29 points short of the row's
  /// width, 64 at the leading side; another at [commitShare] of the row. Either
  /// at least 20 points past the open strip, at most the row.
  ///
  /// NEAR: UIKit is known to keep an action that does not destroy that far past
  /// the strip; one that destroys keeps it here too, so that a narrow row does
  /// not delete where it opens. So does a strip no narrower than the row, past
  /// the row's width then.
  double commitDistance({required GlassSwipeSide side}) {
    final strip = stripWidth(side: side);
    final distance = math.max(
      switch (side) {
        _ when !_destroysOf(side) => commitShare * rowWidth,
        GlassSwipeSide.leading => rowWidth - _destructiveLeadingReserve,
        GlassSwipeSide.trailing => rowWidth - _destructiveTrailingReserve,
      },
      strip + _commitPastStrip,
    );
    return followed(
      strip < rowWidth ? math.min(rowWidth, distance) : distance,
    );
  }

  _Phase _phase = const _Free();

  /// The width the strip of [side] opens to: its buttons, the gaps between
  /// them, a margin at each end and its [trailingInset] or [leadingInset].
  double stripWidth({required GlassSwipeSide side}) {
    final _ = now;
    final count = _countOf(side);
    return count == 0 ? 0 : _startOf(count, side: side) + gap;
  }

  /// The whole width of button [index] of [side].
  double wholeWidth(int index, {required GlassSwipeSide side}) {
    final _ = now;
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

  double _insetOf(GlassSwipeSide side) => switch (side) {
    GlassSwipeSide.leading => leadingInset,
    GlassSwipeSide.trailing => trailingInset,
  };

  bool _destroysOf(GlassSwipeSide side) => switch (side) {
    GlassSwipeSide.leading => leadingDestructive,
    GlassSwipeSide.trailing => trailingDestructive,
  };

  bool _fullSwipeOf(GlassSwipeSide side) => switch (side) {
    GlassSwipeSide.leading => leadingFullSwipe,
    GlassSwipeSide.trailing => trailingFullSwipe,
  };

  // How far from its side's edge the place of button [index] begins, the gap
  // before it included: the side's inset and the buttons before it, each with
  // its gap.
  double _startOf(int index, {required GlassSwipeSide side}) {
    var sum = _insetOf(side) + index * gap;
    for (var i = 0; i < index; i++) {
      sum += wholeWidth(i, side: side);
    }
    return sum;
  }

  /// Whether a finger holds the row.
  bool get held => followed(_phase is _Held);

  // Past its limit the row resists, on each side apart: its commit, or its
  // strip without a full swipe.
  double _bandApply(double raw) {
    final limit = _limitOf(_sideAt(raw));
    final reach = raw.abs();
    return reach <= limit
        ? raw
        : raw.sign * (limit + math.pow(reach - limit, _bandPower));
  }

  double _bandInvert(double value) {
    final limit = _limitOf(_sideAt(value));
    final shown = value.abs();
    return shown <= limit
        ? value
        : value.sign * (limit + math.pow(shown - limit, 1 / _bandPower));
  }

  double _limitOf(GlassSwipeSide side) =>
      _fullSwipeOf(side) ? commitDistance(side: side) : stripWidth(side: side);

  /// Whether the swipe has committed and the row stands past the commit, so
  /// that a release now performs a first action.
  bool get isCommitted => followed(switch (_phase) {
    _Held(:final committed) => committed,
    _Free() => false,
  });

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
    final from = _countOf(_sideAt(value)) > 0 ? value : 0.0;
    final held = _Held(_bandInvert(from), stretches: fullSwipeStretches);
    _phase = held;
    _follow(t, held, from);
  }

  // From time [t] the row and its buttons keep up with the finger that [held]
  // the row, which has it at [value].
  void _follow(double t, _Held held, double value) {
    _aim(t, _offset, value, _trackSpring);
    final pulled = _sideAt(value);
    for (final side in GlassSwipeSide.values) {
      // The buttons of the other side have not left where the row has only now
      // been pulled through its place.
      final looks = side == pulled && value != 0 ? _showOf(side) : _looks(side);
      for (final (i, look) in looks.indexed) {
        final (:scale, :opacity) = side == pulled
            ? _askedOf(
                i,
                side: side,
                pull: value.abs(),
                committed: held.committed,
              )
            : _gone;
        _aim(t, look.scale, scale, _growing);
        _aim(t, look.opacity, opacity, _trackSpring);
      }
    }
    final covers = held.committed && !_destroysOf(pulled);
    _aim(t, _cover, covers ? 1 : 0, _trackSpring);
  }

  // [channel] goes to [target] on [spring] from time [t]: one on its way there
  // already goes on.
  static void _aim(
    double t,
    MotionValue<double> channel,
    double target,
    Spring spring,
  ) {
    if (channel.target == target) return;
    channel.retarget(t, target, spring: spring);
  }

  // How a finger that has the row [pull] points off its place asks button
  // [index] of [side] to show.
  ({double scale, double opacity}) _askedOf(
    int index, {
    required GlassSwipeSide side,
    required double pull,
    required bool committed,
  }) {
    final strip = stripWidth(side: side);
    if (pull <= strip) {
      final place = _startOf(index, side: side);
      final from = place + 4 * gap;
      final whole = place + wholeWidth(index, side: side) + 2 * gap;
      final scale = whole <= from
          ? (pull >= whole ? 1.0 : 0.0)
          : ((pull - from) / (whole - from)).clamp(0.0, 1.0);
      return (scale: scale, opacity: scale < _leastOpacity ? 0 : scale);
    }
    if (!_fullSwipeOf(side)) {
      return (scale: math.min(pull / strip, _stretch), opacity: 1);
    }
    if (index == 0) return (scale: 1, opacity: 1);
    if (committed && !_destroysOf(side)) return _gone;
    final share = math.min(pull / commitDistance(side: side), 1);
    return (scale: 1, opacity: 1 - (1 - _leastOpacity) * share);
  }

  static const _gone = (scale: 0.0, opacity: 0.0);

  List<_Look> _looks(GlassSwipeSide side) => switch (side) {
    GlassSwipeSide.leading => _leadingLooks,
    GlassSwipeSide.trailing => _trailingLooks,
  };

  // The buttons of [side] as they show, a new one from nothing.
  List<_Look> _showOf(GlassSwipeSide side) {
    final looks = _looks(side);
    while (looks.length < _countOf(side)) {
      looks.add((
        scale: own(MotionValue<double>(0)),
        opacity: own(MotionValue<double>(0)),
      ));
    }
    return looks;
  }

  // Lets go of the buttons whose actions went.
  void _dropLooks() {
    for (final side in GlassSwipeSide.values) {
      final looks = _looks(side);
      while (looks.length > _countOf(side)) {
        final (:scale, :opacity) = looks.removeLast();
        disown(scale);
        disown(opacity);
      }
    }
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
  /// edge, by the finger's [velocity] in points a second, and stays committed
  /// as long as the finger is near it. [listWidth] is how wide that list is, or
  /// null for the row's width.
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
    var position = raw + held.added;
    final side = _sideAt(position);
    final fullSwipe = _countOf(side) > 0 && _fullSwipeOf(side);
    final commit = commitDistance(side: side);
    var committed = fullSwipe && position.abs() >= commit;
    if (fullSwipe && !committed && _destroysOf(side)) {
      final list = listWidth ?? rowWidth;
      final nearEdge =
          touchX != null &&
          switch (side) {
            GlassSwipeSide.trailing => touchX < _edgeWidthIn(list),
            GlassSwipeSide.leading => touchX > list - _edgeWidthIn(list),
          };
      final sooner = math.max(
        commit * _edgeShareIn(list, velocity),
        stripWidth(side: side),
      );
      committed = nearEdge && position.abs() >= sooner;
      if (committed && held.added == 0) position = commit * position.sign;
    }
    final next = _Held(
      held.grab,
      added: position - raw,
      committed: committed,
      stretches:
          held.stretches &&
          !committed &&
          position.abs() > stripWidth(side: side),
    );
    _phase = next;
    // A side without actions does not move, as UIKit's pan does not start
    // toward it.
    _follow(t, next, _countOf(side) == 0 ? 0 : _bandApply(position));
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
    // Where the finger has the row, which may still be on its way there.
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
          _sweep(t, velocity: velocity);
        } else {
          performed(t);
          _phase = const _Free(stretched: true);
        }
      case SwipeRelease.opens:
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
    final strip = stripWidth(side: side);
    moveTo(t, side == GlassSwipeSide.leading ? strip : -strip);
  }

  /// The row settles at [value] from time [t], carrying [velocity]: off its
  /// place its buttons on that side come in whole, at 0 they go.
  void moveTo(double t, double value, {double velocity = 0}) {
    _goTo(t, value, velocity: velocity);
    value == 0 ? _leaveButtons(t) : _show(t, _sideAt(value));
  }

  /// An action of the row ran at time [t]: the row closes, but stands a moment
  /// first, or goes on off its place where the action sweeps it, so that one
  /// its app takes out of its list in answer [leave]s from where it is.
  void performed(double t) => _answered(
    t,
    delay: _phase.off == _Off.swept ? _answerWait : _performWait,
  );

  // The row goes home from time [t], [delay] seconds after an answer.
  void _answered(double t, {required double delay}) {
    _goTo(t, 0, delay: delay);
    _leaveButtons(t, delay: delay);
  }

  // Its first trailing action takes the row off its place from time [t], under
  // that action's button, the others as faint as at a commit.
  void _sweep(double t, {double velocity = 0}) {
    _goTo(t, -rowWidth, velocity: velocity, spring: _sweepSpring);
    _phase = const _Free(off: _Off.swept, stretched: true);
    for (final (i, look) in _showOf(GlassSwipeSide.trailing).indexed) {
      _aim(t, look.scale, 1, _appearing);
      _aim(t, look.opacity, i == 0 ? 1 : _leastOpacity, _sweepSpring);
    }
  }

  // The row goes to [value] from time [t] with no finger on it, on [spring] or
  // as it settles.
  void _goTo(
    double t,
    double value, {
    double velocity = 0,
    double delay = 0,
    Spring? spring,
  }) {
    advance(t);
    if (value != 0) {
      // A row that opens as it comes home from a full swipe keeps its first
      // action's stretch until it stands on its strip.
      _phase = _Free(stretched: fullSwipeStretches);
    } else if (_phase case _Held(:final stretched)) {
      _phase = _Free(stretched: stretched);
    }
    if (velocity != 0) _offset.setVelocity(t, velocity);
    _offset.retarget(t, value, spring: spring ?? _settling, delay: delay);
  }

  void _leaveButtons(double t, {double delay = 0}) {
    for (final side in GlassSwipeSide.values) {
      _hide(t, _looks(side), delay: delay);
    }
  }

  // The buttons that look [looks] go from time [t].
  void _hide(double t, Iterable<_Look> looks, {double delay = 0}) {
    for (final (:scale, :opacity) in looks) {
      scale.retarget(t, 0, spring: _appearing, delay: delay);
      opacity.retarget(t, 0, spring: _settling, delay: delay);
    }
  }

  // The buttons of [side] go whole from time [t], each from how it shows. Of
  // those that do not show yet each comes a [stagger] after the one before it.
  void _show(double t, GlassSwipeSide side) {
    final apart = traits.reduceMotion ? 0.0 : stagger;
    final looks = _showOf(side);
    final shown = looks
        .takeWhile(
          (look) => look.scale.valueAt(t) > 0 && look.opacity.valueAt(t) > 0,
        )
        .length;
    for (final (i, (:scale, :opacity)) in looks.indexed) {
      final delay = i < shown ? 0.0 : apart * (i - math.max(0, shown - 1));
      scale.retarget(t, 1, spring: _appearing, delay: delay);
      opacity.retarget(t, 1, spring: _settling, delay: delay);
    }
    _hide(t, _looks(_acrossFrom(side)));
    _cover.retarget(t, 0, spring: _trackSpring);
  }

  static GlassSwipeSide _acrossFrom(GlassSwipeSide side) => switch (side) {
    GlassSwipeSide.leading => GlassSwipeSide.trailing,
    GlassSwipeSide.trailing => GlassSwipeSide.leading,
  };

  // How far open the actions of [side] stand in their own places, neither
  // short of their room nor past it.
  double _openAt(GlassSwipeSide side) =>
      stripWidth(side: side) + _lag.valueAt(now);

  // Whether the first button of [side] takes all the room past the strip.
  bool _stretchesOf(GlassSwipeSide side) =>
      _phase.off != _Off.open || _phase.stretched || _fullSwipeOf(side);

  // Where button [index] of [side] stands with the row moved [pull] points off
  // its place: past the strip the first stretches over the room the row leaves,
  // before the others or over them, or all spread over it without a full swipe.
  ({double center, double width}) _placeOf(
    int index, {
    required GlassSwipeSide side,
    required double pull,
  }) {
    final whole = wholeWidth(index, side: side);
    final middle = _startOf(index, side: side) + gap + whole / 2;
    final past = pull - _openAt(side);
    if (!_stretchesOf(side) && past > 0) {
      final spread = pull / _openAt(side);
      final gaps = _insetOf(side) + (index + 1) * gap;
      return (
        center: (middle - gaps) * spread + gaps * math.min(spread, _stretch),
        width: whole,
      );
    }
    if (index > 0) return (center: middle + math.max(0, past), width: whole);
    final beside = whole + math.max(0, past);
    final edge = _insetOf(side) + gap;
    final over = math.max(beside, pull - edge - gap);
    final width = beside + (over - beside) * _cover.valueAt(now);
    return (center: edge + width / 2, width: width);
  }

  /// The buttons of the side the row is moved toward, the outermost first: none
  /// while the row is in its place.
  List<SwipeButtonPlacement> get buttons {
    final looks = this.looks;
    return [
      for (final (i, (:center, :width, shows: _)) in strip.buttons.indexed)
        SwipeButtonPlacement(
          center: center,
          width: width,
          scale: looks[i].scale,
          opacity: looks[i].opacity,
        ),
    ];
  }
}

/// How a button of a swiped row shows.
typedef _Look = ({MotionValue<double> scale, MotionValue<double> opacity});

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

  /// What a commit near the far edge added to the finger's pull.
  final double added = 0,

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

  /// Swept off by its first trailing action, which destroys.
  swept,

  /// Out of its list, its first button over it.
  left,
}

/// Package-internal members of [SwipeActionsMotion].
@internal
extension SwipeActionsMotionInternal on SwipeActionsMotion {
  /// What [SwipeActionsMotion.offset] is read from.
  MotionValue<double> get offsetValue => _offset;

  /// How each button of [strip] shows.
  List<SwipeLook> get looks {
    final side = _sideAt(_offset.valueAt(now));
    final looks = _looks(side);
    return [
      for (var i = 0; i < _countOf(side); i++)
        if (looks.elementAtOrNull(i) case (:final scale, :final opacity)?)
          (
            scale: scale.valueAt(now),
            opacity: opacity.valueAt(now).clamp(0.0, 1.0),
          )
        else
          SwipeActionsMotion._gone,
    ];
  }

  /// How much of button [index] of [side] shows: how far it is scaled in.
  double shownOf(int index, {required GlassSwipeSide side}) {
    final value = _offset.valueAt(now);
    if (value == 0 || side != _sideAt(value)) return 0;
    final look = _looks(side).elementAtOrNull(index);
    return math.max(0, look?.scale.valueAt(now) ?? 0);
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
    _dropLooks();
    final target = _offset.target;
    if (target == 0) return;
    final side = _sideAt(target);
    if (_phase case final _Held held) {
      _follow(t, held, target);
      return;
    }
    advance(t);
    final open = _phase.off == _Off.open;
    for (final look in _showOf(side).take(open ? _countOf(side) : 1)) {
      if (look.scale.target != 1) {
        look.scale.retarget(t, 1, spring: _appearing);
        look.opacity.retarget(t, 1, spring: _settling);
      }
    }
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

  /// The first trailing action of the open row, one that destroys, is pressed
  /// at time [t], and sweeps the row off its place as a full swipe of it does.
  ///
  /// It stands there until the app takes it out of its list ([leave]) or the
  /// action has run or is refused ([performed], [refused]).
  void sweep(double t) => _sweep(t);

  /// An action of the row was refused at time [t], and the row goes home.
  void refused(double t) => _answered(t, delay: SwipeActionsMotion._answerWait);

  /// The row, moved off its place, leaves its list from time [t]: it goes on
  /// that way until it is gone, and the first button of that side covers it.
  void leave(double t) {
    advance(t);
    final value = _offset.valueAt(t);
    final side = _sideAt(value);
    _phase = _Free(off: _Off.left, stretched: _phase.stretched);
    _show(t, side);
    _hide(t, _looks(side).skip(1));
    _cover.retarget(t, 1, spring: SwipeActionsMotion._trackSpring);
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

  /// Where the buttons of the side the row is moved toward stand now: none
  /// while the row is in its place.
  SwipeStrip get strip {
    final value = _offset.valueAt(now);
    final side = _sideAt(value);
    // A row that goes on past its own width uncovers no more.
    final pull = math.min(value.abs(), rowWidth);
    final looks = this.looks;
    return (
      side: side,
      buttons: [
        if (pull > 0)
          for (final (i, (:scale, :opacity)) in looks.indexed)
            if (_placeOf(i, side: side, pull: pull) case (
              :final center,
              :final width,
            ))
              (
                center: center,
                width: width,
                shows: scale > 0 && opacity > 0,
              ),
      ],
    );
  }
}

/// How far a destructive first action's content has gone to its edge toward the
/// row, as a full swipe stretches the action ([turn]).
///
/// Measured on the iOS 27.3 simulator: it sets out in the very frame the swipe
/// becomes full, and goes there and back on the spring the row and the button's
/// edge move on.
@internal
final class SwipeContentMotion({super.clock}) extends Motion {
  late final _edge = own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );

  /// How far it has gone, from 0 at the middle to 1 at the edge.
  double get atEdge => _edge.valueAt(now).clamp(0.0, 1.0);

  /// The content stands at its edge, or not, at time [t].
  void stand(double t, {required bool atEdge}) => _edge.snap(t, atEdge ? 1 : 0);

  /// The content goes to its edge, or back to the middle, from time [t].
  void turn(double t, {required bool atEdge}) {
    final to = atEdge ? 1.0 : 0.0;
    if (_edge.target == to) return;
    advance(t);
    _edge.retarget(t, to, spring: SwipeActionsMotion._trackSpring);
  }
}

/// Where a button of a swiped row stands: how far its middle stands in from the
/// edge of its side, how wide it is laid out, and whether anything of it shows.
@internal
typedef SwipeButton = ({double center, double width, bool shows});

/// How far a button of a swiped row is scaled in, and how opaque it is.
@internal
typedef SwipeLook = ({double scale, double opacity});

/// The buttons of a side of a swiped row.
@internal
typedef SwipeStrip = ({GlassSwipeSide side, List<SwipeButton> buttons});

GlassSwipeSide _sideAt(double offset) =>
    offset > 0 ? GlassSwipeSide.leading : GlassSwipeSide.trailing;
