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
/// While all of it lies past what the scroll view keeps, it holds no row but
/// those kept alive, only its length: that of its rows as they were laid out,
/// or where they never were, of as many as high as those of the lists before
/// it. A [SliverList] always keeps one, so of a page of many lists most of what
/// builds with it is out of view. What shows stays in its place as the list
/// takes its rows up again and they turn out higher or lower.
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
      )..textScaler = MediaQuery.textScalerOf(context);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSliverMultiBoxAdaptor renderObject,
  ) => (renderObject as RenderSliverJumpList)
    ..textScaler = MediaQuery.textScalerOf(context)
    ..rowsGiven();
}

/// The rows of a [SliverJumpList].
@internal
class RenderSliverJumpList({required super.childManager})
    extends RenderSliverList {
  /// Whether the next layout may start anew far from the rows laid out.
  bool get leaps => true;

  /// Whether the list may let go of its rows while all of it lies past what the
  /// scroll view keeps.
  bool get mayRest => true;

  /// How many rows take up the list's length, or null where that is not known.
  int? get rowCount => childManager.estimatedChildCount;

  /// The size of the text in the rows, by which they may be higher or lower.
  TextScaler get textScaler => _textScaler;
  TextScaler _textScaler = TextScaler.noScaling;
  set textScaler(TextScaler value) {
    if (value == _textScaler) return;
    _textScaler = value;
    if (_rests) markNeedsLayout();
  }

  /// Hears that the list was given its rows anew: without a row of them, no
  /// child tells it that there are more or fewer.
  void rowsGiven() {
    if (_rests && rowCount != _rows) markNeedsLayout();
  }

  /// How much further along the last layout found the rows than they were: the
  /// correction it asked the scroll view for, with which they stay in place.
  double shifted = 0;

  // The list's length as it was last laid out or reckoned, for how many rows,
  // and at which width and text size.
  double? _length;
  int _rows = 0;
  (double, TextScaler)? _sizedFor;

  // Whether the last row told the length, and not the mean of the others.
  bool _told = false;

  // Whether the list holds no row, all of it lying past what the scroll view
  // keeps; and whether it lies before it.
  bool _rests = false;
  bool _passed = false;

  /// Whether the list holds no row and lies after what the scroll view keeps.
  bool get restsAhead => _rests && !_passed;

  @override
  void performLayout() {
    shifted = 0;
    if (mayRest && _rest()) return;
    if (firstChild == null) {
      _takeUp();
    } else if (leaps) {
      _leap();
    }
    _rests = false;
    if (_walkBack() case final moved when moved != 0) {
      shifted = moved;
      geometry = SliverGeometry(scrollOffsetCorrection: moved);
      return;
    }
    super.performLayout();
    final laid = geometry!;
    if (laid.scrollOffsetCorrection != null) return;
    _passed = false;
    _tell(laid.scrollExtent);
    if (mayRest) _rest();
  }

  static SliverMultiBoxAdaptorParentData _placeOf(RenderBox row) =>
      row.parentData! as SliverMultiBoxAdaptorParentData;

  // The list places no row kept alive out of view, and one that a change moved
  // there has no place left: it is reckoned as far past the rows laid out as
  // rows of their mean height put it. By that the scroll view finds the focused
  // field in it as it is typed in, where the framework's lists throw.
  @override
  double? childScrollOffset(RenderObject child) {
    final at = super.childScrollOffset(child);
    final place = child.parentData! as SliverMultiBoxAdaptorParentData;
    if (at != null || !place.keptAlive) return at;
    final (first, last, index) = (firstChild, lastChild, place.index!);
    if (first != null && last != null) {
      final (from, to) = (_placeOf(first), _placeOf(last));
      if ((from.layoutOffset, to.layoutOffset) case (
        final start?,
        final end?,
      )) {
        final until = end + paintExtentOf(last);
        final each = (until - start) / (to.index! - from.index! + 1);
        return index < from.index!
            ? math.max(0, start - (from.index! - index) * each)
            : until + math.max(0, index - to.index! - 1) * each;
      }
    }
    final (length, count) = (_known, rowCount);
    return length == null || count == null ? 0 : length * index / count;
  }

  // Past this many rows between those laid out and those to show, the list
  // starts anew where it goes instead of laying out all it passes.
  static const int _leapsPast = 100;

  double get _from => math.max<double>(
    0,
    constraints.scrollOffset + constraints.cacheOrigin,
  );

  (double, TextScaler) get _size => (constraints.crossAxisExtent, _textScaler);

  // How long the list is by what it was: as long, for as many rows.
  double? get _known {
    final (length, count) = (_length, rowCount);
    if (length == null || count == null || _rows == 0) return null;
    final now = count == _rows ? length : length * count / _rows;
    return now > 0 ? now : null;
  }

  // Remembers what the rows laid out say of the list and of those like it.
  void _tell(double length) {
    final (first, last, count) = (firstChild, lastChild, rowCount);
    if (first == null || last == null || count == null || !length.isFinite) {
      _length = null;
      return;
    }
    final (from, to) = (_placeOf(first), _placeOf(last));
    _length = length;
    _rows = count;
    _sizedFor = _size;
    _told = to.index == childManager.childCount - 1;
    final each =
        (to.layoutOffset! + paintExtentOf(last) - from.layoutOffset!) /
        (to.index! - from.index! + 1);
    if (RenderAbstractViewport.maybeOf(this) case final view? when each > 0) {
      _heights[view] = (each: each, size: _size);
    }
  }

  // The mean height of the rows that a list of a scroll view last laid out.
  static final _heights = Expando<({double each, (double, TextScaler) size})>();

  // How long a list is that lies so far on that its rows are but reckoned
  // with: as many rows as it has, as high as those of the lists before it.
  double? get _reckoned {
    final (count, view) = (rowCount, RenderAbstractViewport.maybeOf(this));
    if (count == null || count == 0 || view is! RenderViewportBase) return null;
    final told = _heights[view];
    if (told == null || told.size != _size) return null;
    if (constraints.growthDirection != GrowthDirection.forward) return null;
    final ahead =
        constraints.precedingScrollExtent -
        view.offset.pixels -
        constraints.viewportMainAxisExtent;
    return ahead / told.each < _leapsPast ? null : count * told.each;
  }

  // Where all of the list lies past what the scroll view keeps, holds none of
  // its rows, only their length. [RenderSliverList] always keeps one, which
  // builds with every build of the list: in a list of many sections most of
  // what is built, and none of it seen.
  bool _rest() {
    final double length;
    final isPassed = constraints.scrollOffset > 0;
    if (isPassed) {
      final known = _known;
      if (known == null || _from < known) return false;
      if (!_told && !(_rests && _passed)) {
        // Nearer than a leap goes, the rows say where the next list starts.
        final last = lastChild;
        final at = last == null ? null : _placeOf(last).layoutOffset;
        final stop = at == null || !last!.hasSize
            ? 0
            : at + paintExtentOf(last);
        if ((_from - stop) * rowCount! / known < _leapsPast) return false;
      }
      length = known;
    } else {
      if (constraints.remainingCacheExtent > precisionErrorTolerance) {
        return false;
      }
      final holds = _sizedFor == _size;
      final known = (holds ? _known : null) ?? _reckoned;
      if (known == null) return false;
      length = known;
      if (!holds) _told = false;
      _sizedFor = _size;
    }
    _length = length;
    _rows = rowCount!;
    _rests = true;
    _passed = isPassed;
    childManager
      ..didStartLayout()
      ..setDidUnderflow(false);
    collectGarbage(childCount, 0);
    geometry = SliverGeometry(scrollExtent: length, maxPaintExtent: length);
    childManager.didFinishLayout();
    return true;
  }

  // Gives a list that holds no row the one to go on from: its last where the
  // scroll comes back to the end of it, so that what follows stays in its
  // place, or the one that stands far into it. None is its first.
  void _takeUp() {
    final (length, count) = (_known, rowCount);
    if (length == null || count == null) return;
    final from = _from;
    final to = from + constraints.remainingCacheExtent;
    final each = length / count;
    final isFromEnd =
        _rests &&
        _passed &&
        constraints.scrollOffset > 0 &&
        (length <= to || length - from < from);
    if (!isFromEnd && from / each < _leapsPast) return;
    childManager
      ..didStartLayout()
      ..setDidUnderflow(false);
    if (!isFromEnd) {
      final row = math.min((from / each).floor(), count - 1);
      addInitialChild(index: row, layoutOffset: row * each);
      return;
    }
    final after = (length - to) / each;
    final skipped = after < _leapsPast ? 0 : math.min(after.floor(), count - 1);
    final last = childManager.childCount - 1 - skipped;
    if (!addInitialChild(index: last)) return;
    final row = firstChild!
      ..layout(constraints.asBoxConstraints(), parentUsesSize: true);
    _placeOf(row).layoutOffset = length - skipped * each - paintExtentOf(row);
  }

  // Lays out the rows from the first one laid out back to where the scroll
  // comes to, and answers how far they lie from where the rows before them say.
  // Where the list was longer or shorter than reckoned, [RenderSliverList]
  // would put its first row at its start and what shows elsewhere.
  double _walkBack() {
    final first = firstChild;
    if (first == null) return 0;
    var at = _placeOf(first).layoutOffset;
    if (at == null) return 0;
    final from = _from;
    final box = constraints.asBoxConstraints();
    var length = 0.0;
    var rows = 0;
    if (at > from) {
      childManager
        ..didStartLayout()
        ..setDidUnderflow(false);
      while (at! > from && indexOf(firstChild!) > 0) {
        final row = insertAndLayoutLeadingChild(box, parentUsesSize: true);
        if (row == null) break;
        final extent = paintExtentOf(row);
        length += extent;
        rows++;
        _placeOf(row).layoutOffset = at -= extent;
      }
    }
    if (constraints.scrollOffset <= 0 && at > -precisionErrorTolerance) {
      // The list starts where its first row does, to the last digit: what
      // rounding leaves of it [RenderSliverList] takes for a fault.
      _placeOf(firstChild!).layoutOffset = 0;
      return 0;
    }
    final index = indexOf(firstChild!);
    final double to;
    if (index == 0) {
      to = 0;
    } else if (at <= 0) {
      // No room is left for the rows before it.
      final row = firstChild!;
      final each = rows > 0
          ? length / rows
          : (row.hasSize ? paintExtentOf(row) : 0.0);
      to = index * each;
    } else {
      return 0;
    }
    for (var row = firstChild; row != null; row = childAfter(row)) {
      final place = _placeOf(row);
      if (place.layoutOffset case final was?) {
        place.layoutOffset = was + to - at;
      }
    }
    _placeOf(firstChild!).layoutOffset = to;
    if ((to - at).abs() < precisionErrorTolerance) return 0;
    // The list ends as much further along or back.
    if (_length case final length?) _length = length + to - at;
    // No further back than the scroll view goes.
    return math.max(
      to - at,
      -constraints.precedingScrollExtent - constraints.scrollOffset,
    );
  }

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
    final from = _from;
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
