import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/foundation/popover_arrow_direction.dart';
import 'package:apple_liquid_glass/src/motion_laws/set_out_traits.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

export 'package:apple_liquid_glass/foundation.dart'
    show GlassPopoverArrowDirection;

/// Where a popover sits relative to its source, as UIKit places an action
/// sheet presented from a source view on iOS 27.
///
/// See also:
///
///  * [placePopover], which computes it.
///  * `PopoverShape`, the outline drawn there.
@immutable
final class const PopoverPlacement({
  /// The popover's content box, without the arrow.
  required final Rect content,

  /// The content edge the arrow sits on.
  required final GlassPopoverArrowDirection arrowDirection,

  /// The arrow's center along [arrowDirection], in the same coordinates as
  /// [content].
  required final double arrowCenter,
}) {
  /// Creates a placement.
  this;

  /// The tip of the arrow: the point the popover grows out of and shrinks
  /// back into.
  Offset get anchor => switch (arrowDirection) {
    GlassPopoverArrowDirection.down => Offset(
      arrowCenter,
      content.bottom + PopoverTuning.arrowLength,
    ),
    GlassPopoverArrowDirection.up => Offset(
      arrowCenter,
      content.top - PopoverTuning.arrowLength,
    ),
    GlassPopoverArrowDirection.left => Offset(
      content.left - PopoverTuning.arrowLength,
      arrowCenter,
    ),
    GlassPopoverArrowDirection.right => Offset(
      content.right + PopoverTuning.arrowLength,
      arrowCenter,
    ),
  };

  /// The popover's whole box, arrow included.
  Rect get bounds => content.expandToInclude(
    Rect.fromCenter(center: anchor, width: 0, height: 0),
  );

  @override
  bool operator ==(Object other) =>
      other is PopoverPlacement &&
      other.content == content &&
      other.arrowDirection == arrowDirection &&
      other.arrowCenter == arrowCenter;

  @override
  int get hashCode => Object.hash(content, arrowDirection, arrowCenter);

  @override
  String toString() =>
      'PopoverPlacement($content, ${arrowDirection.name}, $arrowCenter)';
}

/// The tuning of an iOS 27 popover.
///
/// Fidelity: a value from another source says so on itself.
///
/// Measured: the springs, the hidden scale and the arrow (alerts passport,
/// "Spec - action sheet popover"; popover passport, "Shape").
@internal
abstract final class PopoverTuning() {
  /// The spring a popover presents on: a `CASpringAnimation` of stiffness
  /// 331.9 and damping 29.15 (response 0.345 s, damping ratio 0.80),
  /// scaling the popover and fading it in together.
  static const presentSpring = Spring.response(0.3449, dampingRatio: 0.8);

  /// The spring a popover dismisses on: stiffness 283.97, damping 28.65
  /// (response 0.373 s, damping ratio 0.85).
  static const dismissSpring = Spring.response(0.3729, dampingRatio: 0.85);

  /// The scale a popover grows from and shrinks to, about its arrow tip.
  static const double hiddenScale = 0.01;

  /// The length of the arrow from the content's edge to its tip: UIKit's
  /// popover `arrowHeight`.
  static const double arrowLength = 13;

  /// The width of the arrow where its straight sides, extended, meet the
  /// content's edge: UIKit's popover `arrowBase`.
  static const double arrowBase = 26;

  /// How far beyond [arrowBase] on each side the fillet between the content's
  /// edge and the arrow's side starts, so the arrow leaves the edge over
  /// `arrowBase + 2 * arrowFilletReach` (37): measured on the path UIKit draws.
  static const double arrowFilletReach = 5.5;

  /// The least distance from the arrow's center at which a corner next to the
  /// arrow ends: half of [arrowBase] plus 3.
  ///
  /// A corner that would reach closer is drawn smaller, as UIKit draws it.
  static const double arrowCornerGap = arrowBase / 2 + 3;

  /// The corner radius of a popover's content, where the popover is large
  /// enough to hold it (`PopoverShape`).
  ///
  /// Measured on an action sheet presented from a source view on iOS 27
  /// (popover passport, "Shape").
  static const double cornerRadius = 34;

  /// The nearest the arrow's center comes to a corner of the content:
  /// `cornerRadius (34) + 15 = 49` pt in Liquid Glass.
  ///
  /// Measured (popover passport, "Placement").
  static const double arrowCornerClearance = 49;

  /// What an open popover keeps of its height or, beside its source, its width
  /// before it changes sides as its source moves.
  ///
  /// Measured on the iOS 27.3 simulator above a source, for popovers 120, 180
  /// and 300 tall. NEAR: that it is the same beside one.
  static const double leastSqueezed = 87;

  /// The share of its height or width that a popover of less than 116 keeps in
  /// place of [leastSqueezed].
  ///
  /// NEAR, ours: one so small is not measured. It would turn over at every
  /// tremble of a source where a side only just holds it.
  static const double leastShare = 0.75;

  /// How much more of an open popover, as a share of what its side holds,
  /// another side has to hold before the popover changes sides.
  ///
  /// NEAR, ours: what iOS does as the content or the window of an open popover
  /// changes size is not measured. Without a gain asked for, a source that
  /// rests where two sides hold the same would turn the popover over at every
  /// tremble.
  static const double sideGain = 0.05;

  /// How far above the bottom of its room a popover that stands above its
  /// source ends.
  ///
  /// Measured on the iOS 27.3 simulator, at the safe area of a phone. NEAR:
  /// that it is as much above a keyboard, or with no safe area.
  static const double bottomGap = 7;

  /// How long after a change of its content's size, in seconds, one in the next
  /// frame belongs to the content's own animation, which carries the popover
  /// along; any other change moves the popover on [presentSpring].
  ///
  /// NEAR, ours: the longest frame that still counts as the next one.
  static const double ownResizePause = 0.1;
}

/// The motion of an iOS 27 popover: one progress that scales the popover
/// about its arrow tip from a hundredth of its size and fades it in on a
/// spring of response 0.345 s and damping 0.8, and shrinks and fades it back
/// on one of 0.373 s and 0.85.
///
/// Under Reduce Motion (the motion's [Motion.traits]) the popover keeps its
/// size and only fades, on the same springs. UIKit's popover animation uses the
/// identity transform instead of its shrink under Reduce Motion.
///
/// Android's predictive back runs the dismissal under the finger: the
/// popover shrinks into its arrow and fades with the gesture's progress,
/// a commit finishes on the second spring from the gesture's velocity, and a
/// cancel springs back on the first.
/// Android has no popover of iOS's to measure, so this is the dismissal's
/// own path, not a recording.
///
/// Measured: the shrink and the springs (alerts passport, "Spec - action sheet
/// popover"; popover passport, "Motion"), and Reduce Motion (states passport).
///
/// See also:
///
///  * [placePopover], where the popover sits.
///  * `showGlassPopover` and `glassPopoverRoute`, which run it.
final class PopoverMotion({
  /// What the popover comes in on, the measured spring by default.
  super.openAnimation = PopoverTuning.presentSpring,

  /// What the popover leaves on, the measured spring by default.
  super.leaveAnimation = PopoverTuning.dismissSpring,

  /// The look of the popover at a progress in place of the scale from
  /// [PopoverTuning.hiddenScale] and the fade: a pose about the arrow's tip,
  /// whose blur the popover leaves out. Null for the measured one.
  final MotionPose Function(double progress)? look,
  super.clock,
}) extends PresentedProgress {
  /// Creates the motion of a popover that is not shown yet, on [clock].
  this
    : super(
        restDistance: () => _rest,
      );

  /// The space a popover keeps from the screen's sides, which
  /// [placePopover] keeps and a host leaves out of the width it offers the
  /// content.
  ///
  /// Measured (popover passport, "Sizes").
  static const double margin = 10;

  /// The size of a popover whose content has none of its own along a side:
  /// content that takes all the room it is offered there, as a list does.
  static const Size defaultContentSize = Size(320, 480);

  /// The most a popover's content takes along either side.
  static const double maxContentExtent = 1024;

  /// The progress rests within 1e-3 (NEAR): that lands the far edge of a
  /// 300 pt popover by up to 0.3 pt, looser than [MotionRest.length];
  /// resting at 0.1 pt keeps an action sheet's dismissal 64 ms longer.
  static const double _rest = 1e-3;

  static const double _hiddenScale = PopoverTuning.hiddenScale;

  late final _setOut = SetOutTraits(this);

  @override
  void didAdvance(double t) => _setOut.advanced();

  /// The look the popover wears about its arrow tip: its scale and its
  /// opacity, or its [look]; under Reduce Motion, as the popover set
  /// out with it, its opacity alone.
  MotionPose get pose => switch (look) {
    final look? when !_setOut.reduceMotion => look(progress),
    _ => MotionPose(
      scale: math.max(0, _hiddenScale + (1 - _hiddenScale) * progress),
      opacity: opacity,
    ).wornUnder(_setOut.worn),
  };
}

/// The way of an open popover from one side of its source to another, or to
/// another size: the content travels on the spring the popover presents on,
/// while its arrow, where the side changes, draws in on the old edge over the
/// first half and grows out of the new one over the second.
///
/// NEAR, ours: iOS's own way between two sides or sizes is not measured.
@internal
final class PopoverTurn({super.clock}) extends Motion {
  /// A popover that stands on its side.
  this {
    _turned = own(
      MotionValue<double>(
        1,
        spring: PopoverTuning.presentSpring,
        restDistance: () => PopoverMotion._rest,
      ),
    );
  }

  late final MotionValue<double> _turned;

  /// How far the popover is on its way, from 0 to 1 and a little past it.
  double get progress => _turned.valueAt(now);

  /// Leaves for another place at time [t], from where the popover shows.
  void start(double t) {
    advance(t);
    _turned
      ..snap(t, 0)
      ..retarget(t, 1);
  }
}

/// Places a popover of [size] next to [source] inside [screen], the way
/// UIKit places an iOS 27 popover with any arrow direction.
///
/// Each side of the source is a candidate, in the order above, trailing, below,
/// leading. The popover and the arrow's strip, centered on the source along
/// that side, are cut by the room: [screen] less [padding] (the safe area,
/// keyboard included), and at least [PopoverMotion.margin] from the screen's
/// sides. The side that keeps the largest area wins, earlier candidates on
/// ties.
///
/// There the popover slides as little as it must to stay in the room, its
/// arrow on the source's center but no nearer than 49 points to a corner.
/// Beside the source it slides toward it too, as far as the source's middle.
/// What the room does not hold then is squeezed off, unless
/// [canOverlapSource]: then the popover keeps its size and slides over the
/// source as far as the room needs, its arrow on the same side (UIKit
/// `canOverlapSourceViewRect`). On a side it glides with a source that moves.
/// Only the sides
/// in [permittedArrowDirections] are tried (UIKit `permittedArrowDirections`,
/// every side by default).
///
/// Fidelity: the margins and the sizes are UIKit's; its side choice is fitted
/// to placements. NEAR: a 375 point popover centered on its source stands at
/// 13.5 here, at 14 in UIKit; and right to left tries the left side before the
/// right one, a mirror that is not measured.
///
/// Fitted to the iOS 27 simulator's placements: the order of the sides and
/// the pick among them, in portrait and in landscape, where the popover
/// reaches the safe area's edge (alerts passport, "Spec - action sheet
/// popover"), and where a squeezed popover beside or below its source starts
/// (popover passport, "Runtime check").
///
/// See also:
///
///  * [PopoverPlacement], what it returns.
///  * [GlassPopoverArrowDirection], the sides it tries.
PopoverPlacement placePopover({
  required Size size,
  required Rect source,
  required Size screen,
  EdgeInsets padding = EdgeInsets.zero,
  TextDirection textDirection = TextDirection.ltr,
  Set<GlassPopoverArrowDirection> permittedArrowDirections =
      GlassPopoverArrowDirection.any,
  bool canOverlapSource = false,
}) => _place(
  size: size,
  source: source,
  screen: screen,
  padding: padding,
  textDirection: textDirection,
  permittedArrowDirections: permittedArrowDirections,
  canOverlapSource: canOverlapSource,
);

/// [placePopover] for a popover that already stands on the side [shownOn].
///
/// As its source alone moves ([sourceMoves]) it stays there, squeezed, as long
/// as [PopoverTuning.leastSqueezed] of it is left, and as its content or its
/// window changes size until another side holds at least
/// [PopoverTuning.sideGain] more of it. Then it goes to the side [placePopover]
/// picks. It goes back to a side that is tried earlier once that holds it
/// whole again. Under a source that leaves past the top it leaves too, whole.
///
/// NEAR: that an action sheet, which may overlap its source, changes sides as a
/// popover does as the source moves.
@internal
PopoverPlacement placeShownPopover({
  required GlassPopoverArrowDirection? shownOn,
  required bool sourceMoves,
  required Size size,
  required Rect source,
  required Size screen,
  required EdgeInsets padding,
  required TextDirection textDirection,
  required Set<GlassPopoverArrowDirection> permittedArrowDirections,
  required bool canOverlapSource,
}) => _place(
  shownOn: shownOn,
  sourceMoves: sourceMoves,
  size: size,
  source: source,
  screen: screen,
  padding: padding,
  textDirection: textDirection,
  permittedArrowDirections: permittedArrowDirections,
  canOverlapSource: canOverlapSource,
);

PopoverPlacement _place({
  required Size size,
  required Rect source,
  required Size screen,
  required EdgeInsets padding,
  required TextDirection textDirection,
  required Set<GlassPopoverArrowDirection> permittedArrowDirections,
  required bool canOverlapSource,
  GlassPopoverArrowDirection? shownOn,
  bool sourceMoves = false,
}) {
  assert(
    permittedArrowDirections.isNotEmpty,
    'permittedArrowDirections is empty: name a side of the anchor the '
    'popover may stand at, or leave it out for all four.',
  );
  const margin = PopoverMotion.margin;
  final room = Rect.fromLTRB(
    math.max(margin, padding.left),
    padding.top,
    screen.width - math.max(margin, padding.right),
    screen.height - padding.bottom,
  );
  final candidates = textDirection == TextDirection.ltr
      ? const [
          GlassPopoverArrowDirection.down,
          GlassPopoverArrowDirection.left,
          GlassPopoverArrowDirection.up,
          GlassPopoverArrowDirection.right,
        ]
      : const [
          GlassPopoverArrowDirection.down,
          GlassPopoverArrowDirection.right,
          GlassPopoverArrowDirection.up,
          GlassPopoverArrowDirection.left,
        ];
  final edges = candidates.where(permittedArrowDirections.contains).toList();
  final shown = edges.contains(shownOn) ? shownOn : null;
  final roomiest = _roomiest(edges, size, source, room);
  PopoverPlacement on(
    GlassPopoverArrowDirection edge, {
    bool overlap = false,
  }) => _placedOn(
    edge,
    size,
    source,
    room,
    overlap: overlap,
    leaves: shown != null || roomiest != null,
  );
  // What the side holds beside the source, not over it.
  double held(GlassPopoverArrowDirection edge) {
    final Size(:width, :height) = on(edge).content.size;
    return width * height;
  }

  // Beside a source far out of the window no side keeps any of the popover:
  // it slides in where the most of it stands.
  var edge =
      roomiest ??
      edges.reduce(
        (best, edge) => held(edge) > held(best) + _noGain ? edge : best,
      );
  if (shown != null && shown != edge) {
    final now = held(shown);
    final all = size.width * size.height - _noGain;
    final stays = now >= all
        ? held(edge) < all || edges.indexOf(shown) < edges.indexOf(edge)
        : sourceMoves && _staysWith(shown, on(shown).content.size, size) ||
              held(edge) <= now * (1 + PopoverTuning.sideGain);
    if (stays) edge = shown;
  }
  return on(edge, overlap: canOverlapSource);
}

// Whether a popover of [size] stays on [edge] with [left] of it.
bool _staysWith(GlassPopoverArrowDirection edge, Size left, Size size) {
  final (now, whole) = edge.isVertical
      ? (left.height, size.height)
      : (left.width, size.width);
  return now >
      math.min(PopoverTuning.leastSqueezed, whole * PopoverTuning.leastShare);
}

// Two sides that keep the same differ by rounding as the source moves or the
// window is resized, which must not turn the popover over: a thousandth of a
// square point is no gain.
const _noGain = 1e-3;

// The edge, of [edges], where the room leaves most of the popover and its
// arrow's strip, both centered on the source along it; the earliest on ties,
// and null where it leaves nothing on any.
GlassPopoverArrowDirection? _roomiest(
  Iterable<GlassPopoverArrowDirection> edges,
  Size size,
  Rect source,
  Rect room,
) {
  const arrow = PopoverTuning.arrowLength;
  GlassPopoverArrowDirection? best;
  double most = 0;
  for (final edge in edges) {
    final frame = switch (edge) {
      GlassPopoverArrowDirection.down => Rect.fromLTWH(
        source.center.dx - size.width / 2,
        source.top - arrow - size.height,
        size.width,
        size.height + arrow,
      ),
      GlassPopoverArrowDirection.up => Rect.fromLTWH(
        source.center.dx - size.width / 2,
        source.bottom,
        size.width,
        size.height + arrow,
      ),
      GlassPopoverArrowDirection.left => Rect.fromLTWH(
        source.right,
        source.center.dy - size.height / 2,
        size.width + arrow,
        size.height,
      ),
      GlassPopoverArrowDirection.right => Rect.fromLTWH(
        source.left - arrow - size.width,
        source.center.dy - size.height / 2,
        size.width + arrow,
        size.height,
      ),
    };
    final kept = frame.intersect(room);
    final area =
        math.max<double>(0, kept.width) * math.max<double>(0, kept.height);
    if (area > most + _noGain) {
      most = area;
      best = edge;
    }
  }
  return best;
}

// The popover on [edge], as far from the source's edge as its arrow is long.
// Where the room ends sooner it slides toward the source, over it all the way
// with [overlap] and else only beside it, as far as its middle, and is squeezed
// off by what is still missing. Below a source past the room's top it follows
// that where it [leaves], and else stays in the room. A step of the source
// moves its edges by twice the step at most.
PopoverPlacement _placedOn(
  GlassPopoverArrowDirection edge,
  Size size,
  Rect source,
  Rect room, {
  required bool overlap,
  required bool leaves,
}) {
  const arrow = PopoverTuning.arrowLength;
  final vertical = edge.isVertical;
  // Along the arrow's axis, and across it.
  final (low, high, start, end) = vertical
      ? (room.top, room.bottom, room.left, room.right)
      : (room.left, room.right, room.top, room.bottom);
  final (length, crossLength) = vertical
      ? (size.height, size.width)
      : (size.width, size.height);
  double slideOf(double missing) => overlap
      ? math.max(0, missing)
      : vertical
      ? 0
      : math.max(0, math.min(missing, source.width / 2));
  final double from;
  final double to;
  switch (edge) {
    case GlassPopoverArrowDirection.up || GlassPopoverArrowDirection.left:
      final near = (vertical ? source.bottom : source.right) + arrow;
      from = vertical && leaves && !overlap
          ? math.min(near, high)
          : _within(near - slideOf(near + length - high), low, high);
      to = math.min(from + length, math.max(low, high));
    case GlassPopoverArrowDirection.down || GlassPopoverArrowDirection.right:
      final near = (vertical ? source.top : source.left) - arrow;
      final last = vertical && !overlap ? high - PopoverTuning.bottomGap : high;
      to = math.max(low, math.min(near + slideOf(low + length - near), last));
      from = math.max(to - length, low);
  }
  final crossShown = math.min<double>(crossLength, math.max(0, end - start));
  final cross = _within(
    (vertical ? source.center.dx : source.center.dy) - crossShown / 2,
    start,
    end - crossShown,
  );
  final content = vertical
      ? Rect.fromLTRB(cross, from, cross + crossShown, to)
      : Rect.fromLTRB(from, cross, to, cross + crossShown);
  return PopoverPlacement(
    content: content,
    arrowDirection: edge,
    arrowCenter: popoverArrowCenter(edge, content, source),
  );
}

/// Where the arrow on [edge] of [content] points at [source]: at its middle,
/// or as near it as the corners let the arrow come.
@internal
double popoverArrowCenter(
  GlassPopoverArrowDirection edge,
  Rect content,
  Rect source,
) {
  final (center, low, high) = edge.isVertical
      ? (source.center.dx, content.left, content.right)
      : (source.center.dy, content.top, content.bottom);
  final inset = math.min(PopoverTuning.arrowCornerClearance, (high - low) / 2);
  return _within(center, low + inset, high - inset);
}

/// Package-internal members of [GlassPopoverArrowDirection].
@internal
extension GlassPopoverArrowDirectionInternal on GlassPopoverArrowDirection {
  /// Whether the popover stands above or below its source.
  bool get isVertical =>
      this == GlassPopoverArrowDirection.down ||
      this == GlassPopoverArrowDirection.up;
}

// [value] no higher than [high] and no lower than [low], which wins where a
// room of no length, or a rounding, puts it above [high].
double _within(double value, double low, double high) =>
    math.max(low, math.min(value, high));
