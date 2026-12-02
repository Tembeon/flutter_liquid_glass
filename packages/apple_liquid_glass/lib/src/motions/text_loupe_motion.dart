import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:flutter/painting.dart';

/// The text loupe of iOS 27: the magnifying glass a long press or a
/// handle drag raises over a text field's caret, as the iOS 27.2 simulator
/// draws it.
///
/// The loupe is a capsule [size] wide and tall, of corner [radius], that
/// shows the caret's line [zoom] times larger and stands [lift] points
/// above that line. It opens out of the caret's rect: its shape, its
/// opacity and its magnification (from [zoomOut]) on a critically damped
/// spring of response 0.4, the rise to [lift] on a spring of response 0.5
/// and damping 0.8. Its centre heads for the finger along the caret's
/// line, less the finger's distance from the caret when the loupe opened,
/// as iOS's floating caret follows a finger, held [margin] points inside
/// the bounds the loupe stands in: once per frame of the clock that steps
/// it, as iOS's display link does, the centre's goal moves three tenths of
/// the way there, and the centre follows the goal on a spring of response
/// 0.2. At 60 frames a second a finger moving 200 points a second has the
/// loupe about 0.1 seconds behind it, as on iOS, and the loupe comes within
/// a point of it 0.2 seconds after it stops; a faster display trails less,
/// as iOS's does. The loupe stands on the caret's line, and slides with it
/// to another. Closing, it shrinks back into the caret's rect, its rise
/// and magnification with it, on a critically damped spring of response
/// 0.23.
///
/// The owner tells it where the caret and the finger are ([open], [move])
/// and that the gesture ended ([close]), and draws the body it gives
/// ([bodyAt], [radiusAt], [opacityAt]) with the caret's line magnified
/// [zoomAt] times about [focus], which shows at the body's centre.
///
/// Fidelity. The sizes, the lift, the magnifications, the margin, the
/// springs and the per-frame goal are iOS 27's; the open's opacity replays
/// the simulator's frames to 0.01. NEAR: the tracking spring's damping is
/// unknown (here 1, critically damped: 22 points behind a finger at 200
/// points a second where the simulator showed about 20; once the finger
/// stopped, the simulator's loupe came within 3.3 and 0.5 points in 0.07
/// and 0.14 seconds where this law is 9.5 and 3.0 short, in a recording
/// that logs no finger speed near the stop); the open's rise peaks about 1
/// point past the lift where the simulator showed 2.2, and its width
/// overshot to 123 where this law does not, both likely the flex the
/// loupe's glass takes as it moves, which is not ported, nor is the flex
/// of its width while it trails (116 - 118 moving, 109 - 110 braking);
/// which spring carries the magnification is unknown (here the shape's);
/// where the magnified text sits while the loupe trails is unknown (here
/// the point it heads for shows at the centre); whether the floating
/// caret, and the loupe with it, stops at the text's ends is unknown (here
/// the loupe follows the finger to the margin); the simulator's close
/// began about 0.05 seconds after the finger lifted (width 38 at 0.14
/// seconds where this law gives 14), a delay not ported; a loupe the
/// finger leaves without moving lingered about half a second before it
/// went in one recording, and closes at once here, as it did after a drag;
/// the loupe's fade as a finger draws the caret off its line is not
/// ported, nor is the caret's line rule itself; under Reduce Motion it
/// moves the same, unmeasured.
final class TextLoupeMotion extends Motion {
  /// Creates a closed loupe, stepped by [clock] ([MotionClock.instance]
  /// when null) when it is a root on screen.
  TextLoupeMotion({super.clock}) {
    _loop = own(_TrackLoop(this));
  }

  /// The size of the open loupe: 115 x 85 points.
  static const Size size = Size(115, 85);

  /// The corner radius of the open loupe: half its height, a capsule.
  static const double radius = 42.5;

  /// How far above the caret's line the open loupe's centre stands.
  static const double lift = 75;

  /// How many times larger the open loupe shows the text.
  static const double zoom = 1.25;

  /// How many times larger the loupe shows the text as it starts to open
  /// and when it has closed.
  static const double zoomOut = 0.125;

  /// The least space between the loupe and the sides of its bounds.
  static const double margin = 8;

  static const Spring _openSpring = Spring.response(0.4);
  static const Spring _liftSpring = Spring.response(0.5, dampingRatio: 0.8);
  static const Spring _closeSpring = Spring.response(0.23);
  static const Spring _trackSpring = Spring.response(0.2);

  /// The share of the way to the caret the centre's goal moves each frame.
  static const double _trackShare = 0.3;

  /// The squared distance from the caret under which the goal stops.
  static final double _trackRest = math.pow(2, -23).toDouble();

  late final _morph = own(
    MotionValue<double>(0, restDistance: () => MotionRest.opacity),
  );
  late final _rise = own(
    MotionValue<double>(0, restDistance: () => MotionRest.length),
  );
  late final _center = own(
    MotionValue<Offset>(Offset.zero, restDistance: () => MotionRest.length),
  );
  // The caret's rect the loupe opens out of and closes into: it moves on the
  // open or the close spring when the caret changes mid-morph, so the body
  // never jumps.
  late final _origin = own(
    MotionRect(Rect.zero, springs: const RectSprings.all(_openSpring)),
  );
  late final _TrackLoop _loop;

  Rect _bounds = Rect.largest;
  Rect _caret = Rect.zero;
  double _grab = 0;
  Offset _goal = Offset.zero;
  Offset _focus = Offset.zero;
  bool _open = false;

  /// Whether the gesture that raised the loupe still holds it.
  bool get isOpen => _open;

  /// Whether the loupe shows at [t]: open, or closing and not yet at rest
  /// in the caret.
  bool isShownAt(double t) => _open || !_morph.settledAt(t);

  /// The point the loupe heads for and magnifies about: the finger along
  /// the caret's line, less its distance from the caret at the open, held
  /// [margin] points inside the bounds with the loupe around it.
  Offset get focus => _focus;

  /// Opens the loupe at [t] out of the [caret]'s rect for a finger at
  /// [point], in [bounds], the box it stands in; a loupe still closing
  /// turns back from where it is.
  void open(
    double t, {
    required Rect caret,
    required Offset point,
    required Rect bounds,
  }) {
    final fresh = !isShownAt(t);
    _bounds = bounds;
    if (fresh) {
      _origin.snap(t, caret);
    } else {
      _origin.retarget(t, caret, springs: const RectSprings.all(_openSpring));
    }
    _caret = caret;
    _grab = point.dx - caret.center.dx;
    _focus = _over(caret, point);
    if (fresh) {
      _center.snap(t, _focus);
      _goal = _focus;
    }
    _open = true;
    _morph.retarget(t, 1, spring: _openSpring);
    _rise.retarget(t, lift, spring: _liftSpring);
    _loop.wake(t);
    changed();
  }

  /// Tells the open loupe at [t] that the finger moved to [point] and the
  /// caret to [caret].
  void move(double t, {required Rect caret, required Offset point}) {
    if (!_open) return;
    _caret = caret;
    _focus = _over(caret, point);
    _loop.wake(t);
    changed();
  }

  /// Closes the loupe at [t] into the caret's rect.
  void close(double t) {
    if (!_open) return;
    _open = false;
    _origin.retarget(t, _caret, springs: const RectSprings.all(_closeSpring));
    _morph.retarget(t, 0, spring: _closeSpring);
    _rise.retarget(t, 0, spring: _closeSpring);
    changed();
  }

  /// Where the loupe's body is at [t], in the coordinates of its bounds.
  Rect bodyAt(double t) {
    final m = _morph.valueAt(t);
    final origin = _origin.valueAt(t);
    final center =
        Offset.lerp(origin.center, _center.valueAt(t), m)! -
        Offset(0, _rise.valueAt(t));
    final body = Size.lerp(origin.size, size, m)!;
    return Rect.fromCenter(
      center: center,
      width: body.width,
      height: body.height,
    );
  }

  /// The corner radius of the body at [t].
  double radiusAt(double t) => lerpDouble(
    _origin.valueAt(t).shortestSide / 2,
    radius,
    _morph.valueAt(t),
  )!;

  /// How present the loupe is at [t], 0 gone to 1 fully there.
  double opacityAt(double t) => _morph.valueAt(t);

  /// How many times larger the loupe shows the text at [t].
  double zoomAt(double t) => lerpDouble(zoomOut, zoom, _morph.valueAt(t))!;

  Offset _over(Rect caret, Offset point) {
    final half = size.width / 2 + margin;
    final low = _bounds.left + half;
    final high = _bounds.right - half;
    final x = point.dx - _grab;
    return Offset(
      low > high ? _bounds.center.dx : x.clamp(low, high),
      caret.center.dy,
    );
  }

  bool _track(double t) {
    _goal = Offset.lerp(_goal, _focus, _trackShare)!;
    _center.retarget(t, _goal, spring: _trackSpring);
    return (_goal - _focus).distanceSquared >= _trackRest;
  }
}

/// Moves the loupe's goal toward the point it heads for once per frame of
/// its clock, until the goal reaches it.
final class _TrackLoop extends MotionLoop {
  _TrackLoop(this._loupe);

  final TextLoupeMotion _loupe;

  @override
  bool step(double t) => _loupe._track(t);
}
