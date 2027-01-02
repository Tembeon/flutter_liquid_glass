import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_home.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_opener.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_site.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Lets [child] be picked up and carried to a place that takes [item].
///
/// UIKit: `UIDragInteraction`. SwiftUI: `draggable(_:)`. Flutter:
/// [Draggable] and [LongPressDraggable].
///
/// ```dart
/// MotionDragSource<Message>(item: message, child: MessageRow(message))
/// ```
///
/// A finger lifts it by a hold, so that a quick one still scrolls, and a mouse
/// as soon as it drags. What is lifted is [child] itself, drawn over
/// everything of its view: it is not built again, keeps its state and goes on
/// moving, and a [MotionDropTarget], a `SliverMotionDragList` or a
/// `MotionDragLayout` of the same type takes it. Let go anywhere else, or
/// where it is refused, it flies home at the speed the finger gave it.
///
/// While it is carried by [MotionDragOperation.move], its place stays and is
/// empty. By [MotionDragOperation.copy] it stays where it is, and the hand has
/// [child] built once more, in the themes of its place: like
/// [previewBuilder], it finds no other inherited widget from below the app's
/// overlay, and no key in it may be a [GlobalKey].
///
/// The keyboard picks it up with [MotionPickUpIntent], sends it from place to
/// place with the arrows and Tab, drops it with Space or Enter and gives up
/// with Escape. A screen reader offers an action for each place that has a
/// name and takes it, such as "Move to Done".
///
/// The drag goes on as [child] leaves the tree: as its row is scrolled away,
/// or a page opens. A child that changes its [item] under the finger is not
/// brought along: the thing is gone.
///
/// See also:
///
///  * [MotionDropTarget], a place that takes it.
///  * `SliverMotionDragList` and `MotionDragLayout`, whose items can all be
///    picked up and make room for others.
///  * [MotionDragScope], which says how drags look.
///  * [Draggable], the Flutter counterpart.
class const MotionDragSource<T extends Object>({
  /// What is carried, as places receive it.
  ///
  /// Things are told apart by `==`.
  required final T item,

  /// What is picked up.
  required final Widget child,

  /// Everything that is carried when [item] is picked up, such as all that is
  /// selected; [item] alone when null.
  ///
  /// It is asked at the lift. Those that can be picked up themselves, here or
  /// in another list, gather under this one, and a count says how many there
  /// are. They are dropped in the order given here.
  final ValueGetter<List<T>>? carries,

  /// What a drag may do; the first is what it does by itself.
  ///
  /// With [MotionDragOperation.copy] among them, Option on Apple's platforms
  /// and Control on others, held at the lift, copies.
  final Set<MotionDragOperation> operations = const {.move},

  /// Draws what the hand has instead of [child], which turns into it as it is
  /// lifted.
  final WidgetBuilder? previewBuilder,

  /// The corners of [child]: a look lays a lifted thing whose corners it knows
  /// on a platter with a shadow.
  final BorderRadiusGeometry? borderRadius,

  /// Whether it can be picked up.
  final bool enabled = true,
  super.key,
}) extends StatefulWidget {
  /// Lets [child] be picked up as [item].
  this;

  /// How far the thing [context] is in is lifted: 0 where it lies, 1 in the
  /// hand, and back to 0 as it lands; null in no thing that can be picked up.
  ///
  /// It moves without a build, for a part of a thing that looks otherwise in
  /// the hand, such as the line under a row.
  static ValueListenable<double>? liftOf(BuildContext context) =>
      context.findAncestorStateOfType<DragHomeState>()?.lift;

  /// Whether [lift] would pick something up for a finger at [at].
  static bool lifts(BuildContext context, {required Offset at}) =>
      DragHomeState.around(context, at)?.canPickUp ?? false;

  /// Leaves the hold of the finger [pointer], which lands at [at] on the thing
  /// [context] is in, or else on the one inside of it, to a control there that
  /// does something else for a hold, such as a menu: the thing is not picked up
  /// as the finger rests, and the control has it picked up when it means that
  /// ([lift]).
  ///
  /// Called as the finger lands. A mouse goes on lifting the thing.
  static void leaveHold(
    BuildContext context, {
    required int pointer,
    required Offset at,
  }) => DragHomeState.around(context, at)?.heldByControl = pointer;

  /// Picks up the thing [context] is in, or else the one inside of it at [at],
  /// for the finger [pointer] that is there: for a control that has the finger
  /// already, such as a handle that lifts at once or a menu its hold has
  /// opened.
  ///
  /// An item of a `SliverMotionDragList` or a `MotionDragLayout` is such a
  /// thing too. It sets out from where it lies, or, where the control shows
  /// itself elsewhere, from there: [drawn] is where the box of [context] is
  /// seen, in global coordinates. A finger that has gone on since it [landed]
  /// tells where that was: the thing is looked for there, and comes under the
  /// finger as it lay under it then. Returns whether the finger has it.
  static bool lift(
    BuildContext context, {
    required int pointer,
    required Offset at,
    Offset? landed,
    Rect? drawn,
  }) {
    final home = DragHomeState.around(context, landed ?? at);
    if (home == null) return false;
    return home.pickUp(
      pointer,
      at,
      landed: landed,
      drawn: _drawnWith(context, home, drawn),
    );
  }

  // Where [home] would be seen if it moved with the box of [context], which
  // shows at [drawn].
  static Rect? _drawnWith(
    BuildContext context,
    DragHomeState home,
    Rect? drawn,
  ) {
    final box = context.findRenderObject();
    if (drawn == null || box is! RenderBox || !box.hasSize) return null;
    final own = home.box!.global;
    final here = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    if (here.width == 0) return null;
    final by = drawn.width / here.width;
    return Rect.fromCenter(
      center: drawn.center + (own.center - here.center) * by,
      width: own.width * by,
      height: own.height * by,
    );
  }

  @override
  State<MotionDragSource<T>> createState() => _MotionDragSourceState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<T>('item', item))
      ..add(ObjectFlagProperty<ValueGetter<List<T>>>.has('carries', carries))
      ..add(IterableProperty<MotionDragOperation>('operations', operations))
      ..add(
        ObjectFlagProperty<WidgetBuilder>.has('previewBuilder', previewBuilder),
      )
      ..add(
        DiagnosticsProperty<BorderRadiusGeometry>(
          'borderRadius',
          borderRadius,
          defaultValue: null,
        ),
      )
      ..add(FlagProperty('enabled', value: enabled, ifFalse: 'disabled'));
  }
}

class _MotionDragSourceState<T extends Object>()
    extends State<MotionDragSource<T>>
    implements DragSource {
  final GlobalKey<DragHomeState> _home = GlobalKey();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    DragPlaces.of(View.of(context)).adopt(this, (item) => item == widget.item);
  }

  @override
  void didUpdateWidget(MotionDragSource<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final held = _home.currentState?.places.held;
    if (held == null || !held.isFrom(this, oldWidget.item)) return;
    if (oldWidget.item == widget.item) return held.renew(widget.item);
    tellAppThrough(() => held.lose(oldWidget.item));
  }

  @override
  List<Object> carries(Object item) =>
      askApp<List<T>?>(() => widget.carries?.call(), otherwise: null) ??
      [widget.item];

  @override
  Set<MotionDragOperation> get operations => widget.operations;

  @override
  Widget? preview(BuildContext context, Object item) =>
      item == widget.item && widget.previewBuilder != null
      ? Builder(builder: widget.previewBuilder!)
      : null;

  @override
  BorderRadius? cornersOf(BuildContext context, Object item) =>
      widget.borderRadius?.resolve(Directionality.maybeOf(context));

  @override
  DragHomeState? homeOf(Object item) =>
      item == widget.item ? _home.currentState : null;

  @override
  DropSite? get site => null;

  @override
  void dragChanged() {}

  @override
  Widget build(BuildContext context) => PickUpKeys(
    child: DragHome(
      key: _home,
      item: widget.item,
      source: this,
      enabled: widget.enabled,
      child: widget.child,
    ),
  );
}

/// A place that takes what a drag carries: a folder, an album, a trash, a tab.
///
/// UIKit: `UIDropInteraction`, with `isSpringLoaded`. SwiftUI:
/// `dropDestination(for:)` and `springLoadingBehavior(_:)`. Flutter:
/// [DragTarget].
///
/// ```dart
/// MotionDropTarget<Message>(
///   semanticLabel: folder.name,
///   onDrop: (drop) => setState(() => folder.add(drop.items)),
///   child: FolderRow(folder),
/// )
/// ```
///
/// It takes a drag whose things are all of type [T] and that [accepts] lets
/// in; what is dropped flies into it and is gone. The things a drag moves are
/// still in the app's data at [onDrop]: change it there, once. A thing that
/// stays where it was shows there again.
///
/// Inside a list that takes the same things, a target has the middle half of
/// its height, and above and below it they go between the rows.
///
/// See also:
///
///  * [MotionDragSource], what it takes.
///  * `SliverMotionDragList` and `MotionDragLayout`, which make room for what
///    is dropped.
///  * [DragTarget], the Flutter counterpart.
class const MotionDropTarget<T extends Object>({
  /// The place.
  final Widget child = const SizedBox.shrink(),

  /// Called when something is dropped here; null for a place that only opens
  /// ([onSpringLoad]).
  final ValueChanged<MotionDrop<T>>? onDrop,

  /// Its name, such as "Done": a screen reader offers "Move to Done" on
  /// everything that can be dropped here. Null offers nothing.
  final String? semanticLabel,

  /// Whether it takes these things; it takes all of its type when null.
  ///
  /// It is asked as something is lifted, and again as it is dropped here.
  final bool Function(List<T> items)? accepts,

  /// Called when a thing has been held over it for a moment, to open what it
  /// stands for, such as a folder's page or a tab: the finger goes on carrying
  /// it there.
  final VoidCallback? onSpringLoad,

  /// Builds the place in each phase of a drag, in place of the highlight the
  /// [MotionDragScope] gives it.
  final Widget Function(
    BuildContext context,
    MotionDropPhase phase,
    Widget child,
  )?
  builder,

  /// The corners of its highlight.
  final BorderRadiusGeometry borderRadius = BorderRadius.zero,

  /// How far past its box it still takes a drop: for a small [child], such as
  /// the symbol of a tab.
  final EdgeInsets reach = EdgeInsets.zero,
  super.key,
}) extends StatefulWidget {
  /// Makes [child] take drops.
  this;

  @override
  State<MotionDropTarget<T>> createState() => _MotionDropTargetState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(StringProperty('semanticLabel', semanticLabel, defaultValue: null))
      ..add(
        ObjectFlagProperty<ValueChanged<MotionDrop<T>>>.has('onDrop', onDrop),
      )
      ..add(ObjectFlagProperty<VoidCallback>.has('onSpringLoad', onSpringLoad))
      ..add(
        ObjectFlagProperty<bool Function(List<T>)>.has('accepts', accepts),
      )
      ..add(ObjectFlagProperty<Object>.has('builder', builder))
      ..add(
        DiagnosticsProperty<BorderRadiusGeometry>(
          'borderRadius',
          borderRadius,
          defaultValue: BorderRadius.zero,
        ),
      )
      ..add(
        DiagnosticsProperty<EdgeInsets>(
          'reach',
          reach,
          defaultValue: EdgeInsets.zero,
        ),
      );
  }
}

class _MotionDropTargetState<T extends Object>()
    extends State<MotionDropTarget<T>>
    with DropSiteState<T, MotionDropTarget<T>> {
  @override
  ValueChanged<MotionDrop<T>>? get onDrop => widget.onDrop;

  @override
  String? get semanticLabel => widget.semanticLabel;

  @override
  bool Function(List<T> items)? get accepts => widget.accepts;

  @override
  VoidCallback? get opens => widget.onSpringLoad;

  @override
  EdgeInsets get reach => widget.reach;

  @override
  bool get keepsPlaces => false;

  @override
  (int, int)? positionOf(DragSession session) => null;

  @override
  void hover(DragSession session, Offset at) {}

  @override
  bool? sideOf(Rect row, Offset at) => null;

  @override
  void hoverBeside(DragSession session, DropSite row, {required bool after}) {}

  @override
  void hoverEnd(DragSession session) {}

  @override
  bool step(DragSession session, Offset way) => false;

  @override
  void leave(DragSession session) {}

  @override
  bool drop(DragSession session) => true;

  @override
  int get dropIndex => 0;

  @override
  DragHomeState? placeOf(Object item) => null;

  @override
  bool holds(Object item) => true;

  @override
  void landed(DragSession session) {}

  @override
  void didUpdateWidget(MotionDropTarget<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.semanticLabel != widget.semanticLabel) places.changed();
  }

  @override
  Widget build(BuildContext context) => DropArea(
    site: this,
    child: switch (widget.builder) {
      final builder? => Builder(
        builder: (context) => builder(context, phase, widget.child),
      ),
      null => MotionDragScope.of(context).target(
        context,
        phase,
        widget.borderRadius.resolve(Directionality.maybeOf(context)),
        widget.child,
      ),
    },
  );
}

/// Lets what is held over a control in [child] open it: a tab, a row of a
/// sidebar, a segment, a back button, a folder.
///
/// UIKit: `isSpringLoaded` of a tab bar, a segmented control, a button.
/// SwiftUI: `springLoadingBehavior(_:)`. Flutter: none.
///
/// ```dart
/// MotionSpringLoading<Photo>(
///   child: GlassSegmentedControl(
///     segments: albums,
///     value: shown,
///     onChanged: (album) => setState(() => shown = album),
///   ),
/// )
/// ```
///
/// The app says once what may open; the controls need nothing for it. A finger
/// that carries things of type [T], which [accepts] lets in, and that rests on
/// a control for a moment taps it, as another finger would, and goes on
/// carrying: whatever a tap there does is done. So put it around what opens
/// things and not around a page with a button that deletes them. An inner one
/// decides for what is in it, with [enabled] false too, and a list that takes
/// the thing itself does that instead.
///
/// The bars of a glass page are drawn by its route, outside the page's own
/// widgets: for a back button put it around the navigator, or the whole app.
/// The controls are those of this package and whatever else takes its touches
/// by an `InputRegion`; a Flutter button opens by a [MotionDropTarget] around
/// it.
///
/// See also:
///
///  * [MotionDropTarget], which takes a drop as well, and opens what it says.
///  * [MotionDragSource], what is carried.
class const MotionSpringLoading<T extends Object>({
  /// The controls that open.
  required final Widget child,

  /// Whether they open for these things; they do for all of the type when
  /// null.
  final bool Function(List<T> items)? accepts,

  /// Whether they open at all.
  final bool enabled = true,
  super.key,
}) extends StatelessWidget {
  /// Lets the controls in [child] open under what is held over them.
  this;

  @override
  Widget build(BuildContext context) => SpringScope(
    opens: (items) {
      if (!enabled || items.any((item) => item is! T)) return false;
      final accepts = this.accepts;
      return accepts == null || accepts(items.cast<T>().toList());
    },
    child: child,
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        ObjectFlagProperty<bool Function(List<T>)>.has('accepts', accepts),
      )
      ..add(FlagProperty('enabled', value: enabled, ifFalse: 'disabled'));
  }
}
