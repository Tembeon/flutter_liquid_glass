import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/clock_seconds.dart';
import 'package:apple_liquid_glass/src/foundation/row_actions.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/raw/mouse_drags.dart';
import 'package:apple_liquid_glass/src/raw/scoped_repaint_boundary.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion_laws.dart' show GlassPickerCylinder;

/// Builds what a [RawGlassWheel] draws over its selected row, such as the
/// focus ring and the hover wash, from the wheel's states.
typedef GlassWheelSelectionBuilder = Widget Function(
  BuildContext context,
  GlassWheelSelectionDetails details,
);

/// What a [GlassWheelSelectionBuilder] builds the selected row's overlay
/// from.
///
/// See also:
///
///  * [RawGlassWheel], which describes its selected row with these.
///  * [GlassWheelSelectionBuilder], which builds from them.
@immutable
final class const GlassWheelSelectionDetails({
  /// The wheel's states as they change, such as focused, hovered and dragged.
  ///
  /// A look hands it to what draws the focus ring and the hover wash, which
  /// follow it without a rebuild.
  required final ValueListenable<Set<WidgetState>> statesListenable,
}) {
  /// Describes the overlay of a wheel in [statesListenable].
  this;
}

/// One of iOS 27's picker wheels with no look of its own: a column of
/// rows on a cylinder that a finger turns and that comes to rest on a row.
///
/// UIKit: one component of `UIPickerView`, as `UIDatePicker` with `.wheels`
/// shows it. SwiftUI: `Picker` with `.wheel`. Flutter:
/// `ListWheelScrollView`.
///
/// A finger turns the wheel with a fling that snaps to a row, and a tap on
/// a row of a wheel that stands still turns the wheel to it, unless the
/// finger rested there for longer than a tap takes. The user's
/// turn runs from a finger's touch, a mouse wheel's scroll, a key or a
/// screen reader's command until no finger is down, the glide or the snap
/// has stopped and the last key's step has run: each row the turn comes
/// to plays a selection haptic and calls [onRowChanged], and once it ends
/// on another row, or a full lap of a looping wheel away, [onChanged] hears
/// that row, once, as UIKit's picker calls
/// `pickerView(_:didSelectRow:inComponent:)` once a gesture settles. A
/// wheel whose [value] does not follow returns to it once the turn ends.
/// A new [value] from the app, and a move the app makes through
/// [scrollController], turn the wheel (in a short step with
/// [animated]) without calling anything or playing a haptic.
///
/// It is a value control: one Tab stop whose arrows step a row, Page Up and
/// Page Down a quarter of the rows, Home and End go to the first and last
/// row, and whose accessibility increase and decrease step a row; a key
/// turns the wheel in a 0.3 s step. Screen readers read [semanticLabel]
/// and [rowLabel] of the value, with the rows on either side as the
/// increased and decreased values. A wheel that does not loop ends at its first
/// and last rows: a finger pulls it past them on a rubber band, a fling carries
/// it past them, and a spring brings it back.
///
/// The rows turn on [cylinder], UIKit's law for a wheel of its height and
/// rows, whatever height the wheel is laid out at. A looping wheel has no
/// end either way.
///
/// Fidelity. Measured: the cylinder and the 0.3 s of a scroll the code asks for
/// (picker passport, "Wheel geometry"). Measured on the iOS 27.2 simulator: one
/// selection a swipe (picker passport, "Row height, custom views, disabled"),
/// and on its date wheels the normal deceleration of a fling, the turn to a
/// tapped row in 0.30 s and one selection for it once the wheel rests (date
/// picker API passport, "UIDatePicker wheels with real touches"). Measured on
/// the iOS 27.3 simulator: the spring past the first and last rows, and that a
/// wheel disabled under a finger turns on with it and tells of its row. NEAR,
/// ours: the curve of a key's step and of a tap's turn, not measured. Not
/// measured: how long a finger may rest and still tap, `kLongPressTimeout`
/// here.
///
/// A wheel of its own rows: the cylinder, the turn and the rest come from
/// the core.
///
/// ```dart
/// RawGlassWheel(
///   itemCount: 12,
///   looping: true,
///   value: row,
///   onChanged: (value) => setState(() => row = value),
///   cylinder: const GlassPickerCylinder(height: 216, row: 34),
///   rowBuilder: (context, row) => Center(child: Text('${row + 1}')),
/// )
/// ```
///
/// See also:
///
///  * `GlassPicker`, the iOS picker built on it.
///  * `GlassTimePicker` and `GlassCountDownPicker`, date wheels built on it.
///  * [GlassPickerCylinder], the cylinder its rows turn on.
///  * [ListWheelScrollView], Flutter's wheel.
class const RawGlassWheel({
  /// How many rows the wheel has.
  required final int itemCount,

  /// The selected row, from 0 to [itemCount] less one.
  required final int value,

  /// Called with the row the wheel rests on once the user's turn ends on
  /// another row than it began on, or a full lap away; null disables the
  /// wheel.
  ///
  /// A [value] the app gives while the user turns the wheel is what the row
  /// is compared with from then on, and a wheel the user catches on its way
  /// to one ([animated]) reports the row it then rests on. A wheel
  /// removed in a turn reports the row it had come to where [onRowChanged]
  /// told of it, and nothing otherwise. One disabled in a turn takes no new
  /// touch, but follows the finger that turns it, and reports the row it rests
  /// on to the callback it had, as `UIPickerView` does.
  required final ValueChanged<int>? onChanged,

  /// Builds each row, from 0 to [itemCount] less one; it runs when the wheel's
  /// rows are built, never on a frame of its turn.
  required final IndexedWidgetBuilder rowBuilder,

  /// The cylinder the rows turn on, and how far apart they are; a 216 point
  /// picker's by default.
  ///
  /// Measured (picker passport, "Wheel geometry").
  final GlassPickerCylinder cylinder = const GlassPickerCylinder(
    height: 216,
    row: 32,
  ),

  /// Whether the rows repeat past the last one, as an hour wheel's do.
  final bool looping = false,

  /// Called with each row the user's turn comes to, and how many times a
  /// looping wheel passed from its last row to its first (positive) or back
  /// (negative) on its way there, as the row arrives.
  ///
  /// For what follows the wheel as it turns, such as the 12-hour wheel's
  /// day period or a unit's plural; [onChanged] is the value at rest.
  final void Function(int row, int laps)? onRowChanged,

  /// How much larger the selected row draws than the others.
  final double magnification = 1,

  /// The opacity of the rows outside the selected one.
  final double overAndUnderCenterOpacity = 1,

  /// What the rows show, or null to build them each time the wheel builds:
  /// while it stays equal, along with [itemCount], [looping] and the cylinder,
  /// a new [value] or a rebuild of the wheel builds no row.
  final Object? rowsKey,

  /// Whether a new [value] turns the wheel in a short step instead of
  /// jumping to it.
  final bool animated = false,

  /// How fast a fling of the wheel slows down.
  final ScrollDecelerationRate decelerationRate = ScrollDecelerationRate.normal,

  /// Builds what the wheel draws over its selected row, or null for
  /// nothing.
  final GlassWheelSelectionBuilder? selectionBuilder,

  /// What accessibility reads for the wheel.
  final String? semanticLabel,

  /// What accessibility reads for a row, or null for no value.
  final String Function(int row)? rowLabel,

  /// Where the wheel publishes its states, or null for its own.
  ///
  /// The wheel writes focused, hovered, disabled, and dragged while a
  /// finger drags it; a state the app writes there, such as selected or
  /// error, stays.
  final WidgetStatesController? statesController,

  /// The wheel's focus node, or null for its own.
  final FocusNode? focusNode,

  /// Whether the wheel takes focus when it first appears.
  final bool autofocus = false,

  /// The wheel's scroll position, or null for its own; a wheel never
  /// disposes one it is given.
  ///
  /// The wheel moves it to [value] as it first lays out; one swapped in
  /// later takes the wheel's position as it stands. A move the app
  /// makes through it is the app's: it calls nothing and plays no haptic,
  /// and the wheel returns to [value] when it next rebuilds.
  ///
  /// Flutter: `CupertinoPicker.scrollController`.
  final FixedExtentScrollController? scrollController,
  super.key,
}) extends StatefulWidget {
  /// Creates a wheel of [itemCount] rows showing [value].
  this
    : assert(
        itemCount > 0,
        'RawGlassWheel.itemCount is above 0, not $itemCount: show something '
        'else while there is nothing to choose.',
      ),
      assert(
        value >= 0 && value < itemCount,
        "A wheel's value is one of its rows, from 0 to one less than their "
        'count; a GlassPickerColumn with fewer titles takes a new value with '
        'them.',
      );

  @override
  State<RawGlassWheel> createState() => _RawGlassWheelState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IntProperty('itemCount', itemCount))
      ..add(IntProperty('value', value))
      ..add(DiagnosticsProperty<GlassPickerCylinder>('cylinder', cylinder))
      ..add(ObjectFlagProperty<ValueChanged<int>>.has('onChanged', onChanged))
      ..add(DiagnosticsProperty<bool>('looping', looping, defaultValue: false))
      ..add(
        ObjectFlagProperty<void Function(int row, int laps)>.has(
          'onRowChanged',
          onRowChanged,
        ),
      )
      ..add(DoubleProperty('magnification', magnification, defaultValue: 1))
      ..add(
        DoubleProperty(
          'overAndUnderCenterOpacity',
          overAndUnderCenterOpacity,
          defaultValue: 1,
        ),
      )
      ..add(DiagnosticsProperty<Object>('rowsKey', rowsKey, defaultValue: null))
      ..add(
        FlagProperty(
          'animated',
          value: animated,
          ifTrue: 'animated',
        ),
      )
      ..add(
        EnumProperty<ScrollDecelerationRate>(
          'decelerationRate',
          decelerationRate,
          defaultValue: ScrollDecelerationRate.normal,
        ),
      )
      ..add(
        ObjectFlagProperty<GlassWheelSelectionBuilder>.has(
          'selectionBuilder',
          selectionBuilder,
        ),
      )
      ..add(StringProperty('semanticLabel', semanticLabel, defaultValue: null))
      ..add(
        ObjectFlagProperty<String Function(int row)>.has('rowLabel', rowLabel),
      )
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
      )
      ..add(FlagProperty('autofocus', value: autofocus, ifTrue: 'autofocus'))
      ..add(
        DiagnosticsProperty<FixedExtentScrollController>(
          'scrollController',
          scrollController,
          defaultValue: null,
        ),
      );
  }
}

/// The user's turn of a [RawGlassWheel] ended, on the row it began on too.
///
/// A picker of several wheels hears it and compares what they all show with
/// its app's value: each wheel's own [RawGlassWheel.value] is only the row
/// the picker has seen it come to.
@internal
class const WheelTurnEnd() extends Notification;

/// The wheels whose turn is over while a build of the app's is on its way.
///
/// A turn is told by the number of its row. An app that has just changed the
/// rows would hear a number of the old ones, so a turn ends after the build
/// that gives the wheel the new. What the app does with one end may change the
/// rows of another wheel, as a month does those of its days: each frame tells
/// of one.
abstract final class _TurnEnds() {
  static final _waiting = <_RawGlassWheelState>[];

  static void add(_RawGlassWheelState wheel) {
    _waiting.add(wheel);
    if (_waiting.length == 1) _await();
  }

  static void _await() {
    final binding = SchedulerBinding.instance;
    // After the frame: a report, which waits for the rows this frame builds;
    // the wheel stands still on its row by then.
    binding.addPostFrameCallback(_tell);
    binding.ensureVisualUpdate();
  }

  static void _tell(Duration _) {
    while (_waiting.isNotEmpty) {
      if (_waiting.removeAt(0)._end()) break;
    }
    if (_waiting.isNotEmpty) _await();
  }
}

class _RawGlassWheelState()
    extends State<RawGlassWheel>
    with
        ControlStates<RawGlassWheel>,
        ControlledValue<RawGlassWheel>,
        RowActionsClaim<RawGlassWheel> {
  // A scroll the code asks for takes 0.3 s in UIKit (picker passport,
  // "Wheel geometry"). NEAR, ours: the curve, not measured.
  static const Duration _step = Duration(milliseconds: 300);
  static const Curve _stepCurve = Curves.ease;

  FixedExtentScrollController? _own;
  late final ValueNotifier<AdjustRange> _range = ValueNotifier(_rangeNow());
  late final List<Interaction> _interactions = [
    _WheelInput(
      onCommand: _command,
      onDown: _down,
      onTap: _tap,
      onUp: _up,
      onDisabled: _outlasting.add,
      drags: _drags,
    ),
    _WheelNotches(
      row: () => widget.cylinder.row,
      turns: _turnsBy,
      onTurn: _stepBy,
    ),
  ];
  late final List<Interaction> _lifts = [_WheelLifts(_lifted)];
  // The app's last callback: a turn the app disabled the wheel in ends too.
  ValueChanged<int>? _onChanged;
  // The item the wheel last came to; a looping wheel's items run past its
  // rows both ways.
  late int _item = _controller.initialItem;
  // The item of the app's value as the user's turn began, or of one it gave
  // since; null while no turn runs.
  int? _turnFrom;
  // Whether the turn has come to a row.
  bool _turned = false;
  final ValueNotifier<bool> _turning = ValueNotifier(false);
  int _pointers = 0;
  // The fingers on the wheel as it was disabled, which its input region hears
  // no more of: they turn it until they lift.
  final Set<int> _outlasting = {};
  // The item in the band as a finger touched the resting wheel, which a tap
  // counts its row from; null for a touch that stopped the wheel or joined
  // another one.
  int? _tapFrom;
  int _stepRun = 0;
  // The item the last step of a key or a tap heads to, while it runs: a key
  // held down steps on from there, not from the row the step has reached.
  int? _stepTarget;
  bool _endAsked = false;
  // The item a new value from the app animates the wheel to.
  int? _heading;
  // Whether a controller the app passed still waits to be moved to the
  // value, as the wheel lays out for the first time.
  late bool _givenUnaligned = widget.scrollController != null;
  Widget? _cylinder;
  Object? _cylinderKey;

  int get _count => widget.itemCount;

  FixedExtentScrollController get _controller =>
      widget.scrollController ??
      (_own ??= FixedExtentScrollController(initialItem: widget.value));

  // The lap of [item], counted down past zero.
  int _lapOf(int item) => (item - item % _count) ~/ _count;

  AdjustRange _rangeNow() => AdjustRange(
    canIncrease: widget.looping || widget.value + 1 < _count,
    canDecrease: widget.looping || widget.value > 0,
  );

  @override
  WidgetStatesController? get statesController => widget.statesController;

  @override
  MotionClock get valueClock => MotionClockScope.of(context);

  @override
  ValueListenable<bool> get userDriving => _turning;

  @override
  void initState() {
    super.initState();
    _onChanged = widget.onChanged;
  }

  @override
  void didUpdateWidget(RawGlassWheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _onChanged = widget.onChanged ?? _onChanged;
    _range.value = _rangeNow();
    final value = widget.value;
    if (widget.itemCount != oldWidget.itemCount ||
        widget.looping != oldWidget.looping) {
      _heading = null;
      _item = value;
      if (_turnFrom != null) _turnFrom = _item;
      if (_controller.hasClients) _jumpTo(_item);
    } else if (_turnFrom != null &&
        value != oldWidget.value &&
        value != _item % _count) {
      _turnFrom = _nearest(_item, value);
    }
  }

  @override
  void dispose() {
    // An app that heard the rows of the turn hears where it ends.
    if (widget.onRowChanged != null) _endTurn(tellApp);
    _own?.dispose();
    _range.dispose();
    _turning.dispose();
    super.dispose();
  }

  @override
  void syncFromWidget() {
    if (_controller.hasClients) return _goToValue();
    // A controller passed in this build gets the scroll view as it ends.
    valueClock.schedulePublish(() {
      if (mounted && !_turning.value && _controller.hasClients) _goToValue();
    });
  }

  void _goToValue() {
    final item = _controller.selectedItem;
    final to = _nearest(item, widget.value);
    if (to != (_heading ?? item)) _goTo(to);
  }

  void _goTo(int to) {
    if (widget.animated) {
      _heading = to;
      unawaited(
        _controller
            .animateToItem(to, duration: _step, curve: _stepCurve)
            .whenComplete(() {
              if (_heading == to) _heading = null;
            }),
      );
    } else {
      _heading = null;
      _jumpTo(to);
    }
  }

  // What listens to a controller of the app's may be a widget that cannot
  // build in the build that gives the value.
  void _jumpTo(int item) => widget.scrollController == null
      ? _controller.jumpToItem(item)
      : tellApp(() {
          if (mounted && _controller.hasClients) _controller.jumpToItem(item);
        });

  // The item showing [row] closest to [item], in the lap of [item] or the
  // one beside it.
  int _nearest(int item, int row) {
    if (!widget.looping) return row;
    final base = item - item % _count + row;
    var best = base;
    for (final c in [base - _count, base + _count]) {
      if ((c - item).abs() < (best - item).abs()) best = c;
    }
    return best;
  }

  void _beginTurn() {
    if (widget.onChanged == null) return;
    final heading = _heading;
    _heading = null;
    if (_turnFrom != null) return;
    _turnFrom = heading ?? _item;
    _turned = false;
    _turning.value = true;
    // Caught on its way to the app's value, the wheel has turned from it to
    // the row it was caught on.
    if (heading != null && heading != _item) _came(from: heading);
  }

  // Ends the turn once no finger is down, the wheel has stopped and the
  // last step has run, checked after the event that may end it: a
  // lift that leaves a snap, or a mouse wheel's notch that restarts one,
  // keeps the turn.
  void _askEnd() {
    if (_turnFrom == null || _endAsked) return;
    _endAsked = true;
    scheduleMicrotask(() {
      final binding = SchedulerBinding.instance;
      if (binding.schedulerPhase == SchedulerPhase.idle &&
          !binding.hasScheduledFrame) {
        _end();
      } else {
        _TurnEnds.add(this);
      }
    });
  }

  // Whether the app heard of an end.
  bool _end() {
    _endAsked = false;
    if (!mounted || _pointers > 0 || _stepTarget != null) return false;
    final controller = _controller;
    if (controller.hasClients &&
        controller.position.isScrollingNotifier.value) {
      return false;
    }
    return _endTurn(notifyChanged);
  }

  // The turn is over, or goes with the wheel, on the row it has come to.
  bool _endTurn(void Function(VoidCallback call) tell) {
    final from = _turnFrom;
    if (from == null) return false;
    _turnFrom = null;
    _turning.value = false;
    if (!_turned) return false;
    runOutsideBuild(() => const WheelTurnEnd().dispatch(context));
    final controller = _controller;
    final item = controller.hasClients ? controller.selectedItem : _item;
    final row = item % _count;
    // An app's value that is the row under the finger looks like the app's
    // answer to [RawGlassWheel.onRowChanged], and leaves [from] as it was.
    if (item != from || row != widget.value) {
      tell(() => _onChanged?.call(row));
    }
    return true;
  }

  void _selected(int item) {
    final from = _item;
    _item = item;
    if (_turnFrom == null) return;
    // A row's detent is no event of the region's interactions: the wheel's
    // own scrolling turns it, so it plays as the row arrives.
    MotionHaptic.selection.play(context);
    _came(from: from);
  }

  // The user's turn brought the wheel [from] an item to [_item].
  void _came({required int from}) {
    _turned = true;
    final onRowChanged = widget.onRowChanged;
    if (onRowChanged == null) return;
    final row = _item % _count;
    final laps = _lapOf(_item) - _lapOf(from);
    runOutsideBuild(() => onRowChanged(row, laps));
  }

  bool _drags(PointerDeviceKind kind) =>
      draggedByMouse(context).dragDevices.contains(kind);

  void _down() {
    _tapFrom = _pointers == 0 && _rests ? _item : null;
    _pointers++;
    _beginTurn();
  }

  // Whether the wheel stands on a row. A touch has already stopped a wheel
  // that moved when this hears it, so its turn or its place says so.
  bool get _rests {
    if (_turnFrom != null || _heading != null || !_controller.hasClients) {
      return false;
    }
    final position = _controller.position;
    final off = position.pixels - _item * widget.cylinder.row;
    return off.abs() <= position.physics.toleranceFor(position).distance;
  }

  // A finger tapped [y] below the middle of the wheel.
  void _tap(double y) {
    final from = _tapFrom;
    final rows = _rowsTo(y);
    if (from == null || rows == null || rows == 0) return;
    final to = from + rows;
    if (widget.looping || (to >= 0 && to < _count)) _stepTo(to);
  }

  // How many rows below the band the row drawn [y] below the middle of the
  // wheel stands, or null past the rows on the front of the cylinder.
  int? _rowsTo(double y) {
    final cylinder = widget.cylinder;
    final front = cylinder.rowsPerTurn ~/ 4;
    for (var rows = 0; rows <= front; rows++) {
      if (y.abs() <= cylinder.offsetOf((rows + 0.5) * cylinder.row)) {
        return y < 0 ? -rows : rows;
      }
    }
    return null;
  }

  void _up() {
    if (_pointers > 0) _pointers--;
    // A wheel hidden under the finger stays on its row: the scroll view would
    // turn on under a finger no one sees it follow.
    if (_pointers == 0 &&
        _controller.hasClients &&
        !TickerMode.getValuesNotifier(context).value.enabled) {
      _controller.jumpToItem(_controller.selectedItem);
    }
    _askEnd();
  }

  void _lifted(int pointer) {
    if (_outlasting.remove(pointer)) _up();
  }

  bool _scrolled(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    switch (notification) {
      case ScrollUpdateNotification(:final FixedExtentMetrics metrics)
          when metrics.itemIndex != _item:
        _selected(metrics.itemIndex);
      case UserScrollNotification(:final direction)
          when direction != ScrollDirection.idle:
        _beginTurn();
      case ScrollEndNotification():
        _askEnd();
      default:
    }
    return false;
  }

  // A controller the app passes stands on its own initial item when the
  // wheel's scroll view attaches it, which is built in the wheel's layout:
  // its offset is corrected to the value before the view lays out on it.
  void _alignGiven() {
    if (!_givenUnaligned) return;
    final controller = widget.scrollController;
    if (controller == null || !controller.hasClients) return;
    _givenUnaligned = false;
    final position = controller.position;
    final row = widget.cylinder.row;
    final from = (position.pixels / row).round();
    final to = _nearest(from, widget.value);
    _item = to;
    if (to != from) position.correctBy((to - from) * row);
  }

  // The item the wheel stands on, or the one its last step heads to.
  int get _stepFrom => _stepTarget ?? _controller.selectedItem;

  // Whether a step by [rows] leads anywhere. A wheel under way keeps what it
  // is given at its end too, which would scroll the page around it.
  bool _turnsBy(int rows) {
    if (!_controller.hasClients) return false;
    final to = _stepFrom + rows;
    return widget.looping || to >= 0 && to < _count || _turnFrom != null;
  }

  void _stepBy(int rows) {
    if (_pointers == 0) _stepOn(_stepFrom + rows);
  }

  void _command(ValueCommand command) {
    if (!_controller.hasClients) return;
    final item = _stepFrom;
    final first = widget.looping ? item - item % _count : 0;
    final large = math.max(2, _count ~/ 4);
    _stepOn(switch (command) {
      ValueCommand.increase => item + 1,
      ValueCommand.decrease => item - 1,
      ValueCommand.increaseLarge => item + large,
      ValueCommand.decreaseLarge => item - large,
      ValueCommand.toMinimum => first,
      ValueCommand.toMaximum => first + _count - 1,
    });
  }

  // A step of the user's to [item], or to the row at the end before it.
  void _stepOn(int item) {
    final to = widget.looping ? item : item.clamp(0, _count - 1);
    if (to == _stepFrom) return;
    _beginTurn();
    _stepTo(to);
  }

  void _stepTo(int to) {
    final run = ++_stepRun;
    _stepTarget = to;
    unawaited(
      _controller
          .animateToItem(to, duration: _step, curve: _stepCurve)
          .whenComplete(() {
            if (run != _stepRun) return;
            _stepTarget = null;
            _askEnd();
          }),
    );
  }

  Widget _cylinderOf(double extent) {
    final rowsKey = widget.rowsKey;
    final cylinder = widget.cylinder;
    final controller = _controller;
    final key = (
      rowsKey,
      controller,
      _count,
      widget.looping,
      cylinder,
      extent,
      widget.magnification,
      widget.overAndUnderCenterOpacity,
      widget.decelerationRate,
    );
    final kept = _cylinder;
    if (rowsKey != null && kept != null && key == _cylinderKey) return kept;
    _cylinderKey = key;
    final rowBuilder = widget.rowBuilder;
    return _cylinder = _BeforeLayout(
      onLayout: _alignGiven,
      child: Builder(
        builder: (context) => ListWheelScrollView.useDelegate(
          controller: controller,
          itemExtent: cylinder.row,
          diameterRatio: cylinder.diameterRatioIn(extent),
          perspective: GlassPickerCylinder.perspective,
          squeeze: cylinder.squeezeIn(extent),
          useMagnifier: widget.magnification != 1,
          magnification: widget.magnification,
          overAndUnderCenterOpacity: widget.overAndUnderCenterOpacity,
          scrollBehavior: draggedByMouse(context),
          physics: _WheelPhysics(
            cylinder.row,
            widget.decelerationRate,
            parent: _WheelEnds(decelerationRate: widget.decelerationRate),
          ),
          childDelegate: ListWheelChildBuilderDelegate(
            childCount: widget.looping ? null : _count,
            builder: (context, i) => _row(rowBuilder, context, i % _count),
          ),
        ),
      ),
    );
  }

  // The rows build in the wheel's layout, which an app's builder that throws
  // would leave without them: the row shows the error instead, as a row of a
  // [SliverChildBuilderDelegate] does.
  static Widget _row(
    IndexedWidgetBuilder builder,
    BuildContext context,
    int row,
  ) => askAppOr(() => builder(context, row), orElse: ErrorWidget.builder);

  @override
  Widget buildControl(BuildContext context) {
    final value = widget.value;
    final enabled = widget.onChanged != null;
    final rowLabel = widget.rowLabel;
    final range = _range.value;
    final selection = widget.selectionBuilder;
    return InputRegion(
      interactions: _interactions,
      statesController: widgetStates,
      enabled: enabled,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      adjustRange: _range,
      semantics: SemanticsProperties(
        label: widget.semanticLabel,
        value: rowLabel?.call(value),
        increasedValue: range.canIncrease
            ? rowLabel?.call((value + 1) % _count)
            : null,
        decreasedValue: range.canDecrease
            ? rowLabel?.call((value - 1) % _count)
            : null,
        onLongPress: onRowLongPress,
        customSemanticsActions: rowActions,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Keeps a new touch from the scroll view, and leaves it the one that
          // turns it.
          AbsorbPointer(
            absorbing: !enabled,
            child: NotificationListener<ScrollNotification>(
              onNotification: _scrolled,
              child: ExcludeSemantics(
                child: InputRegion(
                  interactions: _lifts,
                  child: ScopedRepaintBoundary(
                    builder: (context, constraints) => _cylinderOf(
                      constraints.hasBoundedHeight && constraints.maxHeight > 0
                          ? constraints.maxHeight
                          : widget.cylinder.height,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (selection != null)
            Center(
              child: SizedBox(
                height: widget.cylinder.row,
                child: IgnorePointer(
                  child: selection(
                    context,
                    GlassWheelSelectionDetails(
                      statesListenable: widgetStates,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A wheel's value commands, for the keyboard and accessibility, and the
/// touches on it, heard beside the wheel's own scrolling, which takes them:
/// the first touch, of a kind that [drags] the wheel, drags it once it moves
/// past the slop of a drag, and is a tap where it never left [_tapReach] and
/// lifted within [_tapTime].
final class _WheelInput({
  required final ValueChanged<ValueCommand> onCommand,
  required final VoidCallback onDown,

  /// Called with how far below the middle of the wheel a finger tapped.
  required final ValueChanged<double> onTap,
  required final VoidCallback onUp,

  /// Called in place of [onUp] with a touch the wheel was disabled under.
  required final ValueChanged<int> onDisabled,
  required final bool Function(PointerDeviceKind kind) drags,
}) extends Interaction {
  this : super(role: InteractionRole.observer);

  // From here a finger on a wheel of iOS drags it (measured on the iOS 27.2
  // simulator: a wheel under a finger stays 10.33 points behind it).
  static const double _tapReach = 10;

  // A finger that rests longer than a tap, as one that reads the wheel or holds
  // it, picks no row as it lifts. Flutter's bound of a tap; not measured.
  static final double _tapTime = kLongPressTimeout.inClockSeconds;

  int? _pointer;
  Offset _from = Offset.zero;
  double _slop = 0;
  bool _drags = false;
  bool _dragged = false;
  // How far below the wheel's middle the first touch lies while it may be a
  // tap.
  double? _tapY;
  double _downAt = 0;

  @override
  bool get dragged => _dragged;

  @override
  Set<InputKind> get takes => const {InputKind.pointer, InputKind.adjustment};

  @override
  bool accepts(PointerDownInput down) => true;

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case AdjustInput(:final command):
        onCommand(command);
      case PointerDownInput(:final pointer, :final position, :final kind):
        if (_pointer == null) {
          _pointer = pointer;
          _from = position;
          _downAt = input.time;
          _slop = computeHitSlop(kind, null);
          _drags = drags(kind);
          _tapY = input.buttons == kPrimaryButton
              ? position.dy - input.regionSize.height / 2
              : null;
        } else {
          _tapY = null;
        }
        onDown();
      case PointerMoveInput(:final pointer, :final position)
          when pointer == _pointer:
        final travel = position - _from;
        if (travel.distance > _tapReach) _tapY = null;
        if (_drags && travel.dy.abs() > _slop) _dragged = true;
      case PointerUpInput(:final pointer) || PointerCancelInput(:final pointer):
        if (pointer == _pointer) {
          final tapY = _tapY;
          if (input is PointerUpInput &&
              tapY != null &&
              input.time - _downAt <= _tapTime) {
            onTap(tapY);
          }
          _pointer = null;
          _dragged = false;
          _tapY = null;
        }
        if (input case PointerCancelInput(
          reason: PointerCancelReason.disabled,
        )) {
          onDisabled(pointer);
        } else {
          onUp();
        }
      default:
        break;
    }
    return InteractionUpdate.none;
  }
}

/// The wheel of a mouse over the rows, and two fingers on a trackpad where the
/// platform reports them as one: what scrolls a page by points turns these by
/// rows.
///
/// A notch turns one row, however far the platform has it scroll: 4 points for
/// a slow one on macOS and several hundred for a fast one, 53 on Linux, 100 on
/// Windows. A wheel that sends a notch in parts turns a row where they add up
/// to one, and two fingers turn the rows they travel.
///
/// NEAR, ours: not measured.
final class _WheelNotches({
  /// How tall a row is.
  required final ValueGetter<double> row,

  /// Whether the wheel takes a turn of so many rows, down the column where
  /// positive.
  required final bool Function(int rows) turns,
  required final ValueChanged<int> onTurn,
}) extends Interaction {
  // How far a notch scrolls where its length doesn't tell how fast it came.
  static double? get _notch => switch (defaultTargetPlatform) {
    TargetPlatform.linux => 53,
    TargetPlatform.windows => 100,
    _ => null,
  };

  // What the steps that come closely one after another add up to elsewhere: a
  // line of a page on macOS, which a notch is or passes unless it is slow.
  static const double _line = 40;

  double _scrolledAt = double.negativeInfinity;
  int _way = 0;
  // The travel that has turned no row yet.
  double _travel = 0;

  @override
  Set<InputKind> get takes => const {InputKind.pointer, InputKind.wheel};

  @override
  bool accepts(PointerDownInput down) => false;

  @override
  bool goesBeforeScrolls(Axis axis) => axis == Axis.vertical;

  bool _goesOn(PointerScrollInput scroll) =>
      scroll.time - _scrolledAt <= PointerScrollInput.oneScroll &&
      _wayOf(scroll) == _way;

  static int _wayOf(PointerScrollInput scroll) =>
      scroll.scrollDelta.dy.sign.toInt();

  @override
  bool acceptsScroll(PointerScrollInput scroll) {
    final Offset(:dx, :dy) = scroll.scrollDelta;
    return dy.abs() > dx.abs() && (_goesOn(scroll) || turns(_wayOf(scroll)));
  }

  @override
  InteractionUpdate handle(InteractionInput input) {
    if (input is! PointerScrollInput) return InteractionUpdate.none;
    final step = input.scrollDelta.dy.abs();
    final fingers = input.kind == PointerDeviceKind.trackpad;
    final notch = _notch;
    final unit = fingers ? row() : notch ?? _line;
    final starts = !_goesOn(input);
    // Rows turn halfway to the next one.
    if (starts && (fingers || _wayOf(input) != _way)) _travel = unit / 2;
    // A third of a notch is a whole one too, where Windows is set to scroll a
    // line with it, not three: a wheel that sends parts cuts it finer.
    final whole = !fingers && (notch == null ? starts : step >= notch * 0.3);
    _travel = whole ? unit : _travel + step;
    _scrolledAt = input.time;
    _way = _wayOf(input);
    final rows = _travel ~/ unit;
    _travel %= unit;
    if (rows > 0) onTurn(_way * (fingers ? rows : 1));
    return InteractionUpdate.none;
  }
}

/// The fingers of a wheel that lift, heard where it is disabled too.
final class _WheelLifts(final ValueChanged<int> onLift) extends Interaction {
  this : super(role: InteractionRole.observer);

  @override
  Set<InputKind> get takes => const {InputKind.pointer};

  @override
  bool accepts(PointerDownInput down) => true;

  @override
  InteractionUpdate handle(InteractionInput input) {
    if (input
        case PointerUpInput(:final pointer) ||
            PointerCancelInput(:final pointer)) {
      onLift(pointer);
    }
    return InteractionUpdate.none;
  }
}

/// Runs [onLayout] as it lays out, before [child] does: a scroll view in
/// [child] built in the same layout reads an offset corrected there.
class const _BeforeLayout({
  required final VoidCallback onLayout,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderBeforeLayout createRenderObject(BuildContext context) =>
      _RenderBeforeLayout(onLayout);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderBeforeLayout renderObject,
  ) {
    renderObject.onLayout = onLayout;
  }
}

class _RenderBeforeLayout(var VoidCallback onLayout) extends RenderProxyBox {
  @override
  void performLayout() {
    onLayout();
    super.performLayout();
  }
}

// Rests on a row to the point: Flutter's physics take a wheel within a pixel of
// one for one that rests there, and leave it where it is.
class const _WheelPhysics(
  final double row,
  final ScrollDecelerationRate rate, {
  super.parent,
}) extends FixedExtentScrollPhysics {
  @override
  _WheelPhysics applyTo(ScrollPhysics? ancestor) =>
      _WheelPhysics(row, rate, parent: buildParent(ancestor));

  // Between two rows it is no more than a scroll view: its own spring is that
  // of its ends.
  @override
  SpringDescription get spring =>
      BouncingScrollPhysics(decelerationRate: rate).spring;

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final glide = super.createBallisticSimulation(position, velocity);
    if (glide != null) return _EndsOnRow(glide, row);
    final pixels = position.pixels;
    final rest = _nearest(pixels, row);
    if ((rest - pixels).abs() < precisionErrorTolerance) return null;
    return ScrollSpringSimulation(spring, pixels, rest, 0);
  }
}

double _nearest(double pixels, double row) =>
    (pixels / row).roundToDouble() * row;

class const _WheelEnds({super.decelerationRate, super.parent})
    extends BouncingScrollPhysics {
  @override
  _WheelEnds applyTo(ScrollPhysics? ancestor) => _WheelEnds(
    decelerationRate: decelerationRate,
    parent: buildParent(ancestor),
  );

  @override
  SpringDescription get spring => GlassPickerCylinder.endSpring;

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) => switch (super.createBallisticSimulation(position, velocity)) {
    final glide? => _ToTheEnd(glide),
    null => null,
  };
}

// [FixedExtentScrollPhysics] asks where a wheel is after an infinite time. A
// spring that is critically damped answers with no number.
class _ToTheEnd(final Simulation glide) extends Simulation {
  this : super(tolerance: glide.tolerance);

  static const double _hour = 3600;

  @override
  double x(double time) => glide.x(math.min(time, _hour));

  @override
  double dx(double time) => glide.dx(math.min(time, _hour));

  @override
  bool isDone(double time) => glide.isDone(time);
}

class _EndsOnRow(final Simulation glide, final double row) extends Simulation {
  this : super(tolerance: glide.tolerance);

  @override
  double x(double time) {
    final at = glide.x(time);
    return glide.isDone(time) ? _nearest(at, row) : at;
  }

  @override
  double dx(double time) => glide.isDone(time) ? 0 : glide.dx(time);

  @override
  bool isDone(double time) => glide.isDone(time);
}
