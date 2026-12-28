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
}) {
  /// Describes a bar that scrolls [extent] of itself away.
  this : assert(row <= extent, 'The row is a part of the extent.');

  /// What goes, and comes, at the start of the content alone.
  double get atStart => extent - row;

  /// How far the edge has risen for content [scrolled] so far.
  double riseAt(double scrolled) =>
      clampDouble(scrolled, 0, atStart + (rowAway?.value ?? 0));

  /// How much of the bar's row shows, 0 to 1.
  double get rowShown =>
      row <= 0 ? 1 : clampDouble(1 - (rowAway?.value ?? 0) / row, 0, 1);

  @override
  bool operator ==(Object other) =>
      other is TopBarCollapse &&
      other.extent == extent &&
      other.row == row &&
      identical(other.rowAway, rowAway);

  @override
  int get hashCode => Object.hash(extent, row, rowAway);
}
