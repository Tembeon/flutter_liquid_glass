import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion/widgets/slivers_before.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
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
/// the list's length is, until the list is scrolled back to its first row. A
/// jump to the end of the scroll view shows its end, whatever the rows there
/// turn out to be.
///
/// While all of it lies past what the scroll view keeps, it holds no row but
/// those kept alive, only its length: that of its rows as they were laid out,
/// or where they never were, of as many as high as those of the lists before
/// it. A [SliverList] always keeps one, so of a page of many lists most of what
/// builds with it is out of view. What shows stays in its place as the list
/// takes its rows up again and they turn out higher or lower, and as whole
/// slivers with a [key] come or go before it in a scroll view that is scrolled.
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

  /// Whether the list that lands a jump to the end of the scroll view lies in
  /// [sliver]: the last of these there, once all before it are laid out.
  ///
  /// For a sliver of yours that leaves its own as they are while they lie out
  /// of view: one in which the end lands is laid out all the same.
  static bool landsEndIn(RenderSliver sliver) {
    if (sliver is RenderSliverJumpList) return sliver._isLast;
    var lands = false;
    sliver.visitChildren(
      (child) => lands = lands || child is RenderSliver && landsEndIn(child),
    );
    return lands;
  }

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

  /// Whether the rows are those of the last layout, and stand where they go.
  bool get keepsRows => true;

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

  /// How much further along the last layout found the rows than they were. It
  /// asked the scroll view for the same correction where one of them shows,
  /// with which they stay in place.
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

  /// How much longer the list gets by rows that came or left while it holds
  /// none and lies before the view: what shows stays where it is once the
  /// scroll has gone as far.
  double takeRowsBefore() {
    final (length, known) = (_length, _known);
    if (!_rests || !_passed || length == null || known == null) return 0;
    if (constraints.scrollOffset < length) return 0;
    _length = known;
    _rows = rowCount!;
    return known - length;
  }

  /// How far the scroll has to go for the list to stay where it is in the view,
  /// as whole slivers came or went before it.
  double takeSliversBefore() => takeBefore(this);

  /// The same for [sliver], which holds the list.
  @protected
  double takeBefore(RenderSliver sliver) {
    final by = SliversBefore.takeAlong(sliver);
    if (by != 0) _Landing.on(this)?.end += by;
    return by;
  }

  @override
  void performLayout() {
    shifted = 0;
    if (takeSliversBefore() case final by when by != 0) {
      geometry = SliverGeometry(scrollOffsetCorrection: by);
      return;
    }
    final length = keepsRows && _rows == rowCount && _sizedFor == _size
        ? _length
        : null;
    // Once the last row has told the length, the rows change it, and not the
    // reckoning.
    var reckoned = _told && firstChild != null ? null : length;
    if (mayRest && _rest()) return _land(reckoned);
    if (leaps) _dropStrays();
    if (firstChild == null) {
      _takeUp();
    } else if (leaps && _leap()) {
      reckoned = length;
    }
    _rests = false;
    if (_walkBack() case final moved when moved != 0) return goAlong(moved);
    final ahead = _liesAhead && _sizedFor == _size ? _known : null;
    super.performLayout();
    final laid = geometry!;
    if (laid.scrollOffsetCorrection != null) return;
    _passed = false;
    if (ahead == null) {
      _tell(laid.scrollExtent);
    } else {
      // The first row, kept in any case, says less of the others than they did.
      _length = ahead;
      _rows = rowCount!;
      _told = false;
      geometry = SliverGeometry(scrollExtent: ahead, maxPaintExtent: ahead);
    }
    if (mayRest) _rest();
    _land(reckoned);
  }

  /// Scrolls along with the rows, which are [moved] further on than they were.
  @protected
  void goAlong(double moved) {
    shifted = moved;
    _Landing.on(this)?.end += moved;
    geometry = SliverGeometry(scrollOffsetCorrection: moved);
  }

  /// The rows before those laid out take up [by] more than they were reckoned
  /// to, and the list ends as much further along.
  @protected
  void lengthen(double by) {
    if (_length case final length?) _length = length + by;
  }

  // The list is laid out, and was [reckoned] so long before: at the end of the
  // scroll view the scroll goes along with what that was off.
  void _land(double? reckoned) {
    final length = _length;
    final off = length == null || reckoned == null ? 0.0 : length - reckoned;
    final landing = off == 0 ? _Landing.of(this) : _Landing.on(this);
    if (landing == null) return;
    landing.off += off;
    if (landing.off == 0 || !_isLast) return;
    final beyond = length == null
        ? 0.0
        : length - constraints.scrollOffset - constraints.remainingPaintExtent;
    final by = landing.settle(beyond: beyond);
    if (by != 0) geometry = SliverGeometry(scrollOffsetCorrection: by);
  }

  // Whether no other such list comes after it in the scroll view.
  bool get _isLast {
    bool isBefore(RenderObject sliver) {
      if (sliver is RenderSliverJumpList) return true;
      var found = false;
      sliver.visitChildren(
        (child) => found = found || child is RenderSliver && isBefore(child),
      );
      return found;
    }

    RenderObject? sliver = this;
    while (sliver is RenderSliver) {
      final above = sliver.parent;
      if (above
          case final ContainerRenderObjectMixin<
                RenderSliver,
                ContainerParentDataMixin<RenderSliver>
              >
              row) {
        var next = row.childAfter(sliver);
        while (next != null) {
          if (isBefore(next)) return false;
          next = row.childAfter(next);
        }
      }
      sliver = above;
    }
    return true;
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

  // Whether all of the list lies after what the scroll view keeps.
  bool get _liesAhead =>
      constraints.scrollOffset <= 0 &&
      constraints.remainingCacheExtent <= precisionErrorTolerance;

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

  // Where a change of the order left the rows with a gap longer than a leap,
  // or none of them a place, goes on with those that stand where the scroll
  // does, or with none: [RenderSliverList] would lay out all in the gap, or
  // every row from the first on.
  void _dropStrays() {
    final from = _from;
    final to = from + constraints.remainingCacheExtent;
    int? before;
    int? here;
    var (rows, sinceGap) = (0, 0);
    var (hasGap, hasPlace) = (false, false);
    for (var row = firstChild; row != null; row = childAfter(row)) {
      final place = _placeOf(row);
      final index = place.index!;
      if (before != null && index - before > _leapsPast) {
        hasGap = true;
        sinceGap = rows;
      }
      if (place.layoutOffset case final at?) {
        hasPlace = true;
        final end = at + (row.hasSize ? paintExtentOf(row) : 0);
        if (at <= to && end >= from) here ??= sinceGap;
      }
      before = index;
      rows++;
    }
    if (hasPlace && !hasGap) return;
    final strays = here ?? rows;
    if (strays == 0) return;
    childManager
      ..didStartLayout()
      ..setDidUnderflow(false);
    collectGarbage(strays, 0);
  }

  // Gives a list that holds no row the one to go on from, where that is not its
  // first.
  void _takeUp() {
    final (length, count) = (_known, rowCount);
    if (length == null || count == null) return;
    final each = length / count;
    if (!_isNearerEnd(0) && _from / each < _leapsPast) return;
    childManager
      ..didStartLayout()
      ..setDidUnderflow(false);
    _start(each, near: (0, 0));
  }

  // Whether the scroll stands nearer to the list's end than to [offset], or the
  // end shows.
  bool _isNearerEnd(double offset) {
    final length = _known;
    if (length == null || constraints.scrollOffset <= 0) return false;
    final from = _from;
    return length <= from + constraints.remainingCacheExtent ||
        length - from < (from - offset).abs();
  }

  // Lays out the first row of a list that holds none, the rows [each] high in
  // the mean: its last where its end shows or is near, so that the list stays
  // as long as it was said to be and what follows it where it is; else the one
  // that stands there, reckoned from that at the index and the offset [near].
  void _start(double each, {required (int, double) near}) {
    // A list that does not say how many rows it has may have no end: where it
    // ends before this one, the rows are laid out from the first on.
    final count = childManager.estimatedChildCount;
    final from = _from;
    final (index, offset) = near;
    if (count == null || !_isNearerEnd(offset)) {
      final rows = ((from - offset) / each).floor();
      final row = math.max(
        0,
        count == null ? index + rows : math.min(index + rows, count - 1),
      );
      addInitialChild(index: row, layoutOffset: offset + (row - index) * each);
      return;
    }
    final length = _known!;
    final after = (length - from - constraints.remainingCacheExtent) / each;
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
  // would put its first row at its start and what shows elsewhere. Where the
  // scroll has jumped past all the rows none shows that it would move: they go
  // to their places, and the scroll stays.
  double _walkBack() {
    final first = firstChild;
    if (first == null) return 0;
    var at = _placeOf(first).layoutOffset;
    if (at == null) return 0;
    final shows = !leaps || _shows;
    final from = _from;
    final box = constraints.asBoxConstraints();
    var length = 0.0;
    var rows = 0;
    // How tall a row is that takes room: one that leaves takes none, and says
    // nothing of the rows before it.
    var tall = 0.0;
    for (RenderBox? row = first; tall == 0 && row != null;) {
      if (row.hasSize) tall = paintExtentOf(row);
      row = childAfter(row);
    }
    bool goesOn(double at) =>
        indexOf(firstChild!) > 0 && (at > from || at <= 0 && tall == 0);
    if (goesOn(at)) {
      childManager
        ..didStartLayout()
        ..setDidUnderflow(false);
      while (goesOn(at!)) {
        final row = insertAndLayoutLeadingChild(box, parentUsesSize: true);
        if (row == null) break;
        final extent = paintExtentOf(row);
        length += extent;
        rows++;
        if (extent > 0) tall = extent;
        _placeOf(row).layoutOffset = at -= extent;
      }
    }
    final index = indexOf(firstChild!);
    if (index == 0 &&
        constraints.scrollOffset <= 0 &&
        at > -precisionErrorTolerance) {
      // The list starts where its first row does, to the last digit: what
      // rounding leaves of it [RenderSliverList] takes for a fault.
      _placeOf(firstChild!).layoutOffset = 0;
      return 0;
    }
    final double to;
    if (index == 0) {
      to = 0;
    } else if (at <= 0) {
      // No room is left for the rows before it.
      final each = length > 0 ? length / rows : tall;
      if (!shows && each > 0) {
        childManager
          ..didStartLayout()
          ..setDidUnderflow(false);
        collectGarbage(childCount, 0);
        _start(each, near: (0, 0));
        return 0;
      }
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
    lengthen(to - at);
    if (!shows) {
      shifted = to - at;
      return 0;
    }
    // No further back than the scroll view goes.
    return math.max(
      to - at,
      -constraints.precedingScrollExtent - constraints.scrollOffset,
    );
  }

  // Whether a row that is laid out shows where the scroll stands, or what
  // follows the list.
  bool get _shows {
    final from = constraints.scrollOffset;
    final to = from + constraints.remainingPaintExtent;
    final length = _length;
    if (length == null || length < to) return true;
    for (var row = firstChild; row != null; row = childAfter(row)) {
      final at = _placeOf(row).layoutOffset;
      if (at == null || !row.hasSize) continue;
      if (at < to && at + paintExtentOf(row) > from) return true;
    }
    return false;
  }

  // Where the scroll has gone far past the rows laid out, as by a jump to the
  // list's end, lays out the row that stands there by the mean height of those
  // it has. [RenderSliverList] lays out every row on its way, seconds of work
  // in a list of thousands; from the row given here it goes on as from its own,
  // and corrects the scroll offset at the list's first row if the estimate was
  // off.
  bool _leap() {
    var (first, last) = (firstChild, lastChild);
    while (first != null && _placeOf(first).layoutOffset == null) {
      first = childAfter(first);
    }
    if (first == null) return false;
    while (_placeOf(last!).layoutOffset == null) {
      last = childBefore(last);
    }
    final (start, end) = (_placeOf(first).layoutOffset!, _placeOf(last));
    final stop = end.layoutOffset! + (last.hasSize ? paintExtentOf(last) : 0);
    final index = indexOf(first);
    final laidOut = end.index! - index + (last.hasSize ? 1 : 0);
    if (laidOut == 0) return false;
    final each = (stop - start) / laidOut;
    if (each <= 0) return false;
    final from = _from;
    final to = from + constraints.remainingCacheExtent;
    final past = from > stop ? from - stop : start - to;
    if (past / each < _leapsPast) return false;
    childManager
      ..didStartLayout()
      ..setDidUnderflow(false);
    collectGarbage(childCount, 0);
    _start(
      each,
      near: from < (from - start).abs() ? (0, 0) : (index, start),
    );
    return true;
  }
}

// A scroll view in whose layout a list turned out longer or shorter than it was
// reckoned at. A scroll that went to the end of the content, by that reckoning,
// stands past its end then, or short of it: the last list takes it there.
final class _Landing._(final ScrollPosition _scroll) {
  static final _under = <ScrollPosition, _Landing>{};

  /// The one under way in the layout of the scroll view around [list].
  static _Landing? of(RenderSliverJumpList list) =>
      _under.isEmpty ? null : _under[_scrollOf(list)];

  /// The same, or a new one.
  static _Landing? on(RenderSliverJumpList list) {
    final scroll = _scrollOf(list);
    if (scroll == null) return null;
    if (_under.isEmpty) {
      // After the frame: a flag reset, the scroll landed in the frame's layout.
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => _under.clear(),
        debugLabel: 'SliverJumpList.landing',
      );
    }
    return _under[scroll] ??= _Landing._(scroll);
  }

  static ScrollPosition? _scrollOf(RenderSliverJumpList list) {
    if (list.constraints.growthDirection != GrowthDirection.forward) {
      return null;
    }
    return switch (RenderAbstractViewport.maybeOf(list)) {
      RenderViewportBase(:final ScrollPosition offset)
          when offset.hasContentDimensions =>
        offset,
      _ => null,
    };
  }

  /// Where the scroll ends, with the lists as they were reckoned but for those
  /// that [settle] has heard of.
  late double end = _scroll.maxScrollExtent;

  /// How much longer than reckoned the lists are that [settle] has yet to hear
  /// of.
  double off = 0;

  /// How far the scroll goes to stand at the end as it did, or not past it. One
  /// that stands past the end already was taken there by another sliver, which
  /// knows where it goes.
  ///
  /// The last list reaches [beyond] the view. Where that is further than the
  /// reckoning has it, as after a list on the move that is longer than it was,
  /// the scroll stands nowhere near the end, and goes nowhere: another step
  /// would show other rows, and have the lists reckon anew.
  double settle({required double beyond}) {
    final at = _scroll.pixels;
    final past = at - end;
    final isKnown = beyond + past <= off + precisionErrorTolerance;
    end = math.max(_scroll.minScrollExtent, end + off);
    final by = !isKnown || past > precisionErrorTolerance
        ? 0.0
        : past > -precisionErrorTolerance
        ? off
        : math.min<double>(0, end - at);
    off = 0;
    return by.abs() < precisionErrorTolerance
        ? 0
        : math.max(by, _scroll.minScrollExtent - at);
  }
}
