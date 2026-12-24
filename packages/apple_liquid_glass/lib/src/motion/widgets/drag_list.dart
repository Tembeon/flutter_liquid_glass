import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_home.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_site.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_target.dart'
    show MotionDragSource;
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
  final String? label,

  /// Whether it takes these things; it takes all of its type when null.
  ///
  /// It is asked as something is lifted, and again as it is dropped here.
  final bool Function(List<T> items)? accepts,

  /// Everything that is carried when an item is picked up, such as all that is
  /// selected if it is among them; the item alone when null.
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

  /// How a change of the items that no drag made animates.
  final LayoutPlanner planner = const LayoutPlanner.flip(),
  super.key,
}) extends StatefulWidget {
  /// Makes a list of the rows [itemBuilder] builds for [items].
  this;

  @override
  State<SliverMotionDragList<T>> createState() =>
      _SliverMotionDragListState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    _describe<T>(
      properties,
      items: items,
      label: label,
      onDrop: onDrop,
      operations: operations,
    );
  }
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
  final String? label,

  /// Whether it takes these things; it takes all of its type when null.
  ///
  /// It is asked as something is lifted, and again as it is dropped here.
  final bool Function(List<T> items)? accepts,

  /// Everything that is carried when an item is picked up, such as all that is
  /// selected if it is among them; the item alone when null.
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
      label: label,
      onDrop: onDrop,
      operations: operations,
    );
  }
}

void _describe<T extends Object>(
  DiagnosticPropertiesBuilder properties, {
  required List<T> items,
  required String? label,
  required ValueChanged<MotionDrop<T>>? onDrop,
  required Set<MotionDragOperation> operations,
}) => properties
  ..add(IterableProperty<T>('items', items, level: DiagnosticLevel.fine))
  ..add(StringProperty('label', label, defaultValue: null))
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

  /// The axis a row that is carried elsewhere takes no room along, and the way
  /// the rows follow each other; null for a layout, which leaves the child out.
  AxisDirection? get rows;

  /// What the layout knows [item] by.
  Object idOf(Object item);

  late final LayoutMotion _motion = LayoutMotion(
    planner: _DragPlanner(this),
    clock: MotionClockScope.of(context),
  );

  _Visit? _visit;

  // The row of each item as it was last built, so that a gap that moves builds
  // no other; and what it was built for.
  final Map<T, DragHome> _rows = {};

  @override
  DropSite get site => this;

  @override
  bool get keepsPlaces => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    places.adopt(this, items.contains);
    _rows.clear();
  }

  /// The widget was given anew, [before] having been its items.
  void _given(List<T> before) {
    _rows.clear();
    if (places.held case final held?) {
      for (final item in held.items.toList()) {
        if (!held.isFrom(this, item)) continue;
        switch (items.indexOf(item as T)) {
          case < 0 when before.contains(item):
            // It ends the drag, which other places show: once this build is
            // over.
            tellAppThrough(() => held.lose(item));
          case final at when at >= 0:
            held.renew(items[at]);
        }
      }
    }
    if (listEquals(before, items)) return;
    places.changed();
    final visit = _visit;
    if (visit != null) {
      if (visit.dropped && visit.session.items.every(items.contains)) {
        _visit = null;
      } else {
        // The gap stays with the row after it.
        final last = _without(before, visit);
        final now = _without(items, visit);
        var gap = now.length;
        for (var i = visit.gap; i < last.length; i++) {
          final at = now.indexOf(last[i]);
          if (at < 0) continue;
          gap = at;
          break;
        }
        visit
          ..gap = gap
          ..left = null;
      }
    }
  }

  static List<T> _without<T extends Object>(List<T> items, _Visit visit) => [
    for (final item in items)
      if (!visit.session.items.contains(item)) item,
  ];

  /// The items in the order they show, the gap among them.
  List<T> get _order {
    final visit = _visit;
    if (visit == null) return items;
    final others = _without(items, visit);
    final gap = visit.gap.clamp(0, others.length);
    return [
      ...others.take(gap),
      ...visit.session.items.cast<T>(),
      ...others.skip(gap),
    ];
  }

  // Whether [item] takes no room: a drag has it elsewhere, or it lies under the
  // top one of those held over here.
  bool _isOut(T item) {
    final visit = _visit;
    if (visit != null && visit.session.items.contains(item)) {
      return !visit.dropped && item != visit.session.lead.value;
    }
    if (onDrop == null) return false;
    for (final session in places.running) {
      if (!session.empties || session.returns) continue;
      if (!session.isFrom(this, item)) continue;
      // Dropped where it came from.
      if (!session.isHeld && identical(session.site, this)) continue;
      if (session.carried.any((c) => c.value == item && c.done)) continue;
      return true;
    }
    return false;
  }

  Rect? _laidOut(Object item) {
    final id = idOf(item);
    return _motion.contains(id) ? _motion.laidOut(id) : null;
  }

  bool _isVisiting(T item) => _visit?.session.items.contains(item) ?? false;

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
    return _rows[item] = DragHome(
      item: item,
      source: this,
      guest: guest,
      collapsed: collapsed,
      margin: margin,
      laidOut: () => _laidOut(item),
      enabled: canLift?.call(item) ?? true,
      moves: () => _moves(item),
      child: last?.child ?? _built(item),
    );
  }

  Widget _built(T item) =>
      Builder(builder: (context) => itemBuilder(context, item));

  Map<CustomSemanticsAction, VoidCallback> _moves(T item) {
    if (onDrop == null) return const {};
    final look = MotionDragScope.of(context);
    final at = items.indexOf(item);
    return {
      if (at > 0)
        CustomSemanticsAction(label: look.moveUp(context)): () =>
            _step(item, -1),
      if (at >= 0 && at < items.length - 1)
        CustomSemanticsAction(label: look.moveDown(context)): () =>
            _step(item, 1),
    };
  }

  void _step(T item, int by) {
    final at = items.indexOf(item);
    final to = at + by;
    if (at < 0 || to < 0 || to >= items.length) return;
    final drop = MotionDrop<T>(items: [item], index: to);
    withSpring(DragSprings.giveWay, () => tellApp(() => onDrop?.call(drop)));
  }

  // --- What it gives.

  @override
  List<Object> carries(Object item) => switch (givenCarries) {
    final carries? => askApp(() => carries(item as T), otherwise: [item]),
    null => [item],
  };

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
    if (operation == .copy && items.any(this.items.contains)) return false;
    return super.takes(items, operation, source);
  }

  @override
  int get dropIndex => _visit?.gap ?? items.length;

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
  bool holds(Object item) => items.contains(item);

  @override
  DragHomeState? placeOf(Object item) => homeOf(item);

  @override
  bool drop(DragSession session) {
    final visit = _visit;
    if (visit == null || !identical(visit.session, session)) return false;
    if (session.empties && listEquals(_order, items)) return false;
    _giveWay(() => visit.dropped = true);
    return true;
  }

  @override
  void hoverEnd(DragSession session) => _setGap(session, 1 << 30);

  @override
  void hover(DragSession session, Offset at) {
    final visit = _visit;
    if (visit == null || !identical(visit.session, session)) {
      return _setGap(session, _lifted(session) ?? _nearest(session, at) ?? 0);
    }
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
      for (final item in items)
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
    var index = 0;
    for (final item in items) {
      if (session.items.contains(item)) continue;
      final home = homeOf(item);
      if (home != null && DragSession.isUnder(row.context, home.context)) {
        final gap = after ? index + 1 : index;
        if (gap != _visit?.gap) _setGap(session, gap);
        return;
      }
      index++;
    }
  }

  // How far the hand goes until a gap turns back. Not measured.
  static const double _firm = 8;

  void _setGap(DragSession session, int gap) {
    final others = [
      for (final item in items)
        if (!session.items.contains(item)) item,
    ];
    final to = gap.clamp(0, others.length);
    _giveWay(() {
      final visit = _visit;
      if (visit != null && identical(visit.session, session)) {
        visit.gap = to;
      } else {
        _visit = _Visit(session, to);
      }
    });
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
      if (homeOf(session.lead.value)?.box case final box? when box.isLaidOut) {
        box.showOnScreen();
      }
    });
    return true;
  }

  // Where the thing on top lies, while the list still shows it there.
  int? _lifted(DragSession session) {
    final lead = session.lead;
    if (!identical(session.source, this) || !session.empties) return null;
    if (homeOf(lead.value)?.box?.collapsed != null) return null;
    var before = 0;
    for (final item in items) {
      if (item == lead.value) return before;
      if (!session.items.contains(item)) before++;
    }
    return null;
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
  // another gap just as it is halfway there, as a reorder's row gives way
  // (`ListReorder.place`). In a grid of equal cells it is the row's cell.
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
    var index = 0;
    Rect? before;
    Rect? last;
    for (final item in items) {
      if (session.items.contains(item)) continue;
      final at = index++;
      final rect = _isOut(item) ? null : _laidOut(item);
      if (rect == null) continue;
      if (gapRect != null && at >= gap!) {
        slots[at + 1] = lined(rect, -start);
      } else {
        slots[at] = lined(rect, start);
      }
      (before, last) = (last, rect);
    }
    if (gapRect != null) {
      slots[gap!] = gapRect;
    } else if (last != null && slots.containsKey(index - 1)) {
      // After the last one: below or beside it, as the two before it stand.
      final beside = rows == null
          ? before != null && _areBeside(before, last)
          : _isAcross;
      final slot = lined(last, start);
      slots[index] = slot.shift(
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

// Plans as the app's planner does, but puts what a drag has where it belongs at
// once: it shows in the hand, and flies to a place that stands still.
final class _DragPlanner(final _DragItems<Object, StatefulWidget> state)
    extends LayoutPlanner {
  @override
  MotionAnimation? get animation => state.planner.animation;

  @override
  bool get appears => state.planner.appears;

  @override
  Map<Object, LayoutPlan> plan(LayoutChange change) {
    final plans = state.planner.plan(change);
    final carried = {
      for (final session in state.places.running)
        for (final item in session.carried)
          if (!item.done) item.value,
    };
    if (carried.isEmpty) return plans;
    return {
      ...plans,
      for (final id in change.entries.keys)
        if (carried.contains(_itemOf(id))) id: const LayoutPlan(),
    };
  }

  static Object? _itemOf(Object id) => id is _ItemKey ? id.value : id;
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
  String? get label => widget.label;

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
    _given(oldWidget.items);
    if (oldWidget.label != widget.label) places.changed();
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    _visit?.laid = _visit!.gap;
    _rows.removeWhere((item, _) => !order.contains(item));
    return KeyedSubtree(
      key: _sliver,
      child: SliverMotionList(
        ids: order,
        motion: _motion,
        itemBuilder: (context, id) => _row(context, id as T),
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
  String? get label => widget.label;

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
    _given(oldWidget.items);
    if (oldWidget.label != widget.label) places.changed();
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    _visit?.laid = _visit!.gap;
    _rows.removeWhere((item, _) => !order.contains(item));
    return DropArea(
      site: this,
      child: MotionLayout(
        motion: _motion,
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
                Positioned(left: 0, top: 0, width: 0, height: 0, child: child),
            ],
          );
        },
        children: [
          for (final item in order)
            KeyedSubtree(key: _ItemKey(item), child: _row(context, item)),
        ],
      ),
    );
  }
}
