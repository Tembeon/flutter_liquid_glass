import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A list whose rows move, as the scroll view around it sees it ([ScrollBack]).
@internal
abstract interface class ScrollBackList() implements RenderSliver {
  /// How long the list is with its rows where they go.
  double get length;

  /// How much longer it is drawn, its last row on the way.
  double get lag;

  /// The part of the way back of the scroll that is on the springs of its rows.
  double get scrollLag;

  /// Gives the scroll [by] more of a way back on those springs.
  void addScrollLag(double by);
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

  // Where the scroll ended at the most as the way was last reckoned, or null
  // where it is to be reckoned anew.
  double? _end;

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
      math.min(around.view.offset.pixels, math.max(0, around.endOf(drawn))),
    );
    return back
      .._lists.add(list)
      .._follow(around, drawn)
      .._end = null;
  }

  void _finish() {
    _lists.clear();
    _backs[_view] = null;
  }

  double get _lag => _lists.fold(0, (sum, list) => sum + list.scrollLag);

  // How far the scroll could go with each list as long as [lengthOf] says.
  double _endWith(
    _Around around,
    double length,
    double Function(ScrollBackList list) lengthOf,
  ) {
    var end = around.endOf(length);
    for (final list in _lists) {
      if (identical(list, around.list)) continue;
      end += lengthOf(list) - (list.geometry?.scrollExtent ?? 0);
    }
    return math.max(0, end);
  }

  // Another has scrolled: the scroll goes back from there. Past the end it is
  // for the physics to take back.
  void _follow(_Around around, double drawn) {
    final end = _endWith(around, drawn, (list) => list.length + list.lag);
    final at = math.min(_view.offset.pixels, math.max<double>(_at, end));
    final by = at - _at;
    _at = at;
    if (by.abs() < precisionErrorTolerance) return;
    _to += by;
    _end = null;
  }

  /// How far the scroll goes in this frame, as a correction of its offset: the
  /// first list laid out makes it.
  ///
  /// Nothing takes it from a finger, a glide or the app.
  double step(ScrollBackList list) {
    final around = _Around.of(list);
    if (around == null) {
      _finish();
      return 0;
    }
    _follow(around, list.length + list.lag);
    final rests = !_lists.any(_isMoving);
    if (rests) _finish();
    final isScrolling = switch (_view.offset) {
      final ScrollPosition offset => offset.isScrollingNotifier.value,
      _ => false,
    };
    if (isScrolling) {
      _end = null;
      return 0;
    }
    final by = math.max(_to + _lag, math.min(_to, 0)) - _at;
    // Where the scroll goes to the end, that takes it the last of the way, and
    // so exactly there. A position does not notice an end this close.
    final isTaken =
        rests && _to == _end && -by >= Tolerance.defaultTolerance.distance;
    if (isTaken || by.abs() < precisionErrorTolerance) return 0;
    _at += by;
    return by;
  }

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

  /// How long [list] has to be for the scroll to stand where it is.
  double lengthFor(ScrollBackList list) => switch (_Around.of(list)) {
    final around? when _lists.contains(list) && !around.after.any(_isMoving) =>
      _at - around.endOf(0) + precisionErrorTolerance,
    _ => 0,
  };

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

  /// How long everything after it is.
  required final double rest,
}) {
  /// How far the scroll can go with the list [length] long.
  double endOf(double length) {
    final SliverConstraints(:precedingScrollExtent, :viewportMainAxisExtent) =
        list.constraints;
    return precedingScrollExtent +
        length +
        rest -
        viewportMainAxisExtent * (1 - view.anchor);
  }

  /// What is around [list], or null where its end does not end the scroll: it
  /// grows up from the center of the view, or a sliver after it fills what it
  /// leaves of the view.
  static _Around? of(ScrollBackList list) {
    if (list.constraints.growthDirection != GrowthDirection.forward) {
      return null;
    }
    final after = <ScrollBackList>[];
    var rest = 0.0;
    var isFilled = false;
    void look(RenderObject sliver) {
      switch (sliver) {
        case ScrollBackList():
          after.add(sliver);
        case RenderSliverFillRemaining() ||
            RenderSliverFillRemainingAndOverscroll() ||
            RenderSliverFillRemainingWithScrollable():
          isFilled = true;
        case RenderSliver():
          sliver.visitChildren(look);
      }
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
          rest += next.geometry?.scrollExtent ?? 0;
          look(next);
          next = row.childAfter(next);
        }
      }
      switch (above) {
        case RenderViewport():
          return isFilled
              ? null
              : _Around(list: list, view: above, after: after, rest: rest);
        case RenderSliverEdgeInsetsPadding(:final afterPadding):
          rest += afterPadding;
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
}
