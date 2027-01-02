import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/clock_seconds.dart';
import 'package:apple_liquid_glass/src/foundation/misuse.dart';
import 'package:apple_liquid_glass/src/foundation/window_step.dart';
import 'package:apple_liquid_glass/src/motion/reader_focus/reader_focus.dart';
import 'package:apple_liquid_glass/src/raw/toast_bars.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/widgets.dart'
    show LayoutPlanner, MotionLayoutBuilder;

/// A toast that [RawGlassToaster.show] or `showGlassToast` showed.
///
/// See also:
///
///  * [RawGlassToaster] and `GlassToaster`, where the toast shows.
final class GlassToastEntry._(
  var _RawGlassToasterState? _host,
  final Widget _toast,
  final Duration? _duration,
) {
  int _actions = 0;
  final _reader = ReaderFocus();

  // Whether a finger or the mouse is on the toast.
  bool _held = false;

  /// Whether the toast is still there: false from its dismissal on, while
  /// it leaves.
  bool get isShown => _host != null;

  /// Whether a [RawGlassToastAction] stands in the toast, which then stays
  /// while a screen reader navigates.
  bool get hasAction => _actions > 0;

  /// Dismisses the toast, which leaves on its spring.
  ///
  /// A toast already dismissed stays so: it is safe to call more than once, and
  /// after the toast timed out.
  void dismiss() {
    final host = _host;
    _host = null;
    host?._remove(this);
  }

  /// The toast [context] is in, for a toast of the app's own that dismisses
  /// itself.
  ///
  /// The context is one of a widget in the toast, not the one the toast was
  /// shown with, whose entry [RawGlassToaster.show] returns. It throws outside
  /// a toast.
  static GlassToastEntry of(BuildContext context) =>
      maybeOf(context) ??
      (throw debugNoneAbove(
        context,
        caller: 'GlassToastEntry.of',
        needs: 'toast',
        hint:
            'Give the context of a widget in the toast, such as one from its '
            'build method or a Builder. Where the toast is shown, use the '
            'entry that showGlassToast returns.',
      ));

  /// The toast [context] is in, or null outside one.
  static GlassToastEntry? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ToastScope>()?.entry;
}

/// How long a toast shows when its duration is left out.
@internal
const Duration toastDuration = Duration(seconds: 5);

/// Shows [toast] on the nearest toaster above [context], as
/// [RawGlassToaster.show] does for [caller], who is told to put up a [toaster]
/// where there is none.
@internal
GlassToastEntry showToast(
  BuildContext context,
  Widget toast,
  Duration? duration, {
  required String caller,
  required String toaster,
  required String hint,
}) {
  assert(debugCheckMounted(context, caller), 'a place to show it');
  final scope = context.getInheritedWidgetOfExactType<_ToasterScope>();
  if (scope == null) {
    throw debugNoneAbove(
      context,
      caller: caller,
      needs: toaster,
      hint: debugHasBelow(context, (widget) => widget is RawGlassToaster)
          ? 'The $toaster stands below that context, which is the one of a '
                'widget that builds the app. Give the context of a widget on a '
                'page.'
          : hint,
    );
  }
  return scope.state._show(context, toast, duration);
}

/// Where toasts show over [child], with the behavior of a toaster and no look
/// of its own: a toast is any widget, and a layout of the app's own stacks
/// them.
///
/// UIKit has no toast; this is the package's own. Flutter:
/// `ScaffoldMessenger` with its `SnackBar`s.
///
/// [show] puts a toast up, which leaves after its duration, by a swipe
/// toward [dismissDirection], by a screen reader's dismissal or by its entry's
/// [GlassToastEntry.dismiss]. It stays while a mouse rests on it or a finger
/// holds it, and one with a [RawGlassToastAction] while a screen reader
/// navigates (`MediaQuery.accessibleNavigationOf`). Of more than [maxShown] the
/// oldest leaves. The toasts take no focus and let touches beside them through;
/// Tab goes from the top page to their controls and back, and a screen reader
/// hears each as it shows (a live region).
///
/// The toasts stand where [alignment] has them, [margin] in from the safe area
/// and from the bars of the page in sight, which they follow as pages, tabs and
/// sheets come and go: the bars of a `GlassPageScaffold` and a
/// `GlassFloatingTabBar`, a `GlassSafeAreaBar` and a `GlassKeyboardBar`. They
/// come, go and make room by [planner] in the layout of [layoutBuilder].
///
/// These notes come up from the bottom edge, the newest next to it, and leave
/// by a swipe down:
///
/// ```dart
/// RawGlassToaster(
///   alignment: Alignment.bottomCenter,
///   margin: 16,
///   dismissDirection: AxisDirection.down,
///   planner: const LayoutPlanner.flip(
///     animation: Spring.snappy,
///     insert: MotionPose(offsetFraction: Offset(0, 1)),
///     remove: MotionPose(offsetFraction: Offset(0, 1)),
///   ),
///   layoutBuilder: (context, notes) => Column(
///     mainAxisSize: MainAxisSize.min,
///     verticalDirection: VerticalDirection.up,
///     spacing: 8,
///     children: notes,
///   ),
///   child: app,
/// )
/// ```
///
/// Put it above the navigator, as in `WidgetsApp.builder`: a toast outlives the
/// page that showed it. With no toast it adds nothing to [child]: no layer, no
/// frame.
///
/// See also:
///
///  * `GlassToaster`, the toaster of glass toasts, built on it.
///  * [GlassToastEntry], a toast it shows.
///  * [ToastMotion], the swipe and the planner.
class const RawGlassToaster({
  /// The app under the toasts.
  required final Widget child,

  /// Where the toasts stand in the room they are given.
  final AlignmentGeometry alignment = Alignment.topCenter,

  /// The most toasts shown at once.
  ///
  /// A newer one dismisses the oldest that leaves on its own; one that stays
  /// until it is dismissed goes only when all the others stay too, and one
  /// under a finger or the mouse only when all the others are too.
  final int maxShown = 3,

  /// The space between the toasts and the edges of the safe area, or the bars
  /// there.
  final double margin = 0,

  /// The space under each toast, a part of the box that [layoutBuilder] lays
  /// out and [planner] moves; 0 for a layout that spaces them itself.
  final double gap = 0,

  /// The widest the toasts grow.
  final double maxWidth = double.infinity,

  /// The height of the lowest toast, by which the toaster knows the bars the
  /// toasts would touch: one further in than this, such as the bar of a sheet
  /// at half height, is none of them.
  final double minHeight = 44,

  /// Which way a swipe dismisses a toast: a finger takes it that way freely,
  /// and any other way it resists.
  final AxisDirection dismissDirection = AxisDirection.up,

  /// How toasts come, go and make room for each other.
  ///
  /// A step of the window, such as a turn or a keyboard, takes them along at
  /// once whatever it says.
  final LayoutPlanner planner = ToastMotion.planner,

  /// Lays the toasts out, the newest first; in a column by default, the newest
  /// at the top, which the oldest toasts run past where the room is too low.
  ///
  /// It is a [MotionLayout]'s: a widget that lays its children out, each
  /// wrapped for motion. Its own size stands where [alignment] says.
  final MotionLayoutBuilder layoutBuilder = _column,
  super.key,
}) extends StatefulWidget {
  /// Shows toasts over [child].
  this
    : assert(
        maxShown > 0,
        'RawGlassToaster.maxShown is above 0, not $maxShown.',
      );

  // A phone in landscape with its keyboard up has room for a toast or two.
  static Widget _column(BuildContext context, List<Widget> toasts) =>
      OverflowBox(
        alignment: Alignment.topCenter,
        maxHeight: double.infinity,
        fit: OverflowBoxFit.deferToChild,
        child: Column(mainAxisSize: MainAxisSize.min, children: toasts),
      );

  /// Shows [toast], any widget, on the nearest toaster above [context], a
  /// `GlassToaster` too, for [duration] or, when that is null, until it is
  /// dismissed.
  ///
  /// The entry this returns dismisses it from outside, [GlassToastEntry.of]
  /// from within. Any context under the toaster works. It throws without a
  /// toaster.
  ///
  /// A toast shown or dismissed from a build or a layout, or dismissed from a
  /// dispose, counts at once and shows or leaves in the next frame drawn.
  static GlassToastEntry show({
    required BuildContext context,
    required Widget toast,
    Duration? duration = toastDuration,
  }) => showToast(
    context,
    toast,
    duration,
    caller: 'RawGlassToaster.show',
    toaster: 'RawGlassToaster',
    hint:
        'Put a RawGlassToaster above the navigator, in the builder of the '
        'app.',
  );

  @override
  State<RawGlassToaster> createState() => _RawGlassToasterState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        DiagnosticsProperty<AlignmentGeometry>(
          'alignment',
          alignment,
          defaultValue: Alignment.topCenter,
        ),
      )
      ..add(IntProperty('maxShown', maxShown, defaultValue: 3))
      ..add(DoubleProperty('margin', margin, defaultValue: 0))
      ..add(DoubleProperty('gap', gap, defaultValue: 0))
      ..add(
        DoubleProperty('maxWidth', maxWidth, defaultValue: double.infinity),
      )
      ..add(DoubleProperty('minHeight', minHeight, defaultValue: 44))
      ..add(
        EnumProperty<AxisDirection>(
          'dismissDirection',
          dismissDirection,
          defaultValue: AxisDirection.up,
        ),
      )
      ..add(
        DiagnosticsProperty<LayoutPlanner>(
          'planner',
          planner,
          defaultValue: ToastMotion.planner,
        ),
      );
  }
}

class _RawGlassToasterState() extends State<RawGlassToaster> {
  final _entries = <GlassToastEntry>[];
  final _bars = ToastBars();
  final _stand = _Stand();
  FocusScopeNode? _routesScope;
  bool _rebuildQueued = false;
  late MotionClock _clock;

  // How far the stack stands in from its place for the bars under it.
  EdgeInsets _clear = EdgeInsets.zero;
  bool _watchesBars = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock = MotionClockScope.of(context);
  }

  GlassToastEntry _show(
    BuildContext context,
    Widget toast,
    Duration? duration,
  ) {
    final entry = GlassToastEntry._(this, toast, duration);
    final routes = Navigator.maybeOf(context, rootNavigator: true);
    entry._reader.start();
    _change(() {
      _entries.insert(0, entry);
      _routesScope = routes?.focusNode.enclosingScope ?? _routesScope;
    });
    final shown = [
      for (final entry in _entries)
        if (entry.isShown) entry,
    ];
    while (shown.length > widget.maxShown) {
      final older = shown.skip(1);
      final loose = older.where((entry) => !entry._held);
      final oldest = loose.lastWhere(
        (entry) => entry._duration != null,
        orElse: () => loose.lastOrNull ?? shown.last,
      );
      shown.remove(oldest);
      oldest.dismiss();
    }
    return entry;
  }

  void _remove(GlassToastEntry entry) {
    if (!mounted) return entry._reader.end();
    _change(() => _entries.remove(entry));
    entry._reader.giveBack(_clock);
    // After the frame: a toast dismissed in one leaves in the next.
    SchedulerBinding.instance.addPostFrameCallback((_) => entry._reader.end());
  }

  void _change(VoidCallback change) {
    change();
    if (_rebuildQueued) return;
    _rebuildQueued = true;
    // A show or a dismissal can come from a build, a layout, a dependency
    // change or a dispose, in a frame or in the app's first build outside
    // one, where the toaster cannot rebuild. The list holds the change at
    // once, so the stack counts it; the rebuild waits for the end of the
    // running task, before the next frame draws.
    scheduleMicrotask(() {
      _rebuildQueued = false;
      if (!mounted) return;
      setState(_readBars);
      _watchBars();
    });
  }

  // The bars move with their pages and sheets, and this hears nothing of it: a
  // toaster that shows toasts looks at them in each frame that is drawn.
  void _watchBars() {
    if (_watchesBars || _entries.isEmpty) return;
    _watchesBars = true;
    // After the frame: the bars stand where it has drawn them, and nothing
    // shows that late; it is the goal of the spring the toasts are on.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _watchesBars = false;
      if (!mounted) return;
      final was = _clear;
      _readBars();
      if (_clear != was) setState(() {});
      _watchBars();
    });
  }

  void _readBars() {
    final box = context.findRenderObject();
    if (_entries.isEmpty || box is! RenderBox || !box.hasSize) return;
    final RawGlassToaster(:margin, :maxWidth, :minHeight) = widget;
    final room = _roomOf(context, margin).deflateRect(Offset.zero & box.size);
    _clear = _bars.clearOf(
      box,
      stack: widget.alignment
          .resolve(Directionality.maybeOf(context))
          .inscribe(Size(math.min(room.width, maxWidth), room.height), room),
      margin: margin,
      least: minHeight,
    );
  }

  EdgeInsets _clearNow() {
    _readBars();
    return _clear;
  }

  @override
  void dispose() {
    for (final entry in _entries) {
      entry._host = null;
      entry._reader.end();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(
      debugCheckToasterInApp(context, toaster: 'RawGlassToaster'),
      'a place for the toasts',
    );
    final routes = _routesScope;
    return _ToasterScope(
      state: this,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          ToastBarsScope(bars: _bars, child: widget.child),
          Positioned.fill(
            child: Focus(
              parentNode: (routes?.context?.mounted ?? false) ? routes : null,
              canRequestFocus: false,
              skipTraversal: true,
              includeSemantics: false,
              child: _ToastStack(
                toaster: widget,
                entries: List.of(_entries),
                clear: _clear,
                clearNow: _clearNow,
                stand: _stand,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class const _ToasterScope({
  required final _RawGlassToasterState state,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_ToasterScope oldWidget) => false;
}

/// Where the stack hangs in the room it is laid out in, and what moves it there
/// besides the toasts and the bars.
final class _Stand() {
  final window = WindowStep();

  Offset? _point;
  Offset? _before;

  /// How far the frame that runs has moved the point the stack is aligned by.
  Offset get moved => switch ((_before, _point)) {
    (final before?, final point?) => point - before,
    _ => Offset.zero,
  };

  void hang(Offset point) {
    if (_before == null) {
      _before = _point ?? point;
      // After the frame: it only forgets where the stack hung before it.
      SchedulerBinding.instance.addPostFrameCallback((_) => _before = null);
    }
    _point = point;
  }
}

/// [planner] for toasts on [stand]: a step of its window takes those that stay
/// along at once, each on the course it is on, and one that comes or goes in
/// that frame moves them on from there.
@immutable
final class const _InWindow(
  final _Stand stand,
  final LayoutPlanner planner,
) extends LayoutPlanner {
  @override
  MotionAnimation? get animation => planner.animation;

  @override
  bool get appears => planner.appears;

  @override
  Map<Object, LayoutPlan> plan(LayoutChange change) {
    final plans = planner.plan(change);
    if (!stand.window.taken) return plans;
    final alone = change.entries.values.every(
      (entry) => entry is LayoutStaying,
    );
    return {
      ...plans,
      for (final MapEntry(:key, :value) in change.entries.entries)
        if (value case LayoutStaying(:final from))
          key: alone
              ? const LayoutPlan()
              : LayoutPlan(
                  animation: plans[key]!.animation,
                  origin: from.shift(stand.moved),
                ),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is _InWindow &&
      identical(other.stand, stand) &&
      other.planner == planner;

  @override
  int get hashCode => Object.hash(stand, planner);
}

/// Keeps [child] by [clear] away from the bars, and in the frame of a step of
/// the window of [stand] by [clearNow], where that step has the bars. Tells
/// [stand] where [alignment] has the stack.
class const _ClearOfBars({
  required final EdgeInsets clear,
  required final ValueGetter<EdgeInsets> clearNow,
  required final _Stand stand,
  required final Alignment alignment,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderClearOfBars createRenderObject(BuildContext context) =>
      _RenderClearOfBars(clearNow, stand, alignment, padding: clear);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderClearOfBars renderObject,
  ) => renderObject
    ..clearNow = clearNow
    ..alignment = alignment
    ..padding = clear;
}

class _RenderClearOfBars(
  var ValueGetter<EdgeInsets> clearNow,
  final _Stand _stand,
  var Alignment _alignment, {
  required super.padding,
}) extends RenderPadding with MotionResolveHost {
  Alignment get alignment => _alignment;
  set alignment(Alignment value) {
    if (value == _alignment) return;
    _alignment = value;
    markNeedsLayout();
  }

  @override
  bool get resolvesEveryFrame => _stand.window.taken;

  @override
  void resolve() => padding = clearNow();

  @override
  void performLayout() {
    super.performLayout();
    final room = padding.resolve(null).deflateRect(Offset.zero & size);
    _stand.hang(_alignment.withinRect(room));
  }
}

// The insets of the box the toasts of the toaster at [context] stand in.
EdgeInsets _roomOf(BuildContext context, double margin) =>
    GlassInsets.overlayPaddingOf(context) + EdgeInsets.all(margin);

class const _ToastStack({
  required final RawGlassToaster toaster,
  required final List<GlassToastEntry> entries,
  required final EdgeInsets clear,
  required final ValueGetter<EdgeInsets> clearNow,
  required final _Stand stand,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final RawGlassToaster(:alignment, :margin, :maxWidth) = toaster;
    final room = _roomOf(context, margin);
    stand.window.read(context, insets: room);
    return Padding(
      padding: room,
      child: Align(
        alignment: alignment,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          // The layout keeps one box whatever its toasts' sizes: a toast
          // that leaves and the toasts that stay move in it, not with it.
          child: SizedBox.expand(
            child: MotionLayout(
              planner: _InWindow(stand, toaster.planner),
              // The bars push the toasts in from inside it, so they move there
              // on their spring.
              layoutBuilder: (context, children) => _ClearOfBars(
                clear: clear,
                clearNow: clearNow,
                stand: stand,
                alignment: alignment.resolve(Directionality.of(context)),
                child: Align(
                  alignment: alignment,
                  child: toaster.layoutBuilder(context, children),
                ),
              ),
              children: [
                for (final entry in entries)
                  _ToastView(
                    key: ObjectKey(entry),
                    entry: entry,
                    gap: toaster.gap,
                    out: toaster.dismissDirection,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class const _ToastView({
  required final GlassToastEntry entry,
  required final double gap,
  // Which way a swipe dismisses it.
  required final AxisDirection out,
  super.key,
}) extends StatefulWidget {
  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState() extends State<_ToastView> {
  MotionClock? _clock;
  late final MotionValue<double> _drag;

  // How far from its place the finger took the toast, before the band.
  double _grab = 0;
  late final _hold = _Hold(this);
  late final _dismissal = CommandInteraction(
    onDismiss: (_) => widget.entry.dismiss(),
  );
  late DragInteraction _swipe = _swipeAlong(_axis);
  VoidCallback? _cancelTimer;

  // Whether the toast's time is over and it stays for a screen reader, which
  // may be on its action.
  bool _overstays = false;

  late final _reversed = MotionSelection(() => -_drag.value);

  Axis get _axis => axisDirectionToAxis(widget.out);

  ValueListenable<double> get _travel =>
      axisDirectionIsReversed(widget.out) ? _drag : _reversed;

  DragInteraction _swipeAlong(Axis axis) => DragInteraction(
    axis: axis,
    contendsWithControls: true,
    global: true,
    onStart: _grabbed,
    onUpdate: _dragged,
    onEnd: _released,
    onCancel: (_) => ToastMotion.settle(_drag),
  );

  @override
  void didUpdateWidget(_ToastView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_swipe.axis != _axis) _swipe = _swipeAlong(_axis);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final navigates = MediaQuery.accessibleNavigationOf(context);
    if (_overstays && !navigates) _arm(over: true);
    if (_clock != null) return;
    final clock = _clock = MotionClockScope.of(context);
    _drag = MotionValue<double>(0, clock: clock);
    _arm();
  }

  @override
  void dispose() {
    _cancelTimer?.call();
    super.dispose();
  }

  // Counts the toast's time from now, all of it or, where it is [over], none:
  // it goes with the next frame.
  void _arm({bool over = false}) {
    _cancelTimer?.call();
    _cancelTimer = null;
    _overstays = false;
    final duration = over ? Duration.zero : widget.entry._duration;
    final clock = _clock;
    if (duration == null || clock == null) return;
    if (widget.entry._held || !widget.entry.isShown) return;
    _cancelTimer = clock.schedule(clock.now + duration.inClockSeconds, (_) {
      _cancelTimer = null;
      if (!mounted) return;
      final entry = widget.entry;
      if (entry.hasAction && MediaQuery.accessibleNavigationOf(context)) {
        _overstays = true;
        return;
      }
      entry.dismiss();
    });
  }

  void hold({required bool held}) {
    if (held == widget.entry._held) return;
    widget.entry._held = held;
    if (held) {
      _cancelTimer?.call();
      _cancelTimer = null;
    } else {
      _arm();
    }
  }

  // A finger takes the toast where it stands, on its way back included.
  void _grabbed(DragInteractionDetails details) {
    _grab = ToastMotion.drag.invert(_drag.value);
    _dragged(details);
  }

  // [offset] along the way out, below 0 for what dismisses the toast.
  double _along(Offset offset) => switch (widget.out) {
    AxisDirection.up => offset.dy,
    AxisDirection.down => -offset.dy,
    AxisDirection.left => offset.dx,
    AxisDirection.right => -offset.dx,
  };

  double _travelOf(DragInteractionDetails details) =>
      _grab + _along(details.translation);

  void _dragged(DragInteractionDetails details) =>
      _drag.target = ToastMotion.drag.apply(_travelOf(details));

  void _released(DragInteractionDetails details) {
    final travel = _travelOf(details);
    final speed = _along(details.velocity);
    final velocity = speed * ToastMotion.drag.slopeAt(travel);
    if (ToastMotion.dismisses(travel, speed)) {
      ToastMotion.leave(_drag, velocity: velocity);
      widget.entry.dismiss();
      return;
    }
    ToastMotion.settle(_drag, velocity: velocity);
  }

  @override
  Widget build(BuildContext context) {
    final _ToastView(:entry, :gap, :out) = widget;
    final sideways = _axis == Axis.horizontal;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Padding(
        padding: EdgeInsets.only(bottom: gap),
        child: MotionTransition(
          translateX: sideways ? _travel : null,
          translateY: sideways ? null : _travel,
          child: InputRegion(
            interactions: [_hold, _swipe, _dismissal],
            child: _ToastScope(
              entry: entry,
              child: entry._toast,
            ),
          ),
        ),
      ),
    );
  }
}

/// Holds a toast while any finger is on it or the mouse rests there.
final class _Hold(final _ToastViewState _view) extends Interaction {
  this : super(role: InteractionRole.observer);

  final _fingers = <int>{};
  bool _hovered = false;

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput(:final pointer):
        _fingers.add(pointer);
      case PointerUpInput(:final pointer) || PointerCancelInput(:final pointer):
        _fingers.remove(pointer);
      case PointerHoverInput(:final inside):
        _hovered = inside;
      default:
    }
    _view.hold(held: _hovered || _fingers.isNotEmpty);
    return InteractionUpdate.none;
  }
}

class const _ToastScope({
  required final GlassToastEntry entry,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_ToastScope oldWidget) => entry != oldWidget.entry;
}

/// Marks [child] as the action of the toast it stands in, such as an undo: the
/// toast then stays while a screen reader navigates, so that its user can reach
/// it.
///
/// It draws nothing and takes no input. A toast stays for as long as one of its
/// marks stands. Outside a toast it marks nothing.
///
/// See also:
///
///  * `GlassToastAction`, a button that is marked so and dismisses the toast.
///  * [GlassToastEntry.hasAction], which tells whether a toast has one.
class const RawGlassToastAction({
  /// The action.
  required final Widget child,
  super.key,
}) extends StatefulWidget {
  /// Makes [child] the action of the toast it stands in.
  this;

  @override
  State<RawGlassToastAction> createState() => _RawGlassToastActionState();
}

class _RawGlassToastActionState() extends State<RawGlassToastAction> {
  GlassToastEntry? _entry;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final entry = GlassToastEntry.maybeOf(context);
    if (identical(entry, _entry)) return;
    _entry?._actions -= 1;
    entry?._actions += 1;
    _entry = entry;
  }

  @override
  void dispose() {
    _entry?._actions -= 1;
    _entry = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
