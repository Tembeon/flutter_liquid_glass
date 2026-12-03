import 'dart:math' as math;

import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

/// The edge of a popover that points at its source.
enum PopoverArrowDirection {
  /// The popover sits above its source; the arrow points down.
  down,

  /// The popover sits below its source; the arrow points up.
  up,

  /// The popover sits to the right of its source; the arrow points left.
  left,

  /// The popover sits to the left of its source; the arrow points right.
  right;

  /// Every direction, so the popover may sit on any side of its source
  /// (UIKit `UIPopoverArrowDirection.any`).
  static const Set<PopoverArrowDirection> any = {down, up, left, right};
}

/// Where a popover sits relative to its source, as UIKit places an action
/// sheet presented from a source view on iOS 27.
@immutable
class PopoverPlacement {
  /// Creates a placement.
  const PopoverPlacement({
    required this.content,
    required this.arrowDirection,
    required this.arrowCenter,
  });

  /// The popover's content box, without the arrow.
  final Rect content;

  /// The content edge the arrow sits on.
  final PopoverArrowDirection arrowDirection;

  /// The arrow's center along [arrowDirection], in the same coordinates as
  /// [content].
  final double arrowCenter;

  /// The tip of the arrow: the point the popover grows out of and shrinks
  /// back into.
  Offset get anchor => switch (arrowDirection) {
    PopoverArrowDirection.down => Offset(
      arrowCenter,
      content.bottom + PopoverTuning.arrowLength,
    ),
    PopoverArrowDirection.up => Offset(
      arrowCenter,
      content.top - PopoverTuning.arrowLength,
    ),
    PopoverArrowDirection.left => Offset(
      content.left - PopoverTuning.arrowLength,
      arrowCenter,
    ),
    PopoverArrowDirection.right => Offset(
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

/// The measured tuning of an iOS 27 popover (measured on an action sheet
/// presented from a source view).
@internal
abstract final class PopoverTuning {
  /// The spring a popover presents on: a CASpringAnimation of stiffness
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

  /// How far beyond [arrowBase] on each side the fillet between the
  /// content's edge and the arrow's side starts, so the arrow leaves the
  /// edge over `arrowBase + 2 * arrowFilletReach` (37): read from the path
  /// UIKit draws.
  static const double arrowFilletReach = 5.5;

  /// The least distance from the arrow's center at which a corner next to
  /// the arrow ends: half of [arrowBase] plus 3. A corner that would reach
  /// closer is drawn smaller, as UIKit draws it.
  static const double arrowCornerGap = arrowBase / 2 + 3;

  /// The nearest the arrow's center comes to a corner of the content. A
  /// placement that would push the arrow closer is not taken.
  ///
  /// Fitted to the 15 simulator placements. UIKit pins an arrow whose center
  /// comes within 49 of a side (an offset past 71 from the center of a 240 wide
  /// popover) and draws it into the corner; [placePopover] never asks for that
  /// shape.
  static const double arrowCornerClearance = 48;
}

/// The motion of an iOS 27 popover: one progress that scales the popover
/// about its arrow tip from [PopoverTuning.hiddenScale] and fades it
/// in on [PopoverTuning.presentSpring], and shrinks and fades it back
/// on [PopoverTuning.dismissSpring].
///
/// Under Reduce Motion (the motion's [Motion.traits]) the popover keeps its
/// size and only fades, on the same springs. UIKit's popover animation uses the
/// identity transform instead of its shrink under Reduce Motion.
///
/// Android's predictive back runs the dismissal under the finger: the
/// popover shrinks into its arrow and fades with the gesture's progress,
/// a commit finishes on [PopoverTuning.dismissSpring] from the gesture's
/// velocity, and a cancel springs back on [PopoverTuning.presentSpring].
/// Android has no popover of iOS's to measure, so this is the dismissal's
/// own path, not a recording.
final class PopoverMotion extends PresentedProgress {
  /// Creates the motion of a popover that is not shown yet, on [clock].
  PopoverMotion({this.hiddenScale = PopoverTuning.hiddenScale, super.clock})
    : super(
        openSpring: PopoverTuning.presentSpring,
        leaveSpring: PopoverTuning.dismissSpring,
        restDistance: _rest,
      );

  /// The scale of the hidden popover.
  final double hiddenScale;

  /// The space a popover keeps from the screen's sides, which
  /// [placePopover] keeps and a host leaves out of the width it offers the
  /// content.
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
/// Each side of the source is a candidate in the order above, below, then
/// the trailing and the leading side: the popover centers on the source
/// along that side, then slides as little as it must to stay
/// [PopoverMotion.margin] from the screen's sides and inside
/// [padding] (the safe area, keyboard included). Toward the source it may
/// slide by up to the arrow's length, so the arrow tip overlaps the
/// source a little rather than the popover changing sides. A side where
/// that is not enough is skipped, and so is one where the slide would
/// bring the arrow, which stays on the source's center, within
/// [PopoverTuning.arrowCornerClearance] of a corner. Of the rest the
/// one that slides least in total wins, earlier candidates on ties. When
/// no side works the popover goes above or below, where there is more
/// room. Only the sides in [permitted] are tried (UIKit
/// `permittedArrowDirections`, every side by default); when it holds
/// neither above nor below, the fallback goes left or right instead.
///
/// Checked against 15 placements on the iOS 27 simulator.
PopoverPlacement placePopover({
  required Size size,
  required Rect source,
  required Size screen,
  EdgeInsets padding = EdgeInsets.zero,
  TextDirection textDirection = TextDirection.ltr,
  Set<PopoverArrowDirection> permitted = PopoverArrowDirection.any,
}) {
  assert(permitted.isNotEmpty, 'at least one permitted arrow direction');
  const margin = PopoverMotion.margin;
  final room = (
    left: margin + padding.left,
    right: screen.width - margin - padding.right,
    top: padding.top,
    bottom: screen.height - padding.bottom,
  );
  final candidates = textDirection == TextDirection.ltr
      ? const [
          PopoverArrowDirection.down,
          PopoverArrowDirection.up,
          PopoverArrowDirection.left,
          PopoverArrowDirection.right,
        ]
      : const [
          PopoverArrowDirection.down,
          PopoverArrowDirection.up,
          PopoverArrowDirection.right,
          PopoverArrowDirection.left,
        ];
  return _leastShifted(
        candidates.where(permitted.contains),
        size,
        source,
        room,
      ) ??
      (permitted.contains(PopoverArrowDirection.down) ||
              permitted.contains(PopoverArrowDirection.up)
          ? _aboveOrBelow(size, source, room, permitted)
          : _besideSource(size, source, room, permitted));
}

/// The room a popover may take: its sides, top and bottom on the screen.
typedef _Room = ({double left, double right, double top, double bottom});

// The popover on the edge, of [edges], that fits with the arrow on the
// source and moves it least: along its main axis, the one the arrow
// points along, by at most the arrow's length, and across it while the
// arrow keeps clear of the corners; null where none fits.
PopoverPlacement? _leastShifted(
  Iterable<PopoverArrowDirection> edges,
  Size size,
  Rect source,
  _Room room,
) {
  const arrow = PopoverTuning.arrowLength;
  const clearance = PopoverTuning.arrowCornerClearance;
  PopoverPlacement? best;
  var bestShift = double.infinity;
  for (final edge in edges) {
    final vertical =
        edge == PopoverArrowDirection.down || edge == PopoverArrowDirection.up;
    final double ideal;
    final double low;
    final double high;
    final double center;
    final double start;
    final double end;
    final double length;
    final double crossLength;
    if (vertical) {
      ideal = edge == PopoverArrowDirection.down
          ? source.top - arrow - size.height
          : source.bottom + arrow;
      low = room.top;
      high = room.bottom;
      length = size.height;
      start = room.left;
      end = room.right;
      center = source.center.dx;
      crossLength = size.width;
    } else {
      ideal = edge == PopoverArrowDirection.right
          ? source.left - arrow - size.width
          : source.right + arrow;
      low = room.left;
      high = room.right;
      length = size.width;
      start = room.top;
      end = room.bottom;
      center = source.center.dy;
      crossLength = size.height;
    }
    if (high - low < length || end - start < crossLength) continue;
    final main = ideal.clamp(low, high - length);
    final slide = (main - ideal).abs();
    if (slide > arrow) continue;
    final crossIdeal = center - crossLength / 2;
    final cross = crossIdeal.clamp(start, end - crossLength);
    if (center - cross < clearance ||
        cross + crossLength - center < clearance) {
      continue;
    }
    final shift = slide + (cross - crossIdeal).abs();
    if (shift < bestShift) {
      bestShift = shift;
      best = _placement(edge, size, main: main, cross: cross, center: center);
    }
  }
  return best;
}

// Where no edge fits and the arrow may only point sideways: the popover
// beside the source on the side with more room, pressed into the room.
PopoverPlacement _besideSource(
  Size size,
  Rect source,
  _Room room,
  Set<PopoverArrowDirection> permitted,
) {
  const arrow = PopoverTuning.arrowLength;
  const clearance = PopoverTuning.arrowCornerClearance;
  final (:left, :right, :top, :bottom) = room;
  final before = source.left - left;
  final after = right - source.right;
  final edge = switch ((
    permitted.contains(PopoverArrowDirection.right),
    permitted.contains(PopoverArrowDirection.left),
  )) {
    (true, true) =>
      before >= after
          ? PopoverArrowDirection.right
          : PopoverArrowDirection.left,
    (true, false) => PopoverArrowDirection.right,
    _ => PopoverArrowDirection.left,
  };
  final x = edge == PopoverArrowDirection.right
      ? math.max(left, source.left - arrow - size.width)
      : math.min(right - size.width, source.right + arrow);
  final y = (source.center.dy - size.height / 2)
      .clamp(top, math.max(top, bottom - size.height))
      .toDouble();
  final inset = math.min(clearance, size.height / 2);
  final center = source.center.dy.clamp(y + inset, y + size.height - inset);
  return _placement(
    edge,
    size,
    main: x.clamp(left, math.max(left, right - size.width)),
    cross: y,
    center: center,
  );
}

// Where no edge fits and the arrow may point up or down: the popover above
// or below the source, by the room on each side, pressed into the room.
PopoverPlacement _aboveOrBelow(
  Size size,
  Rect source,
  _Room room,
  Set<PopoverArrowDirection> permitted,
) {
  const arrow = PopoverTuning.arrowLength;
  const clearance = PopoverTuning.arrowCornerClearance;
  final (:left, :right, :top, :bottom) = room;
  final canDown = permitted.contains(PopoverArrowDirection.down);
  final canUp = permitted.contains(PopoverArrowDirection.up);
  final above = source.top - top;
  final below = bottom - source.bottom;
  final edge = canDown && (above >= below || !canUp)
      ? PopoverArrowDirection.down
      : PopoverArrowDirection.up;
  final x = (source.center.dx - size.width / 2)
      .clamp(left, math.max(left, right - size.width))
      .toDouble();
  final y = edge == PopoverArrowDirection.down
      ? math.max(top, source.top - arrow - size.height)
      : math.min(bottom - size.height, source.bottom + arrow);
  final inset = math.min(clearance, size.width / 2);
  final center = source.center.dx.clamp(x + inset, x + size.width - inset);
  return _placement(
    edge,
    size,
    main: y.clamp(top, math.max(top, bottom - size.height)),
    cross: x,
    center: center,
  );
}

// A popover of [size] on [edge]: [main] along the axis the arrow points,
// [cross] across it, the arrow centered at [center].
PopoverPlacement _placement(
  PopoverArrowDirection edge,
  Size size, {
  required double main,
  required double cross,
  required double center,
}) {
  final vertical =
      edge == PopoverArrowDirection.down || edge == PopoverArrowDirection.up;
  final content = vertical
      ? Rect.fromLTWH(cross, main, size.width, size.height)
      : Rect.fromLTWH(main, cross, size.width, size.height);
  return PopoverPlacement(
    content: content,
    arrowDirection: edge,
    arrowCenter: center,
  );
}
