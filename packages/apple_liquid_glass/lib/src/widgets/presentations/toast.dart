import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/kept_child.dart';
import 'package:apple_liquid_glass/src/foundation/misuse.dart';
import 'package:apple_liquid_glass/src/foundation/traits.dart';
import 'package:apple_liquid_glass/src/foundation/window_step.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/widgets/controls/button.dart';
import 'package:apple_liquid_glass/src/widgets/controls/button_style.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/motion_style.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/toast_bars.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/presentations/toast.style.g.dart';

/// A toast [showGlassToast] showed.
///
/// See also:
///
///  * [showGlassToast], which gives it.
///  * [GlassToaster], where the toast shows.
final class GlassToastEntry._(
  var _GlassToasterState? _host,
  final Widget _toast,
  final Duration? _duration,
) {
  int _actions = 0;

  /// Whether the toast is still there: false from its dismissal on, while
  /// it leaves.
  bool get isShown => _host != null;

  /// Whether a [GlassToastAction] stands in the toast, which then stays while
  /// a screen reader navigates.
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
  /// The context is one of a widget in the toast, not the one [showGlassToast]
  /// was given, whose entry that function returns. It throws outside a toast.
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

/// Shows [toast] on the nearest [GlassToaster] above [context], for
/// [duration] or, when [duration] is null, until it is dismissed.
///
/// ```dart
/// showGlassToast(
///   context: context,
///   toast: GlassToast(
///     title: const Text('Moved to Archive'),
///     action: GlassToastAction(
///       onPressed: unarchive,
///       child: const Text('Undo'),
///     ),
///   ),
/// );
/// ```
///
/// Any context under the toaster works, a page's or its navigator's: the
/// toast belongs to the toaster and outlives the page that showed it. It
/// throws without a toaster.
///
/// [toast] is usually a [GlassToast] and may be any widget. The entry this
/// returns dismisses it from outside, a [GlassToastAction] and
/// [GlassToastEntry.of] from within. A toast that changes while it is up is a
/// widget that rebuilds, such as a [ValueListenableBuilder] or one with a
/// state.
///
/// See also:
///
///  * [GlassToaster], where its toasts show.
///  * [GlassToast], what they usually are.
///  * `ScaffoldMessenger.showSnackBar`, Flutter's way to the same.
GlassToastEntry showGlassToast({
  required BuildContext context,
  required Widget toast,
  Duration? duration = GlassToaster.duration,
}) {
  assert(debugCheckMounted(context, 'showGlassToast'), 'a place to show it');
  final scope = context.getInheritedWidgetOfExactType<_ToasterScope>();
  if (scope == null) {
    throw debugNoneAbove(
      context,
      caller: 'showGlassToast',
      needs: 'GlassToaster',
      hint: debugHasBelow(context, (widget) => widget is GlassToaster)
          ? 'The GlassToaster stands below that context, which is the one of a '
                'widget that builds the app. Give the context of a widget on a '
                'page.'
          : 'Put a GlassToaster above the navigator, in the builder of the app '
                'under the GlassScope, or make the app a GlassApp, which has '
                'one.',
    );
  }
  return scope.state._show(context, toast, duration);
}

/// Where the toasts of [showGlassToast] show: over [child], at the top
/// center of its safe area.
///
/// UIKit has no toast; this is the package's own. Flutter:
/// `ScaffoldMessenger` with its `SnackBar`s.
///
/// Put it above the navigator, under the `GlassScope` and the theme its
/// toasts draw with, as in `WidgetsApp.builder`. It stacks the toasts down
/// from the top, newest first, at most [maxShown]: a newer one dismisses
/// the oldest that leaves on its own, and one that stays until it is
/// dismissed goes, the oldest first, only when all the others stay too. Each
/// toast leaves on its own after its duration, unless a mouse rests on it or a
/// finger holds it; a toast with an action ([GlassToastAction]) stays while a
/// screen reader navigates (`MediaQuery.accessibleNavigationOf`), as a
/// `SnackBar` does. A swipe up dismisses a toast. A toast shown or dismissed
/// from a build or a layout, or dismissed from a dispose, counts at once and
/// shows or leaves in the next frame drawn. A State's own context finds no
/// toaster any more in its dispose, so a toast is not shown there.
///
/// The stack stands clear of the bars in sight at its edge: a page's
/// navigation bar (its row, not the large title that scrolls away) or toolbar,
/// a `GlassSafeAreaBar`, a tab bar and a `GlassKeyboardBar`, on a page as in a
/// sheet. As pages, tabs and sheets come and go it moves on its spring; with
/// the window's size and the keyboard it goes along at once. A bar of the app's
/// own counts in a `GlassPageScaffold`, a `GlassSafeAreaBar` or a
/// `GlassFloatingTabBar`.
///
/// The stack keeps the theme's [GlassToastMetrics.margin] from the safe
/// area's edges and the bars, and its [GlassToastMetrics.gap] between two
/// toasts, and a toast grows at most to its [GlassToastMetrics.maxWidth]: the
/// [GlassToastStyle] of the `GlassTheme` above the toaster places them, and
/// a toast's own style does not. On a view a hinge or a fold splits it stands
/// on one part, the left or the lower one, as an alert does.
///
/// The toasts are not modal: they take no focus, and touches beside them
/// reach the app. Tab moves between the root navigator's top page and a
/// toast's action, as if the toasts lay among its routes. Screen readers
/// hear a toast as it shows (a live region) and can dismiss it. With no
/// toast the toaster adds nothing to [child]: no layer, no frame.
///
/// Fidelity. Nothing is measured: iOS shows its own notices, such as a
/// paste's, as glass capsules at the top, and the toast follows that look;
/// the sizes, springs and durations are this package's.
///
/// See also:
///
///  * [showGlassToast], which shows toasts on it.
///  * [GlassToast], the usual toast.
class const GlassToaster({
  /// The app under the toasts.
  required final Widget child,

  /// Where the toast stack aligns inside the padded area.
  final AlignmentGeometry alignment = Alignment.topCenter,

  /// The most toasts shown at once; 3 by default.
  final int maxShown = 3,
  super.key,
}) extends StatefulWidget {
  /// Creates a toaster over [child].
  this
    : assert(maxShown > 0, 'GlassToaster.maxShown is above 0, not $maxShown.');

  /// How long a toast shows by default.
  static const Duration duration = Duration(seconds: 5);

  @override
  State<GlassToaster> createState() => _GlassToasterState();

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
      ..add(IntProperty('maxShown', maxShown, defaultValue: 3));
  }
}

class _GlassToasterState() extends State<GlassToaster> {
  final _entries = <GlassToastEntry>[];
  final _bars = ToastBars();
  final _stand = _Stand();
  FocusScopeNode? _routesScope;
  bool _rebuildQueued = false;

  // How far the stack stands in from its place for the bars under it.
  EdgeInsets _clear = EdgeInsets.zero;
  bool _watchesBars = false;

  GlassToastEntry _show(
    BuildContext context,
    Widget toast,
    Duration? duration,
  ) {
    final entry = GlassToastEntry._(this, toast, duration);
    final routes = Navigator.maybeOf(context, rootNavigator: true);
    _change(() {
      _entries.insert(0, entry);
      _routesScope = routes?.focusNode.enclosingScope ?? _routesScope;
    });
    final shown = [
      for (final entry in _entries)
        if (entry.isShown) entry,
    ];
    while (shown.length > widget.maxShown) {
      final oldest = shown
          .skip(1)
          .lastWhere(
            (entry) => entry._duration != null,
            orElse: () => shown.last,
          );
      shown.remove(oldest);
      oldest.dismiss();
    }
    return entry;
  }

  void _remove(GlassToastEntry entry) {
    if (mounted) _change(() => _entries.remove(entry));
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
    final GlassToastMetrics(:margin, :maxWidth, :cornerRadius) = _metrics;
    final room = _roomOf(context, margin).deflateRect(Offset.zero & box.size);
    _clear = _bars.clearOf(
      box,
      stack: widget.alignment
          .resolve(Directionality.maybeOf(context))
          .inscribe(Size(math.min(room.width, maxWidth), room.height), room),
      margin: margin,
      least: 2 * cornerRadius,
    );
  }

  EdgeInsets _clearNow() {
    _readBars();
    return _clear;
  }

  GlassToastMetrics get _metrics =>
      GlassTheme.styleOf<GlassToastStyle>(context)?.metrics ??
      const GlassToastMetrics();

  @override
  void dispose() {
    for (final entry in _entries) {
      entry._host = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                entries: List.of(_entries),
                alignment: widget.alignment,
                metrics: _metrics,
                clear: _clear,
                clearNow: _clearNow,
                stand: _stand,
                motion: GlassTheme.styleOf<GlassToastStyle>(context)?.motion,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class const _ToasterScope({
  required final _GlassToasterState state,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_ToasterScope oldWidget) => false;
}

/// The toasts of a toaster in the app's own motion: [style] over
/// [ToastMotion.planner].
@immutable
final class const _ToastPlanner(
  final GlassPresentationMotionStyle style,
  final TextDirection direction,
) extends LayoutPlanner {
  @override
  MotionAnimation get animation => style.open ?? ToastMotion.planner.animation!;

  @override
  Map<Object, LayoutPlan> plan(LayoutChange change) {
    final plans = ToastMotion.planner.plan(change);
    final away = style.transition?.wornAt(0, direction: direction);
    return {
      for (final MapEntry(:key, :value) in change.entries.entries)
        key: switch (value) {
          LayoutStaying() => LayoutPlan(animation: change.animation),
          LayoutEntering() => LayoutPlan(
            animation: change.animation,
            absent: away ?? plans[key]!.absent,
          ),
          LayoutLeaving() => LayoutPlan(
            // Null jumps, as a change without an animation does.
            animation: change.animation == null
                ? null
                : style.close ?? ToastMotion.planner.animation,
            absent: away ?? plans[key]!.absent,
          ),
        },
    };
  }

  @override
  bool operator ==(Object other) =>
      other is _ToastPlanner &&
      other.style == style &&
      other.direction == direction;

  @override
  int get hashCode => Object.hash(style, direction);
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
  required final List<GlassToastEntry> entries,
  required final GlassPresentationMotionStyle? motion,
  required final AlignmentGeometry alignment,
  required final GlassToastMetrics metrics,
  required final EdgeInsets clear,
  required final ValueGetter<EdgeInsets> clearNow,
  required final _Stand stand,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final GlassToastMetrics(:margin, :gap, :maxWidth) = metrics;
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
              planner: _InWindow(stand, switch (motion) {
                final motion? => _ToastPlanner(
                  motion,
                  Directionality.of(context),
                ),
                null => ToastMotion.planner,
              }),
              // The oldest toasts run past a room too low for them all, as
              // a keyboard leaves on a phone in landscape, until newer ones
              // leave. The bars push the toasts in from inside it, so they
              // move there on their spring.
              layoutBuilder: (context, children) => _ClearOfBars(
                clear: clear,
                clearNow: clearNow,
                stand: stand,
                alignment: alignment.resolve(Directionality.of(context)),
                child: Align(
                  alignment: alignment,
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    maxHeight: double.infinity,
                    fit: OverflowBoxFit.deferToChild,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: children,
                    ),
                  ),
                ),
              ),
              children: [
                for (final entry in entries)
                  _ToastView(key: ObjectKey(entry), entry: entry, gap: gap),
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
  late final List<Interaction> _interactions = [
    FollowInteraction(_Hold(this), role: InteractionRole.observer),
    DragInteraction(
      axis: Axis.vertical,
      contendsWithControls: true,
      global: true,
      onStart: _grabbed,
      onUpdate: _dragged,
      onEnd: _released,
      onCancel: (_) => _settle(),
    ),
    CommandInteraction(onDismiss: (_) => widget.entry.dismiss()),
  ];
  VoidCallback? _cancelTimer;

  // Whether the toast's time is over and it stays for a screen reader, which
  // may be on its action.
  bool _overstays = false;
  bool _hovered = false;
  bool _pressed = false;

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
    if (duration == null || clock == null || _hovered || _pressed) return;
    final seconds = duration.inMicroseconds / Duration.microsecondsPerSecond;
    _cancelTimer = clock.schedule(clock.now + seconds, (_) {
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

  void _hold({bool? hovered, bool? pressed}) {
    _hovered = hovered ?? _hovered;
    _pressed = pressed ?? _pressed;
    if (_hovered || _pressed) {
      _cancelTimer?.call();
      _cancelTimer = null;
    } else if (_cancelTimer == null) {
      _arm();
    }
  }

  // A finger takes the toast where it stands, on its way back included.
  void _grabbed(DragInteractionDetails details) {
    _grab = ToastMotion.drag.invert(_drag.value);
    _dragged(details);
  }

  double _travelOf(DragInteractionDetails details) =>
      _grab + details.translation.dy;

  void _dragged(DragInteractionDetails details) =>
      _drag.target = ToastMotion.drag.apply(_travelOf(details));

  void _released(DragInteractionDetails details) {
    if (ToastMotion.dismisses(_travelOf(details), details.velocity.dy)) {
      widget.entry.dismiss();
      return;
    }
    _settle();
  }

  void _settle() => ToastMotion.settle(_drag);

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Padding(
        padding: EdgeInsets.only(bottom: widget.gap),
        child: MotionTransition(
          translateY: _drag,
          child: InputRegion(
            interactions: _interactions,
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

final class _Hold(final _ToastViewState _view) extends PointerFollower {
  @override
  void down(PointerDownInput input) => _view._hold(pressed: true);

  @override
  void move(PointerMoveInput input) {}

  @override
  void up(PointerUpInput input) => _view._hold(pressed: false);

  @override
  void cancel(PointerCancelInput input) => _view._hold(pressed: false);

  @override
  void hover(PointerHoverInput input) => _view._hold(hovered: input.inside);
}

class const _ToastScope({
  required final GlassToastEntry entry,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_ToastScope oldWidget) => entry != oldWidget.entry;
}

/// The geometry of a [GlassToast] and of the stack a [GlassToaster] shows
/// toasts in.
///
/// A toast reads the body's fields from its [GlassToastStyle] over the
/// theme's. The toaster reads [margin], [gap] and [maxWidth] from the
/// theme's style alone, at its own context.
///
/// Fidelity. Nothing is measured: the defaults are this package's, after the
/// glass capsules iOS shows its own notices in.
///
/// See also:
///
///  * [GlassToastStyle.metrics], which holds them.
@immutable
final class const GlassToastMetrics({
  /// The radius of the body's corners, 22 by default: half the least height
  /// of a toast, so a toast of one line is a capsule.
  final double cornerRadius = 22,

  /// The size of the icon at the default text size, 20 by default; it
  /// grows with the text size setting as the title does.
  final double iconSize = 20,

  /// The space between the icon and the text, 10 by default.
  final double iconGap = 10,

  /// The space between the text and the action, 8 by default.
  final double actionGap = 8,

  /// The space before the text of a toast without an icon, 20 by default.
  final double leadingInset = 20,

  /// The space before the icon, 14 by default.
  final double leadingInsetWithIcon = 14,

  /// The space above and below the text of a toast without an action, 12 by
  /// default.
  final double verticalInset = 12,

  /// The space above, after and below the content of a toast with an
  /// action, 4 by default.
  final double actionInset = 4,

  /// The space after the text of a toast without an action, 20 by default.
  final double trailingInset = 20,

  /// The space between the safe area's edges, or the bars there, and the stack,
  /// 8 by default.
  final double margin = 8,

  /// The space between two toasts of the stack, 8 by default.
  final double gap = 8,

  /// The widest a toast of the stack grows, 400 by default.
  final double maxWidth = 400,
}) with Diagnosticable {
  /// Describes a toast's geometry; a field left out takes its default.
  this;

  /// These metrics with the given fields replaced.
  GlassToastMetrics copyWith({
    double? cornerRadius,
    double? iconSize,
    double? iconGap,
    double? actionGap,
    double? leadingInset,
    double? leadingInsetWithIcon,
    double? verticalInset,
    double? actionInset,
    double? trailingInset,
    double? margin,
    double? gap,
    double? maxWidth,
  }) => GlassToastMetrics(
    cornerRadius: cornerRadius ?? this.cornerRadius,
    iconSize: iconSize ?? this.iconSize,
    iconGap: iconGap ?? this.iconGap,
    actionGap: actionGap ?? this.actionGap,
    leadingInset: leadingInset ?? this.leadingInset,
    leadingInsetWithIcon: leadingInsetWithIcon ?? this.leadingInsetWithIcon,
    verticalInset: verticalInset ?? this.verticalInset,
    actionInset: actionInset ?? this.actionInset,
    trailingInset: trailingInset ?? this.trailingInset,
    margin: margin ?? this.margin,
    gap: gap ?? this.gap,
    maxWidth: maxWidth ?? this.maxWidth,
  );

  /// The metrics between [a] and [b] at [t]; a null end jumps to the other
  /// at the middle.
  static GlassToastMetrics? lerp(
    GlassToastMetrics? a,
    GlassToastMetrics? b,
    double t,
  ) {
    if (identical(a, b)) return a;
    if (a == null || b == null) return t < 0.5 ? a : b;
    return GlassToastMetrics(
      cornerRadius: lerpDouble(a.cornerRadius, b.cornerRadius, t)!,
      iconSize: lerpDouble(a.iconSize, b.iconSize, t)!,
      iconGap: lerpDouble(a.iconGap, b.iconGap, t)!,
      actionGap: lerpDouble(a.actionGap, b.actionGap, t)!,
      leadingInset: lerpDouble(a.leadingInset, b.leadingInset, t)!,
      leadingInsetWithIcon: lerpDouble(
        a.leadingInsetWithIcon,
        b.leadingInsetWithIcon,
        t,
      )!,
      verticalInset: lerpDouble(a.verticalInset, b.verticalInset, t)!,
      actionInset: lerpDouble(a.actionInset, b.actionInset, t)!,
      trailingInset: lerpDouble(a.trailingInset, b.trailingInset, t)!,
      margin: lerpDouble(a.margin, b.margin, t)!,
      gap: lerpDouble(a.gap, b.gap, t)!,
      maxWidth: lerpDouble(a.maxWidth, b.maxWidth, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GlassToastMetrics &&
      other.cornerRadius == cornerRadius &&
      other.iconSize == iconSize &&
      other.iconGap == iconGap &&
      other.actionGap == actionGap &&
      other.leadingInset == leadingInset &&
      other.leadingInsetWithIcon == leadingInsetWithIcon &&
      other.verticalInset == verticalInset &&
      other.actionInset == actionInset &&
      other.trailingInset == trailingInset &&
      other.margin == margin &&
      other.gap == gap &&
      other.maxWidth == maxWidth;

  @override
  int get hashCode => Object.hash(
    cornerRadius,
    iconSize,
    iconGap,
    actionGap,
    leadingInset,
    leadingInsetWithIcon,
    verticalInset,
    actionInset,
    trailingInset,
    margin,
    gap,
    maxWidth,
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('cornerRadius', cornerRadius))
      ..add(DoubleProperty('iconSize', iconSize))
      ..add(DoubleProperty('iconGap', iconGap))
      ..add(DoubleProperty('actionGap', actionGap))
      ..add(DoubleProperty('leadingInset', leadingInset))
      ..add(DoubleProperty('leadingInsetWithIcon', leadingInsetWithIcon))
      ..add(DoubleProperty('verticalInset', verticalInset))
      ..add(DoubleProperty('actionInset', actionInset))
      ..add(DoubleProperty('trailingInset', trailingInset))
      ..add(DoubleProperty('margin', margin))
      ..add(DoubleProperty('gap', gap))
      ..add(DoubleProperty('maxWidth', maxWidth));
  }
}

/// The look of a [GlassToast]; a null field leaves it to the theme's style,
/// then the default.
///
/// The theme's style also places the toaster's stack: its [metrics] give
/// the stack's margin, the gap between toasts and the widest a toast grows
/// ([GlassToaster]), and its [motion] how they come and go.
///
/// See also:
///
///  * [GlassToast], the toast it styles.
///  * [GlassToastMetrics], its geometry.
@immutable
final class const GlassToastStyle({
  /// The tint of the toast's glass, or null for untinted glass, the
  /// default.
  ///
  /// Glass of a toast's height blurs little, as every small body on iOS does:
  /// text it comes over, such as the title of a bar, shows through behind its
  /// own. A tint of the page's color covers it.
  final Color? backgroundColor,

  /// The icon and the title; the label of [GlassTheme.colorsOf] by default.
  /// A color in [titleTextStyle] wins over it for the title.
  final Color? foregroundColor,

  /// The subtitle; the secondary label of [GlassTheme.colorsOf] by default.
  /// A color in [subtitleTextStyle] wins over it.
  final Color? subtitleColor,

  /// The title, over the theme's subheadline style, 15 points; semibold by
  /// default.
  ///
  /// It merges before the text size setting resolves the role, so a weight
  /// given here draws on the system font's weight axis.
  final TextStyle? titleTextStyle,

  /// The subtitle, over the theme's footnote style, 13 points regular.
  final TextStyle? subtitleTextStyle,

  /// The geometry of the toast's body and, in the theme's style, of the
  /// toaster's stack; null leaves it to the theme, then the defaults of
  /// [GlassToastMetrics].
  final GlassToastMetrics? metrics,

  /// How toasts come and go, and make room for each other, in place of dropping
  /// in from half their height above; null for that.
  ///
  /// Like the stack's margin it is the theme's to set, above the toaster: a
  /// toast's own style does not change it. A toast runs straight between its
  /// place and the pose its [GlassPresentationMotionStyle.transition] gives
  /// content that has not come in yet.
  final GlassPresentationMotionStyle? motion,
}) extends GlassStyle<GlassToastStyle> with _$GlassToastStyle {
  /// Creates a style.
  this;
}

/// The look of a toast: an [icon], a [title] with a [subtitle] under it,
/// and an [action] at its end, on a body of glass.
///
/// The body is a capsule while the toast holds one line and rounds its
/// corners by its metrics' radius ([GlassToastMetrics.cornerRadius]) as its
/// text wraps. An action that would leave the text less than half the room
/// stands under it. The title is subheadline semibold and the subtitle footnote
/// in the secondary label; the icon takes the label color, and an icon of its
/// own color, such as a red mark for a failure, keeps it. Give [action] a
/// [GlassToastAction], or a `GlassButton.plain` of its own look: a glass
/// button on glass reads as a second toast.
/// [style] changes the colors, the text and the geometry.
///
/// A toast with an [action] stays while a screen reader navigates: the
/// toast marks it with a [GlassToastAction].
///
/// See also:
///
///  * [GlassToaster], which stacks toasts.
///  * [showGlassToast], which shows one.
///  * [GlassToastStyle], its look.
class const GlassToast({
  /// What the toast says, usually a [Text].
  required final Widget title,

  /// What stands before the text, such as a symbol, or null for nothing.
  final Widget? icon,

  /// What the toast adds under its title, or null for nothing.
  final Widget? subtitle,

  /// The toast's action, such as an undo, usually a [GlassToastAction], or
  /// null for none.
  final Widget? action,

  /// The look, over the theme's and the toast's defaults.
  final GlassToastStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Creates the look of a toast.
  this;

  static GlassToastStyle _defaults(BuildContext context) {
    final GlassResolvedColorScheme(:label, :secondaryLabel) =
        GlassTheme.colorsOf(context);
    return GlassToastStyle(
      foregroundColor: label,
      subtitleColor: secondaryLabel,
      titleTextStyle: const TextStyle(fontWeight: FontWeight.w600),
      metrics: const GlassToastMetrics(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final look = GlassTheme.resolveStyle(context, style, _defaults(context));
    final metrics = look.metrics!;
    final icon = this.icon;
    final subtitle = this.subtitle;
    final action = this.action;
    final edge = action == null ? metrics.verticalInset : metrics.actionInset;
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GlassDefaultTextStyle(
          role: GlassTextRole.subheadline,
          style: TextStyle(
            color: look.foregroundColor,
          ).merge(look.titleTextStyle),
          child: title,
        ),
        if (subtitle != null)
          GlassDefaultTextStyle(
            role: GlassTextRole.footnote,
            style: TextStyle(
              color: look.subtitleColor,
            ).merge(look.subtitleTextStyle),
            child: subtitle,
          ),
      ],
    );
    return GlassSurface(
      shape: LiquidRoundedSuperellipse(radius: metrics.cornerRadius),
      glass: Glass.regular(tint: look.backgroundColor),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: 2 * metrics.cornerRadius),
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            icon == null ? metrics.leadingInset : metrics.leadingInsetWithIcon,
            edge,
            action == null ? metrics.trailingInset : metrics.actionInset,
            edge,
          ),
          child: IconTheme.merge(
            data: IconThemeData(
              color: GlassDynamicColor.maybeResolve(
                look.foregroundColor,
                context,
              ),
              size: GlassTextScale.of(
                context,
                role: GlassTextRole.subheadline,
              ).scaler.scale(metrics.iconSize),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[icon, SizedBox(width: metrics.iconGap)],
                Flexible(
                  // The action comes and goes beside the text.
                  child: KeptChild(
                    around: (text) => action == null
                        ? text
                        : _TextAndAction(
                            gap: metrics.actionGap,
                            textDirection: Directionality.of(context),
                            children: [
                              text,
                              GlassToastAction(child: action),
                            ],
                          ),
                    child: text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      DiagnosticsProperty<GlassToastStyle>('style', style, defaultValue: null),
    );
  }
}

/// A toast's text and its action: beside each other, [gap] apart and centred
/// on each other, while the text has its own width there or half the room;
/// else the action under the text, at its end, in the width there is.
class const _TextAndAction({
  required final double gap,
  required final TextDirection textDirection,
  required super.children,
}) extends MultiChildRenderObjectWidget {
  this : assert(children.length == 2, 'A text and an action.');

  @override
  _RenderTextAndAction createRenderObject(BuildContext context) =>
      _RenderTextAndAction(gap, textDirection);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTextAndAction renderObject,
  ) {
    renderObject
      ..gap = gap
      ..textDirection = textDirection;
  }
}

class _TextAndActionParentData() extends ContainerBoxParentData<RenderBox> {}

class _RenderTextAndAction(var double _gap, var TextDirection _textDirection)
    extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TextAndActionParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TextAndActionParentData> {
  double get gap => _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  RenderBox get _text => firstChild!;
  RenderBox get _action => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TextAndActionParentData) {
      child.parentData = _TextAndActionParentData();
    }
  }

  // By the sizes the two take, not by their intrinsic ones, which a
  // LayoutBuilder in the toast has not.
  (Size, {bool beside}) _layOut(
    BoxConstraints constraints,
    ChildLayouter layoutChild,
  ) {
    final room = constraints.loosen();
    final action = layoutChild(_action, room);
    final left = constraints.maxWidth - _gap - action.width;
    if (left < constraints.maxWidth / 2) {
      final text = layoutChild(_text, room);
      if (text.width > left) {
        return (
          Size(math.max(text.width, action.width), text.height + action.height),
          beside: false,
        );
      }
    }
    final text = layoutChild(_text, room.copyWith(maxWidth: left));
    return (
      Size(
        text.width + _gap + action.width,
        math.max(text.height, action.height),
      ),
      beside: true,
    );
  }

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _text.getMinIntrinsicWidth(height),
    _action.getMinIntrinsicWidth(height),
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _text.getMaxIntrinsicWidth(height) +
      _gap +
      _action.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _layOut(constraints, ChildLayoutHelper.dryLayoutChild).$1,
  );

  @override
  void performLayout() {
    final (own, :beside) = _layOut(constraints, ChildLayoutHelper.layoutChild);
    size = constraints.constrain(own);
    final text = _text.size;
    final action = _action.size;
    final rtl = _textDirection == TextDirection.rtl;
    void place(RenderBox child, double start, double top) =>
        (child.parentData! as _TextAndActionParentData).offset = Offset(
          rtl ? size.width - start - child.size.width : start,
          top,
        );
    place(_text, 0, beside ? (size.height - text.height) / 2 : 0);
    place(
      _action,
      size.width - action.width,
      beside ? (size.height - action.height) / 2 : text.height,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// The action of the toast it stands in, such as an undo.
///
/// Flutter: `SnackBarAction`. With an [onPressed] it is a plain button labeled
/// [child], which dismisses the toast and then calls [onPressed]:
///
/// ```dart
/// GlassToast(
///   title: const Text('Moved to Archive'),
///   action: GlassToastAction(
///     onPressed: unarchive,
///     child: const Text('Undo'),
///   ),
/// )
/// ```
///
/// A toast with an action stays while a screen reader navigates
/// (`MediaQuery.accessibleNavigationOf`), so the reader's user can reach
/// it, as a `SnackBar` with an action does. Without an [onPressed] it marks
/// [child] as one and nothing more, for a control of the app's own that
/// dismisses the toast itself. [GlassToast] marks its `action`; a toast body
/// of the app's own marks its action the same way. The toast holds while any of
/// its marks stands, and lets go when the last one leaves. Outside a toast it
/// marks nothing.
///
/// ```dart
/// class MyNotice extends StatelessWidget {
///   const MyNotice({super.key});
///
///   @override
///   Widget build(BuildContext context) => GlassSurface(
///     child: GlassToastAction(
///       child: GlassButton.plain(
///         onPressed: () => GlassToastEntry.of(context).dismiss(),
///         child: const Text('Close'),
///       ),
///     ),
///   );
/// }
/// ```
///
/// See also:
///
///  * [GlassToastEntry.hasAction], which tells whether a toast has one.
///  * [GlassToaster], which holds the toast.
class const GlassToastAction({
  /// The button's label, or the whole action without an [onPressed].
  ///
  /// The label takes the theme's tint, and the label color under Increase
  /// Contrast.
  required final Widget child,

  /// Called once the button was pressed and the toast is dismissed; null for
  /// a [child] that acts itself.
  final VoidCallback? onPressed,
  super.key,
}) extends StatefulWidget {
  /// Makes [child] the action of the toast it stands in.
  this;

  @override
  State<GlassToastAction> createState() => _GlassToastActionState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      ObjectFlagProperty<VoidCallback>.has('onPressed', onPressed),
    );
  }
}

class _GlassToastActionState() extends State<GlassToastAction> {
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

  void _press() {
    final entry = _entry;
    // A toast on its way out has been answered.
    if (entry != null && !entry.isShown) return;
    entry?.dismiss();
    tellApp(() => widget.onPressed?.call());
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onPressed == null) return widget.child;
    // NEAR, ours: a toast's glass lets through what lies under it, and a tint
    // over that keeps too little contrast for who asked for more. A look the
    // theme gives its buttons stays.
    final plain =
        !GlassTraitsInternal.appearanceAt(context).highContrast ||
        GlassTheme.styleOf<GlassButtonStyle>(context)?.foregroundColor != null;
    return GlassButton.plain(
      onPressed: _press,
      style: plain
          ? null
          : GlassButton.styleFrom(
              foregroundColor: GlassTheme.colorsOf(context).label,
            ),
      child: widget.child,
    );
  }
}
