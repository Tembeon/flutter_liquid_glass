import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/list_order/list_order.dart';
import 'package:apple_liquid_glass/src/raw/reveal_insets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/animation.dart' show LayoutPlanner;
export 'package:apple_liquid_glass/motion/widgets.dart'
    show MotionDragOperation, MotionDrop;

/// Lets the rows of a list be picked up and dropped into it and into the other
/// lists that take a [T], by a hold, by a mouse, by the keyboard and by a
/// screen reader: the [RawGlassList.drag] of a list, the `drag` of a
/// `GlassListSection` and of a `GlassSliverListSection`.
///
/// UIKit: `UITableViewDragDelegate` and `UITableViewDropDelegate`. SwiftUI:
/// `draggable` rows in a `ForEach` with a `dropDestination`.
///
/// ```dart
/// GlassSliverListSection(
///   header: const Text('Today'),
///   ids: today,
///   itemCount: today.length,
///   itemBuilder: (context, i) => GlassListRow(title: Text(today[i].name)),
///   drag: GlassListDrag<Task>(
///     semanticLabel: 'Today',
///     onDrop: (drop) => setState(() {
///       later = drop.outOf(later);
///       today = drop.into(today);
///     }),
///   ),
/// )
/// ```
///
/// The ids of the list are what is carried, each a [T], and they are taken by
/// everything that takes a [T]: another section, a `SliverMotionDragList`, a
/// `MotionDropTarget`. The rows part for what is held over them, at the height
/// it has where it comes from, and the card stays one card around the gap.
///
/// It behaves as a [SliverMotionDragList], which says what [onDrop] and the
/// others do, and goes beside [RawGlassList.onReorderItem], whose handles move
/// a row inside its own list in editing.
///
/// See also:
///
///  * [SliverMotionDragList], the same for rows with no list's look.
///  * [MotionDropTarget], a place that takes a row, such as a folder.
@immutable
final class const GlassListDrag<T extends Object>({
  /// Called when something is dropped on the list; null for one that gives and
  /// takes nothing.
  required final ValueChanged<MotionDrop<T>>? onDrop,

  /// The list's name, such as "Today": a screen reader offers "Move to Today"
  /// on everything that can be dropped here. Null offers nothing.
  final String? semanticLabel,

  /// Whether the list takes these things; it takes every [T] when null.
  final bool Function(List<T> items)? accepts,

  /// Everything that is carried when a row is picked up, such as all that is
  /// selected if it is among them; the row alone when null. Those of this list
  /// are dropped in the order it has them.
  final List<T> Function(T item)? carries,

  /// What a drag from here may do; the first is what it does by itself.
  final Set<MotionDragOperation> operations = const {.move},

  /// Whether a row can be picked up; all can when null.
  final bool Function(T item)? canLift,
}) {
  /// Lets rows be dropped as [onDrop] takes them.
  this;

  Widget _list(_RawGlassListState list) {
    assert(() {
      for (final id in list._shown) {
        if (id is T) continue;
        throw FlutterError.fromParts([
          ErrorSummary(
            'A GlassListDrag<$T> is given to a list with the id $id of type '
            '${id.runtimeType}, not $T.',
          ),
          ErrorDescription('What is dragged from row to row are the ids.'),
          ErrorHint(
            'Give the list its things as ids, or the drag the type of the ids.',
          ),
        ]);
      }
      return true;
    }(), 'says what is wrong');
    return _rows(list);
  }

  Widget _rows(_RawGlassListState list) => SliverMotionDragList<T>(
    items: switch (list._shown) {
      final List<T> items => items,
      final ids => ids.cast<T>().toList(),
    },
    itemBuilder: list._buildRow,
    onDrop: onDrop,
    semanticLabel: semanticLabel,
    accepts: accepts,
    carries: carries,
    operations: operations,
    canLift: canLift,
    borderRadius: list.widget.dragRadius,
    motion: list._motion,
    rowsBuilder: (context, rows) {
      final sliver = list._sliver(
        rows.ids,
        away: rows.away,
        still: rows.still,
        guests: rows.guests,
        rowOf: (id) => rows.itemBuilder(context, id),
      );
      return list.widget.cardBuilder?.call(context, rows.parted, sliver) ??
          sliver;
    },
  );
}

/// The rows of a list by id in a sliver: a change of [ids] inside
/// `withSpring` slides the rows that stay to their new places, fades new
/// rows in and gone rows out where they were, and moves reordered rows;
/// outside one it jumps.
///
/// UIKit: `UITableView` `performBatchUpdates` with `insertRows`,
/// `deleteRows` and `moveRow`, and its reorder control. SwiftUI: `ForEach`
/// in a `List`, with `onMove`. Flutter: `SliverAnimatedList`, and
/// `SliverReorderableList`.
///
/// It has no look of its own: `GlassSliverListSection` gives rows its
/// card. Rows are built lazily by id ([SliverMotionList]). By default a
/// change moves the rows as UIKit's table does ([ListRowPlanner]): on one
/// critically damped spring of response 0.3 whatever the transaction's
/// spring, a deleted row staying while the rows below slide over it and an
/// inserted one coming down from one row up.
///
/// With [onReorderItem], a [RawGlassReorderHandle] inside a row drags it:
/// the row lifts at the touch, before any movement, and follows the finger
/// up and down, drawn above the others ([liftOf] says how lifted it is);
/// a row gives way, on a critically damped spring of response 0.3, once the
/// held row's center passes the edge between the two as they will stand
/// after the swap. On release the row heads to its place on a critically
/// damped spring whose response is 0.0085 s for each point it has to go, at
/// most 0.3 s, and [onReorderItem] hears where it went, as Flutter's
/// `onReorderItem` does: the index the row had and the index it has once
/// moved. A cancel, or [ids] changed by the app during the drag, puts the
/// rows back without a call. Held at an end of what the scroll view around the
/// list shows between the bars, the row scrolls it, as Flutter's
/// `SliverReorderableList` does ([MotionEdgeScroll]).
///
/// Fidelity. Fitted to the iOS 27.2 simulator's frames: the lift, the swap rule
/// and the swap and release springs ([ListReorder]; list API passport, "Reorder
/// drag"). Measured: the table's spring of response 0.3 for a change of the
/// rows (list API passport, "Table animations"). Upward swaps mirror the
/// downward ones, which were the ones captured. The scroll at the list's ends
/// has Flutter's speed: UIKit's was not measured.
///
/// See also:
///
///  * `GlassListSection` and `GlassSliverListSection`, which draw its rows on
///    a card.
///  * [ListRowPlanner], how a change of its rows moves.
///  * [RawGlassReorderHandle], which drags its row.
///  * [SliverAnimatedList], the Flutter sliver for animated rows.
class const RawGlassList({
  /// What identifies each row, in order.
  required final List<Object> ids,

  /// Builds the row of an id.
  required final Widget Function(BuildContext context, Object id) itemBuilder,

  /// How a change of the rows animates.
  final LayoutPlanner planner = const ListRowPlanner(),

  /// Called when a dragged row is dropped somewhere else, with the index it
  /// had and the index it takes once moved; null for a list whose rows do
  /// not reorder.
  final void Function(int fromIndex, int toIndex)? onReorderItem,

  /// Lets rows be picked up and dropped into this list and others; null for
  /// rows that stay in their list.
  ///
  /// [itemBuilder] is then asked for the row of an id [ids] does not have, as
  /// one is held over the list: [guestSizeOf] says how large it is where it
  /// comes from.
  final GlassListDrag<Object>? drag,

  /// The corners of a row in the hand of a [drag], or null for a row that has a
  /// look of its own: with them it lies on a platter with a shadow.
  final BorderRadius? dragRadius,

  /// Puts something around the sliver of the rows of a list with a [drag], such
  /// as the card they stand on, given whether a drag parts them
  /// (`MotionDragRows.parted`).
  final Widget Function(
    BuildContext context,
    ValueListenable<bool> parted,
    Widget rows,
  )?
  cardBuilder,
  super.key,
}) extends StatefulWidget {
  /// Creates a list of the rows [itemBuilder] builds for [ids].
  this;

  /// The size the row around [context] has where a [drag] picked it up, for a
  /// widget inside a row [itemBuilder] built for an id the list does not have;
  /// null for the list's own rows.
  static Size? guestSizeOf(BuildContext context) =>
      _ReorderItem.maybeOf(context, .row)?.guest;

  /// How lifted the row around [context] is, for a widget inside a row
  /// [itemBuilder] built: 1 while a finger holds it, falling to 0 as it
  /// lands, as UIKit fades its shadow; null for a row at rest.
  static ValueListenable<double>? liftOf(BuildContext context) =>
      _ReorderItem.maybeOf(context, .lift)?.lift;

  /// Where the row around [context] stands in its list, for a widget
  /// inside a row [itemBuilder] built: a dragged row's new place counted;
  /// null outside a [RawGlassList].
  static int? positionOf(BuildContext context) =>
      _ReorderItem.maybeOf(context, .place)?.position;

  /// Whether the rows of the list around [context] reorder.
  static bool reordersOf(BuildContext context) =>
      _ReorderItem.maybeOf(context, .row)?.reorders ?? false;

  /// The id of the row around [context], for a widget inside a row
  /// [itemBuilder] built; null outside a [RawGlassList].
  static Object? maybeIdOf(BuildContext context) =>
      _ReorderItem.maybeOf(context, .row)?.id;

  /// The outline level the list's [ListRowPlanner] gives the row around
  /// [context] ([ListRowPlanner.levelOf]), for a widget inside a row
  /// [itemBuilder] built: -1 for a row that heads its section without being
  /// a level of it; null for a row that takes no part in an outline, in a
  /// list that plans no outline, or outside a [RawGlassList].
  static int? levelOf(BuildContext context) =>
      _ReorderItem.maybeOf(context, .row)?.level;

  @override
  State<RawGlassList> createState() => _RawGlassListState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IterableProperty<Object>('ids', ids))
      ..add(DiagnosticsProperty<LayoutPlanner>('planner', planner))
      ..add(
        ObjectFlagProperty<void Function(int fromIndex, int toIndex)>.has(
          'onReorderItem',
          onReorderItem,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassListDrag<Object>>(
          'drag',
          drag,
          defaultValue: null,
        ),
      );
  }
}

class _RawGlassListState() extends State<RawGlassList> {
  late final LayoutMotion _motion = LayoutMotion(
    planner: widget.planner,
    clock: MotionClockScope.of(context),
  );
  late final MotionSelection<double> _lift = _motion.select(
    (_) => _liftNow(),
  );
  late final MotionSelection<bool> _landed = _motion.select(
    (_) => _landing != null && _motion.itemRests(_landing!),
  );
  late final MotionSelection<bool> _settled = _motion.select(
    (m) => m.isSettled,
  );

  // Rows that arrived in the change that runs, and those that left: drawn below
  // the others, so a row coming down from one row up slides out from under its
  // neighbour, and one that goes up with the end of the list goes back there.
  Set<Object> _under = const {};

  // The row in the hand, the order it makes, and its place in it.
  Object? _held;
  List<Object>? _order;
  int _heldAt = 0;
  Object? _landing;
  double _fingerStart = 0;
  double _rowCenter = 0;
  double _slotTop = 0;
  double _dropDistance = 0;
  bool _listening = false;

  // The rows of the last build, a copy, as an app may change its own list in
  // place.
  late List<Object> _ids;

  // The rows as [itemBuilder] gave them, each built in an element of its own,
  // so a change of the order alone builds only the rows whose place in the
  // list changed.
  final Map<Object, _ReorderItem> _rows = {};

  // The app's own row of each id as it was last built. From the moment an id
  // leaves the list its row stays as it was: the app knows the id no more.
  final Map<Object, Widget> _built = {};

  // The outline levels the rows that leave had while they were there, for the
  // same reason.
  final Map<Object, int> _levelsGone = {};

  // The planner given, which knows the levels of the rows that leave.
  LayoutPlanner get _planner => switch (widget.planner) {
    ListRowPlanner(:final rowAnimation, :final levelOf?, :final isSeeThrough)
        when _levelsGone.isNotEmpty =>
      ListRowPlanner(
        rowAnimation: rowAnimation,
        levelOf: (id) => _levelsGone[id] ?? levelOf(id),
        isSeeThrough: isSeeThrough,
      ),
    final planner => planner,
  };

  // How many rows are kept at the most until those that scrolled away go: a
  // list of thousands would hold each it has shown.
  int _mostRows = _fewRows;
  static const int _fewRows = 128;

  void _dropFarRows() {
    if (_rows.length < _mostRows) return;
    bool far(Object id) => _isShown(id) && !_motion.contains(id);
    _rows.removeWhere((id, _) => far(id));
    _built.removeWhere((id, _) => far(id));
    _mostRows = math.max(_fewRows, 2 * _rows.length);
  }

  Widget _buildRow(BuildContext context, Object id) => _isShown(id)
      ? _built[id] = widget.itemBuilder(context, id)
      : _built[id] ?? const SizedBox.shrink();

  // Scrolls the scroll view around at its ends while a row is held.
  MotionEdgeScroll? _scroll;
  double _finger = 0;

  List<Object> get _shown => _order ?? widget.ids;

  // The rows shown, and those of them that take no room, with where they stand
  // in rising order.
  final ListOrder<Object> _rowsShown = ListOrder();
  Set<Object> _away = const {};
  List<int> _awayAt = const [];

  // How often their places changed.
  int _reordered = 0;

  bool _isShown(Object id) => _rowsShown.has(id);

  // Where the row [id] stands among those that take room.
  int? _positionOf(Object id) {
    final at = _rowsShown[id];
    if (at == null || _away.contains(id)) return null;
    return at - countBefore(_awayAt, at);
  }

  int get _roomCount => _rowsShown.length - _awayAt.length;

  @override
  void initState() {
    super.initState();
    _ids = List.of(widget.ids);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listening) return;
    _listening = true;
    _landed.addListener(_endLanding);
    _settled.addListener(_endUnder);
  }

  void _endUnder() {
    if (!_motion.isSettled || !mounted) return;
    if (_under.isEmpty) return;
    setState(() => _under = const {});
  }

  @override
  void didUpdateWidget(RawGlassList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final same = listEquals(_ids, widget.ids);
    if (!same) {
      final (old, now) = changedBetween(_ids, widget.ids);
      _ids = List.of(widget.ids);
      _levelsGone.removeWhere((id, _) => now.contains(id));
      final gone = old.difference(now);
      for (final id in gone) {
        if (_rows[id]?.level case final level?) _levelsGone[id] = level;
      }
      final under = {...now.difference(old), ...gone};
      if (under.isNotEmpty) {
        _under = {..._under, ...under};
        // A change that jumped settles in the frame it is laid out in.
        _motion.clock.schedulePublish(_endUnder);
      }
    }
    _rows.clear();
    _motion.planner = _planner;
    if (_held != null && (!same || widget.onReorderItem == null)) {
      _cancel(_motion.clock.now);
    }
  }

  @override
  void dispose() {
    _stopScrolling();
    _landed.removeListener(_endLanding);
    _settled.removeListener(_endUnder);
    super.dispose();
  }

  double _liftNow() {
    if (_held != null) return 1;
    final id = _landing;
    if (id == null || _dropDistance <= 0) return 0;
    final laid = _motion.laidOut(id);
    if (laid == null) return 0;
    final drawn = _motion.item(id).rect;
    return ((drawn.top - laid.top).abs() / _dropDistance).clamp(0.0, 1.0);
  }

  void _endLanding() {
    if (!_landed.value || !mounted) return;
    setState(() => _landing = null);
  }

  bool _pickUp(Object id, double t, double y) {
    if (widget.onReorderItem == null || _held != null) return false;
    final laid = _motion.laidOut(id);
    if (laid == null) return false;
    if (_landing case final landing?) _motion.releaseItem(t, landing);
    // A row on its way lifts from where it shows.
    final drawn = _motion.item(id).rect;
    setState(() {
      _held = id;
      _landing = null;
      _order = widget.ids.toList();
      _heldAt = _order!.indexOf(id);
      _fingerStart = y;
      _rowCenter = drawn.center.dy;
      _slotTop = laid.top;
    });
    _motion.holdItem(
      t,
      id,
      laid.shift(Offset(0, drawn.center.dy - laid.center.dy)),
    );
    _finger = y;
    final scrollable = Scrollable.maybeOf(context, axis: Axis.vertical);
    if (scrollable != null && scrollable.axisDirection == AxisDirection.down) {
      _scroll = MotionEdgeScroll(
        scrollable: scrollable,
        // The row stays under the finger as the content passes below it.
        onScrolled: () => _move(_motion.clock.now, _finger),
      );
    }
    return true;
  }

  void _stopScrolling() {
    _scroll?.dispose();
    _scroll = null;
  }

  void _move(double t, double y) {
    _finger = y;
    final id = _held;
    final laid = id == null ? null : _motion.laidOut(id);
    if (id == null || laid == null) return;
    _scroll?.carry(
      Rect.fromLTRB(0, y - laid.height / 2, 0, y + laid.height / 2),
    );
    final scrolled = _scroll?.scrolled ?? 0;
    final top = _rowCenter + y - _fingerStart + scrolled - laid.height / 2;
    _motion.holdItem(
      t,
      id,
      Rect.fromLTWH(laid.left, top, laid.width, laid.height),
    );
    final order = _order!;
    final at = _heldAt;
    final place = ListReorder.place(
      order.length,
      (i) =>
          _motion.contains(order[i]) ? _motion.laidOut(order[i])?.height : null,
      at: at,
      slotTop: _slotTop,
      center: top + laid.height / 2,
    );
    if (place.at == at) return;
    _slotTop = place.slotTop;
    ListReorder.giveWay(
      () => setState(() {
        _order = order.toList()
          ..removeAt(at)
          ..insert(place.at, id);
        _heldAt = place.at;
      }),
    );
  }

  void _drop(double t, {required bool moves}) {
    final id = _held;
    if (id == null) return;
    _stopScrolling();
    final from = widget.ids.indexOf(id);
    final to = _heldAt;
    final drawn = _motion.item(id).rect.top;
    final distance = (drawn - _slotTop).abs();
    ListReorder.land(_motion, t, id, distance: distance);
    _change(() {
      _held = null;
      _landing = id;
      _dropDistance = distance;
      _order = null;
    });
    if (moves && from != to && from >= 0) {
      tellApp(() => widget.onReorderItem?.call(from, to));
    }
  }

  // A drop that comes as the list is given other rows moves them from the next
  // frame on.
  void _change(VoidCallback change) {
    change();
    tellApp(() {
      if (mounted) ListReorder.giveWay(() => setState(() {}));
    });
  }

  // The held row's place, where the list lays it out now: rows of another
  // height move it.
  void _laidOut(LayoutChange change) {
    if (_held case final held?) {
      _slotTop = _motion.laidOut(held)?.top ?? _slotTop;
    }
  }

  void _cancel(double t) => _drop(t, moves: false);

  // Where the rows drawn begin and end, walked once a frame for every row that
  // asks.
  late final _edges = _motion.select((_) => _edgesNow);

  // The rows' places while a finger moves a row or it lands: they count then,
  // and not where the rows are drawn.
  late final _handled = _motion.select(
    (_) => _held != null || _landing != null ? _reordered : null,
  );

  // One for as long as the row is there: a row built again keeps its clip.
  final Map<
    Object,
    (double, ValueListenable<double>?, MotionSelection<ListRowEnds>)
  >
  _ends = {};

  MotionSelection<ListRowEnds> _endsNear(
    Object id,
    double within,
    ValueListenable<double>? lift,
  ) {
    if (_ends[id] case (final last, final by, final ends)
        when last == within && identical(by, lift)) {
      return ends;
    }
    final shown = _motion.select(
      (motion) => motion.contains(id) ? _shownOf(id).$1 : null,
    );
    final ends = MotionSelection(
      () {
        final (:top, :bottom) = _endsOf(id, shown.value, within);
        // In the hand it is a card of its own, round at both ends.
        final lies = lift == null ? 1 : 1 - lift.value.clamp(0.0, 1.0);
        return (top: top * lies, bottom: bottom * lies);
      },
      clock: _motion.clock,
    );
    _ends[id] = (within, lift, ends);
    return ends;
  }

  ListRowEnds _endsOf(Object id, Rect? shown, double within) {
    final handled = _handled.value != null;
    if (handled || shown == null) {
      final at = _positionOf(id);
      return (
        top: at == 0 ? 0 : within,
        bottom: at == _roomCount - 1 ? 0 : within,
      );
    }
    final (:top, :bottom) = _edges.value;
    return (
      top: (shown.top - top).clamp(0, within),
      bottom: (bottom - shown.bottom).clamp(0, within),
    );
  }

  // Infinitely far off where the first or the last row is not among those
  // drawn. A row that fades or goes sideways gives its edge up as it goes, to
  // the row that is left there.
  ({double top, double bottom}) get _edgesNow {
    var (top, bottom) = (double.infinity, double.negativeInfinity);
    final passing = <(Rect, double)>[];
    for (final id in _motion.ids) {
      final (rect, there) = _shownOf(id);
      if (there < 1) {
        passing.add((rect, there));
        continue;
      }
      top = math.min(top, rect.top);
      bottom = math.max(bottom, rect.bottom);
    }
    for (final (rect, there) in passing) {
      if (top.isInfinite) (top, bottom) = (rect.top, rect.bottom);
      top += math.min(0, rect.top - top) * there;
      bottom += math.max(0, rect.bottom - bottom) * there;
    }
    final ends = _rowsShown.things;
    return (
      top: ends.isEmpty || _motion.contains(ends.first)
          ? top
          : double.negativeInfinity,
      bottom: ends.isEmpty || _motion.contains(ends.last)
          ? bottom
          : double.infinity,
    );
  }

  // Where a row shows, and how much of it is there.
  (Rect, double) _shownOf(Object id) {
    final LayoutItem(:rect, :pose, :mask) = _motion.item(id);
    final aside = rect.width == 0
        ? 0.0
        : (pose.offset.dx / rect.width + pose.offsetFraction.dx).abs();
    return (
      mask == null
          ? rect
          : Rect.fromLTRB(
              rect.left,
              rect.top.clamp(mask.top, mask.bottom),
              rect.right,
              rect.bottom.clamp(mask.top, mask.bottom),
            ),
      pose.opacity * (1 - aside).clamp(0, 1),
    );
  }

  void _step(Object id, int by) {
    final from = widget.ids.indexOf(id);
    final to = from + by;
    if (from < 0 || to < 0 || to >= widget.ids.length) return;
    tellApp(
      () => ListReorder.giveWay(() => widget.onReorderItem?.call(from, to)),
    );
    MotionDragScope.tellMoved(context, to: to, of: widget.ids.length);
  }

  @override
  Widget build(BuildContext context) =>
      widget.drag?._list(this) ?? _sliver(_shown);

  // The rows of [shown], those [away] with a drag taking no room, each as
  // [rowOf] gives it or built here.
  Widget _sliver(
    List<Object> shown, {
    Set<Object> away = const {},
    Set<Object> still = const {},
    Map<Object, Size> guests = const {},
    Widget Function(Object id)? rowOf,
  }) {
    if (_rowsShown.take(shown) || !setEquals(away, _away)) {
      _reordered++;
      _away = away;
      _awayAt = [for (final id in away) _rowsShown[id]!]..sort();
      bool gone(Object id) => !_isShown(id) && !_motion.contains(id);
      _built.removeWhere((id, _) => gone(id));
      _ends.removeWhere((id, _) => gone(id));
      _levelsGone.removeWhere((id, _) => gone(id));
    }
    final count = _roomCount;
    final raised = _held ?? _landing;
    final levelOf = switch (_planner) {
      final ListRowPlanner planner => planner.levelOf,
      _ => null,
    };
    return SliverMotionList(
      ids: shown,
      motion: _motion,
      onLayout: _laidOut,
      raised: raised,
      lowered: _under,
      still: still,
      itemBuilder: (context, id) {
        final last = _rows[id];
        if (last == null) _dropFarRows();
        final position = _positionOf(id);
        final row = _ReorderItem(
          state: this,
          id: id,
          level: levelOf?.call(id),
          position: position,
          last: position == count - 1,
          lift: id == raised ? _lift : null,
          reorders: widget.onReorderItem != null,
          guest: guests[id],
          child:
              rowOf?.call(id) ??
              last?.child ??
              Builder(builder: (context) => _buildRow(context, id)),
        );
        return last != null &&
                identical(row.child, last.child) &&
                !row.updateShouldNotify(last)
            ? last
            : _rows[id] = row;
      },
    );
  }
}

/// How far the edges of a row are drawn from those of its list's rows, in
/// points.
@internal
typedef ListRowEnds = ({double top, double bottom});

/// How far the row around [context] is drawn from the first and the last edge
/// of the list's rows as they move, for a widget inside a row of a
/// [RawGlassList] that shapes the card they stand on: its corners belong to
/// the edge that shows, which a new last row still slides out to. Null outside
/// a [RawGlassList].
///
/// A distance of [within] or more reads as [within], so that a row further in
/// hears nothing of a list that moves. While a finger moves a row it is the
/// rows' places that count: the edge row 0 and all others [within].
@internal
MotionSelection<ListRowEnds>? listRowEndsOf(
  BuildContext context, {
  required double within,
}) {
  final row = _ReorderItem.maybeOf(context, .row);
  return row?.state._endsNear(row.id, within, listRowLiftOf(context));
}

/// How far a [RawGlassList.drag] has lifted the row around [context], for a
/// widget inside a row of a [RawGlassList]; null where none can.
@internal
ValueListenable<double>? listRowLiftOf(BuildContext context) =>
    _ReorderItem.maybeOf(context, .row)?.state.widget.drag == null
    ? null
    : MotionDragSource.liftOf(context);

/// Where the row around [context] shows among those of its [RawGlassList], or
/// null outside one: as it is now, so that a row that moves is not built again
/// for it.
@internal
int? listRowPlaceOf(BuildContext context) {
  final row = context.getInheritedWidgetOfExactType<_ReorderItem>();
  return row?.state._rowsShown[row.id];
}

// What a widget inside a row reads of it: what the row is, where it stands
// in the list, or how lifted it is. A row that only moves builds again just
// what shows its place.
enum _RowAspect() {
  row,
  place,
  lift,
}

class const _ReorderItem({
  required final _RawGlassListState state,
  required final Object id,
  required final int? level,
  required final int? position,
  required final bool last,
  required final ValueListenable<double>? lift,
  required final bool reorders,
  required final Size? guest,
  required super.child,
}) extends InheritedModel<_RowAspect> {
  static _ReorderItem? maybeOf(BuildContext context, _RowAspect aspect) =>
      InheritedModel.inheritFrom<_ReorderItem>(context, aspect: aspect);

  bool _changed(_ReorderItem old, _RowAspect aspect) => switch (aspect) {
    .row =>
      id != old.id ||
          level != old.level ||
          reorders != old.reorders ||
          guest != old.guest,
    .place => position != old.position || last != old.last,
    .lift => lift != old.lift,
  };

  @override
  bool updateShouldNotify(_ReorderItem oldWidget) =>
      _RowAspect.values.any((aspect) => _changed(oldWidget, aspect));

  @override
  bool updateShouldNotifyDependent(
    _ReorderItem oldWidget,
    Set<_RowAspect> dependencies,
  ) => dependencies.any((aspect) => _changed(oldWidget, aspect));
}

/// What drags its row of a [RawGlassList] that reorders: a touch on it
/// lifts the row at once and moves it with the finger, held against the
/// scroll around the list.
///
/// UIKit: `UITableViewCell`'s reorder control. SwiftUI: a row of a `List`
/// with `onMove` in editing. Flutter: `ReorderableDragStartListener`.
///
/// Outside a list that reorders it is its [child] alone. A screen reader
/// reads it as [semanticLabel] (the localized "Reorder" when null) with a
/// move up and a move down action, which move the row one place. It is a Tab
/// stop, and the up and down arrows there move the row the same way. NEAR: the
/// keys are the package's own; iOS moves a row without a finger only through
/// the two actions, not measured with a keyboard.
///
/// See also:
///
///  * [RawGlassList], the list whose rows it drags.
///  * `GlassListAccessory.reorder`, the iOS reorder control.
///  * [ListReorder], the motion of the drag.
class const RawGlassReorderHandle({
  /// What shows the handle, such as the three lines of UIKit's grip.
  required final Widget child,

  /// What a screen reader reads for the handle.
  final String? semanticLabel,

  /// Whether the handle drags its row; turned off while a finger drags,
  /// the drag is cancelled and the rows go back.
  final bool enabled = true,

  /// Carries the handle's states, focused while the keyboard is on it, which
  /// [child] shows.
  final WidgetStatesController? statesController,

  /// The handle's focus node, or null for its own.
  final FocusNode? focusNode,
  super.key,
}) extends StatefulWidget {
  /// Makes [child] drag its row.
  this;

  @override
  State<RawGlassReorderHandle> createState() => _RawGlassReorderHandleState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(StringProperty('semanticLabel', semanticLabel, defaultValue: null))
      ..add(DiagnosticsProperty<bool>('enabled', enabled, defaultValue: true))
      ..add(
        DiagnosticsProperty<WidgetStatesController>(
          'statesController',
          statesController,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<FocusNode>(
          'focusNode',
          focusNode,
          defaultValue: null,
        ),
      );
  }
}

class const _MoveRowIntent(final int by) extends Intent;

class _RawGlassReorderHandleState() extends State<RawGlassReorderHandle> {
  static const Map<ShortcutActivator, Intent> _shortcuts = {
    SingleActivator(LogicalKeyboardKey.arrowUp): _MoveRowIntent(-1),
    SingleActivator(LogicalKeyboardKey.arrowDown): _MoveRowIntent(1),
  };

  late final _input = _HandleInput(this);
  late final List<Interaction> _interactions = [_input];
  late final Map<Type, Action<Intent>> _keys = {
    _MoveRowIntent: CallbackAction<_MoveRowIntent>(
      onInvoke: (intent) {
        if (_input.holding) return null;
        _item?.state._step(_item!.id, intent.by);
        _followRow();
        return null;
      },
    ),
  };
  FocusNode? _ownFocus;
  _ReorderItem? _item;

  // After the frame: the one that moves the row lays it out where it goes, and
  // draws it where it was, on the way there.
  void _followRow() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final item = _item;
    if (!mounted || item == null) return;
    final box = context
        .getElementForInheritedWidgetOfExactType<_ReorderItem>()
        ?.findRenderObject();
    final motion = item.state._motion;
    final laid = motion.laidOut(item.id);
    if (box is! RenderBox || laid == null) return;
    final goes = laid.top - motion.item(item.id).rect.top;
    box.showOnScreen(rect: Offset(0, goes) & box.size);
    final position = Scrollable.maybeOf(context, axis: .vertical)?.position;
    if (position == null) return;
    final to = clampDouble(
      goes +
          revealOffsetOf(
            position,
            box,
            covered: RevealInsets.of(context),
            from: position.pixels - goes,
          ),
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (to != position.pixels) position.jumpTo(to);
  });

  @override
  void dispose() {
    _ownFocus?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = _item = _ReorderItem.maybeOf(context, .place);
    if (item == null || !RawGlassList.reordersOf(context) || !widget.enabled) {
      return widget.child;
    }
    final strings = GlassLocalizations.of(context);
    // A node of its own beside the row's: a row with a press or actions of
    // its own takes none of these, and would lose its title to them.
    return Semantics(
      container: true,
      child: InputCommands(
        shortcuts: _shortcuts,
        actions: _keys,
        child: InputRegion(
          interactions: _interactions,
          statesController: widget.statesController,
          focusNode:
              widget.focusNode ??
              (_ownFocus ??= FocusNode(debugLabel: 'RawGlassReorderHandle')),
          semantics: SemanticsProperties(
            label: widget.semanticLabel ?? strings.reorderLabel,
            customSemanticsActions: {
              if (item.position != 0)
                CustomSemanticsAction(label: strings.moveUpLabel): () =>
                    item.state._step(item.id, -1),
              if (!item.last)
                CustomSemanticsAction(label: strings.moveDownLabel): () =>
                    item.state._step(item.id, 1),
            },
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// A touch on a reorder handle: it takes the touch at once, so the scroll
/// around the list never moves under it, and drives the drag in global
/// coordinates, as the row it moves carries the handle along.
final class _HandleInput(final _RawGlassReorderHandleState owner)
    extends Interaction {
  int? _pointer;
  bool holding = false;

  @override
  bool get dragged => holding;

  @override
  Set<InputKind> get takes => const {InputKind.pointer};

  @override
  InteractionUpdate handle(InteractionInput input) {
    final item = owner._item;
    if (item == null) return InteractionUpdate.none;
    final state = item.state;
    // Rows that changed end the drag under the finger, and another may move
    // another row since: this one is over.
    final holds = state._held == item.id;
    switch (input) {
      case PointerDownInput() when _pointer == null && accepts(input):
        if (!state._pickUp(item.id, input.time, input.globalPosition.dy)) {
          return InteractionUpdate.none;
        }
        _pointer = input.pointer;
        holding = true;
        return const InteractionUpdate(verdict: .recognized);
      case PointerMoveInput() when input.pointer == _pointer:
        if (holds) state._move(input.time, input.globalPosition.dy);
      case PointerUpInput() when input.pointer == _pointer:
        _pointer = null;
        holding = false;
        if (holds) state._drop(input.time, moves: true);
      case PointerCancelInput() when input.pointer == _pointer:
        _pointer = null;
        holding = false;
        if (holds) state._cancel(input.time);
        return const InteractionUpdate(fails: true);
      default:
    }
    return InteractionUpdate.none;
  }
}
