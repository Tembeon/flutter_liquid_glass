import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/foundation/clock_seconds.dart';
import 'package:apple_liquid_glass/src/foundation/list_row_animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/followed.dart';
import 'package:meta/meta.dart';

export 'package:apple_liquid_glass/foundation.dart' show GlassListRowAnimation;
export 'package:apple_liquid_glass/motion/animation.dart'
    show LayoutPlanner, MotionValue;

/// Plans a list change as UIKit's table animates it: every row moves on one
/// critically damped spring of response 0.3 (stiffness 438.65, damping 41.89),
/// whatever spring the change came with, and a row that leaves or arrives wears
/// [rowAnimation]'s pose. Poses of the app's own may bring a spring of their
/// own ([GlassListRowAnimation.animation]).
///
/// A deleted row stays while the rows below slide over it; one with none below
/// it slides up with the end of the list, under the rows above. An inserted
/// row comes down from one row up, or from as far up as the list's end stood,
/// so that of several rows the last comes down with the end of the list. A row
/// still on its way out as another change comes goes along with the row that
/// slides over it. NEAR: a second change so soon after the first was not
/// measured.
///
/// Where rows show what lies under them ([isSeeThrough]), as cards on the glass
/// of a sheet do, no row goes under another by itself: one that leaves fades
/// out in its place, its card with it, and one that arrives fades in where it
/// will stand, on the spring the rows below slide on, as SwiftUI's `List` has
/// them. UIKit's table slides its rows there too, text over text and the card
/// twice as dark.
///
/// A change outside a transaction jumps, as a `reloadData` does.
///
/// With [levelOf] and the [GlassListRowAnimation.automatic] animation, rows
/// that an outline row's expansion brings in, or its collapse takes away,
/// move as a UIKit collection view list moves them: a run of outline rows
/// deeper than the outline
/// row right above it comes out from under that row,
/// stacked up by the run's height, and slides to its place, shown only where
/// the run stands (UIKit's hiding mask, which grows from nothing as the rows
/// below make room); a collapse slides the run back under the row. Every row
/// of such a change moves on the list's spring, critically damped at 0.25
/// (stiffness 631.65, damping 50.27).
///
/// Measured on the iOS 27.2 simulator: the table spring and poses (list-api
/// passport, "Table animations") and the outline's expansion (lists passport,
/// "Accessory glyphs, outline rows and expand animation"). Measured on the iOS
/// 27.3 simulator: rows that come and go on see-through cards, at the end and
/// in the middle (lists passport, "Sections and rows that come or go out of
/// view, and last rows that go").
///
/// See also:
///
///  * [GlassListRowAnimation], how a row leaves or arrives.
///  * [ListEditMotion], a row's change into editing.
///  * [OutlineDisclosureMotion], the turn of an outline's chevron.
@immutable
final class const ListRowPlanner({
  /// How rows leave and arrive.
  final GlassListRowAnimation rowAnimation = GlassListRowAnimation.automatic,

  /// The outline level of the row of an id, null for a row that takes no part
  /// in an outline; null itself where the rows make no outline.
  ///
  /// A row that heads an outline section without being a level of it (a header
  /// row) is level -1.
  final int? Function(Object id)? levelOf,

  /// Whether what lies under a row shows through it, asked with each change, or
  /// null for rows that cover it.
  final bool Function()? isSeeThrough,
}) extends LayoutPlanner {
  /// Plans changes with [rowAnimation].
  this;

  static const _fade = MotionPose(opacity: 0);
  static const _right = MotionPose(offsetFraction: Offset(1, 0), opacity: 0);
  static const _left = MotionPose(offsetFraction: Offset(-1, 0), opacity: 0);

  @override
  Map<Object, LayoutPlan> plan(LayoutChange change) {
    final outline = change.animation == null
        ? const <Object, LayoutPlan>{}
        : _outline(change);
    final spring = change.animation == null
        ? null
        : outline.isEmpty
        ? ListRowPlannerInternal.tableSpring
        : ListRowPlannerInternal.listSpring;
    if (rowAnimation.kind == ListRowAnimationKind.pose) {
      return _posed(change, spring);
    }
    final kind =
        rowAnimation.kind == ListRowAnimationKind.automatic &&
            (isSeeThrough?.call() ?? false)
        ? ListRowAnimationKind.fade
        : rowAnimation.kind;
    final under = _underTheLast(change);
    final endBefore = _endBefore(change);
    return {
      if (spring != null && _slidesUnder(kind))
        ..._goAlong(change, spring, under: under),
      for (final MapEntry(:key, :value) in change.entries.entries)
        key:
            outline[key] ??
            switch (value) {
              LayoutStaying() => LayoutPlan(animation: spring),
              LayoutEntering(:final to, :final shown) => _enter(
                kind,
                to,
                spring,
                endBefore: endBefore,
                mask: shown == null ? null : _listOf(change),
              ),
              LayoutLeaving(:final from) => _leave(
                kind,
                from,
                spring,
                under: under,
              ),
            },
    };
  }

  // The rows of [change] in the poses the app gave, on its animation or on
  // [spring]; a change with none jumps.
  Map<Object, LayoutPlan> _posed(LayoutChange change, Spring? spring) =>
      LayoutPlanner.flip(
        insert: rowAnimation.insert,
        remove: rowAnimation.remove ?? rowAnimation.insert,
        stagger: rowAnimation.stagger.inClockSeconds,
      ).plan(
        LayoutChange(
          time: change.time,
          entries: change.entries,
          animation: spring == null ? null : rowAnimation.animation ?? spring,
        ),
      );

  @override
  bool get appears => rowAnimation.appears;

  // The plans of the rows an outline row's expansion or collapse moves:
  // each run of rows that arrive, or leave, right under a row that stays
  // and is shallower in the outline than all of them.
  Map<Object, LayoutPlan> _outline(LayoutChange change) {
    final levelOf = this.levelOf;
    if (levelOf == null || rowAnimation != GlassListRowAnimation.automatic) {
      return const {};
    }
    final arriving = <(Object, Rect)>[];
    final leaving = <(Object, Rect)>[];
    final staying = <(Object, Rect, Rect)>[];
    final shown = <Object, Rect>{};
    for (final MapEntry(:key, :value) in change.entries.entries) {
      switch (value) {
        case LayoutEntering(:final to):
          arriving.add((key, to));
        case LayoutLeaving(:final from):
          leaving.add((key, from));
        case LayoutStaying(:final from, :final to, shown: final at):
          staying.add((key, from, to));
          shown[key] = at;
      }
    }
    final plans = <Object, LayoutPlan>{};
    for (final run in _runs(arriving)) {
      final top = run.first.$2.top;
      final parent = staying.where((row) => _meets(row.$3.bottom, top));
      if (!_under(parent, run, levelOf)) continue;
      final region = _region(run);
      // The run comes out from under its row where that row shows now, and
      // goes along with it.
      final (row, _, stands) = parent.first;
      final by = shown[row]!.bottom - stands.bottom;
      for (final (id, to) in run) {
        plans[id] = LayoutPlan(
          animation: ListRowPlannerInternal.listSpring,
          origin: to.translate(0, by - region.height),
          mask: region,
          maskAlong: row,
        );
      }
    }
    for (final run in _runs(leaving)) {
      final top = run.first.$2.top;
      final parent = staying.where((row) => _meets(row.$2.bottom, top));
      if (!_under(parent, run, levelOf)) continue;
      // The run goes under its row where that row stands after the change.
      final shift = parent.first.$3.bottom - parent.first.$2.bottom;
      final region = _region(run).translate(0, shift);
      for (final (id, from) in run) {
        plans[id] = LayoutPlan(
          animation: ListRowPlannerInternal.listSpring,
          destination: from.translate(0, shift - region.height),
          mask: region,
          maskAlong: parent.first.$1,
        );
      }
    }
    return plans;
  }

  static bool _meets(double edge, double top) => (edge - top).abs() <= 0.5;

  // Whether [run] stands right under the one row of [parent], all of it
  // deeper in the outline than that row.
  static bool _under(
    Iterable<(Object, Rect, Rect)> parent,
    List<(Object, Rect)> run,
    int? Function(Object id) levelOf,
  ) {
    if (parent.length != 1) return false;
    final level = levelOf(parent.first.$1);
    if (level == null) return false;
    return run.every((row) => (levelOf(row.$1) ?? level) > level);
  }

  // The rows of [rows] that touch, top to bottom, in runs.
  static List<List<(Object, Rect)>> _runs(List<(Object, Rect)> rows) {
    rows.sort((a, b) => a.$2.top.compareTo(b.$2.top));
    final runs = <List<(Object, Rect)>>[];
    for (final row in rows) {
      if (runs.isNotEmpty && _meets(runs.last.last.$2.bottom, row.$2.top)) {
        runs.last.add(row);
      } else {
        runs.add([row]);
      }
    }
    return runs;
  }

  static Rect _region(List<(Object, Rect)> run) =>
      run.map((row) => row.$2).reduce((a, b) => a.expandToInclude(b));

  // Where the rows that leave the end of the list go, which no row below comes
  // to cover: up with the end of the list, under the rows that stay, or to the
  // start of the list where none does. Null for a list that keeps its end.
  static _UnderTheLast? _underTheLast(LayoutChange change) {
    Rect? staying;
    Rect? leaving;
    Rect? leavingShown;
    for (final entry in change.entries.values) {
      switch (entry) {
        case LayoutStaying(:final to) || LayoutEntering(:final to):
          staying = staying?.expandToInclude(to) ?? to;
        case LayoutLeaving(:final from, :final shown):
          leaving = leaving?.expandToInclude(from) ?? from;
          leavingShown = leavingShown?.expandToInclude(shown) ?? shown;
      }
    }
    if (leaving == null || leavingShown == null) return null;
    final end = staying?.bottom ?? leaving.top;
    if (end >= leaving.bottom - 0.5) return null;
    return (
      end: end,
      by: end - leaving.bottom,
      // A row still on its way from an earlier change shows past its slot.
      shown: (staying?.expandToInclude(leaving) ?? leaving).expandToInclude(
        leavingShown,
      ),
    );
  }

  // The rows still on their way out from an earlier change, each sent as far
  // as [change] sends the row that slides over it, or the end of the list where
  // none does, and no further down than that end, as a row lower than it may be
  // the last over it: left where they were they would come out from under it.
  Map<Object, LayoutPlan> _goAlong(
    LayoutChange change,
    Spring spring, {
    required _UnderTheLast? under,
  }) {
    if (change.leaving.isEmpty) return const {};
    final end = change.entries.values
        .map(
          (entry) => switch (entry) {
            LayoutStaying(:final to) || LayoutEntering(:final to) => to.bottom,
            LayoutLeaving() => null,
          },
        )
        .nonNulls
        .fold<double?>(
          null,
          (end, bottom) => math.max(end ?? bottom, bottom),
        );
    double? by(Rect leaving) {
      double? nearest;
      double? by;
      for (final entry in change.entries.values) {
        final (from, to) = switch (entry) {
          LayoutStaying(:final from, :final to) => (from, to.top - from.top),
          LayoutLeaving(:final from) => (from, under?.by ?? 0),
          LayoutEntering() => (null, 0.0),
        };
        if (from == null || from.top < leaving.top - 0.5) continue;
        if (nearest != null && from.top >= nearest) continue;
        (nearest, by) = (from.top, to);
      }
      return by;
    }

    return {
      for (final MapEntry(:key, value: rect) in change.leaving.entries)
        if (by(rect) ?? under?.by ?? 0 case final by)
          if (math.min(by, (end ?? double.infinity) - rect.bottom) case final by
              when by != 0)
            key: LayoutPlan(
              animation: spring,
              destination: rect.translate(0, by),
            ),
    };
  }

  // Whether a row that leaves goes under others, all there, and does not fade.
  static bool _slidesUnder(ListRowAnimationKind kind) => switch (kind) {
    ListRowAnimationKind.automatic ||
    ListRowAnimationKind.top ||
    ListRowAnimationKind.bottom => true,
    _ => false,
  };

  // Where the list ended before [change], or its start where it had no rows:
  // no row that arrives starts below it.
  static double _endBefore(LayoutChange change) {
    var end = double.negativeInfinity;
    var start = double.infinity;
    for (final entry in change.entries.values) {
      switch (entry) {
        case LayoutStaying(:final from) || LayoutLeaving(:final from):
          end = math.max(end, from.bottom);
        case LayoutEntering(:final to):
          start = math.min(start, to.top);
      }
    }
    return end.isFinite ? end : start;
  }

  // Where the rows of [change] stand: where one that comes back while it leaves
  // shows, as what lies past the end it left under stays hidden.
  static Rect _listOf(LayoutChange change) => [
    for (final entry in change.entries.values)
      if (entry case LayoutStaying(:final to) || LayoutEntering(:final to)) to,
  ].reduce((a, b) => a.expandToInclude(b));

  static LayoutPlan _enter(
    ListRowAnimationKind kind,
    Rect to,
    Spring? spring, {
    required double endBefore,
    required Rect? mask,
  }) {
    final up = to.translate(0, -math.max(to.height, to.bottom - endBefore));
    return switch (kind) {
      // Planned before, with the poses the app gave ([_posed]).
      ListRowAnimationKind.pose ||
      ListRowAnimationKind.none => const LayoutPlan(),
      ListRowAnimationKind.fade => LayoutPlan(
        animation: spring,
        absent: _fade,
      ),
      ListRowAnimationKind.right => LayoutPlan(
        animation: spring,
        absent: _right,
      ),
      ListRowAnimationKind.left => LayoutPlan(
        animation: spring,
        absent: _left,
      ),
      ListRowAnimationKind.top || ListRowAnimationKind.automatic => LayoutPlan(
        animation: spring,
        origin: up,
        mask: mask,
      ),
      ListRowAnimationKind.bottom => LayoutPlan(
        animation: spring,
        origin: to.translate(0, to.height),
        mask: mask,
      ),
      ListRowAnimationKind.middle => LayoutPlan(
        animation: spring,
        origin: to.translate(0, -to.height / 2),
        absent: _fade,
      ),
    };
  }

  static LayoutPlan _leave(
    ListRowAnimationKind kind,
    Rect from,
    Spring? spring, {
    required _UnderTheLast? under,
  }) => switch (kind) {
    ListRowAnimationKind.pose ||
    ListRowAnimationKind.none => const LayoutPlan(),
    ListRowAnimationKind.fade => LayoutPlan(animation: spring, absent: _fade),
    ListRowAnimationKind.right => LayoutPlan(
      animation: spring,
      absent: _right,
    ),
    ListRowAnimationKind.left => LayoutPlan(animation: spring, absent: _left),
    ListRowAnimationKind.top => LayoutPlan(
      animation: spring,
      destination: from.translate(0, -from.height),
    ),
    ListRowAnimationKind.bottom || ListRowAnimationKind.automatic
        when under != null && from.bottom > under.end + 0.5 =>
      LayoutPlan(
        animation: spring,
        destination: from.translate(0, under.by),
        mask: under.shown,
      ),
    ListRowAnimationKind.bottom ||
    ListRowAnimationKind.automatic => LayoutPlan(animation: spring),
    ListRowAnimationKind.middle => LayoutPlan(
      animation: spring,
      destination: from.translate(0, -from.height / 2),
      absent: _fade,
    ),
  };

  @override
  bool operator ==(Object other) =>
      other is ListRowPlanner &&
      other.rowAnimation == rowAnimation &&
      other.levelOf == levelOf &&
      other.isSeeThrough == isSeeThrough;

  @override
  int get hashCode => Object.hash(rowAnimation, levelOf, isSeeThrough);

  @override
  String toString() =>
      'ListRowPlanner($rowAnimation${levelOf == null ? '' : ', has levelOf'}'
      '${isSeeThrough == null ? '' : ', has isSeeThrough'})';
}

/// The end of a list that rows leave: where it stands without them, how far
/// that is, and where its rows show on the way.
typedef _UnderTheLast = ({double end, double by, Rect shown});

/// Package-internal members of [ListRowPlanner].
@internal
extension ListRowPlannerInternal on ListRowPlanner {
  /// UIKit's table spring, critically damped at 0.3.
  ///
  /// Measured on the iOS 27.2 simulator (list-api passport, "Table
  /// animations").
  static const tableSpring = Spring.response(0.3, dampingRatio: 1);

  /// UIKit's collection view list spring, critically damped at 0.25: an
  /// outline's rows move on it as a row expands or collapses, and the row's
  /// chevron turns on it.
  static const listSpring = Spring.response(0.25, dampingRatio: 1);
}

/// A list row's change into and out of editing: [progress] runs from 0,
/// out of editing, to 1 on UIKit's table spring, critically damped at 0.3,
/// which moves the content, slides and fades the edit control in and
/// fades the reorder control.
///
/// Measured on the iOS 27.2 simulator (list-api passport, "Table animations").
///
/// See also:
///
///  * [ListRowPlanner], which moves the rows around it.
final class ListEditMotion({super.clock}) extends Motion {
  /// Creates the motion of a row out of editing.
  this;

  /// How far the row has gone into editing.
  double get progress => _progress.valueAt(now);
  late final _progress = own(MotionValue<double>(0));

  /// The row goes into editing, or out of it, at time [t]: on the spring
  /// when [animated], at once otherwise.
  void edit(double t, {required bool editing, required bool animated}) {
    advance(t);
    final target = editing ? 1.0 : 0.0;
    if (animated) {
      _progress.retarget(t, target, spring: ListRowPlannerInternal.tableSpring);
    } else {
      _progress.snap(t, target);
    }
  }

  /// Whether the row rests out of editing.
  bool get restsOut =>
      followed(_progress.target == 0 && progress <= MotionRest.opacity);
}

/// The turn of an outline row's disclosure chevron: 0 pointing forward, 1
/// pointing down, a quarter turn on the critically damped 0.25 s spring a
/// UIKit collection view list moves on, not the 0.3 s table spring of the
/// rows ([ListEditMotion]).
///
/// Measured on the iOS 27.2 simulator (lists passport, "Accessory glyphs,
/// outline rows and expand animation").
///
/// See also:
///
///  * [ListRowPlanner], which moves the outline's rows.
final class OutlineDisclosureMotion({required var bool _expanded, super.clock})
    extends Motion {
  /// Creates the turn of a row that is expanded or not.
  this;

  /// How far the chevron has turned toward pointing down.
  double get turn => _turn.valueAt(now);
  late final _turn = own(MotionValue<double>(_expanded ? 1 : 0));

  /// The row expands or collapses at time [t].
  void expand(double t, {required bool expanded}) {
    advance(t);
    if (expanded == _expanded) return;
    final turn = _turn;
    _expanded = expanded;
    turn.retarget(
      t,
      expanded ? 1 : 0,
      spring: ListRowPlannerInternal.listSpring,
    );
  }
}
