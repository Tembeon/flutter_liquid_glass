import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion/animation/layout.dart';
import 'package:apple_liquid_glass/src/motion/animation/motion.dart'
    show MotionSelect;
import 'package:apple_liquid_glass/src/motion/animation/selection.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/list_order/list_order.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drawn.dart';
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/layout_item.dart';
import 'package:apple_liquid_glass/src/motion/widgets/resolve.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scroll.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scroll_back.dart';
import 'package:apple_liquid_glass/src/motion/widgets/sliver_jump_list.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A lazy list that animates whatever a change of its data did to its
/// rows: the sliver counterpart of `MotionLayout`.
///
/// UIKit: `UITableView.performBatchUpdates`. SwiftUI: a `List` under
/// `withAnimation`. Flutter: `SliverAnimatedList`, without telling it what
/// changed.
///
/// [ids] is the order of the whole data; [itemBuilder] builds a row by its
/// id while it is in view; a row that asks to be kept alive, as one whose
/// text field has the focus does ([AutomaticKeepAlive]), keeps its state out
/// of view. After a change the rows that moved slide from
/// where they were drawn to where the list puts them, rows inserted in view
/// enter from the planner's insert pose, and a row deleted in view stays
/// drawn where it was, taking no room, while it leaves into the remove
/// pose; its element and state live until it has gone. Rows that a change
/// takes out of view or brings into it slide over its edge with the others, and
/// so does one that scrolls into view while they move; at rest it is placed
/// without motion, and changes out of view move nothing. The list's length
/// follows its last row, so the slivers after it slide along and a scroll view
/// at its end scrolls back as rows leave, both without a jump. Where a
/// [SliverFillRemaining] fills the rest of the view, give it `fillOverscroll:
/// true`: with the default the length waits for the scroll to be back. The
/// frame's transaction decides as in `MotionLayout`.
///
/// Once the start of the list has scrolled out of view, what the reader sees
/// stays where it is, whatever arrives, leaves or grows before it, in this
/// list or in one that has scrolled away whole: the scroll offset takes the
/// change instead. So it does as whole slivers come or go there, such as the
/// sections of a page, which need a [key] for it. Rows in view that are put
/// into another order hold nothing.
///
/// Rects are in the list's scroll offsets, so a scroll during a change moves
/// the rows together and neither starts nor bends a motion. Rows are drawn
/// where they slide, hit where [hitPolicy] says (by default where the list
/// puts them) and read as [semanticsPolicy] says (by default where they are
/// drawn once they rest); a leaving row is neither hit nor read, and nothing
/// in it that takes input takes the focus (`MotionLayout.leavingOf`). A row
/// keeps its laid out size and is drawn centered on its item's rect.
/// `MotionLayout.maybeItemOf`, `MotionLayout.adoptItemOf`,
/// `MotionLayout.leavingOf` and `MotionLayout.holdLeaveOf` work inside a
/// row.
///
/// In a reversed scroll view, as a chat or a log that opens at its end has,
/// the list grows up (or to the left) from its first id, so [ids] holds the
/// newest first, and its rects run from zero into the negative. A row that
/// arrives there while the view stands at the list's start enters and moves
/// the others up.
///
/// ```dart
/// CustomScrollView(
///   reverse: true,
///   slivers: [
///     SliverMotionList(ids: newestFirst, itemBuilder: buildMessage),
///   ],
/// )
/// ```
///
/// The row of [raised] is drawn above the others, as a row lifted under a
/// finger, and the rows of [lowered] below them, as rows that slide in from
/// under their neighbours.
///
/// See also:
///
///  * `MotionLayout`, for the children of a box.
///  * `LayoutMotion`, the motion underneath.
///  * [SliverAnimatedList], the Flutter counterpart.
class const SliverMotionList<T extends Object>({
  /// The rows' ids, in order: the whole data, built or not.
  ///
  /// Unique, and equal by `==` from build to build. The list keeps a copy to
  /// compare with, so one changed in place animates as a new one does.
  required final List<T> ids,

  /// Builds the row of an id.
  required final Widget Function(BuildContext context, T id) itemBuilder,

  /// How a change animates when the list keeps its own motion,
  /// [LayoutPlanner.flip] when null.
  ///
  /// Give this or [motion], not both: a given motion lays out on its own
  /// planner.
  final LayoutPlanner? planner,

  /// The motion the list drives, kept by an owner that also reads it; the
  /// list keeps one of its own on [planner] when null.
  final LayoutMotion? motion,

  /// Called with each change of the rows in view, after the planner planned
  /// it, in the frame's resolve phase before paint: it must not rebuild;
  /// what it marks for layout is laid out again in that frame.
  final ValueChanged<LayoutChange>? onLayout,

  /// Where a child takes touches while it slides: by default where layout
  /// put it, as UIKit hit-tests a view's model layer during an animation.
  final MotionHitPolicy hitPolicy = MotionHitPolicy.model,

  /// When accessibility reads a child while it slides: by default once it
  /// rests, where it rests.
  final MotionSemanticsPolicy semanticsPolicy = MotionSemanticsPolicy.atRest,

  /// The id of the row drawn above the others, or null to draw them in
  /// order.
  final Object? raised,

  /// The ids of the rows drawn below the others.
  final Set<Object> lowered = const {},

  /// The ids of the rows that a change puts in their places at once,
  /// whatever the planner says, such as those a finger carries.
  final Set<Object> still = const {},
  super.key,
}) extends StatefulWidget {
  /// Creates a list of the rows of [ids].
  this
    : assert(
        motion == null || planner == null,
        "A SliverMotionList given a motion lays out on that motion's "
        'planner: give the planner to the motion.',
      );

  @override
  State<SliverMotionList<T>> createState() => _SliverMotionListState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IterableProperty<Object>('ids', ids, level: DiagnosticLevel.fine))
      ..add(
        DiagnosticsProperty<LayoutPlanner>(
          'planner',
          planner,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<LayoutMotion>('motion', motion, defaultValue: null),
      )
      ..add(
        ObjectFlagProperty<ValueChanged<LayoutChange>>.has(
          'onLayout',
          onLayout,
        ),
      )
      ..add(
        EnumProperty<MotionHitPolicy>(
          'hitPolicy',
          hitPolicy,
          defaultValue: MotionHitPolicy.model,
        ),
      )
      ..add(
        EnumProperty<MotionSemanticsPolicy>(
          'semanticsPolicy',
          semanticsPolicy,
          defaultValue: MotionSemanticsPolicy.atRest,
        ),
      )
      ..add(DiagnosticsProperty<Object>('raised', raised, defaultValue: null))
      ..add(
        IterableProperty<Object>(
          'lowered',
          lowered,
          defaultValue: const <Object>{},
        ),
      )
      ..add(
        IterableProperty<Object>(
          'still',
          still,
          defaultValue: const <Object>{},
        ),
      );
  }
}

/// What a row is made from besides its item.
typedef _RowMade = ({
  Widget child,
  int? index,
  bool ghost,
  MotionHitPolicy hit,
  MotionSemanticsPolicy semantics,
});

class _SliverMotionListState<T extends Object>()
    extends State<SliverMotionList<T>>
    with LayoutMotionOwner<SliverMotionList<T>> {
  // The rows in order but for those that leave, and where each stands: a build
  // costs what it changed and the rows in view, not all of them.
  final ListOrder<Object> _order = ListOrder(indexed: true);

  // Those that leave, and those that did before the last change of the order.
  _Leaving _leaving = const _Leaving([]);
  _Leaving _leavingBefore = const _Leaving([]);

  // How often the list was built.
  int _builds = 0;

  // Whether the last build has rows that came and are not laid out yet.
  bool _arrives = false;

  // Whether the build keeps the rows and lets go only of some that have left.
  bool _keeps = true;

  // How far from where the list ends its end is drawn, and how far from where
  // the scroll over it will end that does.
  late MotionSelection<(Offset, Offset)> _endLag = _selectEndLag();

  MotionSelection<(Offset, Offset)> _selectEndLag() =>
      motion.select((m) => (m.endLag, m.scrollLag));

  @override
  LayoutMotion? get givenMotion => widget.motion;

  @override
  LayoutPlanner? get givenPlanner => widget.planner;

  @override
  ValueChanged<LayoutChange>? get onLayout => widget.onLayout;

  @override
  void didUpdateWidget(SliverMotionList<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    motionUpdated(oldWidget.motion);
    if (!identical(oldWidget.motion, widget.motion)) {
      _endLag = _selectEndLag();
    }
  }

  /// How many rows there are, those that leave among them.
  int get rowCount => _order.length + _leaving.rows.length;

  /// Where the row [id] stands among them, or null for one that is not there.
  int? placeOf(Object id) => _leaving.placeOf(id, _order[id]);

  // Where it did before the last change of the order.
  int? _placeBefore(Object id) => _leavingBefore.placeOf(id, _order.before(id));

  /// The row at [place], and how many of those that stay are before it, or null
  /// for one that leaves itself.
  (Object, int?) rowAt(int place) {
    final (before, leaving) = _leaving.upTo(place);
    if (leaving != null) return (leaving, null);
    return (_order.things[place - before], place - before);
  }

  /// Whether the last build brought the row [id] and it is not laid out yet.
  bool isNew(Object id) => _arrives && _order.isNew(id);

  // Those that leave now, each after the row that stood before it in the last
  // order, or the nearest one before that which is still there.
  _Leaving _leave({required bool changed}) {
    if (ghosts.isEmpty) return const _Leaving([]);
    if (!changed) {
      return _Leaving([
        for (final row in _leaving.rows)
          if (ghosts.contains(row.id)) row,
      ]);
    }
    final last = [
      for (final id in ghosts)
        (
          id: id,
          place: _leaving.placeOf(id, _order.before(id))!,
          after: _order.before(id) ?? _leaving.afterOf(id)!,
        ),
    ]..sort((a, b) => a.place.compareTo(b.place));
    final now = _order.since([for (final row in last) row.after]);
    // Several after one row stay in the order they had.
    final order = [for (var i = 0; i < last.length; i++) i]
      ..sort((a, b) => now[a] == now[b] ? a - b : now[a] - now[b]);
    return _Leaving([
      for (final i in order) (id: last[i].id, after: now[i]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final changed = _order.take(widget.ids);
    updateGhosts(changed ? _order.gone : const [], _order.has);
    final leaving = _leave(changed: changed);
    if (changed) {
      _leavingBefore = _leaving;
      _changed = true;
      _changedAt = motion.clock.now;
    }
    _leaving = leaving;
    _keeps = !changed;
    _arrives = changed;
    _builds++;
    return MotionScope(
      motion: motion,
      child: _SliverHost(
        state: this,
        endLag: _endLag,
        raised: widget.raised,
        lowered: widget.lowered,
        sliver: _SliverRows(
          keeps: _keeps,
          delegate: SliverChildBuilderDelegate(
            (context, i) {
              final (id, index) = rowAt(i);
              return _probe(context, id, index);
            },
            childCount: rowCount,
            findChildIndexCallback: (key) => switch (key) {
              ObjectKey(value: final LayoutItemEntry entry)
                  when identical(entries[entry.id], entry) =>
                placeOf(entry.id),
              _ => null,
            },
            // Each row brings its own ([_probe]).
            addAutomaticKeepAlives: false,
            addRepaintBoundaries: false,
            addSemanticIndexes: false,
          ),
        ),
      ),
    );
  }

  // A row keeps one shape of widgets whether it leaves or not: a wrapper
  // that came and went with the leave would move the probe to another
  // render parent in the frame it stops being read, which leaves the row's
  // semantics under the parent it left.
  Widget _probe(BuildContext context, Object id, int? semanticIndex) {
    final entry = entries[id] ??= LayoutItemEntry(motion, id);
    final ghost = ghosts.contains(id);
    final child = ghost
        ? entry.last ?? const SizedBox.shrink()
        : entry.last = askAppOr<Widget>(
            () => widget.itemBuilder(context, id as T),
            orElse: ErrorWidget.builder,
          );
    final made = (
      child: child,
      index: semanticIndex,
      ghost: ghost,
      hit: widget.hitPolicy,
      semantics: widget.semanticsPolicy,
    );
    if (_made[entry] case (final last, final row) when last == made) return row;
    final row = AutomaticKeepAlive(
      key: ObjectKey(entry),
      child: _SemanticIndex(
        index: semanticIndex,
        child: LayoutProbe(
          key: entry.key,
          create: _newProbe,
          motion: motion,
          entry: entry,
          ghost: ghost,
          hitPolicy: widget.hitPolicy,
          semanticsPolicy: widget.semanticsPolicy,
          child: LayoutItemScope(entry: entry, leaving: ghost, child: child),
        ),
      ),
    );
    _made[entry] = (made, row);
    return row;
  }

  _RenderProbe _newProbe(
    LayoutMotion motion,
    LayoutItemEntry entry, {
    required bool ghost,
  }) => _RenderProbe(motion, entry, ghost: ghost, gone: _probeGone);

  // The scroll has let go of a row, and with it goes all its item holds: the
  // widgets it last built among it. A row that comes back is a new one.
  void _probeGone(LayoutItemEntry entry) {
    if (entry.probe == null && identical(entries[entry.id], entry)) {
      entries.remove(entry.id);
    }
  }

  // Each item's row as it was last made, and from what: one made from the same
  // builds nothing again.
  final Expando<(_RowMade, Widget)> _made = Expando();

  // How many rows are before [probe], those that leave aside.
  int _rankOf(_RenderProbe probe) => rowAt(probe._listIndex).$2 ?? 0;

  // How wide the list was as its rows were last placed.
  double? _across;

  // Where the list last put its rows, and how far its coordinates have moved
  // since then.
  Map<Object, Rect> _laid = const {};
  double _laidMoved = 0;

  // Whether the build has other rows than those of [_laid], or another order.
  bool _changed = false;

  // When that build was: one that changed only rows out of view lays out
  // nothing, and the next layout may be a scroll's.
  double _changedAt = 0;

  void _resolve(_RenderSliverHost host) {
    final rects = <Object, Rect>{};
    final laid = <Object, Rect>{};
    for (final probe in host.probes) {
      if (probe.ghost || !probe.hasSize) continue;
      if ((probe as _RenderProbe).keptAlive && !probe.passes) continue;
      final rect = rects[probe.id] = probe.layoutRect;
      if (!probe.passes) laid[probe.id] = rect;
      probe.laidOutRank = _rankOf(probe);
    }
    final motion = this.motion;
    final leaving = <Object>{};
    // The list has another width: its rows stand across it at once, whatever
    // animates, and move along it alone.
    final across = host.constraints.crossAxisExtent;
    final resized = _across != null && across != _across;
    _across = across;
    for (final probe in host.probes) {
      if (probe.ghost) leaving.add(probe.id);
      if (!resized && !probe.ghost || !probe.hasSize) continue;
      if ((probe as _RenderProbe).keptAlive && !probe.passes) continue;
      final was = motion.hostLaidOut(probe.id);
      final now = probe.acrossOf(was);
      if (now == null || now == was) continue;
      motion.refitItem(motion.clock.now, probe.id, now);
      probe.markNeedsCompositedLayerUpdate();
    }
    for (final id in motion.ids.toList()) {
      if (!rects.containsKey(id) && !leaving.contains(id)) motion.forget(id);
    }
    if (!moves) _aimPassing(host, rects, laid);
    _takeBack(host, rects);
    _seat(host, laid);
    place(
      host,
      rects,
      arrived: {
        for (final id in rects.keys)
          if (isNew(id)) id,
      },
      still: widget.still,
    );
    _arrives = false;
    _laid = laid;
    _laidMoved = 0;
    _changed = false;
  }

  // Rows that were on their way out of view as the scroll came to them: the
  // list has them again, not where they were headed for.
  void _takeBack(_RenderSliverHost host, Map<Object, Rect> rects) {
    final back = host._list.back;
    final others = host._list.passing.followedBy(back).any(host.showsOnItsWay);
    for (final row in back) {
      final now = rects[row.id];
      if (now == null || motion.hostLaidOut(row.id) == null) continue;
      if (!host.goesOn(row, others: others)) motion.forget(row.id);
    }
    back.clear();
  }

  // A layout that animates nothing, as the list scrolls or its rows are made
  // higher at once: a row that is or was on its way out of the view goes on to
  // where it goes now. Where the row beside it stands elsewhere at once it does
  // too, and does not come over it.
  void _aimPassing(
    _RenderSliverHost host,
    Map<Object, Rect> rects,
    Map<Object, Rect> laid,
  ) {
    final list = host._list;
    final going = {
      for (final row in list.passing.followedBy(list.back)) row.id,
    };
    if (going.isEmpty) return;
    final t = motion.clock.now;
    final sliver = host.constraints;
    // Those that the last layout placed too, in their order.
    final rows = [
      for (final id in rects.keys)
        if ((going.contains(id) || laid.containsKey(id)) &&
            motion.hostLaidOut(id) != null)
          id,
    ]..sort((a, b) => placeOf(a)!.compareTo(placeOf(b)!));
    final first = rows.indexWhere((id) => !going.contains(id));
    // How far the row before has moved its end, or the row after its start.
    double? by;
    void along(Object id, {required bool isAfter}) {
      final (now, was) = (rects[id]!, motion.hostLaidOut(id)!);
      final (start, end) = sliver.along(was);
      final extent = sliver.along(now).$2 - sliver.along(now).$1;
      if (!going.contains(id)) {
        final (from, to) = sliver.along(now);
        by = isAfter ? to - end : from - start;
        return;
      }
      if (by case final moved?) {
        final from = isAfter ? start + moved : end + moved - extent;
        final to = now.shift(sliver.offsetOf(from - sliver.along(now).$1));
        by = isAfter ? from + extent - end : from - start;
        if (from != start || extent != end - start) motion.refitItem(t, id, to);
      }
      motion.aim(t, id, now);
    }

    for (var i = math.max(first, 0); i < rows.length; i++) {
      along(rows[i], isAfter: true);
    }
    by = null;
    for (var i = first; i >= 0; i--) {
      along(rows[i], isAfter: false);
    }
  }

  // The list lays out only what shows, so a row that comes into view with a
  // change, or while others move, was somewhere no layout tells. It goes with
  // the row beside it that did show, as rows that stay together do; where that
  // is no way in from out of view, as when all beside it have left, it comes
  // from the edge of the view. [rects] are those the list has, without the rows
  // on their way out of the view.
  void _seat(_RenderSliverHost host, Map<Object, Rect> rects) {
    final motion = this.motion;
    bool comes(Object id) => motion.hostLaidOut(id) == null && !isNew(id);
    final changes =
        _changed && _changedAt == motion.clock.now && moves && host.wasInView;
    if (_laid.isEmpty || !changes && motion.isSettled) return;
    if (!rects.keys.any(comes)) return;
    final t = motion.clock.now;
    final sliver = host.constraints;
    // Where the scroll has jumped to rows that were all out of view, they are
    // there at once.
    if (!changes &&
        !rects.entries.any((row) => !comes(row.key) && host.shows(row.value))) {
      return;
    }
    final rows = rects.keys.toList()
      ..sort((a, b) => placeOf(a)!.compareTo(placeOf(b)!));

    // The rows that showed, by where they stood in the order then, and from
    // where to where new ones are out of the view: no further than those were
    // laid out, as the scroll may have come past them in the same frame.
    int? firstShown;
    var lastShown = -1;
    var (outStart, outEnd) = (double.infinity, double.negativeInfinity);
    for (final id in _laid.keys) {
      if (_placeBefore(id) case final at?) {
        firstShown = math.min(firstShown ?? at, at);
        lastShown = math.max(lastShown, at);
      }
      final (start, end) = host._wasAt(id)!;
      outStart = math.min(outStart, start);
      outEnd = math.max(outEnd, end);
    }
    final view = sliver.scrollOffset;
    outStart = math.max(outStart, view);
    outEnd = math.min(outEnd, view + sliver.remainingPaintExtent);
    // Whether the new row at [i] comes over the end of the view, or over its
    // start; null for one that does neither.
    bool? comesFromEnd(int i) {
      if (!changes) return rows.take(i).any((id) => !comes(id));
      final at = _placeBefore(rows[i]);
      if (at == null) return null;
      if (firstShown case final first? when at >= first && at <= lastShown) {
        return null;
      }
      return at > lastShown;
    }

    for (var i = 0; i < rows.length; i++) {
      if (!comes(rows[i])) continue;
      final fromEnd = comesFromEnd(i);
      if (fromEnd == null) continue;
      final start = i;
      while (i + 1 < rows.length &&
          comes(rows[i + 1]) &&
          comesFromEnd(i + 1) == fromEnd) {
        i++;
      }
      final run = rows.sublist(start, i + 1);
      double edgeOf(Rect rect) =>
          fromEnd ? sliver.along(rect).$2 : sliver.along(rect).$1;
      final beside =
          (fromEnd ? rows.take(start).toList().reversed : rows.skip(i + 1))
              .where(
                (id) =>
                    !comes(id) &&
                    !isNew(id) &&
                    !widget.still.contains(id) &&
                    id != widget.raised,
              )
              .firstOrNull;
      // How far from its place the run starts to come in over the edge.
      final way = fromEnd
          ? outEnd - sliver.along(rects[run.first]!).$1
          : outStart - sliver.along(rects[run.last]!).$2;
      if (beside != null) {
        final to = edgeOf(rects[beside]!);
        final drawn = edgeOf(motion.hostItem(beside).rect) - to;
        final isOut = fromEnd ? drawn >= way : drawn <= way;
        if (!changes || isOut) {
          // Beside a row that is far from its place by now, one that shows only
          // now would come into the midst of the view: it comes in over the
          // edge, and is there as that row is.
          final share = isOut ? 1.0 : clampDouble(way / drawn, 0, 1);
          final by = sliver.offsetOf(
            edgeOf(motion.hostLaidOut(beside)!) - to,
          );
          for (final id in run) {
            motion.stood(
              t,
              id,
              rects[id]!.shift(by),
              beside: beside,
              edge: sliver.edge(end: fromEnd),
              share: share,
            );
          }
          continue;
        }
      }
      if (!changes) continue;
      final by = sliver.offsetOf(way);
      for (final id in run) {
        motion.stood(t, id, rects[id]!.shift(by));
      }
    }
  }
}

/// The rows of a list that leave, in order: each with how many of those that
/// stay stand before it.
final class const _Leaving(final List<({Object id, int after})> rows) {
  /// How many of the others stand before the row [id], or null for one that is
  /// not among these.
  int? afterOf(Object id) =>
      rows.where((row) => row.id == id).firstOrNull?.after;

  /// Where the row [id] stands with these among the others: one that stays has
  /// [at] of those before it.
  int? placeOf(Object id, int? at) {
    if (at != null) {
      return at + rows.takeWhile((row) => row.after <= at).length;
    }
    final among = rows.indexWhere((row) => row.id == id);
    return among < 0 ? null : rows[among].after + among;
  }

  /// How many of these stand before [place], and the one that stands there.
  (int, Object?) upTo(int place) {
    for (final (i, row) in rows.indexed) {
      final at = row.after + i;
      if (at >= place) return (i, at == place ? row.id : null);
    }
    return (rows.length, null);
  }
}

/// The rows of a [SliverMotionList], drawn wherever they slide through what the
/// scroll view shows: a [SliverList] draws only those it places there.
class const _SliverRows({
  required super.delegate,

  /// Whether the rows are those of the last build, but for some that have left.
  required final bool keeps,
}) extends SliverList {
  @override
  SliverMultiBoxAdaptorElement createElement() => _SliverRowsElement(this);

  @override
  RenderSliverList createRenderObject(BuildContext context) =>
      _RenderSliverRows(
        childManager: context as SliverMultiBoxAdaptorElement,
      )..textScaler = MediaQuery.textScalerOf(context);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSliverRows renderObject,
  ) => renderObject
    ..textScaler = MediaQuery.textScalerOf(context)
    ..rowsGiven();
}

class _SliverRowsElement(_SliverRows super.widget)
    extends SliverMultiBoxAdaptorElement {
  this : super(replaceMovedChildren: true);

  static _RowPlace? _placeOf(Element child) =>
      child.renderObject?.parentData as _RowPlace?;

  // A row takes the place of the row that had its index, for the rows above it
  // that came or went out of view. One that had left took no room: the rows
  // after it stay where they were.
  @override
  void performRebuild() {
    if (!(widget as _SliverRows).keeps) {
      super.performRebuild();
      return;
    }
    final places = <Element, double?>{};
    visitChildren((child) => places[child] = _placeOf(child)?.layoutOffset);
    super.performRebuild();
    visitChildren((child) {
      if (places.containsKey(child)) {
        _placeOf(child)?.layoutOffset = places[child];
      }
    });
  }

  // A row kept alive out of view may keep the place it had in view, and one on
  // its way out has none but is drawn.
  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    super.debugVisitOnstageChildren((child) {
      if (!(_placeOf(child)?.keptAlive ?? false)) visitor(child);
    });
    final list = renderObject as _RenderSliverRows;
    visitChildren((child) {
      final row = child.renderObject;
      if (row is _RenderSemanticIndex && list.showsPassing(row)) {
        visitor(child);
      }
    });
  }
}

/// The place of a row in its list.
class _RowPlace() extends SliverMultiBoxAdaptorParentData {
  /// Whether the list has the row nowhere, but it is still drawn on its way out
  /// of the view.
  bool passes = false;

  /// Where a row on its way out goes, in the list's scroll offsets. Not its
  /// [layoutOffset], which a rebuild hands on to the row that has its index
  /// next.
  double? passesTo;

  /// Where the row belongs, in the list's scroll offsets.
  double? get offset => passes && keptAlive ? passesTo : layoutOffset;

  /// Whether the list itself keeps the row, which it says only while it lets go
  /// of rows: at any other time [keepAlive] is what the app's [KeepAlive] last
  /// said, and is compared with what that says next.
  bool isHeld = false;

  @override
  bool get keepAlive => isHeld || super.keepAlive;
}

class _RenderSliverRows({required super.childManager})
    extends RenderSliverJumpList {
  // The rows on their way out of the view ([_RowPlace.passes]).
  final List<_RenderSemanticIndex> _passing = [];

  /// The rows on their way out of the view.
  Iterable<_RenderProbe> get passing => _passing.map((row) => row.probe);

  /// Those that were until the last layout of the motion: they have gone, or
  /// the list has come to them again.
  final Set<_RenderProbe> back = {};

  /// Whether [row] is on its way out of the view and still in it.
  bool showsPassing(_RenderSemanticIndex row) =>
      _passing.contains(row) && _host.showsOnItsWay(row.probe);

  /// The first row that was on its way out of the view and has gone, with the
  /// layout it was still there in, or null where none has since: another one
  /// may go in each frame, and one that a layout kept, as the view was longer
  /// in it, may go in the next.
  (_RenderProbe, int)? get passed {
    final others = _anyShows(_passing);
    final gone = passing
        .where((row) => !_host.goesOn(row, others: others))
        .firstOrNull;
    return gone == null ? null : (gone, _layouts);
  }

  int _layouts = 0;

  bool _anyShows(Iterable<_RenderSemanticIndex> rows) => rows.any(
    (row) => identical(row.parent, this) && _host.showsOnItsWay(row.probe),
  );

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! _RowPlace) child.parentData = _RowPlace();
  }

  // A row that is kept out of the list's layout needs none as it moves, but one
  // on its way out needs its place.
  @override
  void move(RenderBox child, {RenderBox? after}) {
    super.move(child, after: after);
    if (_placeOf(child).passes) markNeedsLayout();
  }

  // A change may put rows that show far out of view, past those laid out: they
  // are drawn until they are there.
  @override
  void collectGarbage(int leadingGarbage, int trailingGarbage) {
    final going = <_RenderSemanticIndex>[];
    var row = firstChild;
    for (var i = 0; i < leadingGarbage; i++) {
      going.add(row! as _RenderSemanticIndex);
      row = childAfter(row);
    }
    row = lastChild;
    for (var i = 0; i < trailingGarbage; i++) {
      going.add(row! as _RenderSemanticIndex);
      row = childBefore(row);
    }
    final others = _anyShows(_passing.followedBy(going));
    for (final row in going) {
      final place = _placeOf(row);
      if (place.passes || !_host.goesOn(row.probe, others: others)) continue;
      place
        ..passes = true
        ..passesTo = null
        ..layoutOffset = null;
      _passing.add(row);
    }
    for (final row in _passing) {
      _placeOf(row).isHeld = true;
    }
    super.collectGarbage(leadingGarbage, trailingGarbage);
    for (final row in _passing) {
      _placeOf(row).isHeld = false;
    }
  }

  // Lets go of the rows that have gone out of view, and of those the list has
  // come to again.
  void _sift({required bool lets}) {
    final others = lets && _anyShows(_passing);
    _passing.removeWhere((row) {
      if (!identical(row.parent, this)) return true;
      final place = _placeOf(row);
      if (place.keptAlive) {
        if (!lets || _host.goesOn(row.probe, others: others)) return false;
        // The list no longer lays it out: what changes in it is its own.
        row.layout(constraints.asBoxConstraints());
      }
      place.passes = false;
      back.add(row.probe);
      return true;
    });
  }

  // The rows on their way out go to where those laid out end, which is past
  // the view: their own places may be thousands of rows on. As the view scrolls
  // after them they go further on.
  void _layOutPassing() {
    if (_passing.isEmpty) return;
    final box = constraints.asBoxConstraints();
    for (final row in _passing) {
      row.layout(box, parentUsesSize: true);
    }
    _passing.sort((a, b) => indexOf(a).compareTo(indexOf(b)));
    final anew = _host.state._changed;
    final (first, last) = (firstChild, lastChild);
    bool isBefore(RenderBox row) =>
        first != null && indexOf(row) < indexOf(first);
    var end = last == null
        ? constraints.scrollOffset + constraints.remainingPaintExtent
        : _placeOf(last).layoutOffset! + paintExtentOf(last);
    for (final row in _passing) {
      if (isBefore(row)) continue;
      final place = _placeOf(row);
      final was = anew ? end : place.passesTo ?? end;
      final to = place.passesTo = math.max(was, end);
      end = to + paintExtentOf(row);
    }
    if (first == null) return;
    var start = _placeOf(first).layoutOffset!;
    for (final row in _passing.reversed) {
      if (!isBefore(row)) continue;
      final place = _placeOf(row);
      final to = start - paintExtentOf(row);
      final was = anew ? to : place.passesTo ?? to;
      start = place.passesTo = math.min(was, to);
    }
  }

  /// The rows on their way out go along with the others, whose scroll offsets
  /// are [by] further on.
  void shiftPassing(double by) {
    for (final row in _passing) {
      final place = _placeOf(row);
      if (place.passesTo case final to?) place.passesTo = to + by;
    }
  }

  @override
  double? childScrollOffset(RenderObject child) {
    final place = child.parentData! as _RowPlace;
    return place.passes ? place.offset : super.childScrollOffset(child);
  }

  @override
  bool paintsChild(RenderBox child) =>
      super.paintsChild(child) || _placeOf(child).passes;

  /// How far on past the view the rows were laid out for the scroll stands,
  /// while the list is drawn longer than its rows ([_RenderSliverHost]).
  double ahead = 0;

  @override
  void paint(PaintingContext context, Offset offset) {
    final vertical = constraints.axis == Axis.vertical;
    final shown = geometry!.paintExtent;
    void paintRow(RenderBox row) {
      final at = childMainAxisPosition(row);
      if (!_shows(row, at)) return;
      final to = constraints.reversed ? shown - at - paintExtentOf(row) : at;
      context.paintChild(
        row,
        offset + (vertical ? Offset(0, to) : Offset(to, 0)),
      );
    }

    final first = firstChild;
    bool isBefore(RenderBox row) =>
        first != null && indexOf(row) < indexOf(first);
    _passing.where(isBefore).forEach(paintRow);
    for (var row = first; row != null; row = childAfter(row)) {
      paintRow(row);
    }
    _passing.where((row) => !isBefore(row)).forEach(paintRow);
  }

  // Whether [row], which starts [at] far into the view, is in the view on its
  // way or where it goes.
  bool _shows(RenderBox row, double at) {
    final view = constraints.remainingPaintExtent;
    if (at < view && at + paintExtentOf(row) > 0) return true;
    final probe = (row as _RenderSemanticIndex).child;
    if (probe is! _RenderProbe || !probe.moving && !probe.ghost) return false;
    final way = probe.way;
    if (way == null) return false;
    final scrolled = constraints.scrollOffset;
    final (start, end) = constraints.along(way);
    return start - scrolled < view + ahead && end > scrolled;
  }

  // The rows as they are drawn from the top down: a touch goes to the one it
  // shows on.
  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) {
    final host = parent! as _RenderSliverHost;
    int depthOf(RenderBox row) {
      final probe = (row as _RenderSemanticIndex).child;
      if (probe is! _RenderProbe) return 1;
      if (probe.id == host.raised) return 0;
      return host.lowered.contains(probe.id) ? 2 : 1;
    }

    final boxes = BoxHitTestResult.wrap(result);
    for (var depth = 0; depth < 3; depth++) {
      for (var row = lastChild; row != null; row = childBefore(row)) {
        if (depthOf(row) != depth) continue;
        if (hitTestBoxChild(
          boxes,
          row,
          mainAxisPosition: mainAxisPosition,
          crossAxisPosition: crossAxisPosition,
        )) {
          return true;
        }
      }
    }
    return false;
  }

  /// The row the next layout keeps in its place, whatever happens to the rows
  /// before it; null to keep none.
  _Held? held;

  _RenderSliverHost get _host => parent! as _RenderSliverHost;

  @override
  bool get leaps => held == null;

  // While a row moves, leaves or is in the hand, the rows are where they are
  // drawn from.
  @override
  bool get mayRest => held == null && _host.isAtRest;

  @override
  bool get keepsRows => !_host.state._changed && _host.isAtRest;

  // One that leaves takes no room.
  @override
  int? get rowCount => _host.state._order.length;

  @override
  void rowsGiven() {
    // Those that came are told apart from those that scroll in by the layout
    // after they came.
    if (childCount == 0 && _host.state._changed) markNeedsLayout();
    super.rowsGiven();
  }

  // The host has asked before it laid the rows out.
  @override
  double takeSliversBefore() => 0;

  /// What [takeSliversBefore] is for the host.
  double takeBeforeHost() => takeBefore(_host);

  @override
  void performLayout() {
    _layouts++;
    _sift(lets: true);
    if (_holdMoved() case final moved when moved != 0) return goAlong(moved);
    if (ScrollBack.takesAlong(_host, takeRowsBefore()) case final moved
        when moved != 0) {
      return goAlong(moved);
    }
    super.performLayout();
    _sift(lets: false);
    if (geometry!.scrollOffsetCorrection == null) _layOutPassing();
  }

  static _RowPlace _placeOf(RenderBox row) => row.parentData! as _RowPlace;

  // Lays out the rows from the held one back to the start of what is laid out,
  // or of the list, gives each its place, and answers how far the held one has
  // moved from where it was. [RenderSliverList] works from the first row it has
  // on, so that a row that comes or goes before the view would move the view.
  double _holdMoved() {
    final held = this.held;
    if (held == null) return 0;
    var row = firstChild;
    var before = 0;
    while (row != null &&
        !identical((row as _RenderSemanticIndex).child, held.row)) {
      row = childAfter(row);
      before++;
    }
    if (row == null) return 0;
    childManager
      ..didStartLayout()
      ..setDidUnderflow(false);
    final box = constraints.asBoxConstraints();
    row.layout(box, parentUsesSize: true);
    // Rows that no longer follow each other, as when many arrive at once.
    for (var at = row; ; before--) {
      final previous = childBefore(at);
      if (previous == null || indexOf(previous) != indexOf(at) - 1) break;
      previous.layout(box, parentUsesSize: true);
      at = previous;
    }
    if (before > 0) collectGarbage(before, 0);

    final from = constraints.scrollOffset + constraints.cacheOrigin;
    var length = 0.0;
    // Those that leave take no room, and say nothing of how tall a row is.
    var rows = 0;
    // Where the held row belongs: after the rows that took the place it keeps.
    var to = held.to;
    void count(RenderBox before) {
      final extent = paintExtentOf(before);
      length += extent;
      if (!(before as _RenderSemanticIndex).probe.ghost) rows++;
      if (indexOf(before) >= held.first) to += extent;
    }

    for (var at = childBefore(row); at != null; at = childBefore(at)) {
      count(at);
    }
    while (indexOf(firstChild!) > 0 &&
        (length < to - from || indexOf(firstChild!) > held.first)) {
      insertAndLayoutLeadingChild(box, parentUsesSize: true);
      count(firstChild!);
    }
    final start = indexOf(firstChild!);
    var offset = start == 0 ? length : math.max(length, held.offset);
    if (start > 0 && held.came != 0) {
      // What came or went before the rows laid out is as tall as they are.
      final each = rows == 0 ? paintExtentOf(row) : length / rows;
      offset = math.max(
        length,
        held.offset + held.came * each,
      );
    }
    // As far back as the scroll stands, which is further on than the rows are
    // laid out for while the end of the list is on its way.
    final by = math.max(offset - to, -constraints.scrollOffset - ahead);
    if (by.abs() < precisionErrorTolerance) offset = to;
    if (!_host.state._changed) lengthen(offset - to);
    final moved = ScrollBack.takesAlong(_host, by);
    _placeOf(row).layoutOffset = offset;
    for (var at = childBefore(row); at != null; at = childBefore(at)) {
      _placeOf(at).layoutOffset = offset -= paintExtentOf(at);
    }
    return moved;
  }
}

/// A row that keeps its place through a layout.
///
/// It was laid out at `offset`, and `came` more rows are before it since then.
/// The rows from the index `first` to it are to start at `to`: its own index
/// and its own offset, unless rows in view before it left or changed places.
typedef _Held = ({
  _RenderProbe row,
  double offset,
  int came,
  int first,
  double to,
});

extension on SliverConstraints {
  /// The direction the rows of a list follow each other in.
  AxisDirection get direction =>
      applyGrowthDirectionToAxisDirection(axisDirection, growthDirection);

  bool get reversed => axisDirectionIsReversed(direction);

  /// Where [rect], in the list's coordinates, starts and ends in its scroll
  /// offsets: the two are the same unless the list grows up or to the left,
  /// where its rects run from zero into the negative.
  (double, double) along(Rect rect) => switch (direction) {
    AxisDirection.down => (rect.top, rect.bottom),
    AxisDirection.right => (rect.left, rect.right),
    AxisDirection.up => (-rect.bottom, -rect.top),
    AxisDirection.left => (-rect.right, -rect.left),
  };

  /// A way of [by] in the list's scroll offsets, in its coordinates.
  Offset offsetOf(double by) => offsetAlong(direction, by);

  /// The edge of a row that the next one stands at, or the one before it.
  Alignment edge({required bool end}) {
    final to = offsetOf(end ? 1 : -1);
    return Alignment(to.dx, to.dy);
  }
}

class const _SemanticIndex({
  required final int? index,
  required Widget super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderSemanticIndex createRenderObject(BuildContext context) =>
      _RenderSemanticIndex(index);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSemanticIndex renderObject,
  ) {
    renderObject.index = index;
  }
}

// RenderIndexedSemantics, with no index for a leaving row.
class _RenderSemanticIndex(var int? _index) extends RenderProxyBox {
  int? get index => _index;
  set index(int? value) {
    if (value == _index) return;
    _index = value;
    markNeedsSemanticsUpdate();
  }

  _RenderProbe get probe => child! as _RenderProbe;

  // A row is hit where it is drawn as it slides, which its probe knows, and not
  // within the place the list gave it.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      hitTestChildren(result, position: position);

  // A leaving row is configured too, with no index: it has a node of its own
  // still, which its height of zero keeps out of the tree. Before 3.49 Flutter
  // asserts on a row that has none in the very frame its content is left out,
  // where that content was a node with nothing to show (flutter/flutter#191620).
  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.indexInParent = index;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(IntProperty('index', index, ifNull: 'leaving'));
  }
}

class const _SliverHost({
  required final _SliverMotionListState state,
  required final MotionSelection<(Offset, Offset)> endLag,
  required final Object? raised,
  required final Set<Object> lowered,
  required Widget sliver,
}) extends SingleChildRenderObjectWidget {
  this : super(child: sliver);

  @override
  _RenderSliverHost createRenderObject(BuildContext context) =>
      _RenderSliverHost(state, endLag, raised, lowered)
        ..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSliverHost renderObject,
  ) {
    renderObject
      ..state = state
      ..endLag = endLag
      ..following = followsMotion(context)
      ..raised = raised
      ..lowered = lowered;
  }
}

class _RenderSliverHost(
  var _SliverMotionListState state,
  var MotionSelection<(Offset, Offset)> _endLag,
  var Object? _raised,
  var Set<Object> _lowered,
) extends RenderProxySliver
    with MotionResolveHost, LayoutProbeHost, RenderMotionFollowMixin
    implements ScrollBackList {
  this {
    _hear();
  }

  MotionSelection<(Offset, Offset)> get endLag => _endLag;
  set endLag(MotionSelection<(Offset, Offset)> value) {
    if (identical(value, _endLag)) return;
    _endLag = value;
    _hear();
    markNeedsLayout();
  }

  void _hear() => motionFollow.hear([
    (_endLag, _endMoved),
    (
      state.motion.select((_) => child == null ? null : _list.passed),
      () => child?.markNeedsLayout(),
    ),
  ]);

  void _endMoved() {
    _scrollBack?.step();
    markNeedsLayout();
  }

  _RenderSliverRows get _list => child! as _RenderSliverRows;

  /// Whether the change laid out now left rows where they showed as it began.
  bool get wasInView {
    final from = constraints.scrollOffset;
    final to = from + constraints.remainingPaintExtent;
    return state._laid.keys.any((id) {
      final (start, end) = _wasAt(id)!;
      return start < to && end > from;
    });
  }

  /// Whether [row] shows where it is drawn while rows move, wherever the list
  /// has it now.
  bool showsOnItsWay(_RenderProbe row) =>
      _isOnItsWay(row) && shows(state.motion.hostItem(row.id).rect);

  /// Whether [row] is to be seen on its way: it shows there, or the scroll has
  /// overtaken it and it comes after, together with [others] that show still. A
  /// scroll that has left them all behind finds the rows in their places.
  bool goesOn(_RenderProbe row, {required bool others}) =>
      _isOnItsWay(row) &&
      shows(others ? row.way! : state.motion.hostItem(row.id).rect);

  bool _isOnItsWay(_RenderProbe row) =>
      state.motion.hostLaidOut(row.id) != null && (row.moving || state.moves);

  /// Whether some of [rect], in the list's coordinates, is in the view.
  bool shows(Rect rect) {
    final (start, end) = constraints.along(rect);
    final from = constraints.scrollOffset;
    return start < from + constraints.remainingPaintExtent && end > from;
  }

  Object? get raised => _raised;
  set raised(Object? value) {
    if (value == _raised) return;
    _raised = value;
    markNeedsPaint();
  }

  Set<Object> get lowered => _lowered;
  set lowered(Set<Object> value) {
    if (setEquals(value, _lowered)) return;
    _lowered = value;
    markNeedsPaint();
  }

  // A row painted again after the list moves its layer above the rows
  // painted before: every row but the lowered and the leaving ones goes
  // again, in order, when some are lowered, and the raised one goes last.
  @override
  void paint(PaintingContext context, Offset offset) {
    context.paintChild(child!, offset + _rows.paintOffset);
    final raised = _raised;
    final lowered = _lowered;
    if (raised == null && lowered.isEmpty) return;
    void again(LayoutProbeBox probe) {
      if (!probe.hasSize || probe.layer?.parent == null) return;
      final at = MatrixUtils.getAsTranslation(probe.getTransformTo(this));
      if (at != null) context.paintChild(probe, offset + at);
    }

    if (lowered.isNotEmpty) {
      final shown = [
        for (final probe in probes)
          if (probe is _RenderProbe &&
              !probe.ghost &&
              !lowered.contains(probe.id) &&
              probe.id != raised)
            probe,
      ]..sort((a, b) => a._listIndex.compareTo(b._listIndex));
      shown.forEach(again);
    }
    if (raised == null) return;
    for (final probe in probes) {
      if (probe.id == raised && probe is _RenderProbe && !probe.ghost) {
        again(probe);
        return;
      }
    }
  }

  @override
  void performLayout() {
    if (_list.takeBeforeHost() case final by when by != 0) {
      geometry = SliverGeometry(scrollOffsetCorrection: by);
      return;
    }
    _scrollBack = ScrollBack.of(this)?..follow(this);
    var lag = this.lag;
    // The list lies before the view, all of it.
    final isPast =
        _ended &&
        _length > 0 &&
        constraints.scrollOffset >= _length + math.max(0, lag);
    _layOutRows(lag);
    var laid = child!.geometry!;
    if (laid.scrollOffsetCorrection != null) {
      geometry = laid;
      return;
    }
    if (isPast && _reachesEnd) {
      // What follows the list stays where it is, and the rows that leave stay
      // before the view.
      final moved = ScrollBack.takesAlong(this, laid.scrollExtent - _length);
      if (moved != 0) {
        _goAlong(moved);
        _build = state._builds;
        geometry = SliverGeometry(scrollOffsetCorrection: moved);
        return;
      }
    }
    final (length, ended, build, seen) = (_length, _ended, _build, _seen);
    _length = laid.scrollExtent;
    _build = state._builds;
    _ended = _reachesEnd;
    final scroll = constraints.scrollOffset;
    _seen = scroll + constraints.cacheOrigin + constraints.remainingCacheExtent;
    // The length of a list whose end was not laid out is an estimate, which
    // changes as the list scrolls: only a change of its rows moves its end, and
    // only from past what was laid out and what shows now: another list or the
    // scroll on its way back may bring the end into view with the change. In a
    // view that went altogether past what was laid out the end just is there.
    final changed = build != _build;
    final moves = ended
        ? changed || _ended
        : changed && _ended && seen >= scroll;
    if (length != _length && build != null && moves && state.moves) {
      final past = math.max(seen, scroll + constraints.remainingPaintExtent);
      state.motion.holdEnd(
        state.motion.clock.now,
        constraints.offsetOf(
          (ended ? length : math.min(length, past)) - _length,
        ),
      );
      _scrollBack = ScrollBack.start(this, drawn: length + lag);
      lag = this.lag;
    } else if (length != _length && !ended && !_ended && lag != 0) {
      // Reckoned anew while the list's end is on its way there.
      state.motion.aimEnd(
        state.motion.clock.now,
        constraints.offsetOf(length - _length),
      );
      lag = this.lag;
    }
    _scrollBack?.settle(this);
    final (:spare, :from) =
        _scrollBack?.holdOf(this, _spare) ?? (spare: 0.0, from: null);
    if (spare != _spare) {
      state.motion.aimEnd(
        state.motion.clock.now,
        constraints.offsetOf(_spare - spare + (from ?? lag) - lag),
      );
      _spare = spare;
      lag = this.lag;
    }
    _layOutRows(lag);
    laid = child!.geometry!;
    final room =
        _scrollBack?.roomFor(this, spare) ?? (scrolled: 0.0, drawn: 0.0);
    geometry =
        lag == 0 && room.scrolled <= _length ||
            laid.scrollOffsetCorrection != null
        ? laid
        : _lagging(math.max(room.drawn, _length + lag), room: room.scrolled);
    _rows.paintOffset = constraints.reversed
        ? constraints.offsetOf(_ahead) +
              _alongAxis(geometry!.paintExtent - laid.paintExtent)
        : constraints.offsetOf(_ahead);
    scheduleResolve();
  }

  // A layout moves the rows by [moved], and with them the scroll offset where
  // it [scrolls]: to the motion they stay.
  void _goAlong(double moved, {bool scrolls = true}) {
    if (moved == 0) return;
    state.motion.shiftAll(state.motion.clock.now, constraints.offsetOf(moved));
    _list.shiftPassing(moved);
    _length += moved;
    if (scrolls) _scrollBack?.shift(moved);
    _seen += moved;
    state._laidMoved += moved;
    for (final probe in probes) {
      (probe as _RenderProbe).laidOutRank = state._rankOf(probe);
    }
  }

  // What keeps its place once the start of the list has scrolled out of view:
  // what comes and goes before the view leaves the reader alone.
  _Held? get _held {
    final scroll = constraints.scrollOffset;
    if (scroll <= 0 || state._laid.isEmpty) return null;
    // The layout before this one, in the same frame, has put it in its place.
    if (_settled case final row? when row.attached && !row.keptAlive) {
      final at = row._place?.layoutOffset;
      return at == null ? null : _heldAt(row, at);
    }
    final end = scroll + constraints.remainingPaintExtent + _ahead.abs();
    final shown = <(_RenderProbe, double)>[];
    (_RenderProbe, double)? before;
    (_RenderProbe, double)? after;
    for (final probe in probes) {
      if (probe is! _RenderProbe || probe.ghost || probe.keptAlive) continue;
      final was = _wasAt(probe.id);
      if (was == null) continue;
      if (was.$2 <= scroll) {
        if (before == null || was.$1 > before.$2) before = (probe, was.$1);
      } else if (was.$1 >= end) {
        if (after == null || was.$1 < after.$2) after = (probe, was.$1);
      } else {
        shown.add((probe, was.$1));
      }
    }
    if (!state._changed) {
      if (shown.isEmpty) return null;
      final (row, start) = shown.reduce((a, b) => b.$2 < a.$2 ? b : a);
      return _heldAt(row, start);
    }
    final isBare = shown.isEmpty;
    if (isBare) {
      // The view has not come here just now, far from the rows laid out.
      final laid = state._laid.keys.map((id) => _wasAt(id)!);
      if (!laid.any((was) => was.$2 > scroll) ||
          !laid.any((was) => was.$1 < end)) {
        return null;
      }
      if (after == null) {
        return before == null ? null : _heldAt(before.$1, before.$2);
      }
    }
    if (isBare) shown.add(after!);
    shown.sort((a, b) => a.$2.compareTo(b.$2));
    final still = state.widget.still;
    final loose = [
      for (final row in shown)
        if (!still.contains(row.$1.id)) row,
    ];
    final kept = _firstInOrder(loose.isEmpty ? shown : loose);
    if (kept == null) return null;
    final (row, start) = kept;
    // The place of the first row in view, which may be another that left or
    // went elsewhere: the rows that are there in its stead take it.
    var to = start;
    var left = 0;
    for (final id in state._laid.keys) {
      final (from, until) = _wasAt(id)!;
      if (until <= scroll || from >= start) continue;
      to = math.min(to, from);
      if (!state._order.has(id)) left++;
    }
    // Where all that was in view has left, what follows starts at its edge.
    if (isBare) to = math.max(to, scroll);
    var first = row._listIndex;
    for (var i = first - 1; i >= 0; i--) {
      final (id, index) = state.rowAt(i);
      if (index == null) continue;
      if (_wasAt(id) case (_, final until)) {
        if (until <= scroll) break;
      } else if (!state.isNew(id) || left-- <= 0) {
        break;
      }
      first = i;
    }
    return (
      row: row,
      offset: start,
      came: _cameBefore(row),
      first: first,
      to: to,
    );
  }

  _Held _heldAt(_RenderProbe row, double at) => (
    row: row,
    offset: at,
    came: _cameBefore(row),
    first: row._listIndex,
    to: at,
  );

  // How many more rows are before [row] than as it was last laid out.
  int _cameBefore(_RenderProbe row) => state._rankOf(row) - row.laidOutRank;

  // Where the row [id] started and ended as it was last placed, in the scroll
  // offsets of now.
  (double, double)? _wasAt(Object id) {
    final was = state._laid[id];
    if (was == null) return null;
    final (start, end) = constraints.along(was);
    return (start + state._laidMoved, end + state._laidMoved);
  }

  // The first of the most of [rows], given in their old order, that still
  // follow each other, or null where fewer than half do: put into another
  // order, they show nothing the reader could stay with.
  static (_RenderProbe, double)? _firstInOrder(
    List<(_RenderProbe, double)> rows,
  ) {
    final runs = List.filled(rows.length, 1);
    var best = rows.length - 1;
    for (var i = rows.length - 1; i >= 0; i--) {
      final at = rows[i].$1._listIndex;
      for (var j = i + 1; j < rows.length; j++) {
        if (rows[j].$1._listIndex < at) continue;
        runs[i] = math.max(runs[i], runs[j] + 1);
      }
      if (runs[i] >= runs[best]) best = i;
    }
    return rows.length > 1 && runs[best] * 2 <= rows.length ? null : rows[best];
  }

  // The row this frame's last layout held.
  _RenderProbe? _settled;

  // The list's length, whether its last row told it, the build its rows were
  // of, and how far down they were laid out, as they last were.
  double _length = 0;
  bool _ended = false;
  double _seen = 0;
  int? _build;

  // The way back of the scroll over the list, where it has one, and how much
  // longer than its rows that holds the list.
  ScrollBack? _scrollBack;
  double _spare = 0;

  @override
  double get length => _length;

  @override
  double get lag => _along(state.motion.endLag) + _spare;

  @override
  double get scrollLag => _along(state.motion.scrollLag);

  @override
  void addScrollLag(double by) =>
      state.motion.aimScroll(state.motion.clock.now, constraints.offsetOf(by));

  @override
  void dropScrollLag() => state.motion.stopScroll(state.motion.clock.now);

  @override
  void detach() {
    _scrollBack?.leave(this);
    super.detach();
  }

  bool get _vertical => constraints.axis == Axis.vertical;

  Offset _alongAxis(double by) => _vertical ? Offset(0, by) : Offset(by, 0);

  double _along(Offset lag) {
    final along = _vertical ? lag.dy : lag.dx;
    return constraints.reversed ? -along : along;
  }

  SliverPhysicalParentData get _rows =>
      child!.parentData! as SliverPhysicalParentData;

  bool get _reachesEnd {
    final last = (child! as RenderSliverMultiBoxAdaptor).lastChild;
    if (last == null) return !(child! as _RenderSliverRows).restsAhead;
    final at = (last.parentData! as SliverMultiBoxAdaptorParentData).index!;
    return at == state.rowCount - 1;
  }

  /// Whether every row stands where the list has it, and none is in the hand.
  bool get isAtRest =>
      _raised == null &&
      _lowered.isEmpty &&
      state.widget.still.isEmpty &&
      state.ghosts.isEmpty &&
      lag == 0 &&
      !probes.any((probe) => (probe as _RenderProbe).moving);

  // Lays the rows out where they show. While the list is drawn longer than its
  // rows, a scroll at its end stands past where they end: they are laid out as
  // if it had come back already, and drawn where the scroll is.
  void _layOutRows(double lag) {
    final scroll = constraints.scrollOffset;
    final to = lag <= 0
        ? scroll
        : math.min(
            scroll,
            math.max<double>(
              0,
              math.max(
                _length - constraints.remainingPaintExtent,
                scroll - lag,
              ),
            ),
          );
    final held = _held;
    _settled = held?.row;
    _ahead = to - scroll;
    (child! as _RenderSliverRows)
      ..held = held
      ..ahead = -_ahead;
    if (child!.geometry?.scrollOffsetCorrection != null) {
      // The scroll went as the rows asked, which they do not hear of where they
      // are laid out for the same place again: they would ask for it anew.
      invokeLayoutCallback<SliverConstraints>((_) => child!.markNeedsLayout());
    }
    child!.layout(
      to == scroll
          ? constraints
          : constraints.copyWith(
              scrollOffset: to,
              cacheOrigin: math.max(constraints.cacheOrigin, -to),
            ),
      parentUsesSize: true,
    );
    final shifted = _list.shifted;
    _list.shifted = 0;
    _goAlong(
      shifted,
      scrolls: child!.geometry!.scrollOffsetCorrection == shifted,
    );
  }

  // How far from the scroll offset the rows are laid out.
  double _ahead = 0;

  // The list as it is drawn, [length] long, and as long as leaves the scroll
  // [room] on its way back.
  SliverGeometry _lagging(double length, {required double room}) {
    final shown = calculatePaintOffset(constraints, from: 0, to: length);
    return SliverGeometry(
      scrollExtent: math.max(length, room),
      paintExtent: shown,
      // Rows past the end on its way to them show, and take touches there.
      hitTestExtent: calculatePaintOffset(
        constraints,
        from: 0,
        to: math.max(length, _length),
      ),
      maxPaintExtent: length,
      cacheExtent: calculateCacheOffset(constraints, from: 0, to: length),
      hasVisualOverflow: true,
    );
  }

  @override
  double childMainAxisPosition(RenderSliver child) => _ahead;

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) => super.hitTestChildren(
    result,
    mainAxisPosition: mainAxisPosition - childMainAxisPosition(child!),
    crossAxisPosition: crossAxisPosition,
  );

  @override
  void resolve() {
    _settled = null;
    state._resolve(this);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IterableProperty<Object>('leaving', state.ghosts, ifEmpty: 'none'))
      ..add(DiagnosticsProperty<Object>('raised', _raised, defaultValue: null))
      ..add(IterableProperty<Object>('lowered', _lowered, ifEmpty: 'none'));
  }
}

class _RenderProbe(
  super.motion,
  super.entry, {
  required super.ghost,

  /// Told the item once nothing can show the probe again.
  required final ValueChanged<LayoutItemEntry> gone,
}) extends LayoutProbeBox {
  BoxConstraints? _lastConstraints;

  @override
  void dispose() {
    gone(entry);
    super.dispose();
  }

  // A sliver ghost takes no room and is not read, so its flip lays it out
  // and reads its semantics again.
  @override
  set ghost(bool value) {
    if (value == ghost) return;
    super.ghost = value;
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  SliverConstraints? get _constraints => switch (host) {
    final RenderSliver sliver => sliver.constraints,
    _ => null,
  };

  bool get _vertical => _constraints?.axis != Axis.horizontal;

  @override
  void performLayout() {
    final child = this.child;
    if (!ghost) {
      _lastConstraints = constraints;
      super.performLayout();
      _drawnSize = laidOutSize;
      host?.scheduleResolve();
      return;
    }
    if (child == null) {
      size = _drawnSize = constraints.smallest;
      return;
    }
    // As long as it was, and as wide as the list is now.
    final last = _lastConstraints ?? constraints;
    child.layout(
      _vertical
          ? last.copyWith(
              minWidth: constraints.minWidth,
              maxWidth: constraints.maxWidth,
            )
          : last.copyWith(
              minHeight: constraints.minHeight,
              maxHeight: constraints.maxHeight,
            ),
      parentUsesSize: true,
    );
    _drawnSize = child.size;
    host?.scheduleResolve();
    size = constraints.constrain(
      _vertical ? Size(child.size.width, 0) : Size(0, child.size.height),
    );
  }

  _RowPlace? get _place {
    RenderObject? node = this;
    while (node is RenderBox) {
      if (node.parentData case final _RowPlace data) {
        return data;
      }
      node = node.parent;
    }
    return null;
  }

  int get _listIndex => _place?.index ?? 0;

  /// Whether the row is out of view and only kept alive: the list lays it out
  /// nowhere.
  bool get keptAlive => _place?.keptAlive ?? false;

  /// Whether the row is out of the list's layout, on its way out of the view.
  bool get passes => _place?.passes ?? false;

  /// How many rows, those that leave aside, were before this one where the
  /// motion has it laid out.
  int laidOutRank = 0;

  /// The child's size: a ghost takes no room but keeps what it drew.
  @override
  Size get drawnSize => _drawnSize;
  Size _drawnSize = Size.zero;

  @override
  Rect? get placed => motion.hostLaidOut(id) == null ? null : layoutRect;

  /// Where the list puts this row, in the list's coordinates.
  @override
  Rect get layoutRect {
    var main = 0.0;
    var cross = 0.0;
    RenderObject node = this;
    while (node is RenderBox) {
      final data = node.parentData;
      if (data is _RowPlace) {
        final at = data.offset ?? 0;
        main += _constraints?.reversed ?? false
            ? -at - (_vertical ? node.size.height : node.size.width)
            : at;
        break;
      }
      if (data is BoxParentData) {
        main += _vertical ? data.offset.dy : data.offset.dx;
        cross += _vertical ? data.offset.dx : data.offset.dy;
      }
      final parent = node.parent;
      if (parent == null) break;
      node = parent;
    }
    final origin = _vertical ? Offset(cross, main) : Offset(main, cross);
    return origin & drawnSize;
  }

  /// [rect], as far along the list as it is, across it where the list has the
  /// row now.
  Rect? acrossOf(Rect? rect) {
    if (rect == null) return null;
    final now = layoutRect;
    return _vertical
        ? Rect.fromLTWH(now.left, rect.top, now.width, rect.height)
        : Rect.fromLTWH(rect.left, now.top, rect.width, now.height);
  }

  /// From where the row is drawn to where the list puts it, or last put it,
  /// in the list's coordinates; null for a row it has not placed.
  Rect? get way =>
      motion.hostLaidOut(id)?.expandToInclude(motion.hostItem(id).rect);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      !ghost && super.hitTest(result, position: position);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (!ghost) super.visitChildrenForSemantics(visitor);
  }
}
