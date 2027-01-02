import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drawn.dart';
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/input_commands.dart';
import 'package:apple_liquid_glass/src/motion/widgets/input_intents.dart';
import 'package:apple_liquid_glass/src/motion/widgets/input_region.dart';
import 'package:apple_liquid_glass/src/motion/widgets/keep_touch.dart';
import 'package:apple_liquid_glass/src/motion/widgets/keyboard_use.dart';
import 'package:apple_liquid_glass/src/motion/widgets/layout.dart'
    show MotionLayout;
import 'package:apple_liquid_glass/src/motion/widgets/mouse_target.dart';
import 'package:apple_liquid_glass/src/motion/widgets/pointer_line.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:apple_liquid_glass/src/motion/widgets/text_hold.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The place of one thing that can be lifted: it lifts [child] for a finger,
/// a mouse, the keyboard or a screen reader, and stands empty while it is
/// carried.
///
/// The child is never built or laid out for a drag. While it is carried its
/// place paints nothing, and the drag's carrier paints it where the hand has
/// it, so it keeps its state, goes on moving and is itself again as it lands.
@internal
class const DragHome({
  /// The thing.
  required final Object item,

  /// What gives it, and what goes with it.
  required final DragSource source,

  /// The thing's widget.
  required final Widget child,

  /// The drag it was built for, whose thing lands here; null for one of the
  /// source's own.
  final DragSession? guest,

  /// The axis it takes no room along while its thing is elsewhere, or null
  /// while it keeps its room.
  final Axis? collapsed,

  /// The room around the thing, which is no part of it.
  final EdgeInsets margin = EdgeInsets.zero,

  /// Where the source's motion has it laid out, for a flight that ends here;
  /// null for one that stays where it is.
  final Rect? Function()? laidOut,

  /// Whether it can be lifted.
  final bool enabled = true,

  /// The actions a screen reader offers beside sending it to a place.
  final Map<CustomSemanticsAction, VoidCallback> Function()? moves,

  super.key,
}) extends StatefulWidget {
  @override
  State<DragHome> createState() => DragHomeState();
}

/// The state of a [DragHome].
@internal
class DragHomeState()
    extends State<DragHome>
    with AutomaticKeepAliveClientMixin<DragHome> {
  /// The places of its view.
  late DragPlaces places;
  bool _laid = false;

  /// The clock of its place.
  late MotionClock clock;

  /// The motion preferences of its place.
  late MotionTraits traits;

  final _HomeFocus _focus = _HomeFocus();
  late final MotionFollow _follow = MotionFollow.widget(following: true)
    ..hear([(KeyboardUse.changes, _focusChanged), (_focus, _focusChanged)]);
  late final List<Interaction> _interactions = [
    _HoldToLift(this),
    _MouseLift(this),
  ];
  bool _focused = false;

  /// Its box, once built.
  RenderDragHome? box;

  /// The thing.
  Object get item => widget.item;

  /// What gives it.
  DragSource get source => widget.source;

  CarriedItem? _lifted;
  VoidCallback? _letLeave;

  // What a drag has of the thing, for those that ask how lifted it is.
  MotionSignal<CarriedItem?>? _carried;

  /// How lifted the thing is: 0 while it lies here.
  late final ValueListenable<double> lift = () {
    final carried = _carried = MotionSignal(_lifted, clock: clock);
    return MotionSelection(
      () => carried.value?.motion.lift.value ?? 0,
      clock: clock,
    );
  }();

  // Its own place or its new one, not the gap of a list the thing was only held
  // over.
  bool get _holdsLeave => switch (_lifted) {
    final lifted? =>
      identical(lifted.home, this) || identical(lifted.place, this),
    null => false,
  };

  /// Stays built, should it leave its list, until its thing has landed.
  void holdLeave() {
    if (mounted && _holdsLeave) _letLeave = MotionLayout.holdLeaveOf(context);
  }

  /// What a drag has of the thing, which leaves this place empty; null while
  /// the thing lies here.
  CarriedItem? get lifted => _lifted;
  set lifted(CarriedItem? value) {
    if (identical(value, _lifted)) return;
    _lifted = value;
    _carried?.write(clock.now, value);
    box?.away = value;
    // A row the app takes out of its list as it is dropped stays until it has
    // landed: it is what is seen in flight.
    _letLeave?.call();
    _letLeave = _holdsLeave ? MotionLayout.holdLeaveOf(context) : null;
    if (wantKeepAlive) return updateKeepAlive();
    // After the frame: a row built for a thing that lands in that same frame
    // tells its list only then that it stays, and it has to be true by then.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) updateKeepAlive();
    });
  }

  // A row scrolled out of view goes on being carried.
  @override
  bool get wantKeepAlive => _lifted != null;

  @override
  void initState() {
    super.initState();
    _follow.attach();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    clock = MotionClockScope.of(context);
    traits = MotionTraitsOverride.of(context);
    // A move to another parent lets go of the leave.
    holdLeave();
    if ((_lifted?.done ?? false) && !MotionLayout.leavingOf(context)) {
      lifted = null;
    }
    final places = DragPlaces.of(View.of(context));
    if (_laid && identical(places, this.places)) return;
    if (_laid) this.places.take(this);
    this.places = places..lay(this);
    _laid = true;
    _bind();
  }

  @override
  void didUpdateWidget(DragHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.guest != widget.guest || oldWidget.item != widget.item) {
      _bind();
    }
  }

  // A thing a drag has: built for the drag that hovers or lands here, or
  // built again while it is carried.
  void _bind() {
    final guest = widget.guest;
    if (guest != null) {
      for (final carried in guest.carried) {
        if (carried.value != item || carried.done) continue;
        lifted = carried;
      }
      return;
    }
    // The gap a thing was held over is its row once it is dropped there; the
    // app may have put it there itself, with the thing on its way elsewhere.
    if (_lifted case final lifted?
        when lifted.value == item && (_holdsLeave || lifted.way == .place)) {
      return;
    }
    final carried = places.carriedFrom(source, item);
    if (carried == null || carried.done) {
      lifted = null;
      return;
    }
    final emptied = places.running.any(
      (session) => session.empties && session.carried.contains(carried),
    );
    if (!emptied) return;
    carried.home = this;
    lifted = carried;
  }

  @override
  void dispose() {
    places.take(this);
    if (_lifted case final carried?) {
      if (identical(carried.home, this)) carried.home = null;
      if (identical(carried.place, this)) carried.place = null;
    }
    _follow.detach();
    _focus.dispose();
    super.dispose();
  }

  /// Where it stands, in global coordinates and in those of what lays it out;
  /// null while it does not, or where a page or a tab that shows covers it.
  (Rect, Rect?)? get place {
    final box = this.box;
    if (box == null || !box.isLaidOut || widget.collapsed != null) return null;
    if (!isReachableAt(context)) return null;
    return (box.global, widget.laidOut?.call());
  }

  /// [carried] has come here, or went elsewhere for good.
  void landed(CarriedItem carried) {
    if (!identical(_lifted, carried)) return;
    if (mounted && MotionLayout.leavingOf(context)) {
      // What its list let go of is seen no more.
      _letLeave?.call();
      _letLeave = null;
      return;
    }
    final here = identical(
      carried.way == .home ? carried.home : carried.place ?? carried.home,
      this,
    );
    lifted = null;
    if (!here || carried.motion.presence.target == 0) box?.fadeIn(clock);
  }

  /// [carried] fades in here, while it fades out where the hand left it.
  void appear(CarriedItem carried) {
    if (!identical(_lifted, carried)) return;
    // A row the app took out of its list in this frame has moved in the tree
    // and is not drawn there yet: what it left as it went is the last of it.
    if (box?.pictureOf(carried)?.carriedLayer case final last?
        when identical(carried.home, this)) {
      carried.remains.layer = last;
    }
    carried.isBack = true;
    lifted = null;
    box?.fadeIn(clock);
  }

  /// Gives it the focus of a keyboard that dropped it.
  void takeFocus() {
    if (!mounted) return;
    if (!_focus.stops) {
      // The list around it has the keys for it.
      for (final node in _focus.ancestors) {
        if (node is FocusScopeNode) return;
        if (node.canRequestFocus && !node.skipTraversal) {
          return node.requestFocus();
        }
      }
    } else if (_focus.skipTraversal) {
      _focus.traversalDescendants.firstOrNull?.requestFocus();
    } else {
      _focus.requestFocus();
    }
  }

  /// Has a screen reader go on from it, as the row its action moved.
  void takeReader() {
    if (!mounted || !SemanticsBinding.instance.semanticsEnabled) return;
    // The node that reads the thing is that around the first of its content,
    // which is as deep as the thing makes it.
    RenderObject? inner = box?.child;
    for (var at = inner; at != null; inner = at) {
      RenderObject? first;
      at.visitChildrenForSemantics((child) => first ??= child);
      if (first == null) break;
      at = first;
    }
    inner?.sendSemanticsEvent(const FocusSemanticEvent());
  }

  /// What a screen reader can do with it has changed.
  void actionsChanged() {
    if (mounted) setState(() {});
  }

  void _focusChanged() {
    final focused = KeyboardUse.inUse && _focus.hasPrimaryFocus;
    if (focused == _focused || !mounted) return;
    setState(() => _focused = focused);
  }

  bool get _lifts => widget.enabled && mounted && (_lifted?.done ?? true);

  /// Whether a finger can pick it up now.
  // One that flies can be caught, where its place is.
  bool get canPickUp => widget.enabled && mounted && places.held == null;

  /// Has the finger [pointer] at [at] pick it up, from where it is [drawn]
  /// now: false where it can't.
  bool pickUp(
    int pointer,
    Offset at, {
    Offset? landed,
    Offset? to,
    Rect? drawn,
  }) {
    if (!canPickUp) return false;
    keepTouch(context, pointer);
    final session = DragSession.lift(
      this,
      pointer: pointer,
      at: at,
      landed: landed,
      drawn: drawn,
    );
    if (to != null) session?.moveTo(to);
    return session != null;
  }

  /// The thing [context] is in, or one inside of it that lies at [at].
  static DragHomeState? around(BuildContext context, Offset at) =>
      context.findAncestorStateOfType<DragHomeState>() ??
      DragPlaces.of(View.of(context)).homes
          .where(
            (home) =>
                (home.box?.isLaidOut ?? false) &&
                home.box!.global.contains(at) &&
                DragSession.isUnder(home.context, context),
          )
          .firstOrNull;

  /// The finger whose hold is that of a control in the thing or around it, such
  /// as a menu, which then lifts the thing itself ([pickUp]); null for none.
  int? heldByControl;

  // Whether a mouse that lands at [at] is on a control in the thing which a
  // drag moves, such as a slider or a segmented control, and so drags that. A
  // finger drags one too, but only until it has rested long enough to lift the
  // thing, on a control as beside it.
  //
  // NEAR: what a mouse drags there on iPadOS is not measured.
  bool _isTaken(Offset at) {
    final box = this.box;
    if (box == null || !box.isLaidOut) return true;
    final hits = BoxHitTestResult();
    box.hitTest(hits, position: box.globalToLocal(at));
    return hits.path.any(
      (entry) => switch (entry.target) {
        MouseTarget(:final mouseTarget?) =>
          mouseTarget.enabled && mouseTarget.followsDrag,
        _ => false,
      },
    );
  }

  Map<CustomSemanticsAction, VoidCallback> _offers(MotionDragLook look) {
    if (!widget.enabled || !SemanticsBinding.instance.semanticsEnabled) {
      return const {};
    }
    final operation = source.operations.firstOrNull;
    final items = source.carries(item);
    return {
      ...?widget.moves?.call(),
      if (operation != null)
        for (final site in places.sites)
          if (site.semanticLabel case final label?
              when site.receives &&
                  !identical(site, source.site) &&
                  site.isReachable &&
                  site.takes(items, operation, source))
            CustomSemanticsAction(
              label: look.sendTo(context, label, operation),
            ): () =>
                _send(site),
    };
  }

  void _send(DropSite site) {
    if (!mounted || !site.mounted) return;
    DragSession.lift(this, toOnePlace: true)?.sendTo(site);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final look = MotionDragScope.of(context);
    _focus.stops = MotionDragScope.takesFocusAt(context);
    return look.source(
      context,
      actions: _offers(look),
      focused: _focused,
      borderRadius: source.cornersOf(context, item) ?? BorderRadius.zero,
      child: InputRegion(
        interactions: _interactions,
        enabled: widget.enabled,
        focusNode: _focus,
        child: _Home(
          state: this,
          collapsed: widget.collapsed,
          margin: widget.margin,
          child: _Lifted(child: widget.child),
        ),
      ),
    );
  }
}

// A thing with a control in it, such as a row that opens, is no Tab stop of its
// own: the control is.
class _HomeFocus() extends FocusNode {
  // Whether the thing may be a stop at all: not in a list with keys of its own.
  bool stops = true;

  @override
  bool get skipTraversal =>
      !stops ||
      descendants.any(
        (node) =>
            node is! FocusScopeNode &&
            node.canRequestFocus &&
            !node.skipTraversal,
      );
}

/// Has the keys of [MotionPickUpIntent.defaultShortcuts] pick up the thing in
/// [child] that has the focus: one for all the things of a list.
@internal
class const PickUpKeys({required final Widget child, super.key})
    extends StatelessWidget {
  static final Map<Type, Action<Intent>> _actions = {
    MotionPickUpIntent: _PickUp(),
  };

  @override
  Widget build(BuildContext context) => InputCommands(
    shortcuts: MotionPickUpIntent.defaultShortcuts,
    actions: _actions,
    child: child,
  );
}

class _PickUp() extends ContextAction<MotionPickUpIntent> {
  // The thing [context] is in: that of the focus, where a key asks, or a row
  // that a list with keys of its own names.
  static DragHomeState? _homeAt(BuildContext? context) =>
      (context ?? FocusManager.instance.primaryFocus?.context)
          ?.findAncestorStateOfType<DragHomeState>();

  @override
  bool isEnabled(MotionPickUpIntent intent, [BuildContext? context]) {
    final home = _homeAt(context);
    if (home == null || !home._lifts || home.places.held != null) return false;
    if (home._focus.hasPrimaryFocus) return true;
    final focus = FocusManager.instance.primaryFocus?.context;
    if (focus?.findAncestorStateOfType<EditableTextState>() != null) {
      return false;
    }
    if (intent.fromWithin) return true;
    // A stop that is no control, such as a view with a context menu, stands for
    // the thing it fills.
    return focus != null &&
        Actions.maybeFind<ActivateIntent>(focus) == null &&
        Actions.maybeFind<AdjustValueIntent>(focus) == null;
  }

  @override
  Object? invoke(MotionPickUpIntent intent, [BuildContext? context]) {
    if (_homeAt(context) case final home?) DragSession.lift(home)?.takeKeys();
    return null;
  }
}

// A finger or a pen that holds still lifts, so that a quick one still scrolls
// and drags the control it is on.
//
// Measured on the iOS 27.3 simulator: a row of a table lifts 0.33 s after
// contact wherever the finger rests, on a control too, which then does nothing,
// and on text that can be selected, which has its word selected only as the
// finger lifts where it rested. NEAR: a hold on a field that takes text is not
// measured; it keeps its caret here.
final class _HoldToLift(final DragHomeState home) extends LongPressInteraction {
  this : super(duration: 0.33, contendsWithControls: true);

  PointerDownInput? _down;
  Offset _at = Offset.zero;
  TextHold? _text;

  // The long press of a screen reader is the thing's own.
  @override
  Set<InputKind> get takes => const {InputKind.pointer};

  @override
  bool accepts(PointerDownInput down) =>
      super.accepts(down) &&
      down.kind != PointerDeviceKind.mouse &&
      !_touched(down.pointer).any(TextHold.isCarets);

  Iterable<HitTestTarget> _touched(int pointer) =>
      home.box?.touchedBy(pointer) ?? const [];

  bool get _left => home.heldByControl == pointer;

  @override
  double? get nextDue => _left ? null : super.nextDue;

  @override
  InteractionUpdate advance(double time) =>
      _left ? InteractionUpdate.none : super.advance(time);

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput() when _down == null || pointer == null:
        _down = input;
        _at = input.globalPosition;
        _text = null;
      case PointerMoveInput() when input.pointer == _down?.pointer:
        _at = input.globalPosition;
        if (allowableMovement.strays(
          _down!,
          origin: _down!.position,
          position: input.position,
          regionBox: input.regionBox,
        )) {
          _text = null;
        }
      default:
    }
    return super.handle(input);
  }

  @override
  void Function(double t)? get onStart => (_) {
    final pointer = _down!.pointer;
    _text = TextHold.of(home.context, _touched(pointer), at: _at);
    home.pickUp(pointer, _at);
  };

  @override
  void Function(double t)? get onCommit =>
      (_) => _text?.release(_at, kind: _down!.kind);
}

// A mouse lifts as soon as it drags.
final class _MouseLift(final DragHomeState home) extends DragInteraction {
  this
    : super(
        slop: 4,
        contendsWithControls: true,
        global: true,
        trackpadPans: false,
      );

  int _pointer = 0;

  @override
  bool accepts(PointerDownInput down) =>
      super.accepts(down) &&
      down.kind == PointerDeviceKind.mouse &&
      !home._isTaken(down.globalPosition);

  @override
  InteractionUpdate handle(InteractionInput input) {
    if (input case PointerDownInput(:final pointer)) _pointer = pointer;
    return super.handle(input);
  }

  @override
  ValueChanged<DragInteractionDetails>? get onStart =>
      (details) => home.pickUp(
        _pointer,
        details.startPosition,
        to: details.position,
      );
}

class const _Home({
  required final DragHomeState state,
  required final Axis? collapsed,
  required final EdgeInsets margin,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderDragHome createRenderObject(BuildContext context) =>
      state.box = RenderDragHome(collapsed, margin)..away = state.lifted;

  @override
  void updateRenderObject(BuildContext context, RenderDragHome renderObject) {
    renderObject
      ..collapsed = collapsed
      ..margin = margin;
    state.box = renderObject;
  }
}

/// The box of a [DragHome]: it paints its child, or nothing while a drag has
/// it.
@internal
class RenderDragHome(var Axis? _collapsed, var EdgeInsets _margin)
    extends RenderShiftedBox
    with RenderMotionFollowMixin {
  this : super(null);

  /// The room around the child.
  EdgeInsets get margin => _margin;
  set margin(EdgeInsets value) {
    if (value == _margin) return;
    _margin = value;
    markNeedsLayout();
  }

  /// The axis it takes no room along, or null.
  Axis? get collapsed => _collapsed;
  set collapsed(Axis? value) {
    if (value == _collapsed) return;
    _collapsed = value;
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  CarriedItem? _away;

  /// What a drag has of its child, or null while the child lies here.
  CarriedItem? get away => _away;
  set away(CarriedItem? value) {
    if (identical(value, _away)) return;
    _away = value;
    _shown = null;
    motionFollow.hear(const []);
    _lifted?.boundary = value != null;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
    if (value != null) return;
    final heard = onBack;
    onBack = null;
    heard?.call();
  }

  MotionValue<double>? _shown;

  /// Lets the child fade in where it lies.
  void fadeIn(MotionClock clock) {
    final shown = _shown = MotionValue(
      0,
      converter: MotionConverter.opacity,
      clock: clock,
    );
    motionFollow.hear([(shown, markNeedsPaint)]);
    shown.animate(clock.now, 1, animation: DragSprings.giveWay);
    markNeedsPaint();
  }

  /// How far the child has faded in since it lies here again, or null where it
  /// lies here all there.
  ValueListenable<double>? get fadesIn => switch (_shown) {
    final shown? when !shown.settledAt(shown.clock.now) => shown,
    _ => null,
  };

  /// What hears once that the child lies here again.
  VoidCallback? onBack;

  RenderLifted? get _lifted => child as RenderLifted?;

  /// What the carrier of [item] paints in place of this box: nothing of a row
  /// that its list keeps out of view and has never laid out, nor of one that
  /// has left the tree or shows its child again, of which the carrier has how
  /// it was drawn last.
  RenderLifted? pictureOf(CarriedItem item) =>
      identical(item, _away) && attached && (_lifted?.hasSize ?? false)
      ? _lifted
      : null;

  /// Whether it stands somewhere on the screen: laid out in the tree, and no
  /// row that is only kept alive, which its list puts nowhere.
  bool get isLaidOut =>
      attached && hasSize && getTransformTo(null).determinant() != 0;

  /// Where its child lies, in global coordinates.
  Rect get global =>
      MatrixUtils.transformRect(getTransformTo(null), _at & child!.size);

  /// The size of its child.
  Size get content => Size(child!.size.width, child!.size.height);

  Offset get _at => (child!.parentData! as BoxParentData).offset;

  @override
  set child(RenderBox? value) {
    super.child = value;
    _lifted?.boundary = _away != null;
  }

  // The child's size when it last had room.
  Size? _full;

  @override
  void performLayout() {
    final child = this.child!;
    final collapsed = _collapsed;
    if (collapsed == null) {
      child.layout(constraints.deflate(_margin), parentUsesSize: true);
      _full = content;
      (child.parentData! as BoxParentData).offset = _margin.topLeft;
      size = constraints.constrain(_margin.inflateSize(child.size));
      return;
    }
    // It keeps the size it had, or the room its content has come to need along
    // the list, and what changes in it lays out no list.
    final room = constraints.deflate(_margin);
    child.layout(switch (_full) {
      final full? when collapsed == Axis.vertical => BoxConstraints(
        minWidth: full.width,
        maxWidth: full.width,
        minHeight: full.height,
        maxHeight: math.max(full.height, room.maxHeight),
      ),
      final full? => BoxConstraints(
        minWidth: full.width,
        maxWidth: math.max(full.width, room.maxWidth),
        minHeight: full.height,
        maxHeight: full.height,
      ),
      null => room.loosen(),
    }, parentUsesSize: _full == null);
    size = constraints.constrain(
      collapsed == Axis.vertical
          ? Size(constraints.minWidth, 0)
          : Size(0, constraints.minHeight),
    );
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      (child?.getMinIntrinsicWidth(math.max(0, height - _margin.vertical)) ??
          0) +
      _margin.horizontal;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      (child?.getMaxIntrinsicWidth(math.max(0, height - _margin.vertical)) ??
          0) +
      _margin.horizontal;

  @override
  double computeMinIntrinsicHeight(double width) =>
      (child?.getMinIntrinsicHeight(math.max(0, width - _margin.horizontal)) ??
          0) +
      _margin.vertical;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      (child?.getMaxIntrinsicHeight(math.max(0, width - _margin.horizontal)) ??
          0) +
      _margin.vertical;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _margin.inflateSize(
      child?.getDryLayout(constraints.deflate(_margin)) ?? Size.zero,
    ),
  );

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_away != null) return;
    final shown = _shown?.value ?? 1;
    if (shown >= 1) {
      layer = null;
      return super.paint(context, offset);
    }
    final fade = switch (layer) {
      final MotionTransitionLayer fade => fade,
      _ => MotionTransitionLayer(),
    };
    fade
      ..offset = offset
      ..update(transform: null, clip: null, opacity: shown, blur: 0);
    layer = fade;
    context.pushLayer(fade, super.paint, Offset.zero);
  }

  @override
  bool get alwaysNeedsCompositing => _shown != null;

  // Under a hand it is where the carrier paints it, for glass that asks where
  // it stands.
  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final carrier = _away?.carrier;
    if (carrier == null || !carrier.attached || !hasSize) {
      return super.applyPaintTransform(child, transform);
    }
    final here = Matrix4.tryInvert(getTransformTo(null));
    if (here == null) return;
    transform
      ..multiply(here)
      ..multiply(carrier.getTransformTo(null))
      ..multiply(carrier.fitOf(content));
  }

  // The pointers that are down on the child.
  final Map<int, LineHitTestEntry> _landed = {};

  /// What [pointer], which is down, landed on in the child, the innermost
  /// first.
  Iterable<HitTestTarget> touchedBy(int pointer) =>
      _landed[pointer]?.inside ?? const [];

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final from = result.path.length;
    if (!size.contains(position) ||
        !hitTestChildren(result, position: position)) {
      return false;
    }
    result.add(LineHitTestEntry(this, position, result, from: from));
    return true;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _away == null && super.hitTestChildren(result, position: position);

  @override
  void handleEvent(PointerEvent event, LineHitTestEntry entry) {
    switch (event) {
      case PointerDownEvent(:final pointer):
        _landed[pointer] = entry;
      case PointerUpEvent(:final pointer) || PointerCancelEvent(:final pointer):
        _landed.remove(pointer);
      default:
    }
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_away == null) super.visitChildrenForSemantics(visitor);
  }
}

class const _Lifted({required super.child})
    extends SingleChildRenderObjectWidget {
  @override
  RenderLifted createRenderObject(BuildContext context) => RenderLifted();
}

/// What a carrier paints of a [DragHome]: a layer of its own while it is
/// carried.
@internal
class RenderLifted() extends RenderProxyBox {
  bool _boundary = false;

  /// Whether it is carried.
  bool get boundary => _boundary;
  set boundary(bool value) {
    if (value == _boundary) return;
    _boundary = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  bool get isRepaintBoundary => _boundary;

  /// How a carrier drew it last, or null where none has.
  OffsetLayer? get carriedLayer => switch (layer) {
    final OffsetLayer layer when _boundary => layer,
    _ => null,
  };

  // As it leaves the tree under a hand, it leaves how it was drawn last.
  @override
  void detach() {
    if (parent case RenderDragHome(:final _away?)) {
      if (carriedLayer case final last?
          when identical(_away.home?.box, parent)) {
        _away.remains.layer = last;
      }
    }
    super.detach();
  }
}
