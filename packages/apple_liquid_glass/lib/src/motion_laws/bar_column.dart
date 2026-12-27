import 'package:apple_liquid_glass/src/motion_laws/bar_frames.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_layout.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

/// The room iPhone Duo's column leaves its bars: the [left] side of the
/// groups, all [glassColumnWidth] wide, the [top] the first of them stands at
/// and the [bottom] the last one ends at.
@internal
@immutable
final class const GlassColumnRoom({
  required final double left,
  required final double top,
  required final double bottom,
}) {
  /// Creates the room.
  this;

  @override
  bool operator ==(Object other) =>
      other is GlassColumnRoom &&
      other.left == left &&
      other.top == top &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, bottom);

  @override
  String toString() => 'GlassColumnRoom($left, $top to $bottom)';
}

/// The space between iPhone Duo's column of bars and the window's edges, its
/// side and its bottom alike.
///
/// Measured on the iOS 27.2 simulator (fold passport, "The vertical bar
/// column").
@internal
const double glassColumnInset = 24;

/// How wide the groups of iPhone Duo's column are.
///
/// Measured on the iOS 27.2 simulator (fold passport, "The vertical bar
/// column").
@internal
const double glassColumnWidth = 48;

/// The groups of iPhone Duo's column in their places, and the ids of the
/// buttons that the menu of its ellipsis has, in the menu's order; none where
/// all have room.
@internal
typedef GlassColumnLayout = ({
  List<GlassBarCapsuleLayout> groups,
  List<Object> overflowed,
});

/// Lays out the groups of iPhone Duo's column in [room]: a navigation bar's one
/// under another from its top, the [fixed] ones that always stay (the back
/// button), the page's [leading] and its [trailing] ones, and the [toolbar]'s
/// up to its bottom, [GlassBarMetrics.groupGap] apart; the buttons of a group
/// stand one under another, each as round as a lone icon's.
///
/// What has no room goes into the menu of [more], which ends the trailing side
/// ([overflowGlassColumn]): the toolbar's first, then the trailing buttons by
/// [trailingPriorities] and last the leading ones, which the menu lists by
/// [leadingPriorities]. It stands on a glass of its own beside a button that is
/// [apart].
///
/// A row turned on its side, in the middle of [glassColumnWidth]: its lengths
/// are [layoutGlassBar]'s, but that a button is no longer than a lone icon's
/// whatever it shows, and that a fixed space parts two groups and moves neither
/// (NEAR, not measured: a space of a width).
///
/// Measured on the iOS 27.2 simulator (fold passport, "The vertical bar
/// column" and "Vertical bar knobs").
@internal
GlassColumnLayout layoutGlassColumn({
  required List<GlassBarCapsuleSpec> fixed,
  required List<GlassBarCapsuleSpec> leading,
  required List<GlassBarCapsuleSpec> trailing,
  required List<GlassBarCapsuleSpec> toolbar,
  required List<int> leadingPriorities,
  required List<int> trailingPriorities,
  required GlassBarButtonSpec more,
  required GlassColumnRoom room,
  required GlassBarMetrics metrics,
  Set<Object> apart = const {},
}) {
  final left = room.left + (glassColumnWidth - metrics.capsuleHeight) / 2;
  Rect turned(Rect rect) => Rect.fromLTWH(
    left + rect.top,
    rect.left,
    rect.height,
    rect.width,
  );
  List<GlassBarCapsuleSpec> round(List<GlassBarCapsuleSpec> run) => [
    for (final group in run)
      GlassBarCapsuleSpec([
        for (final button in group.buttons)
          GlassBarButtonSpec(button.id, 0, GlassBarButtonKind.icon),
      ]),
  ];
  final shown = overflowGlassColumn(
    fixed: round(fixed),
    leading: round(leading),
    trailing: round(trailing),
    toolbar: round(toolbar),
    leadingPriorities: leadingPriorities,
    trailingPriorities: trailingPriorities,
    more: more,
    length: room.bottom - room.top,
    metrics: metrics,
    apart: apart,
  );
  return (
    groups: [
      for (final group in layoutGlassBar(
        leading: round(shown.top),
        trailing: shown.toolbar,
        width: room.bottom,
        top: 0,
        leadingInset: room.top,
        trailingInset: 0,
        metrics: metrics,
      ))
        GlassBarCapsuleLayout(
          group.id,
          turned(group.rect),
          items: [
            for (final item in group.items)
              GlassBarItemLayout(item.id, turned(item.rect)),
          ],
          segment: group.segment,
          anonymous: group.anonymous,
        ),
    ],
    overflowed: shown.overflowed,
  );
}
