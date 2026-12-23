import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/foundation/popover_arrow_direction.dart';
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
class const PopoverPlacement({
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
}

/// The motion of an iOS 27 popover: one progress that scales the popover
/// about its arrow tip from [hiddenScale] and fades it in on a spring of
/// response 0.345 s and damping 0.8, and shrinks and fades it back on one of
/// 0.373 s and 0.85.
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
  /// The scale of the hidden popover.
  final double hiddenScale = PopoverTuning.hiddenScale,
  super.clock,
}) extends PresentedProgress {
  /// Creates the motion of a popover that is not shown yet, on [clock].
  this
    : super(
        openAnimation: PopoverTuning.presentSpring,
        leaveAnimation: PopoverTuning.dismissSpring,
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

  /// The look the popover wears about its arrow tip: its scale and its
  /// opacity, under Reduce Motion its opacity alone.
  MotionPose get pose => MotionPose(
    scale: math.max(0, hiddenScale + (1 - hiddenScale) * progress),
    opacity: opacity,
  ).wornUnder(traits);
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
/// Toward the source it may slide by up to the arrow's length, so the arrow
/// tip overlaps the source a little. Where that is not enough it starts from
/// the source's edge above or below it, or from the source's middle beside
/// it, and is squeezed into the room, unless [canOverlapSource]: then it
/// keeps its size and slides over the source as far as the room needs, its
/// arrow on the same side (UIKit `canOverlapSourceViewRect`). Only the sides
/// in [permittedArrowDirections] are tried (UIKit `permittedArrowDirections`,
/// every side by default).
///
/// Fidelity: the margins, the arrow's overlap and the sizes are UIKit's; its
/// side choice is fitted to placements. NEAR: a 375 point popover centered on
/// its source stands at 13.5 here, at 14 in UIKit; and right to left tries the
/// left side before the right one, a mirror that is not measured.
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
}) {
  assert(
    permittedArrowDirections.isNotEmpty,
    'at least one permitted arrow direction',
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
  final edge = _roomiest(
    candidates.where(permittedArrowDirections.contains),
    size,
    source,
    room,
  );
  return _placedOn(edge, size, source, room, overlap: canOverlapSource);
}

// The edge, of [edges], where the room leaves most of the popover and its
// arrow's strip, both centered on the source along it; the earliest on ties.
GlassPopoverArrowDirection _roomiest(
  Iterable<GlassPopoverArrowDirection> edges,
  Size size,
  Rect source,
  Rect room,
) {
  const arrow = PopoverTuning.arrowLength;
  // Two sides that keep the same differ by rounding as the source moves or
  // the window is resized, which must not turn the popover over: a
  // thousandth of a square point is no gain.
  const gain = 1e-3;
  var best = edges.first;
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
    if (area > most + gain) {
      most = area;
      best = edge;
    }
  }
  return best;
}

// The popover on [edge]: beside the source's edge, at most the arrow's length
// over it, where the room holds it there; else from the source's edge above or
// below it and from its middle beside it, squeezed into that room, or at its
// own size over the source with [overlap].
PopoverPlacement _placedOn(
  GlassPopoverArrowDirection edge,
  Size size,
  Rect source,
  Rect room, {
  required bool overlap,
}) {
  const arrow = PopoverTuning.arrowLength;
  final vertical =
      edge == GlassPopoverArrowDirection.down ||
      edge == GlassPopoverArrowDirection.up;
  // Whether the popover comes before its source along the arrow's axis.
  final before =
      edge == GlassPopoverArrowDirection.down ||
      edge == GlassPopoverArrowDirection.right;
  // Along the arrow's axis, and across it.
  final (low, high, start, end) = vertical
      ? (room.top, room.bottom, room.left, room.right)
      : (room.left, room.right, room.top, room.bottom);
  final (length, crossLength) = vertical
      ? (size.height, size.width)
      : (size.width, size.height);
  final center = vertical ? source.center.dx : source.center.dy;

  final near = switch (edge) {
    GlassPopoverArrowDirection.down => source.top - arrow,
    GlassPopoverArrowDirection.up => source.bottom + arrow,
    GlassPopoverArrowDirection.left => source.right + arrow,
    GlassPopoverArrowDirection.right => source.left - arrow,
  };
  final ideal = before ? near - length : near;
  var shown = length;
  var main = _within(ideal, low, high - length);
  if (length > high - low || (main - ideal).abs() > arrow) {
    // In the room, which a source under the keyboard lies out of.
    final from = _within(
      vertical
          ? near
          : before
          ? source.center.dx - arrow
          : source.center.dx + arrow,
      low,
      high,
    );
    final space = overlap
        ? high - low
        : before
        ? from - low
        : high - from;
    shown = math.min(length, math.max(0, space));
    main = _within(before ? from - shown : from, low, high - shown);
  }
  final crossShown = math.min<double>(crossLength, math.max(0, end - start));
  final cross = _within(center - crossShown / 2, start, end - crossShown);
  final inset = math.min(PopoverTuning.arrowCornerClearance, crossShown / 2);
  return PopoverPlacement(
    content: vertical
        ? Rect.fromLTWH(cross, main, crossShown, shown)
        : Rect.fromLTWH(main, cross, shown, crossShown),
    arrowDirection: edge,
    arrowCenter: _within(center, cross + inset, cross + crossShown - inset),
  );
}

// [value] no higher than [high] and no lower than [low], which wins where a
// room of no length, or a rounding, puts it above [high].
double _within(double value, double low, double high) =>
    math.max(low, math.min(value, high));
