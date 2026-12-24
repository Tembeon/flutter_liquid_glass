import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A [SliverList] that a jump across thousands of rows does not lay out all of.
///
/// UIKit: the estimated row heights of a `UITableView`. Flutter: a
/// [SliverList], which builds every row between where the scroll was and where
/// it goes, as the End key or a drag of the scroll indicator asks it to, and
/// `SliverFixedExtentList`, for rows of one height known ahead.
///
/// Rows may be of any height. Where the scroll goes more than a hundred rows
/// past those it has laid out, it starts anew with the row that stands there by
/// the mean height of those it has, so a place that far away is an estimate, as
/// the list's length is, until the list is scrolled back to its first row.
///
/// ```dart
/// CustomScrollView(
///   slivers: [
///     SliverJumpList.builder(
///       itemCount: 5000,
///       itemBuilder: (context, index) => Text('Row $index'),
///     ),
///   ],
/// )
/// ```
///
/// See also:
///
///  * `SliverMotionList`, whose rows slide as they change, and which jumps as
///    this does.
///  * `GlassSliverListSection`, the rows of a card.
class SliverJumpList extends SliverList {
  /// Creates a list of the rows its `delegate` gives.
  const SliverJumpList({required super.delegate, super.key});

  /// Creates a list of the rows [itemBuilder] builds as they come into view.
  SliverJumpList.builder({
    required super.itemBuilder,
    super.key,
    super.itemCount,
    super.addAutomaticKeepAlives,
    super.addRepaintBoundaries,
    super.addSemanticIndexes,
  }) : super.builder();

  @override
  RenderSliverList createRenderObject(BuildContext context) =>
      RenderSliverJumpList(
        childManager: context as SliverMultiBoxAdaptorElement,
      );
}

/// The rows of a [SliverJumpList].
@internal
class RenderSliverJumpList({required super.childManager})
    extends RenderSliverList {
  /// Whether the next layout may start anew far from the rows laid out.
  bool get leaps => true;

  @override
  void performLayout() {
    if (leaps) _leap();
    super.performLayout();
  }

  static SliverMultiBoxAdaptorParentData _placeOf(RenderBox row) =>
      row.parentData! as SliverMultiBoxAdaptorParentData;

  // Past this many rows between those laid out and those to show, the list
  // starts anew where it goes instead of laying out all it passes.
  static const int _leapsPast = 100;

  // Where the scroll has gone far past the rows laid out, as by a jump to the
  // list's end, lays out the row that stands there by the mean height of those
  // it has. [RenderSliverList] lays out every row on its way, seconds of work
  // in a list of thousands; from the row given here it goes on as from its own,
  // and corrects the scroll offset at the list's first row if the estimate was
  // off.
  void _leap() {
    final (first, last) = (firstChild, lastChild);
    if (first == null || last == null) return;
    final (start, end) = (_placeOf(first).layoutOffset, _placeOf(last));
    if (start == null || end.layoutOffset == null) return;
    final stop = end.layoutOffset! + (last.hasSize ? paintExtentOf(last) : 0);
    final laidOut = end.index! - indexOf(first) + 1;
    final each = (stop - start) / laidOut;
    if (each <= 0) return;
    final from = math.max<double>(
      0,
      constraints.scrollOffset + constraints.cacheOrigin,
    );
    final to = from + constraints.remainingCacheExtent;
    final past = from > stop ? from - stop : start - to;
    if (past / each < _leapsPast) return;
    // Reckoned from the nearer of the list's start and the rows laid out.
    final (index, offset) = from < (from - start).abs()
        ? (0, 0.0)
        : (indexOf(first), start);
    final rows = ((from - offset) / each).floor();
    // A list that does not say how many rows it has may have no end: where it
    // ends before this one, the rows are laid out from the first on.
    final count = childManager.estimatedChildCount;
    final row = math.max(
      0,
      count == null ? index + rows : math.min(index + rows, count - 1),
    );
    childManager
      ..didStartLayout()
      ..setDidUnderflow(false);
    collectGarbage(childCount, 0);
    addInitialChild(index: row, layoutOffset: offset + (row - index) * each);
  }
}
