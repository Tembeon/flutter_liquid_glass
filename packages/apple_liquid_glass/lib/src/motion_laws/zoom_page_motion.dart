import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart'
    show InteractionSession, PanVelocityTracker;
import 'package:apple_liquid_glass/src/motion_laws/followed.dart';
import 'package:apple_liquid_glass/src/motion_laws/navigation_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_tuning.dart';
import 'package:apple_liquid_glass/src/motion_laws/source_ride.dart';
import 'package:apple_liquid_glass/src/motion_laws/window_corner.dart';
import 'package:apple_liquid_glass/src/motion_laws/zoom_frame.dart';
import 'package:apple_liquid_glass/src/motion_laws/zoom_pull.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show AxisDirection;

export 'package:apple_liquid_glass/motion/animation.dart' show PulledOpen;

/// The motion of UIKit's zoom transition into a pushed page
/// (`preferredTransition = .zoom` on a view controller pushed onto a
/// navigation controller).
///
/// The zooming container's center and width ride one spring and its height
/// another on the way in; a back-button pop returns all of them on UIKit's
/// zoom-out spring, a drag's dismissal on [ZoomPageTuning.dismissSpring]
/// and [ZoomPageTuning.dismissHeightSpring]. A finger holds the page where
/// [ZoomPageMotion.dragFrame] says and the page follows it on
/// [ZoomTuning.dragSpring]. The page's content is drawn
/// at its own size scaled by the container's width, from the container's
/// top, or where a part of it shows what the source does with that part over
/// the source's look ([ZoomPageMotion.contentPlacement]); it fades in over the
/// look, which stays whole under it, and on the way back the look fades in
/// over the content; the page underneath dims and the container casts a shadow
/// on it.
///
/// Fidelity: a value from another source says so on itself.
///
/// Fitted to an iPhone 16 Pro: the push's springs (navigation-pages passport,
/// "Spec - push zoom"). Measured: the interactive dismiss's recognition,
/// progress, scale and release (navigation-pages passport, "Zoom interactive
/// dismiss: recognition, progress, scale, release").
@internal
abstract final class ZoomPageTuning() {
  /// The spring the container's center and width travel on toward the
  /// page, and the zoom's own course with them ([ZoomPageMotion.reach]).
  static const Spring openSpring = Spring.response(0.317);

  /// The spring the container's height grows on toward the page.
  static const Spring openHeightSpring = Spring.response(
    0.406,
    dampingRatio: 0.925,
  );

  /// The spring the whole container travels on back into the source when the
  /// page is popped without a finger: iOS's zoom-out spring.
  ///
  /// Measured (sheets passport, "Spec - zoom from a source").
  static const Spring closeSpring = ZoomTuning.zoomOut;

  /// The spring the container's center and width travel on back into the
  /// source after a drag dismissed the page.
  ///
  /// Fitted to device drags (navigation-pages passport, "Spec - push zoom").
  static const Spring dismissSpring = Spring.response(
    0.45,
    dampingRatio: 0.81,
  );

  /// The spring the container's height shrinks on after a drag dismissed
  /// the page.
  ///
  /// Fitted to device drags (navigation-pages passport, "Spec - push zoom").
  static const Spring dismissHeightSpring = Spring.response(
    0.33,
    dampingRatio: 0.98,
  );

  /// The [ZoomPageMotion.reach] under which a page that goes back beneath the
  /// source's look ([ZoomPageMotion.isLookOnTop]) fades, slowly at first: what
  /// shows of it beside the look is gone by the time the source shows again.
  ///
  /// Measured on iOS, with a part of the page that shows what the source does
  /// and without one, to 0.03 of its opacity.
  static const double landingReach = 0.74;

  /// The side of the circle in the middle of the page that one goes back to
  /// where nothing shows its source as it sets off: it has faded before it is
  /// there.
  ///
  /// Measured on iOS.
  static const double goneSourceSide = 44;

  /// The spring the dimming rises on: UIKit's zoom-in spring.
  ///
  /// Measured (sheets passport, "Spec - zoom from a source").
  static const Spring openDimmingSpring = ZoomTuning.zoomIn;

  /// The spring the dimming falls on: UIKit's zoom-out spring.
  ///
  /// Measured (sheets passport, "Spec - zoom from a source").
  static const Spring closeDimmingSpring = ZoomTuning.zoomOut;

  /// The spring the dimming falls on, and the page underneath comes back
  /// on, after a drag dismissed the page.
  static const Spring dismissDimmingSpring = ZoomTuning.interactiveReach;

  /// How much narrower the page underneath grows as it recedes.
  ///
  /// Measured on the iOS 27.2 simulator: it shrinks to 0.9138 of a 402 point
  /// page (navigation pages passport, "Recheck").
  static const double recedeInset = 104 / 3;

  /// The smallest share of its size the page underneath recedes to.
  ///
  /// Not measured.
  static const double recedeFloor = 0.8;

  /// The scale, about its middle, of a page [width] wide underneath, which has
  /// receded by [recede] ([PageMotion.recede]).
  static double recedeScale(double width, double recede) {
    if (recede <= 0 || width <= 0) return 1;
    final full = math.max(recedeFloor, (width - recedeInset) / width);
    return 1 - (1 - full) * recede.clamp(0.0, 1.0);
  }

  /// The springs the page fades in and out on in place under Reduce Motion,
  /// with no container, dimming or receding page underneath: UIKit's zoom-in
  /// and zoom-out springs.
  ///
  /// Measured (sheets passport, "Spec - zoom from a source").
  static const Spring reducedOpenSpring = ZoomTuning.zoomIn;
  static const Spring reducedCloseSpring = ZoomTuning.zoomOut;

  /// How far, in radians, a drag may lean off straight down, or off level
  /// toward the trailing edge and down, and still move the page: 22.5 degrees,
  /// as on iOS.
  ///
  /// Drags up, up and toward the trailing edge, or toward the leading edge
  /// never do.
  static const double dragAngle = math.pi / 8;

  /// How much farther than [panSlop], in points, a drag outside the
  /// [dragAngle] cones may still turn into them before it gives up: UIKit's
  /// hysteresis padding, 15.
  static const double dragAnglePadding = 15;

  /// The finger travel, in points, past which a drag takes the page, and which
  /// comes out of each axis of its translation when it does: the pan slop of
  /// iOS, 10.
  ///
  /// The drag then counts along the axis it leaned on most, its other component
  /// starting from 0.
  static const double panSlop = InteractionSession.panHysteresis;

  /// The projected translation past which a pan from the leading edge dismisses
  /// the page: 200 points, measured from where the pan began.
  static const double edgeDismissThreshold = 200;

  /// The pinch scale under which a released pinch dismisses the page.
  static const double pinchDismissScale = 0.5;

  /// How far down, in points, the point between the pinching fingers may move
  /// before a released pinch dismisses the page whatever its scale (a pinch's
  /// threshold, at no speed).
  static const double pinchDismissDrop = 200;

  /// The scale a pinch shows at least before it resists: the minimum pinch
  /// scale of iOS 27.
  static const double pinchMinimumScale = 0.25;

  /// How far below [pinchMinimumScale] a pinch can ever show the page.
  static const double pinchStretchBelow = 0.1;

  /// How far above full size a pinch can ever show the page.
  static const double pinchStretchAbove = 0.75;

  /// Whether a finger that has travelled [delta] drags the page: null while
  /// the travel is within [slop], then true once it is in a cone, which
  /// [inCone] tells of the least travel along the cone's middle, and false
  /// once it has gone [dragAnglePadding] past [panSlop] outside.
  static bool? leans(
    Offset delta,
    bool Function(double least) inCone, {
    double slop = panSlop,
  }) {
    final distance = delta.distance;
    if (distance <= slop) return null;
    if (inCone(math.cos(dragAngle) * distance)) return true;
    return distance <= panSlop + dragAnglePadding ? null : false;
  }
}

/// The zoom of a pushed page out of its source and back, in the page's
/// coordinates.
///
/// The container is four quantities in points - its center, width and
/// height - each a spring of its own. [open] puts it on the source and
/// [start] sends it to the page; [leave] sends it back into the source,
/// carrying each one's velocity, so a reversal is continuous. While a
/// finger drags the page ([dragStart] or [edgePanStart], [dragUpdate]) or
/// two fingers pinch it ([pinchStart], [pinchUpdate]), the container heads
/// for the frame the fingers hold ([dragFrame], [pinchFrame]) on
/// [ZoomTuning.dragSpring] at every move; [dragEnd] either returns the
/// page or reports a dismissal, after which the shell pops the page and
/// [leave] starts from where the page is shown, at rest.
///
/// A finger that pulls the source opens the page by the same law run the
/// other way ([PulledOpen]): the container keeps under the finger from the
/// source on the drag's spring ([pullMoved]), a release opens it as far from
/// the source as a drag's closes it from the page ([pullOpens]), and it then
/// goes the rest of the way as a drag short of a dismissal returns, or back
/// into the source as after a drag.
///
/// It rests within [MotionRest.length] for the frame and
/// [MotionRest.opacity] for the crossfade and the dimming (NEAR).
///
/// Fidelity: a drag holds the frame iOS 27.2 draws, to 0.01 points on the
/// simulator and 0.3 points of where it rests on the device. NEAR:
/// - the springs move the drawn width and height, where iOS springs the
///   scale and the cut height apart: a slow simulator drag replays within
///   half a point;
/// - where the finger stops, the simulator lands the scale within a frame
///   and the position on the spring; here both settle on the spring, 0.5
///   points off for two frames;
/// - the tracking spring's retarget impulse is unknown and 0 here, with
///   which that drag replays within half a point;
/// - a pan from the edge begins 15 points in and counts from the touch
///   before, as the navigation's edge pan does; its own rule is unknown;
/// - a drag that began only after another gesture let the touch go counts
///   from where it began ([dragUpdate]'s `begin`); which gestures hold the
///   zoom's drag back on iOS is unknown, so the page's own drag never waits;
/// - on slow device drags the page trails the device by up to 5.3 points
///   (rms);
/// - a release turns the page back from the frame shown, at rest, which a
///   device flick strays from by about 41 points (rms).
///
/// See also:
///
///  * [ZoomPageTuning], the springs and thresholds it runs.
///  * [PageSlideMotion], the sliding transition.
final class ZoomPageMotion({
  Rect page = Rect.zero,

  /// Whether the page grows out of a context menu's preview, as iOS commits a
  /// tapped preview into the page it opens: the container's size and corners
  /// move on a spring of 0.5 s and damping 0.7, as UIKit solves it (mass 1,
  /// stiffness 387.2746, damping 27.551), that starts at 15 times its
  /// distance a second, its center and the page's fade on a critically damped
  /// 0.35 s spring; the preview fades out over the first 0.14 s, and the screen
  /// behind gives way to the page's background from 0.105 s to 0.245 s.
  ///
  /// Both the preview and the page fill the container, centered. Once the page
  /// is in, a finger takes it and it leaves as a zooming page does; one that
  /// leaves before that goes back as it came.
  ///
  /// Measured (context-menu passport, "Preview commit animation").
  final bool commits = false,
  super.clock,
}) extends PageMotion with Sourced, PulledOpen {
  /// Creates a motion for a page filling [page], in global coordinates.
  this : _origin = page.topLeft, _size = page.size;

  static final _commitSize = Spring.settling(duration: 0.5, dampingRatio: 0.7);
  static final _commitMove = Spring.settling(duration: 0.35, dampingRatio: 1);
  static const double _commitKick = 15;
  static const _commitLook = TimingCurve(duration: 0.14, curve: Curves.linear);
  static const _commitBackdrop = TimingCurve(
    duration: 0.14,
    curve: Curves.linear,
  );
  static const double _commitBackdropDelay = 0.105;

  // Whether the page is in its commit: from the start until it is in, or gone.
  bool get _committing => commits && !_arrived;
  bool _arrived = false;

  // The page moves again: a commit or a pull that came to rest is over.
  void _endArrival() {
    if (_pull != null || presence != PresenceStatus.shown) return;
    _arrived = true;
    _lookOver = false;
  }

  /// The radius of the display's corners, which the container's corners
  /// turn into.
  double displayRadius = SheetTuning.fallbackDisplayRadius;

  // What the window cuts the corners of a page at rest to, or null where that
  // is the display's.
  double? _windowRadius;

  // The radius of the page's own corners where the container has it now.
  double get _pageRadius => WindowCorner.radius(
    WindowCorner.apart(rect, _page),
    window: _windowRadius ?? displayRadius,
    display: displayRadius,
  );

  double _pageRadiusVelocity(double t) => WindowCorner.radiusVelocity(
    WindowCorner.apart(rect, _page),
    window: _windowRadius ?? displayRadius,
    display: displayRadius,
    apartVelocity: WindowCorner.apartVelocity(
      rect,
      _page,
      RectVelocity(
        center: Offset(_cx.velocityAt(t), _cy.velocityAt(t)),
        size: Size(_w.velocityAt(t), _h.velocityAt(t)),
      ),
    ),
  );

  late final _cx = own(
    MotionValue<double>(
      0,
      spring: ZoomPageTuning.openSpring,
      converter: MotionConverter.length,
    ),
  );
  late final _cy = own(
    MotionValue<double>(
      0,
      spring: ZoomPageTuning.openSpring,
      converter: MotionConverter.length,
    ),
  );
  late final _w = own(
    MotionValue<double>(
      0,
      spring: ZoomPageTuning.openSpring,
      converter: MotionConverter.length,
    ),
  );
  late final _h = own(
    MotionValue<double>(
      0,
      spring: ZoomPageTuning.openHeightSpring,
      converter: MotionConverter.length,
    ),
  );
  late final _fade = own(
    MotionValue<double>(
      1,
      spring: ZoomPageTuning.openDimmingSpring,
      converter: MotionConverter.opacity,
    ),
  );
  late final _dim = own(
    MotionValue<double>(
      1,
      spring: ZoomPageTuning.openDimmingSpring,
      converter: MotionConverter.opacity,
    ),
  );
  late final _reach = own(
    MotionValue<double>(
      1,
      spring: ZoomPageTuning.openDimmingSpring,
      converter: MotionConverter.opacity,
    ),
  );
  // The corners on the screen of a page that goes back by itself.
  late final _corners = own(
    MotionValue<double>(0, converter: MotionConverter.length),
  );
  bool _cornersBack = false;
  late final _cornersTurn = ZoomCornersTurn(own);
  late final _look = own(
    MotionValue<double>(1, converter: MotionConverter.opacity),
  );
  late final _lookSize = ZoomLookSize(own);
  ValueGetter<Object?>? _lookOf;
  // Asked for the thing on the page that the source shows too.
  ValueGetter<ZoomTarget?>? _target;
  // Where that was last, null until the page has had one, and what the look
  // has yet to go to it from where the one before it was.
  ZoomTarget? _lineUp;
  MotionValue<Rect>? _toLineUp;
  // How far the look has come to lie over it rather than from side to side at
  // the page's top.
  late final _lined = own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );
  // How much of the way out the fingers that drag the page have it: what a
  // drag shrinks the page by, in parts of what it does over its reach.
  late final _drawnOut = own(
    MotionValue<double>(
      0,
      spring: ZoomTuning.dragSpring,
      converter: MotionConverter.opacity,
    ),
  );
  // How much is left to see of a page that goes back while nothing shows its
  // source any more, or whose look has yet to come, or null while neither was.
  MotionValue<double>? _remains;
  bool _hasSource = true;
  final Offset _origin;
  Size _size;
  bool _shown = false;

  bool _started = false;
  bool _leavesAfterPush = false;
  // The zoom that may still go back into the same source as this one opens,
  // whether it did, and whether another came out of the source as this one went
  // back, which draws nothing since.
  ZoomPageMotion? _landing;
  bool _replaces = false;
  bool _given = false;
  // Whether nothing draws its page any more, which goes before the motion rests
  // where the app stills it: it stands where it was left then.
  bool _gone = false;
  // Whether the page fades in its place, as under Reduce Motion without a
  // finger, in place of zooming.
  bool _inPlace = false;
  // Whether the source stays shown: the page came in its place, and may not
  // cover it as a finger takes it on the way in, though it zooms from there.
  bool _leavesSource = false;
  // Whether the push runs under Reduce Motion: read as it commits, where the
  // source's lease reads [hidesSource].
  bool _reduced = false;
  // Whether what lies below stands still while the page zooms over it, as under
  // Reduce Motion, and only dims.
  bool _belowStill = false;
  Rect _source = Rect.zero;
  double _sourceRadius = 0;
  Size _sourceLaidOut = Size.zero;
  double _sourceOpacity = 1;
  // How the page below drew the source then.
  double _sourceScale = 1;
  // Where the fingers touched the page, null while none drags it.
  Offset? _dragFrom;
  Offset _finger = Offset.zero;
  // Whether the drag has begun: past the slop or the edge's hysteresis, or
  // at a pinch's first move.
  bool _began = false;
  // Where the drag began, the point the page shrinks about.
  Offset _anchor = Offset.zero;
  // The translation the drag had when it began.
  Offset _held = Offset.zero;
  // Whether a move has sent the page toward the fingers since the drag
  // began: the later ones track.
  bool _followed = false;
  // The direction of the drag toward the dismissal.
  AxisDirection _direction = AxisDirection.down;
  // Where a pan from the leading edge measures its translation from.
  Offset? _edgeFrom;
  // The scale of a pinch, null while a finger drags.
  double? _pinch;
  // The way a finger pulls the page open, null while none does, and how far
  // it has gone.
  AxisDirection? _pull;
  double _pulledBy = 0;
  // Whether the look is drawn over the content, with an opacity of its own.
  bool _lookOver = false;
  // The reach under which the content fades beneath the look, null while it
  // does not go back there.
  double? _landsFrom;
  // Whether the content stays whole over the look until that fills the
  // container.
  bool _coversLook = false;
  // Whether the page goes back with no look over it, as nothing showed its
  // source when it set off.
  bool _goesBare = false;
  // Whether the page that goes back covered all that lies beneath it in the
  // container as it set off.
  bool _covered = false;
  // Where the source stood as the pull began: it recedes with the page below
  // while the page comes, and the finger measures from where it was.
  Rect? _pullSource;
  // Whether a finger opened the page.
  bool _pulled = false;
  // The velocity UIKit's pan releases at, from each move that changes the
  // finger's place.
  PanVelocityTracker _pan = PanVelocityTracker();

  Rect get _page => Offset.zero & _size;

  /// Whether a finger drags the page.
  bool get isDragging => followed(_dragFrom != null);

  /// The source frame the motion zooms out of and back into.
  Rect get source => followed(_source);

  /// The size the source's look is laid out at: the source's own, however large
  /// it shows ([SourceGeometry.laidOutSize]). One the source takes while the
  /// look is drawn it has as the page is back in it ([ZoomLookSize]).
  Size get lookSize => _lookSize.valueAt(now);

  @override
  bool get isShown => followed(_shown);

  /// Whether a finger may take the page now: from the first frame of its zoom
  /// in on, where it is, and again on its way back from a drag that did not
  /// dismiss it.
  bool get takesDrag => followed(_shown && _started);

  @override
  bool get holds => _inHand || _waits;

  bool get _inHand => _dragFrom != null || _pull != null;

  // A frame to come starts it, or lets it go.
  bool get _waits => (_shown && !_started) || _leavesAfterPush;

  @override
  bool get restsHeld => _inHand && !_waits;

  @override
  bool get awaitsStart => followed(!_started && (_shown || _leavesAfterPush));

  @override
  PresenceStatus get presence => presenceOf(shown: _shown, settled: isSettled);

  /// The zoom's [reach], and while a finger drags the page what that leaves of
  /// it, by which the shared bar goes.
  ///
  /// Measured on iOS: the bar goes by the finger, while the dimming and the
  /// page below stay as they are until it lifts. NEAR: a pinch counts as the
  /// drag that shows the page as small, and as a page is opened again while it
  /// goes back, the bar goes on as the page below does.
  @override
  double get progress => followed(
    _inPlace
        ? fade
        : math.min(
            _replaces ? dimming : reach,
            1 - _drawnOut.valueAt(now).clamp(0.0, 1.0),
          ),
  );

  @override
  bool get hidesSource =>
      followed(_started || _pulled ? !_leavesSource : !traits.reduceMotion);

  /// The source is at [geometry] at [t]: a page zooming back into it goes along
  /// with it, whatever moves it, and heads to a size it takes ([SourceRide]).
  /// One that nothing shows any more, as a row taken out of its list, is null:
  /// the page goes to where it last was, whole, and is gone once it is there.
  /// One whose source is gone as it sets off goes to the middle of the screen
  /// instead and fades out on its way
  /// ([ZoomPageTuning.goneSourceSide]).
  ///
  /// Measured on iOS.
  @override
  void sourceMoved(double t, SourceGeometry? geometry) {
    advance(t);
    if (_given) return;
    final look = _lookOf?.call();
    final another = _ride.isAnother(look);
    final along = _ride.goesAlong(t, shows: geometry != null, look: look);
    if (_hasSource != (geometry != null)) {
      _hasSource = geometry != null;
      if (_started && !_shown && !_leavesAfterPush && !_inPlace) {
        _hasSource ? _lookBack(t) : _leaveWithSource(t);
      }
    }
    if (geometry == null) return;
    final source = geometry.rect.shift(-_origin);
    final radius = geometry.borderRadius.topLeft.x;
    final laidOut = geometry.laidOutSize;
    final resized = laidOut != _sourceLaidOut;
    if (source != _source ||
        radius != _sourceRadius ||
        resized ||
        geometry.opacity != _sourceOpacity) {
      if ((another || resized) && _started && !_cornersBack && !_inPlace) {
        _cornersTurn.turn(
          t,
          from: _sourceRadius,
          to: radius,
          was: _committing ? source.width : _source.width,
          now: source.width,
          animation: _w.spring,
        );
      }
      _source = source;
      _sourceRadius = radius;
      _sourceLaidOut = laidOut;
      _sourceOpacity = geometry.opacity;
      changed();
    }
    _sourceScale = ZoomPageTuning.recedeScale(_size.width, recede);
    _layLook(t);
    if (_dragFrom != null || _inPlace) return;
    if (_pull != null && _started) {
      _followPull(t);
    } else if (_started && !_shown && !_leavesAfterPush) {
      if (along) {
        _cx.shift(_cx.target, _source.center.dx);
        _cy.shift(_cy.target, _source.center.dy);
        if (!resized) {
          _w.shift(_w.target, _source.width);
          _h.shift(_h.target, _source.height);
          if (_cornersBack) _corners.shift(_corners.target, _sourceRadius);
        }
      }
      _retarget(t, _source);
      if (_cornersBack && _corners.target != _sourceRadius) {
        _corners.retarget(t, _sourceRadius);
      }
    }
  }

  void _layLook(double t) => _lookSize.follow(
    t,
    _sourceLaidOut,
    look: _lookOf?.call(),
    drawn: _started && (lookOpacity > 0 || _shown && reach < 1),
    back: _shown || _leavesAfterPush ? null : _w.spring,
  );

  MotionValue<double> get _left => _remains ??= own(
    MotionValue<double>(1, converter: MotionConverter.opacity),
  );

  // The source is gone. It goes whole as its row is taken away, and the page
  // stays whole too, on its way to where it stood; one that faded with the page
  // it stood on fades on.
  void _leaveWithSource(double t) {
    if (1 - _sourceOpacity > MotionRest.opacity) {
      _left.retarget(t, 0, spring: ZoomPageTuning.closeSpring);
    }
    // Of a page below that has yet to come back to its size.
    final scale = _sourceScale;
    final drawn = _sourceLaidOut.width * scale;
    if ((_source.width - drawn).abs() > MotionRest.length) return;
    final middle = _page.center;
    _source = Rect.fromCenter(
      center: middle + (_source.center - middle) / scale,
      width: _source.width / scale,
      height: _source.height / scale,
    );
    _retarget(t, _source);
    changed();
  }

  // The source is there again: what is left of the page stays, and the look
  // comes over one that went back without it.
  void _lookBack(double t) {
    _remains?.retarget(t, 1, spring: ZoomPageTuning.closeSpring);
    if (!_goesBare) return;
    _goesBare = false;
    _landsFrom = math.min(ZoomPageTuning.landingReach, reach);
    _fadeBack(t);
  }

  // Nothing shows the source as the page sets off: it goes to the middle of
  // what it filled.
  void _goWithoutSource(double t) {
    _source = Rect.fromCenter(
      center: _page.center,
      width: ZoomPageTuning.goneSourceSide,
      height: ZoomPageTuning.goneSourceSide,
    );
    _sourceRadius = ZoomPageTuning.goneSourceSide / 2;
    _sourceOpacity = 1;
    _retarget(t, _source);
    if (_cornersBack) _corners.retarget(t, _sourceRadius);
  }

  final _ride = SourceRide();

  /// The page takes [size] from time [t]: a page at rest takes it at once,
  /// as a laid-out page does, and one on its way heads to it.
  void resize(double t, Size size) {
    if (size == _size) return;
    advance(t);
    _size = size;
    if (_dragFrom != null) return;
    if (_pull != null) {
      _pullSource = null;
      _followPull(t);
      return;
    }
    if (_inPlace || (_started && presence == PresenceStatus.shown)) {
      _set(t, _page);
    } else if ((_shown || _leavesAfterPush) && _started) {
      _retarget(t, _page);
    } else if (_goesBare) {
      _goWithoutSource(t);
    }
  }

  /// Puts the container on the source at time [t], to zoom out of it once
  /// [start] runs.
  @override
  void open(double t) {
    advance(t);
    _reduced = _belowStill = traits.reduceMotion;
    _shown = true;
    _arrived = false;
    _started = _pull != null;
    changed();
    _lookOver = commits || _pull != null;
    _landsFrom = null;
    _coversLook = _goesBare = _covered = false;
    _look.snap(t, 1);
    _drawnOut.snap(t, 0);
    _remains?.snap(t, 1);
    if (_lineUp != null) _lined.snap(t, 0);
    if (_started) _set(t, _source);
    _fade.snap(t, 0);
    _dim.snap(t, 0);
    _reach.snap(t, 0);
    _cornersBack = false;
    _cornersTurn.end(t);
    final landing = _landing;
    _landing = null;
    _replaces = landing != null && _takes(landing);
    if (_replaces) _replace(t, landing!);
  }

  bool _takes(ZoomPageMotion from) =>
      !_reduced &&
      !(from._shown || from._inPlace || from._given || from.awaitsStart) &&
      from._dragFrom == null &&
      !from._gone &&
      !from.isSettled &&
      identical(from.clock, clock);

  // [last] is gone in the frame this one comes out of the source, as on iOS,
  // and what lies below goes on from where that one has it.
  void _replace(double t, ZoomPageMotion last) {
    last.advance(t);
    _belowStill = last._belowStill;
    _dim
      ..snap(t, last._dim.valueAt(t))
      ..setVelocity(t, last._dim.velocityAt(t))
      ..retarget(t, 0, spring: last._dim.spring);
    last._give(t);
  }

  List<MotionValue<double>> get _zoomed => [
    _cx,
    _cy,
    _w,
    _h,
    _fade,
    _dim,
    _reach,
  ];

  void _give(double t) {
    _given = true;
    _set(t, _source);
    for (final part in [_look, _fade, _dim, _reach, _lined, _drawnOut]) {
      part.snap(t, 0);
    }
    _toLineUp?.snap(t, Rect.zero);
    _remains?.snap(t, 1);
    _corners.snap(t, _sourceRadius);
    _cornersTurn.end(t);
    _layLook(t);
    changed();
  }

  @override
  bool pullStarted(double t, AxisDirection direction) {
    if (commits) return false;
    advance(t);
    _pull = direction;
    _pulledBy = 0;
    _pullSource = null;
    _pulled = _lookOver = true;
    _followed = false;
    changed();
    return true;
  }

  @override
  bool get isPulled => followed(_pull != null);

  /// The finger that pulls the page open has gone [travel] at [t]: the
  /// container heads for the frame it holds on [ZoomTuning.dragSpring], as
  /// under a drag, and what it shows and the dimming come with it.
  @override
  void pullMoved(double t, double travel) {
    advance(t);
    if (_pull == null) return;
    _pulledBy = travel;
    _followPull(t);
  }

  ZoomPull get _pullLaw => ZoomPull(
    source: _pullSource ??= _source,
    target: _page,
    direction: _pull!,
  );

  void _followPull(double t) {
    if (_lineUp == null) _line(t);
    final law = _pullLaw;
    for (final (value, target) in [
      (_fade, ZoomPull.contentAt(_pulledBy)),
      (_look, ZoomPull.lookAt(_pulledBy)),
      (_dim, law.shareAt(_pulledBy)),
      (_reach, law.shareAt(_pulledBy)),
    ]) {
      value.retarget(
        t,
        target,
        spring: ZoomTuning.dragSpring,
        tracking: _followed,
      );
    }
    _follow(t, law.frameAt(_pulledBy));
  }

  @override
  bool pullOpens(double velocity) =>
      followed(_pull != null && _pullLaw.opens(_pulledBy, velocity));

  @override
  void pullEnded(double t) {
    advance(t);
    if (_pull == null) return;
    _pull = null;
    _zoomTo(t, _page, ZoomTuning.returnSpring);
    _fade.retarget(t, 1, spring: ZoomTuning.returnSpring);
    _look.retarget(t, 0, spring: ZoomTuning.returnSpring);
    _dim.retarget(t, 1, spring: ZoomTuning.returnSpring);
    _reach.retarget(t, 1, spring: ZoomTuning.returnSpring);
    changed();
  }

  /// Zooms out of the source into the page from time [t].
  @override
  void start(double t) {
    advance(t);
    if (!awaitsStart) return;
    _set(t, _source);
    _started = true;
    _open(t);
    _queueLeave();
  }

  void _open(double t) {
    _line(t);
    if (commits) return _commit(t);
    if (_reduced) {
      _inPlace = _leavesSource = true;
      _set(t, _page);
      _reach.snap(t, 1);
      _fade.retarget(t, 1, spring: ZoomPageTuning.reducedOpenSpring);
      return;
    }
    _zoomTo(
      t,
      _page,
      ZoomPageTuning.openSpring,
      height: ZoomPageTuning.openHeightSpring,
    );
    _dim.retarget(
      _replaces ? now : t,
      1,
      spring: ZoomPageTuning.openDimmingSpring,
    );
    _reach.retarget(t, 1, spring: ZoomPageTuning.openSpring);
    _fade.crossfade(t, show: true, spring: _reach.spring);
    if (_lookOver) _look.crossfade(t, show: false, spring: _reach.spring);
  }

  void _commit(double t) {
    final page = _page;
    _cx.retarget(t, page.center.dx, spring: _commitMove);
    _cy.retarget(t, page.center.dy, spring: _commitMove);
    for (final (value, to) in [
      (_w, page.width),
      (_h, page.height),
      (_reach, 1.0),
    ]) {
      value.setVelocity(t, _commitKick * (to - value.valueAt(t)));
      value.retarget(t, to, spring: _commitSize);
    }
    _fade.retarget(t, 1, spring: _commitMove);
    _look.animate(t, 0, animation: _commitLook);
    _dim.animate(
      t,
      1,
      animation: _commitBackdrop,
      delay: _commitBackdropDelay,
    );
  }

  @override
  void showInPlace(double t) {
    advance(t);
    _started = true;
    _landsFrom = null;
    _coversLook = false;
    _set(t, _page);
    _look.snap(t, 0);
    _fade.snap(t, 1);
    _dim.snap(t, 1);
    _reach.snap(t, 1);
    _leaveIfQueued(t);
  }

  // A leave that waited for the push begins at [t].
  void _leaveIfQueued(double t) {
    if (!_leavesAfterPush) return;
    _leavesAfterPush = false;
    leaveAfterPush(t);
  }

  // The leave a pop before the push's first frame asked for, at the end of
  // the push, once that end is known: a delayed part's is not until it
  // starts.
  void _queueLeave() {
    if (!_leavesAfterPush ||
        !_started ||
        isScheduled(#leaveAfterPush) ||
        isScheduled(#delayedPart)) {
      return;
    }
    var end = double.negativeInfinity;
    for (final part in [..._zoomed, _look]) {
      // Read, a part takes the delayed change that came due.
      part.valueAt(now);
      final rest = part.restTime();
      if (rest == null) {
        // At that time, whether or not a frame is drawn there.
        if (part.dueAfter(now) case final due? when due > now) {
          at(due, (_) => _queueLeave(), slot: #delayedPart);
        }
        return;
      }
      end = math.max(end, rest);
    }
    at(end, _leaveIfQueued, slot: #leaveAfterPush);
  }

  @override
  void didAdvance(double t) {
    _ride.advanced(t);
    _queueLeave();
  }

  /// Zooms back into the source from time [t].
  ///
  /// After a drag the container starts from where the page is shown, at rest,
  /// without the finger's speed, and rides [ZoomPageTuning.dismissSpring] and
  /// [ZoomPageTuning.dismissHeightSpring]; otherwise
  /// [ZoomPageTuning.closeSpring].
  ///
  /// A page at rest fades out in its place instead while Reduce Motion is on,
  /// whatever it came by, over a page that stands as it does at rest. One on
  /// its way goes back as it came.
  ///
  /// Measured on a device: the start at rest after a drag (navigation-pages
  /// passport, "Spec - push zoom").
  @override
  bool leave(double t) {
    advance(t);
    if (awaitsStart || _leavesAfterPush) {
      _shown = false;
      _leavesAfterPush = true;
      changed();
      return true;
    }
    _endArrival();
    _line(t);
    final covers = 1 - _fade.valueAt(t) < MotionRest.opacity;
    final held = _dragFrom != null || _pull != null;
    if (held) {
      _set(t, rect);
      _drawnOut.snap(t, _drawnOut.valueAt(t));
      _dragFrom = null;
      _pull = null;
    }
    if (!held) _leaveRest(t, inPlace: traits.reduceMotion);
    _shown = false;
    _started = true;
    if (_inPlace && !held) {
      if (covers) _fade.snap(t, 1);
      for (final part in [_fade, _dim]) {
        part.retarget(t, 0, spring: ZoomPageTuning.reducedCloseSpring);
      }
      return true;
    }
    // A page in its place shows nothing of its source's look: taken on its way
    // in, it has the look come from there.
    final unlooked = _inPlace && !covers;
    if (unlooked) _left.snap(t, 0);
    _inPlace = false;
    _ride.setOff(t);
    if (covers && (!_lookOver || _look.valueAt(t) < MotionRest.opacity)) {
      // The size the source took meanwhile is the look's own from the first
      // frame, unless that shows beside the page already.
      _lookSize.follow(
        t,
        _sourceLaidOut,
        look: _lookOf?.call(),
        drawn: !_pageFills,
      );
      _coversLook = _hasSource && _outgrowsPage(t);
      _lookOver = !_coversLook;
      _look.snap(t, _lookOver ? 0 : 1);
    }
    _goesBare =
        !_hasSource && _lookOver && _look.valueAt(t) < MotionRest.opacity;
    final below = held
        ? ZoomPageTuning.dismissDimmingSpring
        : ZoomPageTuning.closeDimmingSpring;
    final bare = _goesBare || unlooked && !_hasSource;
    if (bare || _remains != null) {
      _left.retarget(t, bare ? 0 : 1, spring: below);
    }
    _covered = covers && !_goesBare;
    if (_goesBare) {
      _landsFrom = null;
      _line(t);
    } else if (_lookOver || _coversLook) {
      _landsFrom = math.min(ZoomPageTuning.landingReach, reach);
    }
    if (!held) {
      _corners
        ..snap(t, radius)
        ..setVelocity(t, _radiusVelocity(t))
        ..retarget(t, _sourceRadius, spring: ZoomPageTuning.closeSpring);
      _cornersBack = true;
      _zoomTo(t, _source, ZoomPageTuning.closeSpring);
    } else {
      _zoomTo(
        t,
        _source,
        ZoomPageTuning.dismissSpring,
        height: ZoomPageTuning.dismissHeightSpring,
      );
    }
    if (bare) _goWithoutSource(t);
    for (final part in [_dim, _reach]) {
      part.retarget(t, 0, spring: below);
    }
    _fadeBack(t);
    _layLook(t);
    return true;
  }

  // Lines the look up with the thing on the page that the source shows too: it
  // goes along with that wherever it moves, and flies to one that comes in its
  // place, unless none can tell, as the page sets off either way. A page that
  // goes back with no look goes as one without such a thing.
  void _line(double t) {
    if (_committing) return;
    final to = _goesBare ? null : _target?.call();
    final last = _lineUp;
    if (to == null && last == null) return;
    final way = _reach.valueAt(t);
    final unseen = way <= 0 || 1 - way < MotionRest.opacity;
    if (to != null && to != last) {
      if (last != null && !identical(to.of, last.of)) {
        final left = unseen || _lined.valueAt(t) == 0
            ? Rect.zero
            : _sides(_lineUpAt(t), to.rect, (from, to) => from - to);
        (_toLineUp ??= own(
            MotionValue<Rect>(Rect.zero, converter: MotionConverter.rect),
          ))
          ..snap(t, left)
          ..retarget(t, Rect.zero, spring: ZoomPageTuning.closeSpring);
      }
      _lineUp = to;
      changed();
    }
    final lined = to == null ? 0.0 : 1.0;
    if (unseen) {
      _lined.snap(t, lined);
    } else if (_lined.target != lined) {
      _lined.retarget(t, lined, spring: ZoomPageTuning.closeSpring);
    }
  }

  Rect _lineUpAt(double t) => switch (_toLineUp?.valueAt(t)) {
    null => _lineUp!.rect,
    final left => _sides(_lineUp!.rect, left, (at, left) => at + left),
  };

  static Rect _sides(Rect a, Rect b, double Function(double, double) of) =>
      Rect.fromLTRB(
        of(a.left, b.left),
        of(a.top, b.top),
        of(a.right, b.right),
        of(a.bottom, b.bottom),
      );

  // Whether the look lies over more than the page does, as on a photo that
  // fills the page from edge to edge or is scrolled half way out of it: it goes
  // on past the page's edges then, where only the look shows the photo.
  //
  // NEAR: beside a photo that is narrower than the page and goes past its top,
  // nothing shows there. iOS is not captured.
  bool _outgrowsPage(double t) {
    if (_lineUp == null || _lookSize.valueAt(t).isEmpty) return false;
    final page = (Offset.zero & _size).inflate(MotionRest.length);
    return page.expandToInclude(_partAt(t)) != page;
  }

  bool _lookFills(double t) {
    final part = _partAt(t);
    final shown = ZoomFrame.shownAround(
      part,
      page: _size,
      frame: rect.size,
      reach: _reach.valueAt(t).clamp(0.0, 1.0),
      look: 1,
    );
    return part.expandToInclude(shown.deflate(MotionRest.length)) == part;
  }

  // Whether the page alone fills the container: one that its look outgrows does
  // not until it is all but in.
  bool get _pageFills {
    final frame = rect;
    final placed = _pageIn(frame);
    if (placed == null) return true;
    final page = placed.shift & _size * placed.scale;
    final shown = (Offset.zero & frame.size).deflate(precisionErrorTolerance);
    return page.expandToInclude(shown) == page;
  }

  Rect _partAt(double t, {Size? look}) => ZoomFrame.partUnder(
    look ?? _lookSize.valueAt(t),
    page: _size,
    target: _lineUpAt(t),
    lined: _lined.valueAt(t).clamp(0.0, 1.0),
  );

  // The one of the look and the content that is over the other says how much of
  // which shows; the one under it stays whole. A look that is larger than the
  // page is under it, and the page goes once the look alone fills the
  // container. A source that nothing shows as the page sets off has none: what
  // it was last shown as may be another thing, as where a photo viewer turned
  // to a photo whose card its grid has not built.
  void _fadeBack(double t) {
    if (_goesBare) return;
    if (_coversLook) {
      if (!_lookFills(t)) return;
      _coversLook = false;
    }
    (_lookOver ? _look : _fade).crossfade(
      t,
      show: _lookOver,
      spring: _reach.spring,
    );
  }

  // How much of the content shows: of one that goes back beneath the look, less
  // as it lands, and as it goes without one.
  double _shownOfPage(double t) {
    final fade = _fade.valueAt(t).clamp(0.0, 1.0);
    if (_goesBare) return fade * _left.valueAt(t);
    final from = _landsFrom;
    if (from == null) return fade;
    // One let go where it set out has no way to land on.
    final way = from > 0 ? (_reach.valueAt(t) / from).clamp(0.0, 1.0) : 0.0;
    return fade * way * (2 - way) * (_remains?.valueAt(t) ?? 1);
  }

  // Reduce Motion as it is now says how a page at rest goes, whatever it came
  // by, and how what lies below stands meanwhile: dimmed under one that zooms,
  // and receded unless the setting is on. A finger zooms it in either case. One
  // on its way goes back as it came.
  //
  // Measured on iOS. NEAR: a setting that changes while the page is on its way
  // is not captured.
  void _leaveRest(double t, {required bool inPlace}) {
    if (presence != PresenceStatus.shown) return;
    _dim.snap(t, inPlace ? 0 : 1);
    _belowStill = traits.reduceMotion;
    _inPlace = _leavesSource = inPlace;
  }

  void _retarget(double t, Rect to) {
    if (_cx.target != to.center.dx) _cx.retarget(t, to.center.dx);
    if (_cy.target != to.center.dy) _cy.retarget(t, to.center.dy);
    if (_w.target != to.width) _w.retarget(t, to.width);
    if (_h.target != to.height) _h.retarget(t, to.height);
  }

  /// A finger touched the page at [position] at time [t]; it takes the page
  /// once [dragUpdate] carries it past [ZoomPageTuning.panSlop].
  void dragStart(double t, Offset position) {
    advance(t);
    _endArrival();
    _line(t);
    _leaveRest(t, inPlace: false);
    _dragFrom = position;
    _finger = position;
    _began = false;
    _followed = false;
    _held = Offset.zero;
    _anchor = position;
    _direction = AxisDirection.down;
    _pan = PanVelocityTracker()..addPosition(t, position);
    _edgeFrom = null;
    _pinch = null;
    changed();
  }

  /// A finger that touched the page's leading edge at [position] at time
  /// [t] drags it toward the trailing side of [textDirection] once
  /// [dragUpdate] carries it [NavigationPopMotion.edgeHysteresis] inward,
  /// counting the translation from [from], the touch before the one that
  /// begins the pan, as the navigation's edge pan does; [dragEnd] weighs it
  /// against [ZoomPageTuning.edgeDismissThreshold].
  void edgePanStart(
    double t,
    Offset position, {
    required Offset from,
    required TextDirection textDirection,
  }) {
    dragStart(t, position);
    _edgeFrom = from;
    _direction = textDirection == TextDirection.rtl
        ? AxisDirection.left
        : AxisDirection.right;
  }

  /// Two fingers began to pinch the page in about [focal], the point
  /// between them, at time [t].
  void pinchStart(double t, Offset focal) {
    dragStart(t, focal);
    _pinch = 1;
  }

  /// The pinching fingers stand [scale] times as far apart as when they began,
  /// about [focal], at time [t].
  ///
  /// The first move begins the pinch and leaves the page where it is; each
  /// later one sends the page toward [pinchFrame] on
  /// [ZoomTuning.dragSpring].
  void pinchUpdate(double t, double scale, Offset focal) {
    advance(t);
    final from = _dragFrom;
    if (from == null || _pinch == null) return;
    _pinch = scale;
    _finger = focal;
    if (!_began) {
      _began = true;
      return;
    }
    _drawOut(t, pinchFrame(_page, from, scale, focal - from));
  }

  /// The dragging finger is at [position] at time [t].
  ///
  /// The move that carries a finger past [ZoomPageTuning.panSlop] (or a
  /// pan from the edge past [NavigationPopMotion.edgeHysteresis]) begins
  /// the drag and leaves the page where it is; each later one sends the
  /// page toward [dragFrame] on [ZoomTuning.dragSpring]. With [begin], a
  /// drag that has not begun yet begins here whatever its travel and counts
  /// its translation from [position], as UIKit's pan does when its start
  /// waited on another gesture.
  void dragUpdate(double t, Offset position, {bool begin = false}) {
    advance(t);
    final from = _dragFrom;
    if (from == null || _pinch != null) return;
    if (position != _finger) _pan.addPosition(t, position);
    _finger = position;
    if (!_began) {
      _begin(position - from, begin: begin);
      return;
    }
    _drawOut(t, dragFrame(_page, _anchor, _translation, direction: _direction));
  }

  void _begin(Offset travel, {required bool begin}) {
    final edge = _edgeFrom;
    if (edge != null) {
      if (!begin && _along(travel) <= NavigationPopMotion.edgeHysteresis) {
        return;
      }
      _held = _finger - edge;
    } else {
      if (!begin && travel.distance <= ZoomPageTuning.panSlop) return;
      final vertical = travel.dy.abs() >= travel.dx.abs();
      _direction = vertical
          ? AxisDirection.down
          : travel.dx < 0
          ? AxisDirection.left
          : AxisDirection.right;
      double slopped(double c) => c > 0
          ? math.max(0, c - ZoomPageTuning.panSlop)
          : math.min(0, c + ZoomPageTuning.panSlop);
      _held = begin
          ? Offset.zero
          : vertical
          ? Offset(0, slopped(travel.dy))
          : Offset(slopped(travel.dx), 0);
    }
    _began = true;
    _anchor = _finger;
  }

  Offset get _translation => _finger - _anchor + _held;

  double _along(Offset v) => switch (_direction) {
    AxisDirection.left => -v.dx,
    AxisDirection.right => v.dx,
    _ => v.dy,
  };

  // The fingers that drag the page have it at [to].
  void _drawOut(double t, Rect to) {
    final tracking = _followed;
    _follow(t, to);
    final shrunk = _size.width > 0 ? 1 - to.width / _size.width : 0.0;
    _drawnOut.retarget(
      t,
      math.max(0, shrunk / (1 - ZoomTuning.dragMinimumScale)),
      spring: ZoomTuning.dragSpring,
      tracking: tracking,
    );
  }

  void _follow(double t, Rect to) {
    final tracking = _followed;
    _followed = true;
    for (final (value, target) in [
      (_cx, to.center.dx),
      (_cy, to.center.dy),
      (_w, to.width),
      (_h, to.height),
    ]) {
      value.retarget(
        t,
        target,
        spring: ZoomTuning.dragSpring,
        tracking: tracking,
      );
    }
  }

  /// The fingers left the page at time [t]; returns whether the page zooms back
  /// into its source (the shell then pops the page and [leave] runs) or returns
  /// to full screen.
  ///
  /// A drag dismisses as [ZoomTuning.dismissThreshold] says, a pan from the
  /// edge as [ZoomPageTuning.edgeDismissThreshold], and a pinch as
  /// [ZoomPageTuning.pinchDismissScale] and [ZoomPageTuning.pinchDismissDrop]
  /// say.
  ///
  /// [velocity] is the finger's as it lifts, as its region reports it
  /// (`PointerUpInput.velocity`), the moves before the drag began included;
  /// null reads it from the moves [dragUpdate] heard, as a replay does.
  bool dragEnd(double t, {Offset? velocity}) {
    advance(t);
    final from = _dragFrom;
    if (from == null) return false;
    final speed = _along(velocity ?? _pan.velocity);
    final dismisses = switch (_pinch) {
      final scale? =>
        scale < ZoomPageTuning.pinchDismissScale ||
            (_finger - from).dy > ZoomPageTuning.pinchDismissDrop,
      null =>
        _began &&
            Projection.fast.exitFor(
                  _along(_translation),
                  speed,
                  _edgeFrom == null ? _dismissals : _edgeDismissals,
                ) !=
                null,
    };
    if (dismisses) return true;
    stay(t);
    return false;
  }

  static const _dismissals = [
    ProjectionExit(threshold: ZoomTuning.dismissThreshold),
  ];
  static const _edgeDismissals = [
    ProjectionExit(threshold: ZoomPageTuning.edgeDismissThreshold),
  ];

  /// Returns the page to full screen from time [t]: the finger let go
  /// short of a dismissal, or the dismissal it asked for was refused.
  void stay(double t) {
    advance(t);
    _dragFrom = null;
    _pinch = null;
    _edgeFrom = null;
    _zoomTo(t, _page, ZoomTuning.returnSpring);
    _drawnOut.retarget(t, 0, spring: ZoomTuning.returnSpring);
    changed();
  }

  void _zoomTo(double t, Rect to, Spring spring, {Spring? height}) {
    _cx.retarget(t, to.center.dx, spring: spring);
    _cy.retarget(t, to.center.dy, spring: spring);
    _w.retarget(t, to.width, spring: spring);
    _h.retarget(t, to.height, spring: height ?? spring);
  }

  /// Whether the page follows a finger that has travelled [delta] since
  /// the touch: null while the travel is within [slop], then true once it
  /// heads down or toward the trailing edge of [textDirection] within
  /// [ZoomPageTuning.dragAngle], and false once it has gone
  /// [ZoomPageTuning.dragAnglePadding] past [ZoomPageTuning.panSlop] outside
  /// those cones.
  ///
  /// A smaller [slop] is for a page that has to have the finger before a scroll
  /// view under it takes it; the page still moves from
  /// [ZoomPageTuning.panSlop] on.
  bool? allowsDrag(
    Offset delta, {
    TextDirection textDirection = TextDirection.ltr,
    double slop = ZoomPageTuning.panSlop,
  }) {
    final along = textDirection == TextDirection.rtl ? -delta.dx : delta.dx;
    return ZoomPageTuning.leans(
      delta,
      (least) => delta.dy >= least || (along >= least && delta.dy >= 0),
      slop: slop,
    );
  }

  /// The page held by a drag toward [direction] (down, or sideways right or
  /// left) that began at [anchor] and has moved by [translation], its slop
  /// taken out.
  ///
  /// Along the drag the translation runs freely up to
  /// [ZoomTuning.dragReach] of the page's height (its width, sideways)
  /// and on a rubber band past it, as wide as the page's shorter side; it
  /// runs on that band at once backwards and across. The page shrinks
  /// uniformly by 0.4 per reach of travel about [anchor] and moves with the
  /// translation. Dragged down, a page taller than wide whose bottom would
  /// pass the page's bottom is cut from below instead, by a band that keeps
  /// at least half its height, and its bottom stays near the page's bottom
  /// while its top follows the finger; its content stays at the top.
  Rect dragFrame(
    Rect page,
    Offset anchor,
    Offset translation, {
    AxisDirection direction = AxisDirection.down,
  }) => ZoomFrame.dragFrame(page, anchor, translation, direction: direction);

  /// The page pinched by fingers that began about [from] and stand [scale]
  /// times as far apart about [from] plus [delta]: it shows the scale held
  /// inside [ZoomPageTuning.pinchMinimumScale] and full size by UIKit's rubber
  /// band, [ZoomPageTuning.pinchStretchBelow] and
  /// [ZoomPageTuning.pinchStretchAbove] past them (iOS's pinch also turns the
  /// page with the fingers, which this does not), about the point between the
  /// fingers, which it follows.
  Rect pinchFrame(Rect page, Offset from, double scale, Offset delta) {
    const low = ZoomPageTuning.pinchMinimumScale;
    final shown = scale < low
        ? const RubberBand(
            low,
            double.infinity,
            dimension: ZoomPageTuning.pinchStretchBelow,
          ).apply(scale)
        : const RubberBand(
            double.negativeInfinity,
            1,
            dimension: ZoomPageTuning.pinchStretchAbove,
          ).apply(scale);
    return Rect.fromCenter(
      center: from + delta + (page.center - from) * shown,
      width: page.width * shown,
      height: page.height * shown,
    );
  }

  void _set(double t, Rect r) {
    _cx.snap(t, r.center.dx);
    _cy.snap(t, r.center.dy);
    _w.snap(t, r.width);
    _h.snap(t, r.height);
  }

  // Where the springs have the container.
  Rect get _sprung => Rect.fromCenter(
    center: Offset(_cx.valueAt(now), _cy.valueAt(now)),
    width: math.max(0, _w.valueAt(now)),
    height: math.max(0, _h.valueAt(now)),
  );

  /// The container's frame.
  Rect get rect {
    final _ = now;
    // Its springs take it from the source at the time the zoom counts from,
    // all at once, which lies before the frames that wait for it.
    return _started ? _sprung : _source;
  }

  /// How far the page has come out of its source, 0 there and 1 in: the zoom's
  /// own course, which a finger that holds the page small leaves at 1.
  double get reach => _reach.valueAt(now).clamp(0.0, 1.0);

  /// The container's corner radius, from the source's to [displayRadius]
  /// by [reach], as the page's own corners are at the scale it is drawn at
  /// ([ZoomFrame.radius]); between the two as they are while the page commits,
  /// which fills the container. A page that goes back by itself turns them as
  /// they are drawn, on the spring of its frame, from what they were. In a
  /// window that does not cut a page to the display's corners they turn to what
  /// it does over the last of the way in, and back under a finger.
  ///
  /// Measured on iOS, but for such a window.
  double get radius => followed(
    math.max(
      0,
      _cornersBack
          ? _corners.valueAt(now)
          : _committing || _size.width <= 0
          ? lerpDouble(_radiusFrom(now), _pageRadius, reach)!
          : ZoomFrame.radius(
              _radiusFrom(now),
              _pageRadius,
              reach,
              scale: rect.width / _size.width,
              sourceScale: _source.width / _size.width,
            ),
    ),
  );

  double _radiusFrom(double t) => _sourceRadius + _cornersTurn.valueAt(t);

  // How fast the corners turn by the zoom's reach.
  double _radiusVelocity(double t) {
    final reached = _reach.velocityAt(t);
    final turned = _pageRadiusVelocity(t);
    final left = _cornersTurn.velocityAt(t);
    if (_committing || _size.width <= 0) {
      return (_pageRadius - _radiusFrom(t)) * reached +
          lerpDouble(left, turned, reach)!;
    }
    return ZoomFrame.radiusVelocity(
      _radiusFrom(t),
      _pageRadius,
      reach,
      scale: rect.width / _size.width,
      sourceScale: _source.width / _size.width,
      reachVelocity: reached,
      scaleVelocity: _w.velocityAt(t) / _size.width,
      toVelocity: turned,
      fromVelocity: left,
    );
  }

  /// Where the page's content is drawn in the container, as a uniform
  /// scale and the shift of its top left: the container's width over the
  /// page's, from the container's top; filling the container, centered,
  /// while the page commits.
  ///
  /// A page with a part that shows what its source does fills the container at
  /// the source with that alone, and with the rest of itself as far as it has
  /// come in ([reach]).
  ZoomPlacement get contentPlacement => followed(_placedIn(rect).content);

  /// Where the source's look, laid out at [lookSize], is drawn in the
  /// container: as wide as that, from its top, or over the part of the page
  /// that shows what the source does.
  ZoomPlacement get lookPlacement => followed(_placedIn(rect).look);

  ({ZoomPlacement content, ZoomPlacement look}) _placedIn(Rect frame) {
    final page = _pageIn(frame);
    return (
      content: page ?? _placed(_size, frame),
      look: _lookIn(frame, lookSize, page),
    );
  }

  // Where the page is drawn in [frame] as the look lies over a part of it, or
  // null where the two go each by itself.
  ZoomPlacement? _pageIn(Rect frame) {
    if (_committing ||
        _lineUp == null ||
        _lined.valueAt(now) <= 0 ||
        frame.isEmpty ||
        lookSize.isEmpty ||
        _size.isEmpty) {
      return null;
    }
    final shown = ZoomFrame.shownAround(
      _partAt(now),
      page: _size,
      frame: frame.size,
      reach: reach,
      look: _look.valueAt(now).clamp(0.0, 1.0),
    );
    final scale = frame.width / shown.width;
    return ZoomPlacement(scale: scale, shift: -shown.topLeft * scale);
  }

  // Where a look of size [look] is drawn in [frame], over its part of a [page]
  // drawn there or by itself.
  ZoomPlacement _lookIn(Rect frame, Size look, ZoomPlacement? page) {
    if (page == null || look.isEmpty) return _placed(look, frame);
    final part = _partAt(now, look: look);
    return ZoomPlacement(
      scale: page.scale * part.width / look.width,
      shift: part.topLeft * page.scale + page.shift,
    );
  }

  ZoomPlacement _placed(Size size, Rect frame) =>
      ZoomFrame.placement(frame, size, fills: _committing);

  /// The opacity of the page's content.
  ///
  /// On the way back it lies beneath the look that comes over it
  /// ([isLookOnTop]) and stays longer than it shows through that: where the
  /// look does not reach, it goes by [ZoomPageTuning.landingReach].
  ///
  /// NEAR: on iOS the page that comes shows sooner beside the look than over
  /// it, whole at 0.54 of the way instead of [ZoomTuning.crossfade].
  double get fade => _shownOfPage(now).clamp(0.0, 1.0);

  /// The opacity of the source's look, which is whole under the page's content
  /// until that covers it, so that nothing below the zoom shows through the
  /// two, nor beside a page that the look outgrows.
  ///
  /// It has a fade of its own where it is drawn over the content
  /// ([isLookOnTop]), and none is drawn under Reduce Motion, where the source
  /// shows itself.
  double get lookOpacity {
    final _ = now;
    if (_inPlace || _given || _reduced && !_started) return 0;
    final look = isLookOnTop
        ? _look.valueAt(now).clamp(0.0, 1.0)
        : fade < 1 || _landsFrom != null || !_pageFills
        ? 1.0
        : 0.0;
    return look * (_remains?.valueAt(now).clamp(0.0, 1.0) ?? 1);
  }

  /// The opacity of the whole zoom, the container with its shadow and the
  /// dimming: the source's own at the source, and full on the page.
  ///
  /// A page that goes back into one on its way out itself lands in what is
  /// gone by then, and goes with it.
  ///
  /// NEAR: two zooms back at once are not captured on iOS.
  double get opacity => followed(
    _inPlace || _committing ? 1 : lerpDouble(_sourceOpacity, 1, reach)!,
  );

  /// Whether the source's look is drawn over the page's content rather than
  /// under it: while the page commits, on a page a finger pulls open until it
  /// is in, and on one that goes back into its source.
  ///
  /// A page that goes back before it has covered the look fades out over that
  /// as it came.
  ///
  /// Measured on iOS: of the source and the page, the one that comes fades in
  /// over the other, which stays whole.
  bool get isLookOnTop => followed(_lookOver);

  /// Whether what lies under the container is the screen giving way to the
  /// page's background, as while the page commits, rather than a dimming.
  bool get coversBackdrop => followed(_committing);

  /// The fraction of the dimming and of the shadow, or of the backdrop's
  /// cover while the page commits.
  double get dimming => _dim.valueAt(now).clamp(0.0, 1.0);

  // The page underneath recedes with the dimming, as iOS moves both on the
  // transition's progress, and stands still under Reduce Motion.
  //
  // NEAR: under a page that a finger pulls open too, which iOS has no API for.
  @override
  double get recede => followed(_belowStill) ? 0 : dimming;
}

/// The thing on a page that its source shows too: which one it is, and where,
/// in the page's coordinates.
@internal
typedef ZoomTarget = ({Object of, Rect rect});

/// What a page's route does with its zoom.
@internal
extension ZoomPageMotionInternal on ZoomPageMotion {
  /// What the window cuts the corners of the page at rest to, which those of
  /// the display ([ZoomPageMotion.displayRadius]) turn from and back into
  /// ([WindowCorner]), or null where the two are one.
  set windowRadius(double? value) => _windowRadius = value;

  /// The zoom that last left the same source: gone as this one opens, where it
  /// still zooms back then.
  set landing(ZoomPageMotion? value) => _landing = value;

  /// Reads what the look of the source is, one for as long as it is the same
  /// ([ZoomLookSize]).
  set lookOf(ValueGetter<Object?>? value) => _lookOf = value;

  /// Asked for the thing on the page that its source shows too, or null where
  /// it has none.
  set target(ValueGetter<ZoomTarget?>? value) => _target = value;

  /// Whether the page is on its way, and [followTarget] is to be told of each
  /// frame.
  bool get followsTarget => followed(_target != null && _started && !isSettled);

  /// Goes along with a [target] that moves, comes or goes as the page is on its
  /// way.
  void followTarget(double t) {
    advance(t);
    if (!followsTarget) return;
    _line(t);
    if (_coversLook) _fadeBack(t);
  }

  /// The opacity of the source's background, which fills the container beneath
  /// the look and the page: the look's own, and whole from the first under a
  /// page that covers it as it goes back.
  double get groundOpacity {
    final look = lookOpacity;
    return _covered && !_given
        ? _remains?.valueAt(now).clamp(0.0, 1.0) ?? 1
        : look;
  }

  /// The container and what it shows, on a source that a press draws at
  /// [press], in parts of the place it rests in ([ZoomFrame.pressed]).
  ///
  /// A finger that opens the page lets go of a glass button that is lifted
  /// still, and one may press it as the page goes back: the container takes as
  /// much of the press as it has not come to the page.
  ({Rect rect, double radius, ZoomPlacement content, ZoomPlacement look})
  drawnOn(Rect press) {
    final drawn = ZoomFrame.pressed(
      rect,
      radius,
      Rect.lerp(press, ZoomFrame.unpressed, reach.clamp(0.0, 1.0))!,
    );
    final placed = _placedIn(drawn.rect);
    return (
      rect: drawn.rect,
      radius: drawn.radius,
      content: placed.content,
      look: placed.look,
    );
  }

  /// Where a look of [size] is drawn in the container at [frame], as
  /// [drawnOn] has one of [lookSize].
  ZoomPlacement placeLook(Size size, Rect frame) =>
      followed(_lookIn(frame, size, _pageIn(frame)));

  /// Nothing draws the page any more: no other goes on from it.
  void pageGone() => _gone = true;
}
