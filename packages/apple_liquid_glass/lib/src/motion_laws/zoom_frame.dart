import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:flutter/painting.dart'
    show
        Alignment,
        Axis,
        AxisDirection,
        BoxFit,
        applyBoxFit,
        axisDirectionToAxis;
import 'package:meta/meta.dart';

/// The springs of UIKit's zoom transition (`preferredTransition = .zoom`),
/// one spec for a pushed page and a presentation alike.
///
/// Measured (navigation-pages passport, "Spec - push zoom"; sheets passport,
/// "Spec - zoom from a source").
@internal
abstract final class ZoomTuning() {
  /// The zoom in's spring: critically damped, 0.34 s.
  static const Spring zoomIn = Spring.response(0.34);

  /// The zoom out's spring.
  static const Spring zoomOut = Spring.response(0.34, dampingRatio: 0.92);

  /// The spring the container's center travels on into the source after a
  /// drag let it go.
  static const Spring interactivePosition = Spring.response(
    0.45,
    dampingRatio: 0.82,
  );

  /// The spring the container's size travels on into the source after a drag
  /// let it go.
  static const Spring interactiveTransform = Spring.response(
    0.42,
    dampingRatio: 0.8,
  );

  /// The spring the container's corners turn into the source's on after a drag
  /// let it go, and what lies below comes back on: from rest, whatever the
  /// finger's speed.
  ///
  /// Measured.
  static const Spring interactiveReach = Spring.response(0.4);

  /// The share of its way on which a zoom has faded in what it goes to: a
  /// presentation's content over the source's look on the way out, and the look
  /// over the content on the way back. What it leaves stays whole under that.
  ///
  /// Measured on iOS.
  static const double crossfade = 0.65;

  /// The share of the zoomed frame's height (its width, sideways) a drag
  /// travels to shrink it to [dragMinimumScale]; past it the frame resists
  /// on a rubber band as wide as its shorter side, and so does a drag
  /// backwards or across.
  static const double dragReach = 0.6;

  /// The scale a drag shows at [dragReach]: the frame shrinks uniformly,
  /// 0.4 of its size per reach of travel, about the point where the drag
  /// began.
  static const double dragMinimumScale = 0.6;

  /// The spring the frame follows a drag on: its first move after the drag
  /// begins on a critically damped 0.2 s spring, every later one on a
  /// tracking spring of damping 0.85 and response 0.08 that keeps the
  /// frame's speed, about 22 ms behind a steady finger.
  static const Spring dragSpring = Spring.response(
    0.2,
    tracking: Spring.response(0.08, dampingRatio: 0.85),
  );

  /// The projected translation past which a released frame zooms back into
  /// its source: the translation along the drag's axis, its slop taken out,
  /// projected on the release speed along it ([Projection.fast]), over 150
  /// points.
  static const double dismissThreshold = 150;

  /// The spring a frame released short of a dismissal returns on, center
  /// and size alike: critically damped, response 0.25.
  ///
  /// Measured.
  static const Spring returnSpring = Spring.response(0.25);
}

/// The zoom of a sheet that rests floating out of a source that is not glass,
/// and back into it by itself: its center and its size go on springs of their
/// own and pass where they rest, and while it is small it is a capsule.
///
/// Measured on the iOS 27.3 simulator, a sheet at half the screen's height out
/// of a card and out of a circle. NEAR: sideways iOS sends the center back at
/// once, 0.1 s faster than up and down, and here the corners round with the
/// size, from [LiquidZoomTuning.virtualRadius].
///
/// See also:
///
///  * [ZoomTuning], the springs of one that docks, and of one a finger let go.
@internal
abstract final class FloatingZoomTuning() {
  /// The sheet's open.
  static const RectAnimation open = RectAnimation(
    center: Spring.response(0.34, dampingRatio: 0.79),
    width: Spring.response(0.4, dampingRatio: 0.78),
    height: Spring.response(0.4, dampingRatio: 0.78),
  );

  /// The sheet's close: its size at once, its center 0.03 s later.
  static const RectAnimation close = RectAnimation(
    center: Spring.response(0.397, dampingRatio: 0.79),
    width: Spring.response(0.305, dampingRatio: 0.78),
    height: Spring.response(0.305, dampingRatio: 0.78),
    centerDelay: 0.03,
  );

  /// The share of its way at which a sheet is as round as a capsule, and has
  /// the source's corners before. NEAR: iOS draws it round from its first
  /// frame.
  static const double roundAt = 0.2;
}

/// The springs of UIKit's liquid morph out of a glass source, which its
/// zoom runs where both the source and the presentation are glass: the
/// sheet's glass grows out of a droplet at the source as the source's glass
/// travels toward it, the two fused into one body.
///
/// Device layer sampling (sheets passport, "Spec - liquid zoom from a glass
/// source"). NEAR: the fusion radius is the menu's envelope, assumed; the
/// source's glass rests at least [rest] times 2 points inside the sheet
/// where a third of the way to its center falls outside it; a sheet docked
/// at its large detent closes on the medium detent's springs, where UIKit
/// shrinks its height faster.
@internal
abstract final class LiquidZoomTuning() {
  /// The diameter of the circle at the source's center the sheet grows out
  /// of, and shrinks back into; NEAR: from the large detent UIKit closes
  /// into an 11.9 point circle (one sample).
  static const double drop = 20.5;

  /// The sheet's open: its center and its size on springs of their own.
  static const RectAnimation open = RectAnimation(
    center: Spring.response(0.295, dampingRatio: 0.68),
    width: Spring.response(0.36, dampingRatio: 0.74),
    height: Spring.response(0.36, dampingRatio: 0.74),
  );

  /// The sheet's close: its size at once, its center 0.033 s later.
  static const RectAnimation close = RectAnimation(
    center: Spring.response(0.42, dampingRatio: 0.82),
    width: Spring.response(0.49, dampingRatio: 0.80),
    height: Spring.response(0.49, dampingRatio: 0.80),
    centerDelay: 0.033,
  );

  /// The radius the sheet's corners round from as it opens, held to its
  /// shorter side, so the sheet stays a capsule until it outgrows it.
  static const double virtualRadius = 500;

  /// The spring the corners round on toward the sheet's own as it opens,
  /// after [openCornersDelay].
  static const Spring openCorners = Spring.response(0.4, dampingRatio: 0.8);

  /// How long after the open starts its corners start to round, in seconds.
  static const double openCornersDelay = 0.028;

  /// The spring the corners round up on as the sheet closes, toward 201
  /// points.
  static const Spring closeCorners = Spring.response(0.48, dampingRatio: 0.82);

  /// The share of the way from [virtualRadius] to a 38 point corner a
  /// closing sheet's corners head back to: there they stand at 201 points.
  /// NEAR: a sheet of other corners heads to that share of its own way
  /// (211 points for the 54 point bottom corners of an inset iPhone sheet),
  /// where a sheet this small is a capsule anyway.
  static const double closeRounding =
      (virtualRadius - 201) / (virtualRadius - 38);

  /// How far the source's glass travels toward the sheet's center as the
  /// sheet opens.
  static const double travel = 1 / 3;

  /// The side of the square the source's glass shrinks into inside the
  /// opened sheet.
  static const double rest = 12;

  /// The source's glass on its way into the sheet: its center travels and
  /// its height flattens on one spring, its width narrows on its own.
  static const RectAnimation sourceOut = RectAnimation(
    center: Spring.response(0.355, dampingRatio: 0.74),
    width: Spring.response(0.205, dampingRatio: 0.97),
    height: Spring.response(0.355, dampingRatio: 0.74),
  );

  /// The source's glass on its way back: it travels 0.006 s after the close
  /// starts, widens 0.017 s after, and regains its height at once.
  static const RectAnimation sourceBack = RectAnimation(
    center: Spring.response(0.42, dampingRatio: 0.69),
    width: Spring.response(0.54, dampingRatio: 0.74),
    height: Spring.response(0.49, dampingRatio: 0.80),
    centerDelay: 0.006,
    widthDelay: 0.017,
  );

  /// The spring the source's look and the sheet's content crossfade on,
  /// both ways, within 0.003 of the opacities UIKit's portals show.
  static const Spring crossfade = Spring.response(0.207, dampingRatio: 0.98);
}

/// The frame law of a zoom out of a source: how its container's corners and its
/// content follow it on its way to what it zooms into and back, at a reach of 0
/// on the source and of 1 there.
///
/// The reach is the zoom's own course, on a spring as its frame is, rather than
/// read from the frame: a finger that holds the zoom small has not brought it
/// back, and a source about as large as what it opens leaves the frame's size
/// nothing to tell.
@internal
abstract final class ZoomFrame() {
  /// The radius of a container's corners at [reach], from the source's [from]
  /// to [to], on its way out and under a finger and from there back.
  ///
  /// The corners are those of what the container zooms into, which it shows at
  /// [scale], and turn into the source's at [sourceScale], its scale there. So
  /// one that a finger holds small has them as much smaller, and out of a round
  /// source they are rounder on the way than at either end.
  ///
  /// One that goes back by itself turns them as they are drawn, on the spring
  /// of its frame.
  ///
  /// Measured on iOS. NEAR: half way out of a circle of 44 points they are up
  /// to 10 points rounder here, and out of a card up to 2.
  static double radius(
    double from,
    double to,
    double reach, {
    required double scale,
    required double sourceScale,
  }) => sourceScale > 0
      ? lerpDouble(from / sourceScale, to, reach)! * scale
      : lerpDouble(from, to, reach)!;

  /// How fast the [radius] changes as the reach goes at [reachVelocity], the
  /// scale at [scaleVelocity], the radius it turns to at [toVelocity] and the
  /// source's at [fromVelocity].
  static double radiusVelocity(
    double from,
    double to,
    double reach, {
    required double scale,
    required double sourceScale,
    required double reachVelocity,
    required double scaleVelocity,
    double toVelocity = 0,
    double fromVelocity = 0,
  }) {
    final drawn = sourceScale <= 0 ? 1.0 : sourceScale;
    final start = from / drawn;
    final turned = lerpDouble(fromVelocity / drawn, toVelocity, reach)!;
    if (sourceScale <= 0) return (to - from) * reachVelocity + turned;
    return ((to - start) * reachVelocity + turned) * scale +
        lerpDouble(start, to, reach)! * scaleVelocity;
  }

  /// Where a body that no press moves is drawn, in parts of the place it rests
  /// in ([pressed]): all of it.
  static const Rect unpressed = Rect.fromLTWH(0, 0, 1, 1);

  /// The body that rests in [frame] with corners of [radius] as a press draws
  /// it at [part], in parts of [frame]: [unpressed] at rest.
  ///
  /// Its corners go by the lesser of its scales, as a glass body's do
  /// (`GlassBody.drawnRadius`).
  static ({Rect rect, double radius}) pressed(
    Rect frame,
    double radius,
    Rect part,
  ) => part == unpressed
      ? (rect: frame, radius: radius)
      : (
          rect: Rect.fromLTRB(
            frame.left + part.left * frame.width,
            frame.top + part.top * frame.height,
            frame.left + part.right * frame.width,
            frame.top + part.bottom * frame.height,
          ),
          radius: radius * math.min(part.width, part.height),
        );

  /// The frame held by a drag toward [direction] (down, or sideways right or
  /// left) that began at [anchor] and has moved by [translation], its slop
  /// taken out, from [page], where it stands at rest: UIKit's interactive
  /// zoom dismiss, for a page and a sheet alike.
  ///
  /// Along the drag the translation runs freely up to
  /// [ZoomTuning.dragReach] of the frame's height (its width, sideways)
  /// and on a rubber band past it, as wide as the frame's shorter side; it
  /// runs on that band at once backwards and across. The frame shrinks
  /// uniformly by 0.4 per reach of travel about [anchor] and moves with the
  /// translation. Dragged down, a frame taller than wide whose bottom would
  /// pass its resting bottom is cut from below instead, by a band that keeps
  /// at least half its height, and its bottom stays near its resting bottom
  /// while its top follows the finger; its content stays at the top.
  ///
  /// Measured (navigation-pages passport, "Zoom interactive dismiss:
  /// recognition, progress, scale, release").
  static Rect dragFrame(
    Rect page,
    Offset anchor,
    Offset translation, {
    AxisDirection direction = AxisDirection.down,
  }) {
    assert(
      direction != AxisDirection.up,
      'A zoomed frame is dragged down or sideways, never up.',
    );
    final dimension = page.shortestSide;
    double band(double v, double low, double high) =>
        RubberBand(low, high, dimension: dimension).apply(v);
    final vertical = axisDirectionToAxis(direction) == Axis.vertical;
    final reach = ZoomTuning.dragReach * (vertical ? page.height : page.width);
    final on = vertical ? translation.dy : translation.dx;
    final leftward = direction == AxisDirection.left;
    final shown = leftward ? band(on, -reach, 0) : band(on, 0, reach);
    final across = band(vertical ? translation.dx : translation.dy, 0, 0);
    final progress = leftward ? (shown / reach).abs() : shown / reach;
    final scale = 1 - (1 - ZoomTuning.dragMinimumScale) * progress;
    var center =
        page.center +
        (vertical ? Offset(across, shown) : Offset(shown, across)) +
        (anchor - page.center) * (1 - scale);
    var height = page.height;
    if (vertical && page.height > page.width) {
      final overflow = math.max(
        0,
        (center.dy + scale * page.height / 2 - page.bottom) / scale,
      );
      height = RubberBand(
        page.height / 2,
        page.height,
        dimension: page.height / 2,
      ).apply(page.height - overflow);
      center = center.translate(0, -(page.height - height) / 2);
    }
    return Rect.fromCenter(
      center: center,
      width: page.width * scale,
      height: height * scale,
    );
  }

  /// Where content of [size] is drawn in [frame], as a uniform scale and the
  /// shift of its top left: laid out at its own size and scaled by the
  /// frame's width over its own, from the frame's top; or centered, where it
  /// [fills] all of the frame.
  static ZoomPlacement placement(Rect frame, Size size, {bool fills = false}) {
    if (size.width <= 0 || size.height <= 0) {
      return const ZoomPlacement(scale: 1, shift: Offset.zero);
    }
    final across = frame.width / size.width;
    if (!fills) return ZoomPlacement(scale: across, shift: Offset.zero);
    final scale = math.max(across, frame.height / size.height);
    return ZoomPlacement(
      scale: scale,
      shift: Offset(
        (frame.width - size.width * scale) / 2,
        (frame.height - size.height * scale) / 2,
      ),
    );
  }

  /// The part of a [page] that a source's look of size [look] lies over, in the
  /// page's coordinates: the largest of the look's proportions in the middle of
  /// [target], the thing on the page that the source shows too.
  ///
  /// So a square card that shows the middle of a photo lies over that middle of
  /// the photo on the page, also where the photo goes past the page's edges.
  /// With [lined] under 1 it is on its way there from where a look lies on a
  /// page with no such thing: from side to side at its top.
  ///
  /// On iOS the app names the rectangle, and the look lies as wide as that is
  /// from its top: on one of the look's proportions both are the same. Here
  /// [target] is a thing on the page instead, which a card seldom shows from
  /// its top.
  static Rect partUnder(
    Size look, {
    required Size page,
    required Rect target,
    required double lined,
  }) {
    final top = Offset.zero & Size(page.width, page.width / look.aspectRatio);
    if (target.isEmpty) return top;
    final fitted = applyBoxFit(BoxFit.contain, look, target.size).destination;
    return Rect.lerp(top, Alignment.center.inscribe(fitted, target), lined)!;
  }

  /// What a container of size [frame] shows of a [page] whose [part]
  /// ([partUnder]) fills it from side to side at the source, in the page's
  /// coordinates: the rest of the page comes in around it with [reach].
  ///
  /// The look that lies over the part goes evenly, from as wide as the
  /// container to the part's share of the page's width, and as evenly from the
  /// container's top to where the part is on the page. The page goes with it,
  /// whatever the container's proportions are: what that is taller by than the
  /// page has come in, it shows below.
  ///
  /// A part that is larger than the page, as the middle of a photo that two
  /// fingers enlarged, ends where the page goes on or the other way around: on
  /// the way the container shows it from its middle, and no more than one of
  /// them fills, by as much of the look as is drawn, [look], from 0 to 1.
  ///
  /// Measured on iOS. NEAR: a page that would end above the container's bottom
  /// is drawn lower, and one whose part is larger than the page or goes past
  /// its edges; neither is captured.
  static Rect shownAround(
    Rect part, {
    required Size page,
    required Size frame,
    required double reach,
    required double look,
  }) {
    final whole = Offset.zero & page;
    final come =
        reach * part.width / lerpDouble(page.width, part.width, reach)!;
    final even = Rect.lerp(part, whole, come)!;
    final shape = frame.width / frame.height;
    double filled(Rect rect) => math.min(rect.width, rect.height * shape);
    double before(double start, double rest) =>
        rest == 0 ? 0.5 : (start / rest).clamp(0.0, 1.0);

    final over = math.max(part.width / page.width, part.height / page.height);
    final middled =
        ((over - 1) / _larger).clamp(0.0, 1.0) *
        ((1 - come) / _middled).clamp(0.0, 1.0) *
        before(part.top, page.height - part.height);
    double topOf(double height) => even.top + (even.height - height) * middled;

    final alone = filled(whole);
    final both = math.max(alone, filled(part));
    final covers = math.min(even.width, lerpDouble(alone, both, look)!);
    // The look covers what is wider than the page once it has come there from
    // above and below too, as it has not where a finger cut the container.
    final top = topOf(covers / shape);
    final bare = math.max(
      part.top - top,
      top + covers / shape - part.bottom,
    );
    final width = lerpDouble(
      math.min(even.width, alone),
      covers,
      (1 - bare / _bare).clamp(0.0, 1.0),
    )!;
    final height = width / shape;
    final lowest = math.max(page.height, even.bottom) - height;
    final shown = topOf(height);
    return Rect.fromLTWH(
      even.left +
          (even.width - width) * before(part.left, page.width - part.width),
      math.max(math.min(shown, lowest), math.min(shown, 0)),
      width,
      height,
    );
  }

  // How much larger than the page a part is that [shownAround] shows from its
  // middle, the share of the way on which that gets there, and the points of
  // the page by which its look may miss an end of the container that it alone
  // fills from side to side.
  static const double _larger = 0.02;
  static const double _middled = 1 / 3;
  static const double _bare = 8;
}

/// What a zoom fades in over what it leaves, or out from over what it goes to,
/// on its way ([ZoomTuning.crossfade]).
@internal
extension ZoomCrossfade on MotionValue<double> {
  /// Fades in from [t], or out where it is not to [show], on the [spring] the
  /// zoom goes on: whole, or gone, before that is there.
  void crossfade(double t, {required bool show, required Spring spring}) {
    final opacity = valueAt(t);
    if (opacity < 0 || opacity > 1) snap(t, opacity.clamp(0.0, 1.0));
    const all = 1 / ZoomTuning.crossfade;
    retarget(t, show ? all : 1 - all, spring: spring);
  }
}

/// The size a zoom lays its source's look out at: the source's own
/// ([SourceGeometry.laidOutSize]), which it may change while the look is drawn,
/// as one that its list builds anew in a window that has turned.
///
/// The look stays as it is under what comes over it until that is in, gone or
/// not, as the parts the two share go by it, and goes to the source's size
/// beside the container that goes back into the source, so that what it shows
/// keeps the size it is drawn at. Another look that comes in its place,
/// as the card's own where the preview of its context menu goes, has the
/// source's size from the first: what draws the two keeps the one that goes at
/// its own.
///
/// NEAR: not captured on iOS.
@internal
final class ZoomLookSize(P Function<P extends MotionPart>(P part) own) {
  final MotionValue<Size> _size = own(
    MotionValue<Size>(Size.zero, converter: MotionConverter.size),
  );
  Object? _look;

  /// The size at time [t].
  Size valueAt(double t) {
    final Size(:width, :height) = _size.valueAt(t);
    return Size(math.max(0, width), math.max(0, height));
  }

  /// The source is laid out at [source] at time [t], as its [look], one for as
  /// long as it is the same, is [drawn], or what is drawn stands by where its
  /// parts are; what goes back into the source has its size on [back].
  void follow(
    double t,
    Size source, {
    required Object? look,
    required bool drawn,
    MotionAnimation? back,
  }) {
    final another = look != _look;
    _look = look;
    if (!drawn || another) {
      _size.snap(t, source);
    } else if (back != null && _size.target != source) {
      _size.animate(t, source, animation: back);
    }
  }
}

/// The corners of a zoom's source as its container turns to them, where
/// another thing came to show the source on the way, or the same at another
/// size: as where the preview of a context menu goes and the widget below it
/// shows again.
///
/// The container goes on from those the last one had, beside the frame, which
/// heads to the size of the one that came.
///
/// NEAR: not captured on iOS.
@internal
final class ZoomCornersTurn(
  final P Function<P extends MotionPart>(P part) _own,
) {
  MotionValue<double>? _left;

  /// How much rounder than the source's they are at time [t].
  double valueAt(double t) => _left?.valueAt(t) ?? 0;

  /// How fast that goes at time [t].
  double velocityAt(double t) => _left?.velocityAt(t) ?? 0;

  /// The source, which was [was] points wide with corners of [from], is [now]
  /// points wide with those of [to] from time [t] on: they turn on [animation].
  void turn(
    double t, {
    required double from,
    required double to,
    required double was,
    required double now,
    required MotionAnimation animation,
  }) {
    final scale = was > 0 && now > 0 ? now / was : 1.0;
    final by = (from + valueAt(t)) * scale - to;
    final velocity = velocityAt(t) * scale;
    if (by == 0 && velocity == 0) return;
    (_left ??= _own(MotionValue<double>(0, converter: MotionConverter.length)))
      ..snap(t, by)
      ..setVelocity(t, velocity)
      ..animate(t, 0, animation: animation);
  }

  /// They are the source's from time [t] on.
  void end(double t) => _left?.snap(t, 0);
}

/// Where content is drawn in a zoom's container: laid out at its own size,
/// scaled uniformly about its top left, and shifted.
///
/// See also:
///
///  * `ZoomPageMotion.contentPlacement` and `ZoomPageMotion.lookPlacement`,
///    which answer it.
@immutable
final class const ZoomPlacement({
  /// The uniform scale of the content.
  required final double scale,

  /// Where the content's top left is drawn, from the container's top left.
  required final Offset shift,
}) {
  /// Creates a placement.
  this;

  @override
  bool operator ==(Object other) =>
      other is ZoomPlacement && other.scale == scale && other.shift == shift;

  @override
  int get hashCode => Object.hash(scale, shift);

  @override
  String toString() => 'ZoomPlacement($scale, $shift)';
}
