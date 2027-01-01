import 'package:apple_liquid_glass/src/motion_laws/row_scroll_motion.dart';
import 'package:flutter/foundation.dart';

/// How the far edge of a page's top bar rises as the content scrolls, before
/// the content passes under it.
@internal
@immutable
final class const TopBarCollapse({
  /// How far it rises in all: by what the bar scrolls away.
  final double extent = 0,

  /// The part of [extent] that goes last and may come back over scrolled
  /// content, as the navigation row beside iPhone Duo's column does.
  final double row = 0,

  /// How far that part is away, up to [row]; null where it is 0.
  final ValueListenable<double>? rowAway,

  /// The edge effect under that part as it comes back; null where [rowAway] is.
  final ValueListenable<RowEdge>? rowEdge,
}) {
  /// Describes a bar that scrolls [extent] of itself away.
  this
    : assert(row <= extent, 'The row is a part of the extent.'),
      assert(
        (rowAway == null) == (rowEdge == null),
        'A row that comes back has an edge.',
      );

  /// What goes, and comes, at the start of the content alone.
  double get atStart => extent - row;

  /// How far the edge has risen for content [scrolled] so far.
  double riseAt(double scrolled) =>
      clampDouble(scrolled, 0, atStart + (rowAway?.value ?? 0));

  @override
  bool operator ==(Object other) =>
      other is TopBarCollapse &&
      other.extent == extent &&
      other.row == row &&
      identical(other.rowAway, rowAway) &&
      identical(other.rowEdge, rowEdge);

  @override
  int get hashCode => Object.hash(extent, row, rowAway, rowEdge);
}
