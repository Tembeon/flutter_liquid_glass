import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A list whose rows move, as the scroll view around it sees it ([ScrollBack]).
@internal
abstract interface class ScrollBackList() implements RenderSliver {
  /// How long the list is with its rows where they go.
  double get length;

  /// How much longer it is drawn, its last row on the way, or its end held for
  /// what fills the view after it ([ScrollBack.holdOf]).
  double get lag;

  /// The part of the way back of the scroll that is on the springs of its rows.
  double get scrollLag;

  /// Gives the scroll [by] more of a way back on those springs.
  void addScrollLag(double by);

  /// Takes what is left of it from them: none of it is under way any more.
  void dropScrollLag();
}

/// The scroll of a scroll view on its way back, since rows left that it stood
/// over.
///
/// It goes on the springs of the rows, as `UITableView` animates its content
/// offset with them. The end of the content alone would hold it until it has
/// come into view, and take it to the start of content that is now shorter than
/// the view in the first frames of a long way.
///
/// A scroll view has one, whichever of its lists change: where the scroll goes
/// follows from all of them, and each has on its springs what its own change
/// added to the way.
@internal
final class ScrollBack._(final RenderViewport _view, var double _at) {
  static final _backs = Expando<ScrollBack>();

  // Where the scroll goes, from [_at], where it stands.
  late double _to = _at;

  // Nearer than this to where it goes the scroll is back, and the end of a list
  // there: what is left does not show.
  static const double _near = 0.5;

  // Where the scroll ended at the most as the way was last reckoned, or null
  // where it is to be reckoned anew.
  double? _end;

  // Whether a finger, a glide or the app has the scroll, or has just moved it:
  // what is left of the way is then from where it stands.
  bool _isTaken = false;

  // What moves the scroll, heard as another does: a layout that corrects it
  // tells nobody.
  ViewportOffset? _offset;

  final Set<ScrollBackList> _lists = {};

  /// The one under way in the scroll view around [list].
  static ScrollBack? of(ScrollBackList list) {
    var above = list.parent;
    while (above is RenderSliver) {
      above = above.parent;
    }
    return above is RenderViewport ? _backs[above] : null;
  }

  /// The rows of [list] change, which was drawn [drawn] long: [settle] says
  /// what way back that gives the scroll. Null where the end of the list does
  /// not end the scroll.
  static ScrollBack? start(ScrollBackList list, {required double drawn}) {
    final around = _Around.of(list);
    if (around == null) return null;
    final back = _backs[around.view] ??= ScrollBack._(
      around.view,
      math.min(around.view.offset.pixels, around.endOf(drawn)),
    );
    return back
      .._lists.add(list)
      .._follow(around, drawn)
      .._end = null;
  }

  /// How much of [by] the scroll goes along with the rows of [list] as it gets
  /// that much longer before the view, so that all that shows stays.
  ///
  /// What fills the view after the list gives way to it, and grows as it gets
  /// shorter: what follows that stands where it is. Going along would move it
  /// in one frame, by what the filling takes up, and may leave the scroll past
  /// its end: the rows make room there as they do in the view.
  static double takesAlong(ScrollBackList list, double by) {
    if (by.abs() < precisionErrorTolerance) return 0;
    final around = _Around.of(list);
    if (around == null || around.filling == null) return by;
    final reach = around.reachOf(list.length + list.lag);
    final past =
        math.max(reach, _backs[around.view]?._at ?? reach) - around.filledEnd;
    if (by > 0) return past < -precisionErrorTolerance ? 0 : by;
    return past < precisionErrorTolerance ? 0 : math.max(by, -past);
  }

  void _finish() {
    _lists.clear();
    if (identical(_backs[_view], this)) _backs[_view] = null;
    _offset?.removeListener(_take);
    _offset = null;
  }

  void _take() => _isTaken = true;

  double get _lag => _lists.fold(0, (sum, list) => sum + list.scrollLag);

  // How far the content reaches past the view with each list as long as
  // [lengthOf] says, and nothing filling the view.
  double _reachWith(
    _Around around,
    double length,
    double Function(ScrollBackList list) lengthOf,
  ) {
    var reach = around.reachOf(length);
    for (final list in _lists) {
      if (identical(list, around.list)) continue;
      reach += lengthOf(list) - _Around.lengthIn(list);
    }
    return reach;
  }

  // How far the scroll could go so.
  double _endWith(
    _Around around,
    double length,
    double Function(ScrollBackList list) lengthOf,
  ) => math.max(around.filledEnd, _reachWith(around, length, lengthOf));

  // Another has scrolled: the scroll goes back from there. Past the end it is
  // for the physics to take back, but for the room [roomFor] leaves past it and
  // what rounding adds to that.
  void _follow(_Around around, double drawn) {
    if (!identical(_offset, _view.offset)) {
      _offset?.removeListener(_take);
      _offset = _view.offset..addListener(_take);
    }
    final end = _endWith(around, drawn, (list) => list.length + list.lag);
    final at = math.min(
      _view.offset.pixels,
      math.max<double>(_at, end) + 2 * precisionErrorTolerance,
    );
    final by = at - _at;
    _at = at;
    if (by.abs() < precisionErrorTolerance) return;
    _to += by;
    _end = null;
  }

  /// Takes up where the scroll stands as [list] is laid out: what is laid out
  /// before it may have corrected that.
  void follow(ScrollBackList list) {
    final around = _Around.of(list);
    if (around == null || !_lists.any(_isMoving)) return _finish();
    _follow(around, list.length + list.lag);
  }

  /// Takes the scroll as far as the springs of the rows have come, before the
  /// frame is laid out.
  ///
  /// Nothing takes it from a finger, a glide or the app.
  void step() {
    final around = _lists.isEmpty ? null : _Around.of(_first);
    if (around == null) return _finish();
    _follow(around, around.list.length + around.list.lag);
    final rests = !_lists.any(_isMoving);
    if (rests) _finish();
    if (_view.offset case final ScrollPosition offset
        when offset.isScrollingNotifier.value) {
      _isTaken = true;
    }
    if (_isTaken) return;
    final lag = _lag;
    final isBack = around.endWaits && lag.abs() < _near;
    final by = math.max(isBack ? _to : _to + lag, math.min(_to, 0)) - _at;
    // Where the scroll goes to the end, that takes it the last of the way, and
    // so exactly there. A position does not notice an end this close.
    final isAtEnd =
        rests && _to == _end && -by >= Tolerance.defaultTolerance.distance;
    if (isAtEnd || by.abs() < precisionErrorTolerance) return;
    _at += by;
    _view.offset.correctBy(by);
  }

  // The first of the lists in the scroll view.
  ScrollBackList get _first => _lists.reduce(
    (one, other) =>
        other.constraints.precedingScrollExtent <
            one.constraints.precedingScrollExtent
        ? other
        : one,
  );

  /// The same for the one under way in [view], if any.
  static void along(RenderViewport view, double by) => _backs[view]?.shift(by);

  /// The content moves by [by] under the scroll, and the scroll with it.
  void shift(double by) {
    _at += by;
    _to += by;
    _end = null;
  }

  /// Reckons where the scroll goes, now that the length of [list] is known, and
  /// gives [list] what that adds to the way.
  void settle(ScrollBackList list) {
    final around = _lists.contains(list) ? _Around.of(list) : null;
    if (around == null) return;
    if (_isTaken) {
      _isTaken = false;
      _end = null;
      for (final list in _lists) {
        list.dropScrollLag();
      }
    }
    final end = _endWith(around, list.length, (list) => list.length);
    if (_end case final last?
        when (end - last).abs() < precisionErrorTolerance) {
      return;
    }
    _end = end;
    _to = math.min(_at, end);
    final by = _at - _to - _lag;
    if (by.abs() > precisionErrorTolerance) list.addScrollLag(by);
  }

  /// How long [list] has to be for the scroll to stand where it is, and how
  /// long it is drawn at least, held [spare] longer than its rows ([holdOf]):
  /// what fills the view after it then ends with the view, also while a finger
  /// has the scroll.
  ({double scrolled, double drawn}) roomFor(
    ScrollBackList list,
    double spare,
  ) {
    final around = _aroundLast(list);
    if (around == null) return (scrolled: 0, drawn: 0);
    final length = math.max(_at, around.filledEnd) - around.reachOf(0);
    final isOnItsWay = _at - around.filledEnd > precisionErrorTolerance;
    return (
      scrolled: isOnItsWay ? length + precisionErrorTolerance : 0,
      drawn: around.endWaits && (isOnItsWay || spare != 0)
          ? math.max(0, length)
          : 0,
    );
  }

  /// How much longer than its rows [list] is held until the scroll is back,
  /// which has been [spare] so far, and the [ScrollBackList.lag] it goes on
  /// from to its last row, once both are there.
  ///
  /// A [RenderSliverFillRemaining] after it is as long as what the list leaves
  /// of the view, so the scroll has nowhere to stand once that has begun to
  /// grow: the end of the list goes to where the view ends with the shortest
  /// of it, and waits.
  ({double spare, double? from}) holdOf(ScrollBackList list, double spare) {
    const none = (spare: 0.0, from: null);
    final around = _aroundLast(list);
    if (around == null || !around.endWaits) return none;
    final isBack = _at - _to < _near;
    if (isBack && spare == 0) return none;
    final reach = _reachWith(around, list.length, (list) => list.length);
    final short = math.max<double>(0, around.filledEnd - reach);
    if ((short - spare).abs() > precisionErrorTolerance) {
      return (spare: short, from: null);
    }
    final left = _lists.fold(-spare, (sum, list) => sum + list.lag);
    return isBack && left < _near
        ? (spare: 0, from: around.filledEnd - around.reachOf(list.length))
        : (spare: spare, from: null);
  }

  // What is around [list] where it is the last that moves, or null.
  _Around? _aroundLast(ScrollBackList list) {
    if (!_lists.contains(list)) return null;
    final around = _Around.of(list);
    return around == null || around.after.any(_isMoving) ? null : around;
  }

  bool _isMoving(ScrollBackList list) =>
      _lists.contains(list) && (list.lag != 0 || list.scrollLag != 0);

  /// [list] goes from the scroll view.
  void leave(ScrollBackList list) {
    if (!_lists.remove(list)) return;
    _to += list.scrollLag;
    if (_lists.isEmpty) _finish();
  }
}

/// What a scroll view shows beside a list.
class const _Around({
  required final ScrollBackList list,
  required final RenderViewport view,

  /// The lists after it.
  required final List<ScrollBackList> after,

  /// How long everything after it is, what fills the view with it as short as
  /// it gets.
  required final double rest,

  /// What fills the view after it, or null.
  required final RenderSliverSingleBoxAdapter? filling,

  /// How long what comes after [filling] is.
  required final double past,
}) {
  double get _length =>
      list.constraints.viewportMainAxisExtent * (1 - view.anchor);

  /// How far the content reaches past the view with the list [length] long and
  /// nothing filling the view.
  double reachOf(double length) =>
      list.constraints.precedingScrollExtent + length + rest - _length;

  /// How far the scroll can go in content shorter than the view.
  double get filledEnd => filling == null
      ? 0
      : list.constraints.viewportMainAxisExtent + past - _length;

  /// How far the scroll can go with the list [length] long.
  double endOf(double length) => math.max(filledEnd, reachOf(length));

  /// Whether the end of the list waits until the scroll is back: [filling] is
  /// as long as what the list leaves of the view, while one that fills the
  /// overscroll reaches to the end of the view wherever it starts.
  bool get endWaits => filling is RenderSliverFillRemaining;

  /// What is around [list], or null where its end does not end the scroll: it
  /// grows up from the center of the view.
  static _Around? of(ScrollBackList list) {
    if (list.constraints.growthDirection != GrowthDirection.forward) {
      return null;
    }
    final after = <ScrollBackList>[];
    RenderSliverSingleBoxAdapter? filling;
    void look(RenderObject sliver) {
      switch (sliver) {
        case ScrollBackList():
          after.add(sliver);
        case RenderSliverFillRemaining() ||
            RenderSliverFillRemainingAndOverscroll():
          filling ??= sliver as RenderSliverSingleBoxAdapter;
        case RenderSliver():
          sliver.visitChildren(look);
      }
    }

    var rest = 0.0;
    var past = 0.0;
    void add(double length) {
      rest += length;
      if (filling != null) past += length;
    }

    RenderObject sliver = list;
    for (;;) {
      final above = sliver.parent;
      if (above
          case final ContainerRenderObjectMixin<
                RenderSliver,
                ContainerParentDataMixin<RenderSliver>
              >
              row &&
              (RenderViewport() || RenderSliverMainAxisGroup())) {
        var next = row.childAfter(sliver as RenderSliver);
        while (next != null) {
          add(lengthIn(next));
          final filled = filling;
          look(next);
          if (filling case final filling? when filled == null) {
            rest +=
                _shortestOf(filling, list.constraints) -
                (filling.geometry?.scrollExtent ?? 0);
            past = _afterIn(next, filling);
          }
          next = row.childAfter(next);
        }
      }
      switch (above) {
        case RenderViewport():
          return _Around(
            list: list,
            view: above,
            after: after,
            rest: rest,
            filling: filling,
            past: past,
          );
        case RenderSliverEdgeInsetsPadding(:final afterPadding):
          add(afterPadding);
        case RenderSliverMainAxisGroup():
          break;
        case ContainerRenderObjectMixin():
          return null;
        case RenderSliver():
          break;
        case _:
          return null;
      }
      sliver = above!;
    }
  }

  /// How long [sliver] is in the scroll view. One that has just asked the
  /// scroll to go along with it says nothing of it until it is laid out again.
  static double lengthIn(RenderSliver sliver) {
    final geometry = sliver.geometry;
    if (geometry == null) return 0;
    if (geometry.scrollOffsetCorrection == null) return geometry.scrollExtent;
    if (sliver case final ScrollBackList list) return list.length + list.lag;
    var length = sliver is RenderSliverEdgeInsetsPadding
        ? sliver.mainAxisPadding
        : 0.0;
    sliver.visitChildren((child) {
      if (child is RenderSliver) length += lengthIn(child);
    });
    return length;
  }

  // How long [filling] is with nothing of the view left to it: as its child. It
  // is yet to be laid out where it came with the change, beside [list].
  static double _shortestOf(
    RenderSliverSingleBoxAdapter filling,
    SliverConstraints list,
  ) {
    final child = filling.child;
    if (child == null) return 0;
    final SliverConstraints(:axis, :crossAxisExtent) = filling.geometry == null
        ? list
        : filling.constraints;
    return switch (axis) {
      .horizontal => child.getMaxIntrinsicWidth(crossAxisExtent),
      .vertical => child.getMaxIntrinsicHeight(crossAxisExtent),
    };
  }

  // How long what comes after [filling] in [outer] is, itself or around it.
  static double _afterIn(
    RenderSliver outer,
    RenderSliverSingleBoxAdapter filling,
  ) {
    final (around, laid) = (outer.geometry, filling.geometry);
    if (around == null || laid == null) return 0;
    return around.scrollExtent -
        laid.scrollExtent -
        filling.constraints.precedingScrollExtent +
        outer.constraints.precedingScrollExtent;
  }
}
