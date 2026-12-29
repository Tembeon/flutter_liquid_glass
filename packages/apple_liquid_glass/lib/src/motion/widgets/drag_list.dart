import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/list_order/list_order.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_home.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_site.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_target.dart'
    show MotionDragSource;
import 'package:apple_liquid_glass/src/motion/widgets/edge_scroll.dart';
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/haptics.dart';
import 'package:apple_liquid_glass/src/motion/widgets/layout.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:apple_liquid_glass/src/motion/widgets/sliver_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A lazy list whose rows can be picked up, that makes room for what is held
/// over it and takes what is dropped: a column of a board, a section of a
/// list.
///
/// UIKit: a table with a drag and a drop delegate. SwiftUI: a `ForEach` of
/// `draggable` views in a `dropDestination`. Flutter: none; its
/// [SliverReorderableList] moves rows inside one list.
///
/// ```dart
/// CustomScrollView(
///   slivers: [
///     SliverMotionDragList<Task>(
///       items: column.tasks,
///       itemBuilder: (context, task) => TaskCard(task),
///       onDrop: (drop) => setState(() {
///         for (final other in columns) {
///           other.tasks = drop.outOf(other.tasks);
///         }
///         column.tasks = drop.into(column.tasks);
///       }),
///     ),
///   ],
/// )
/// ```
///
/// Any place of the scroll view around it belongs to it, the empty room below
/// its rows too; of several lists in one scroll view the nearest takes a
/// drop. The rows it moves over give way on a spring, and close up behind a
/// thing that goes elsewhere. The gap is the row [itemBuilder] builds for the
/// carried item, unseen: it has the size the thing will have there.
///
/// A list hears of a drop from itself as of one from another, and of none that
/// leaves its order as it was. [onDrop] changes the data; a thing the data does
/// not have here once it has landed flies back home. Rows are laid out and
/// moved by a [SliverMotionList], with whose rules for [items] it works: give a
/// new list, of things that are unique in it by `==`. Moving something over the
/// list builds no row that stays.
///
/// See also:
///
///  * [MotionDragLayout], for a grid, a wrap or any other layout.
///  * [SliverMotionList], the list underneath.
///  * [MotionDragSource], for a single thing, which this takes as well.
///  * `RawGlassList`, whose rows a handle reorders.
class const SliverMotionDragList<T extends Object>({
  /// The things of the list, in order.
  required final List<T> items,

  /// Builds the row of a thing: also of one that is carried here from
  /// elsewhere and that [items] does not have.
  required final Widget Function(BuildContext context, T item) itemBuilder,

  /// Called when something is dropped here; null for a list that gives and
  /// takes nothing.
  final ValueChanged<MotionDrop<T>>? onDrop,

  /// Its name, such as "Done": a screen reader offers "Move to Done" on
  /// everything that can be dropped here. Null offers nothing.
  final String? semanticLabel,

  /// Whether it takes these things; it takes all of its type when null.
  ///
  /// It is asked as something is lifted, and again as it is dropped here.
  final bool Function(List<T> items)? accepts,

  /// Everything that is carried when an item is picked up, such as all that is
  /// selected if it is among them; the item alone when null.
  ///
  /// Those of this list are dropped in the order it has them, whichever was
  /// picked up.
  final List<T> Function(T item)? carries,

  /// What a drag from here may do, as [MotionDragSource.operations] says.
  final Set<MotionDragOperation> operations = const {.move},

  /// Draws what the hand has instead of an item's row.
  final Widget Function(BuildContext context, T item)? previewBuilder,

  /// The corners of the rows, as [MotionDragSource.borderRadius] says.
  final BorderRadiusGeometry? borderRadius,

  /// The room around each row: no part of what is lifted, as padding that
  /// [itemBuilder] puts around it would be.
  final EdgeInsetsGeometry margin = EdgeInsets.zero,

  /// Whether an item can be picked up; all can when null.
  final bool Function(T item)? canLift,

  /// How a change of the items that no drag made animates when the list keeps
  /// its own motion, [LayoutPlanner.flip] when null.
  ///
  /// Give this or [motion], not both: a given motion lays out on its own
  /// planner.
  final LayoutPlanner? planner,

  /// The motion the list drives, kept by an owner that also reads it, such as
  /// one that draws a card under the rows; the list keeps one of its own on
  /// [planner] when null.
  final LayoutMotion? motion,

  /// Makes the sliver of the rows, in place of a [SliverMotionList] of them,
  /// for an owner that puts something around each.
  final Widget Function(BuildContext context, MotionDragRows rows)? rowsBuilder,
  super.key,
}) extends StatefulWidget {
  /// Makes a list of the rows [itemBuilder] builds for [items].
  this
    : assert(
        motion == null || planner == null,
        "A SliverMotionDragList given a motion lays out on that motion's "
        'planner: give the planner to the motion.',
      );

  @override
  State<SliverMotionDragList<T>> createState() =>
      _SliverMotionDragListState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    _describe<T>(
      properties,
      items: items,
      semanticLabel: semanticLabel,
      onDrop: onDrop,
      operations: operations,
    );
  }
}

/// The rows of a [SliverMotionDragList] as it shows them now, for
/// [SliverMotionDragList.rowsBuilder].
@immutable
final class const MotionDragRows({
  /// Every row in the order it shows, the gap of what is held over the list
  /// among them: the ids of a [SliverMotionList]. What a drag carries without a
  /// picture of it, as most of a long selection, stays in its place until it is
  /// dropped.
  required final List<Object> ids,

  /// The motion the rows are to be laid out by.
  required final LayoutMotion motion,

  /// Builds a row, the same widget as last time where nothing changed.
  required final Widget Function(BuildContext context, Object id) itemBuilder,

  /// Those of [ids] that take no room: a drag has them elsewhere.
  required final Set<Object> away,

  /// Those of [ids] a drag has, here or elsewhere, which take their places at
  /// once: [SliverMotionList.still].
  required final Set<Object> still,

  /// The size where they lay of those of [ids] that come from elsewhere and
  /// that the list's items do not have.
  required final Map<Object, Size> guests,

  /// Whether a drag parts the rows, until they lie edge to edge again: when a
  /// card under them shows, for the gap, and what a row that slides has left or
  /// not come to yet, is a part of it. The sliver ends where the last row is
  /// drawn to end.
  required final ValueListenable<bool> parted,
}) {
  /// Describes the rows of a list.
  this;
}

/// A layout whose children can be picked up, that makes room for what is held
/// over it and takes what is dropped: a grid of photos, a tray of chips.
///
/// UIKit: a collection view with a drag and a drop delegate. SwiftUI: a
/// `LazyVGrid` of `draggable` views in a `dropDestination`.
///
/// ```dart
/// MotionDragLayout<Tag>(
///   items: tags,
///   itemBuilder: (context, tag) => TagChip(tag),
///   layoutBuilder: (context, chips) => Wrap(spacing: 8, children: chips),
///   onDrop: (drop) => setState(() => tags = drop.into(tags)),
/// )
/// ```
///
/// It is to a [MotionLayout] what [SliverMotionDragList] is to a
/// [SliverMotionList], and behaves as that one does. Its own box takes a drop:
/// give one that may be empty room of its own, as with a [ConstrainedBox] of a
/// `minHeight` around it.
///
/// See also:
///
///  * [SliverMotionDragList], for a long list.
///  * [MotionLayout], the layout underneath.
class const MotionDragLayout<T extends Object>({
  /// The things of the layout, in order.
  required final List<T> items,

  /// Builds the child of a thing: also of one that is carried here from
  /// elsewhere and that [items] does not have.
  required final Widget Function(BuildContext context, T item) itemBuilder,

  /// Lays the children out.
  required final MotionLayoutBuilder layoutBuilder,

  /// Called when something is dropped here; null for a layout that gives and
  /// takes nothing.
  final ValueChanged<MotionDrop<T>>? onDrop,

  /// Its name, such as "Favorites": a screen reader offers "Move to Favorites"
  /// on everything that can be dropped here. Null offers nothing.
  final String? semanticLabel,

  /// Whether it takes these things; it takes all of its type when null.
  ///
  /// It is asked as something is lifted, and again as it is dropped here.
  final bool Function(List<T> items)? accepts,

  /// Everything that is carried when an item is picked up, such as all that is
  /// selected if it is among them; the item alone when null.
  ///
  /// Those of this layout are dropped in the order it has them, whichever was
  /// picked up.
  final List<T> Function(T item)? carries,

  /// What a drag from here may do, as [MotionDragSource.operations] says.
  final Set<MotionDragOperation> operations = const {.move},

  /// Draws what the hand has instead of an item's child.
  final Widget Function(BuildContext context, T item)? previewBuilder,

  /// The corners of the children, as [MotionDragSource.borderRadius] says.
  final BorderRadiusGeometry? borderRadius,

  /// Whether an item can be picked up; all can when null.
  final bool Function(T item)? canLift,

  /// How a change of the items that no drag made animates.
  final LayoutPlanner planner = const LayoutPlanner.flip(),
  super.key,
}) extends StatefulWidget {
  /// Lays out the children [itemBuilder] builds for [items].
  this;

  @override
  State<MotionDragLayout<T>> createState() => _MotionDragLayoutState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    _describe<T>(
      properties,
      items: items,
      semanticLabel: semanticLabel,
      onDrop: onDrop,
      operations: operations,
    );
  }
}

void _describe<T extends Object>(
  DiagnosticPropertiesBuilder properties, {
  required List<T> items,
  required String? semanticLabel,
  required ValueChanged<MotionDrop<T>>? onDrop,
  required Set<MotionDragOperation> operations,
}) => properties
  ..add(IterableProperty<T>('items', items, level: DiagnosticLevel.fine))
  ..add(StringProperty('semanticLabel', semanticLabel, defaultValue: null))
  ..add(ObjectFlagProperty<ValueChanged<MotionDrop<T>>>.has('onDrop', onDrop))
  ..add(IterableProperty<MotionDragOperation>('operations', operations));

// What is held over the list or was dropped on it, until the app has it here.
final class _Visit(final DragSession session, var int gap) {
  bool dropped = false;

  // The gap as the rows are laid out, which the hand may be ahead of; null
  // before they are laid out with one.
  int? laid;

  // Where the gap was before it moved last, and where the thing was then: it
  // goes back there only once the hand has gone some way, for a layout of
  // children of many sizes could otherwise move one to and fro under a still
  // hand.
  int? left;
  Offset at = Offset.zero;

  // Whether the gap is still where the thing lay. It stays there until the hand
  // has gone some way: as the others of a group leave the rows before it, those
  // after them come up under a still hand.
  bool lies = false;
}

/// What a list and a layout of things keep the same way: the order they show
/// under a drag, the row of each, and where a drop goes.
mixin _DragItems<T extends Object, W extends StatefulWidget>
    on DropSiteState<T, W>
    implements DragSource {
  List<T> get items;
  Widget Function(BuildContext context, T item) get itemBuilder;
  List<T> Function(T item)? get givenCarries;
  Widget Function(BuildContext context, T item)? get previewBuilder;
  BorderRadiusGeometry? get borderRadius;

  /// The room around each item.
  EdgeInsets get margin => EdgeInsets.zero;
  bool Function(T item)? get canLift;
  LayoutPlanner get planner;
  LayoutMotion? get givenMotion => null;

  /// The axis a row that is carried elsewhere takes no room along, and the way
  /// the rows follow each other; null for a layout, which leaves the child out.
  AxisDirection? get rows;

  /// What the layout knows [item] by.
  Object idOf(Object item);

  late final LayoutMotion _motion =
      givenMotion ??
      LayoutMotion(
        planner: _GivenPlanner(this),
        clock: MotionClockScope.of(context),
      );

  _Visit? _visit;

  // The items the list was last given, and where each of them is: an app may
  // change its own list in place before it builds this one again.
  final ListOrder<T> _places = ListOrder();

  List<T> get _items => _places.things;

  int? _placeOf(Object item) => _places[item];

  // The row of each item as it was last built, so that a gap that moves builds
  // no other; and what it was built for. Of those that were laid out lately
  // alone: a drag asks them all where they are.
  final Map<T, DragHome> _rows = {};
  int _mostRows = _fewRows;
  static const int _fewRows = 128;

  // Lets go of the rows that scrolled away, once in as many as are kept.
  void _dropFarRows() {
    if (_rows.length < _mostRows) return;
    _rows.removeWhere((item, _) => !_motion.contains(idOf(item)));
    _mostRows = math.max(_fewRows, 2 * _rows.length);
  }

  @override
  DropSite get site => this;

  @override
  bool get keepsPlaces => true;

  @override
  (int, int)? positionOf(DragSession session) {
    final visit = _visit;
    if (visit == null || !identical(visit.session, session)) return null;
    return (
      visit.gap + 1,
      _amongOthers(session, _items.length) + session.items.length,
    );
  }

  @override
  void initState() {
    super.initState();
    _places.take(items);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    places.adopt(this, holds);
    _rows.clear();
  }

  /// The widget was given anew.
  void _given() {
    _rows.clear();
    final held = places.held;
    final own = [
      for (final item in held?.items ?? const <Object>[])
        if (held!.isFrom(this, item)) (item, was: holds(item)),
    ];
    final visit = _visit;
    final after = visit == null
        ? const <Never>[]
        : _items.sublist(_afterGap(visit));
    final changed = _places.take(items);
    for (final (item, :was) in own) {
      final at = _placeOf(item);
      if (at == null) {
        // It ends the drag, which other places show: once this build is over.
        if (was) tellAppThrough(() => held!.lose(item));
      } else if (!identical(_items[at], item)) {
        held!.renew(_items[at]);
      }
    }
    if (!changed) return;
    places.changed();
    if (visit == null) return;
    final session = visit.session;
    if (visit.dropped && _ownOf(session).length == session.items.length) {
      _visit = null;
      return;
    }
    // The gap stays with the row after it.
    final next = after
        .where((item) => !session.has(item))
        .map(_placeOf)
        .nonNulls
        .firstOrNull;
    visit
      ..gap = _amongOthers(session, next ?? _items.length)
      ..left = null;
  }

  /// The items in the order they show, the gap among them.
  ///
  /// Those out of view that go along, for which the hand draws nothing, stay
  /// where they are until the drop: gone from above the view they would move
  /// all that shows, and as rows of no room thousands would be built at once.
  List<T> get _order {
    final visit = _visit;
    if (visit == null) return items;
    final session = visit.session;
    final own = _ownOf(session);
    if (visit.dropped) {
      return _withGap(
        visit,
        [
          for (final item in session.items)
            if (_isShown(item as T)) item,
        ],
        without: own,
      );
    }
    return _withGap(
      visit,
      session.items.where(session.draws),
      without: [
        for (final at in own)
          if (session.draws(_items[at])) at,
      ],
    );
  }

  /// The items in the order a drop here gives them.
  List<T> get _ordered => switch (_visit) {
    final visit? => _withGap(
      visit,
      visit.session.items,
      without: _ownOf(visit.session),
    ),
    null => _items,
  };

  // The items with [held] in the gap of [visit], and none of those at the
  // places [without], which rise.
  List<T> _withGap(
    _Visit visit,
    Iterable<Object> held, {
    required List<int> without,
  }) {
    final gap = _afterGap(visit);
    final order = <T>[];
    var from = 0;
    void addTo(int to) => order.addAll(_items.sublist(from, to));
    for (final at in without.where((at) => at < gap)) {
      addTo(at);
      from = at + 1;
    }
    addTo(gap);
    order.addAll(held.cast());
    from = gap;
    for (final at in without.where((at) => at >= gap)) {
      addTo(at);
      from = at + 1;
    }
    addTo(_items.length);
    return order;
  }

  // Where the item after the gap of [visit] is, or how many there are where it
  // is the last.
  int _afterGap(_Visit visit) {
    var at = visit.gap;
    for (final own in _ownOf(visit.session)) {
      if (own > at) break;
      at++;
    }
    return math.min(at, _items.length);
  }

  // How many items but those of [session] are before [place].
  int _amongOthers(DragSession session, int place) =>
      place - countBefore(_ownOf(session), place);

  // Whether [item] is among those that show: it is of the list, or held here.
  bool _isShown(T item) =>
      holds(item) || _isVisiting(item) && _visit!.session.draws(item);

  // Whether [item] takes no room: a drag has it elsewhere, or it lies under the
  // top one of those held over here.
  bool _isOut(T item) {
    final visit = _visit;
    if (visit != null && visit.session.has(item)) {
      return !visit.dropped &&
          visit.session.draws(item) &&
          item != visit.session.lead.value;
    }
    if (onDrop == null) return false;
    for (final session in places.running) {
      if (!session.isFrom(this, item)) continue;
      if (!session.empties || session.returns) continue;
      // Dropped where it came from.
      if (!session.isHeld && identical(session.site, this)) continue;
      // One the hand draws nothing for stays until the app has moved it.
      if (session.carried.any(
        (c) => c.value == item && !c.done && !_comesBack(c),
      )) {
        return true;
      }
    }
    return false;
  }

  Rect? _laidOut(Object item) {
    final id = idOf(item);
    return _motion.contains(id) ? _motion.laidOut(id) : null;
  }

  bool _isVisiting(T item) => _visit?.session.has(item) ?? false;

  void _giveWay(VoidCallback change) {
    if (!mounted) return;
    withSpring(DragSprings.giveWay, () => setState(change));
  }

  DragHome _row(BuildContext context, T item) {
    final out = _isOut(item);
    final guest = _isVisiting(item) ? _visit!.session : null;
    final collapsed = !out
        ? null
        : axisDirectionToAxis(rows ?? AxisDirection.down);
    final last = _rows[item];
    if (last != null && last.collapsed == collapsed && last.guest == guest) {
      return last;
    }
    if (last == null) _dropFarRows();
    return _rows[item] = DragHome(
      item: item,
      source: this,
      guest: guest,
      collapsed: collapsed,
      margin: margin,
      laidOut: () => _laidOut(item),
      enabled: onDrop != null && (canLift?.call(item) ?? true),
      moves: () => _moves(item),
      child: last?.child ?? _built(item),
    );
  }

  // What a drag has is in its place at once: it shows in the hand, and flies to
  // a place that stands still.
  Set<Object> get _still => {
    for (final session in places.running)
      for (final item in session.carried)
        if (!item.done && !_liesHere(item)) idOf(item.value),
  };

  // Whether the row of [item] fades in here while that fades where the hand let
  // it go: nothing flies under Reduce Motion.
  bool _comesBack(CarriedItem item) =>
      item.way == .into && item.motion.traits.reduceMotion || _liesHere(item);

  // Whether the row of [item] shows here, as any other, while that goes
  // elsewhere, such as into the tab this list is in, or fades in the hand.
  bool _liesHere(CarriedItem item) => switch (item.way) {
    .into || .gone => homeOf(item.value)?.lifted == null && holds(item.value),
    .held || .place || .home => false,
  };

  // The rows of things that show no more.
  void _forget() => _rows.removeWhere((item, _) => !_isShown(item));

  Widget _built(T item) =>
      Builder(builder: (context) => itemBuilder(context, item));

  Map<CustomSemanticsAction, VoidCallback> _moves(T item) {
    if (onDrop == null) return const {};
    final look = MotionDragScope.of(context);
    final at = _placeOf(item);
    if (at == null) return const {};
    return {
      if (at > 0)
        CustomSemanticsAction(label: look.moveUp(context)): () =>
            _step(item, -1),
      if (at < _items.length - 1)
        CustomSemanticsAction(label: look.moveDown(context)): () =>
            _step(item, 1),
    };
  }

  void _step(T item, int by) {
    final at = _placeOf(item);
    if (at == null) return;
    final to = at + by;
    if (to < 0 || to >= _items.length) return;
    final drop = MotionDrop<T>(items: [item], index: to);
    withSpring(DragSprings.giveWay, () => tellApp(() => onDrop?.call(drop)));
    MotionDragScope.tellMoved(context, to: to, of: _items.length);
  }

  // --- What it gives.

  @override
  List<Object> carries(Object item) {
    final carries = givenCarries;
    if (carries == null) return [item];
    final lifted = item as T;
    return _inOrder({
      ...askApp(() => carries(lifted), otherwise: [lifted]),
      lifted,
    });
  }

  // [carried] with those the list has in its own order, whichever was picked up
  // and however the app keeps what is selected. Things of other places stay
  // where they are among them.
  List<T> _inOrder(Set<T> carried) {
    final own = [for (final item in carried) ?_placeOf(item)]..sort();
    final next = own.iterator;
    return [
      for (final item in carried)
        if (_placeOf(item) != null && next.moveNext())
          _items[next.current]
        else
          item,
    ];
  }

  @override
  Widget? preview(BuildContext context, Object item) =>
      switch (previewBuilder) {
        final builder? => Builder(
          builder: (context) => builder(context, item as T),
        ),
        null => null,
      };

  @override
  BorderRadius? cornersOf(BuildContext context, Object item) =>
      borderRadius?.resolve(Directionality.maybeOf(context));

  @override
  DragHomeState? homeOf(Object item) => places.homes
      .where((home) => home.item == item && identical(home.source, this))
      .firstOrNull;

  @override
  void dragChanged() => _giveWay(() {});

  // --- What it takes.

  @override
  bool takes(
    List<Object> items,
    MotionDragOperation operation,
    DragSource source,
  ) {
    // Things are unique in a list: a copy goes only where there is none.
    if (operation == .copy && items.any(holds)) {
      return false;
    }
    return super.takes(items, operation, source);
  }

  @override
  int get dropIndex => _visit?.gap ?? _items.length;

  @override
  void leave(DragSession session) {
    if (!identical(_visit?.session, session)) return;
    _giveWay(() => _visit = null);
  }

  @override
  void landed(DragSession session) {
    if (!identical(_visit?.session, session)) return;
    _giveWay(() => _visit = null);
  }

  @override
  bool holds(Object item) => _places.has(item);

  @override
  DragHomeState? placeOf(Object item) => homeOf(item);

  @override
  bool drop(DragSession session) {
    final visit = _visit;
    if (visit == null || !identical(visit.session, session)) return false;
    // A copy is of what it does not have.
    if (listEquals(_ordered, _items)) return false;
    _giveWay(() => visit.dropped = true);
    return true;
  }

  @override
  void hoverEnd(DragSession session) => _setGap(session, 1 << 30);

  @override
  void hover(DragSession session, Offset at) {
    final visit = _visit;
    if (visit == null || !identical(visit.session, session)) {
      final lifted = _lifted(session);
      _setGap(session, lifted ?? _nearest(session, at) ?? 0);
      _visit
        ?..lies = lifted != null
        ..at = at;
      return;
    }
    if (visit.lies && (at - visit.at).distance < _firm) return;
    visit.lies = false;
    // Rows that take a drop themselves are gone over with the finger, which has
    // to come to one before the row gives way.
    final byFinger = places.sites.any(
      (site) =>
          !site.keepsPlaces &&
          site.receives &&
          session.answeredBy(site) &&
          DragSession.isUnder(site.context, context),
    );
    if (byFinger) {
      final open = homeOf(session.lead.value)?.place?.$1;
      if (open?.contains(session.finger) ?? false) return;
    }
    final gap = _nearest(session, byFinger ? session.finger : at);
    if (gap == null || gap == visit.gap) return;
    if (gap == visit.left && (at - visit.at).distance < _firm) return;
    final last = visit.gap;
    _setGap(session, gap);
    visit
      ..left = last
      ..at = at;
    session.play(MotionHaptic.selection);
  }

  // Whether the items stand beside each other rather than below, as the first
  // two do.
  bool get _isAcross {
    if (rows case final rows?) {
      return axisDirectionToAxis(rows) == Axis.horizontal;
    }
    final first = [
      for (final item in _items)
        if (!_isOut(item)) ?_laidOut(item),
    ].take(2).toList();
    return first.length == 2 && _areBeside(first[0], first[1]);
  }

  static bool _areBeside(Rect one, Rect two) =>
      one.top < two.bottom && two.top < one.bottom;

  bool get _isRightToLeft => switch (rows) {
    final rows? => rows == AxisDirection.left,
    null => Directionality.of(context) == TextDirection.rtl,
  };

  @override
  bool? sideOf(Rect row, Offset at) {
    final across = _isAcross;
    final into = across
        ? (at.dx - row.left) / row.width
        : (at.dy - row.top) / row.height;
    if (into >= 0.25 && into <= 0.75) return null;
    final turned = across ? _isRightToLeft : rows == AxisDirection.up;
    return (into > 0.5) != turned;
  }

  @override
  void hoverBeside(DragSession session, DropSite row, {required bool after}) {
    for (final (at, item) in _laidOutBeside(session)) {
      final home = homeOf(item);
      if (home == null || !DragSession.isUnder(row.context, home.context)) {
        continue;
      }
      final gap = after ? at + 1 : at;
      if (gap != _visit?.gap) _setGap(session, gap);
      return;
    }
  }

  // How far the hand goes until a gap turns back. Not measured.
  static const double _firm = 8;

  void _setGap(DragSession session, int gap) {
    final to = gap.clamp(0, _amongOthers(session, _items.length));
    _giveWay(() {
      final visit = _visit;
      if (visit != null && identical(visit.session, session)) {
        visit.gap = to;
      } else {
        _visit = _Visit(session, to);
      }
    });
    session.tell(.over);
  }

  @override
  bool step(DragSession session, Offset way) {
    final visit = _visit;
    if (visit == null || !identical(visit.session, session)) return false;
    final slots = _slots(session);
    final from = slots[visit.laid]?.center;
    if (from == null) return false;
    int? to;
    var least = double.infinity;
    for (final MapEntry(key: gap, value: slot) in slots.entries) {
      if (gap == visit.gap) continue;
      final cost = DragSession.costOf(
        Rect.fromCenter(center: slot.center, width: 0, height: 0),
        from,
        way,
      );
      if (cost == null || cost >= least) continue;
      (to, least) = (gap, cost);
    }
    if (to == null) return false;
    _setGap(session, to);
    // After the frame: it scrolls to the gap where the frame laid it out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final home = homeOf(session.lead.value);
      if (home?.box case final box? when box.isLaidOut) {
        showClearOfBars(home!.context, box);
      }
    });
    return true;
  }

  // Where the thing on top lies, while the list still shows it there.
  int? _lifted(DragSession session) {
    final lead = session.lead;
    if (!identical(session.source, this) || !session.empties) return null;
    if (homeOf(lead.value)?.box?.collapsed != null) return null;
    final at = _placeOf(lead.value);
    return at == null ? null : _amongOthers(session, at);
  }

  int? _nearest(DragSession session, Offset at) {
    int? nearest;
    var least = double.infinity;
    for (final MapEntry(key: gap, value: slot) in _slots(session).entries) {
      final away = (slot.center - at).distanceSquared;
      if (away >= least) continue;
      (nearest, least) = (gap, away);
    }
    return nearest;
  }

  // Where the thing would stand, in global coordinates, for each gap that could
  // open among the rows laid out now.
  //
  // A row the gap passes moves by the gap's own size, so the gap comes to end
  // where the row ends now, or to start where it starts. In a list that is
  // exact, whatever the rows' heights: the middle of the thing is nearest to
  // another gap just as it is halfway there, as a reorder's row gives way to
  // one as tall or taller (`ListReorder.place`). In a grid of equal cells it is
  // the row's cell.
  Map<int, Rect> _slots(DragSession session) {
    final visit = identical(_visit?.session, session) ? _visit : null;
    final toGlobal = _toGlobal;
    if (toGlobal == null) return const {};
    final lead = session.lead;
    final gap = visit?.laid;
    final gapRect = gap == null ? null : _laidOut(lead.value);
    final size = gapRect?.size ?? lead.size;
    final start = Alignment(
      _isRightToLeft ? 1 : -1,
      rows == AxisDirection.up ? 1 : -1,
    );
    Rect lined(Rect rect, Alignment corner) =>
        corner.inscribe(size, Rect.fromPoints(rect.topLeft, rect.bottomRight));
    final slots = <int, Rect>{};
    Rect? before;
    Rect? last;
    var end = -1;
    for (final (at, item) in _laidOutBeside(session)) {
      final rect = _laidOut(item)!;
      if (gapRect != null && at >= gap!) {
        slots[at + 1] = lined(rect, -start);
      } else {
        slots[at] = lined(rect, start);
      }
      (before, last, end) = (last, rect, at);
    }
    if (gapRect != null) {
      slots[gap!] = gapRect;
    } else if (last != null &&
        end == _amongOthers(session, _items.length) - 1) {
      // After the last one: below or beside it, as the two before it stand.
      final beside = rows == null
          ? before != null && _areBeside(before, last)
          : _isAcross;
      final slot = lined(last, start);
      slots[end + 1] = slot.shift(
        beside
            ? Offset(-start.x * last.width, 0)
            : Offset(0, -start.y * last.height),
      );
    }
    return {
      for (final MapEntry(:key, :value) in slots.entries)
        key: MatrixUtils.transformRect(toGlobal, value),
    };
  }

  // Where those of [session] that the list has are, in rising order.
  List<int> _ownOf(DragSession session) =>
      [for (final item in session.items) ?_placeOf(item)]..sort();

  // The items laid out now but those of [session], in order, each with its
  // place among the others.
  List<(int, T)> _laidOutBeside(DragSession session) {
    final own = _ownOf(session);
    return [
      for (final item in _rows.keys)
        if (_placeOf(item) case final at?
            when !session.has(item) && !_isOut(item) && _laidOut(item) != null)
          (at - countBefore(own, at), item),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
  }

  // From the coordinates the motion lays the rows out in to the screen's, as
  // any row that stands tells.
  Matrix4? get _toGlobal {
    for (final home in places.homes) {
      if (!identical(home.source, this)) continue;
      final box = home.box;
      if (box == null || !box.isLaidOut || box.collapsed != null) continue;
      if (_laidOut(home.item) == null) continue;
      final drawn = _motion.item(idOf(home.item)).rect;
      return box.getTransformTo(null)
        ..translateByDouble(-drawn.left, -drawn.top, 0, 1);
    }
    return null;
  }
}

// The planner the app gives now.
final class _GivenPlanner(final _DragItems<Object, StatefulWidget> state)
    extends LayoutPlanner {
  @override
  MotionAnimation? get animation => state.planner.animation;

  @override
  bool get appears => state.planner.appears;

  @override
  Map<Object, LayoutPlan> plan(LayoutChange change) =>
      state.planner.plan(change);
}

// The key of an item's child in a layout.
final class const _ItemKey(super.value) extends ValueKey<Object>;

class _SliverMotionDragListState<T extends Object>()
    extends State<SliverMotionDragList<T>>
    with
        DropSiteState<T, SliverMotionDragList<T>>,
        _DragItems<T, SliverMotionDragList<T>> {
  final GlobalKey _sliver = GlobalKey();

  @override
  List<T> get items => widget.items;

  @override
  Widget Function(BuildContext context, T item) get itemBuilder =>
      widget.itemBuilder;

  @override
  ValueChanged<MotionDrop<T>>? get onDrop => widget.onDrop;

  @override
  String? get semanticLabel => widget.semanticLabel;

  @override
  bool Function(List<T> items)? get accepts => widget.accepts;

  @override
  List<T> Function(T item)? get givenCarries => widget.carries;

  @override
  Set<MotionDragOperation> get operations => widget.operations;

  @override
  Widget Function(BuildContext context, T item)? get previewBuilder =>
      widget.previewBuilder;

  @override
  BorderRadiusGeometry? get borderRadius => widget.borderRadius;

  @override
  bool Function(T item)? get canLift => widget.canLift;

  @override
  LayoutPlanner get planner => widget.planner ?? const LayoutPlanner.flip();

  @override
  LayoutMotion? get givenMotion => widget.motion;

  @override
  EdgeInsets get margin =>
      widget.margin.resolve(Directionality.maybeOf(context));

  @override
  Object idOf(Object item) => item;

  ScrollableState? get _scrollable =>
      context.findAncestorStateOfType<ScrollableState>();

  @override
  AxisDirection get rows => _scrollable?.axisDirection ?? AxisDirection.down;

  // The scroll view it is in: the room its rows leave there is its own.
  @override
  RenderBox? get area => switch (_scrollable?.context.findRenderObject()) {
    final RenderBox box => box,
    _ => null,
  };

  @override
  Rect? get bounds {
    final sliver = _sliver.currentContext?.findRenderObject();
    if (sliver is! RenderSliver || !sliver.attached) return null;
    final geometry = sliver.geometry;
    // Scrolled out of view.
    if (geometry == null ||
        geometry.paintExtent <= 0 && geometry.scrollExtent > 0) {
      return null;
    }
    final across = sliver.constraints.crossAxisExtent;
    return MatrixUtils.transformRect(
      sliver.getTransformTo(null),
      Offset.zero &
          (sliver.constraints.axis == Axis.vertical
              ? Size(across, geometry.paintExtent)
              : Size(geometry.paintExtent, across)),
    );
  }

  @override
  void didUpdateWidget(SliverMotionDragList<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _given();
    if (oldWidget.semanticLabel != widget.semanticLabel) places.changed();
  }

  MotionDragRows _shown(
    List<T> order,
    Widget Function(BuildContext context, Object id) itemBuilder,
  ) {
    final away = {
      for (final session in places.running)
        for (final CarriedItem(value: item) in session.carried)
          if (item is T && _isShown(item) && _isOut(item)) item,
    };
    _part(isParted: _visit != null || away.isNotEmpty);
    return MotionDragRows(
      ids: order,
      motion: _motion,
      itemBuilder: itemBuilder,
      away: away,
      still: _still,
      guests: {
        for (final carried in _visit?.session.carried ?? const <CarriedItem>[])
          if (!holds(carried.value)) carried.value: carried.size,
      },
      parted: _parted,
    );
  }

  // Whether a drag parts the rows, or parted them and they still come to rest.
  late final _parted = MotionSignal<bool>(false, clock: _motion.clock);
  bool _isParted = false;

  late final _settled = _motion.select((m) => m.isSettled);
  late final MotionFollow _rest = MotionFollow.widget(following: true)
    ..hear([(_settled, _rests)]);

  // The way in of the row that fades in last.
  ValueListenable<double>? _awaited;

  void _await(ValueListenable<double>? shown) {
    if (identical(shown, _awaited)) return;
    _awaited = shown;
    _rest.hear([(_settled, _rests), if (shown != null) (shown, _rests)]);
  }

  void _part({required bool isParted}) {
    final ends = _isParted && !isParted;
    _isParted = isParted;
    // Rows that rest already as the last thing out of them lands give no word
    // of it.
    if (ends) _motion.clock.schedulePublish(_rests);
    if (!isParted || _parted.value) return;
    _parted.write(_motion.clock.now, true);
    _rest.attach();
  }

  void _rests() {
    if (!mounted || _isParted || !_parted.value || !_motion.isSettled) return;
    // What still flies to its row, or fades in there, shows what lies behind.
    for (final home in places.homes) {
      if (!identical(home.source, this) || !holds(home.item)) continue;
      final box = home.box;
      if (box?.away != null) {
        box!.onBack = () => _motion.clock.schedulePublish(_rests);
        return;
      }
      if (box?.fadesIn case final shown?) {
        return _await(shown);
      }
    }
    _await(null);
    _rest.detach();
    _parted.write(_motion.clock.now, false);
  }

  @override
  void dispose() {
    if (_parted.value) _rest.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    _visit?.laid = _visit!.gap;
    _forget();
    Widget row(BuildContext context, Object id) => _row(context, id as T);
    return PickUpKeys(
      child: KeyedSubtree(
        key: _sliver,
        child: switch (widget.rowsBuilder) {
          final builder? => builder(context, _shown(order, row)),
          null => SliverMotionList(
            ids: order,
            motion: _motion,
            still: _still,
            itemBuilder: row,
          ),
        },
      ),
    );
  }
}

class _MotionDragLayoutState<T extends Object>()
    extends State<MotionDragLayout<T>>
    with
        DropSiteState<T, MotionDragLayout<T>>,
        _DragItems<T, MotionDragLayout<T>> {
  @override
  List<T> get items => widget.items;

  @override
  Widget Function(BuildContext context, T item) get itemBuilder =>
      widget.itemBuilder;

  @override
  ValueChanged<MotionDrop<T>>? get onDrop => widget.onDrop;

  @override
  String? get semanticLabel => widget.semanticLabel;

  @override
  bool Function(List<T> items)? get accepts => widget.accepts;

  @override
  List<T> Function(T item)? get givenCarries => widget.carries;

  @override
  Set<MotionDragOperation> get operations => widget.operations;

  @override
  Widget Function(BuildContext context, T item)? get previewBuilder =>
      widget.previewBuilder;

  @override
  BorderRadiusGeometry? get borderRadius => widget.borderRadius;

  @override
  bool Function(T item)? get canLift => widget.canLift;

  @override
  LayoutPlanner get planner => widget.planner;

  @override
  Object idOf(Object item) => _ItemKey(item);

  @override
  AxisDirection? get rows => null;

  @override
  void didUpdateWidget(MotionDragLayout<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _given();
    if (oldWidget.semanticLabel != widget.semanticLabel) places.changed();
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    _visit?.laid = _visit!.gap;
    _forget();
    return PickUpKeys(
      child: DropArea(
        site: this,
        child: MotionLayout(
          motion: _motion,
          still: _still,
          // A child that is carried elsewhere is no part of the layout, so that
          // no spacing is left of it; it stays built beside it.
          layoutBuilder: (context, children) {
            final here = <Widget>[];
            final out = <Widget>[];
            for (final (i, item) in order.indexed) {
              (_isOut(item) ? out : here).add(children[i]);
            }
            return Stack(
              fit: StackFit.passthrough,
              clipBehavior: Clip.none,
              children: [
                widget.layoutBuilder(context, here),
                for (final child in out)
                  Positioned(
                    left: 0,
                    top: 0,
                    width: 0,
                    height: 0,
                    child: child,
                  ),
              ],
            );
          },
          children: [
            for (final item in order)
              KeyedSubtree(key: _ItemKey(item), child: _row(context, item)),
          ],
        ),
      ),
    );
  }
}
