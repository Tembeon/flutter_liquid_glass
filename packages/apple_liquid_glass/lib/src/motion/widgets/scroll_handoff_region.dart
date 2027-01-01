import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/widgets/input_region.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scroll_handoff.dart';
import 'package:apple_liquid_glass/src/motion/widgets/transformed.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Hands the drags of the scroll views in [child] to the container around them,
/// whatever controller each has: one of its own, that of a route in a nested
/// navigator, or a coordinator's, as in a `NestedScrollView`.
///
/// A finger drags a scroll view as it always does, by the scroll view's own
/// gesture. At each of its moves the region asks [handoff] whether the
/// container takes it in place of the content, and hands the finger back to the
/// content once the container lets go of it.
///
/// ```dart
/// late final _pull = DragInteraction(
///   axis: Axis.vertical,
///   onStart: (drag) => card.grab(drag.time),
///   onUpdate: (drag) => card.pull(drag.time, drag.translation.dy),
///   onEnd: (drag) => card.release(drag.time, drag.velocity.dy),
/// );
/// late final _handoff = ScrollHandoff.drag(_pull);
///
/// Widget build(BuildContext context) => ScrollHandoffRegion(
///   handoff: _handoff,
///   child: InputRegion(
///     interactions: [_pull],
///     child: Column(
///       children: [
///         const Header(),
///         Expanded(child: ListView(children: rows)),
///       ],
///     ),
///   ),
/// );
/// ```
///
/// The nearest region along a scroll view's axis has its drags. Those of a
/// wheel, as a `ListWheelScrollView`, stay with the wheel, and a scroll bar's
/// thumb scrolls the content wherever it stands. A scroll view that has a
/// [ScrollHandoffController] asks that one instead. To keep the drags of a
/// scroll view with its content, as under a refresh indicator, put a region
/// around it with [ScrollHandoff.none].
///
/// As an `InputRegion` does, it takes the touches that land in its box. It
/// hears a scroll view by its [ScrollNotification]s: one that something
/// between them keeps from bubbling up keeps its drags.
///
/// UIKit: what a sheet does with the scroll views inside it.
///
/// See also:
///
///  * [ScrollHandoff], which decides what the container takes.
///  * [ScrollHandoffController], for one scroll view alone.
class const ScrollHandoffRegion({
  /// What the drags of the scroll views ask.
  ///
  /// One given in its place under a finger is asked once the container has let
  /// go of the drag it holds.
  required final ScrollHandoff handoff,

  /// The container's content, scroll views and all.
  required final Widget child,

  /// The axis of the scroll views whose drags it hands on.
  final Axis axis = Axis.vertical,
  super.key,
}) extends StatefulWidget {
  /// Creates a region that asks [handoff] at every move of a scroll view in
  /// [child].
  this;

  @override
  State<ScrollHandoffRegion> createState() => _ScrollHandoffRegionState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<ScrollHandoff>('handoff', handoff))
      ..add(EnumProperty<Axis>('axis', axis, defaultValue: Axis.vertical));
  }
}

class _ScrollHandoffRegionState() extends State<ScrollHandoffRegion> {
  late final _drags = _ScrollDrags(this);
  late final List<Interaction> _interactions = [_drags];

  @override
  Widget build(BuildContext context) => InputRegion(
    interactions: _interactions,
    child: ScrollHandoffScope(
      region: this,
      axis: widget.axis,
      child: NotificationListener<ScrollNotification>(
        onNotification: _drags.scrolled,
        child: widget.child,
      ),
    ),
  );
}

/// The finger that drags a scroll view of the region.
///
/// It hears each move before the scroll view's recognizer does. Until the
/// container first takes one the drag is the scroll view's own; from then on
/// the finger is this one's, which moves either the container, the content held
/// where it stands, or the content by a drag of its own.
final class _ScrollDrags(
  final _ScrollHandoffRegionState _region,
) extends Interaction {
  this : super(role: InteractionRole.observer);

  // The pointer heard last, and where it is on the screen: the one whose event
  // a scroll view that begins to drag answers.
  ({int pointer, Offset at})? _latest;

  // The finger that drags [_scrolls], which are several where they scroll as
  // one, as a NestedScrollView's two do.
  int? _finger;
  Offset _at = Offset.zero;
  final List<ScrollableState> _scrolls = [];
  Matrix4? _toScroll;
  bool _begins = false;

  // What holds the content where it stands, or drags it for the finger: none
  // while the drag is the scroll view's own.
  ScrollHoldController? _hold;
  Drag? _drag;

  // What the container that follows the finger hears of it.
  ScrollHandoff? _holder;

  // Whether a change of the scroll view's activity is this one's.
  bool _changes = false;

  ScrollPosition get _position => _scrolls.first.position;

  @override
  Set<InputKind> get takes => const {
    InputKind.pointer,
    InputKind.trackpadPan,
  };

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput(:final pointer, :final globalPosition):
        _latest = (pointer: pointer, at: globalPosition);
      case PointerMoveInput(:final pointer, :final globalPosition):
        if (pointer == _finger) _moved(globalPosition);
        _latest = (pointer: pointer, at: globalPosition);
      case PointerUpInput(:final pointer):
        if (pointer == _finger) {
          _lifted(input.heldStill ? Offset.zero : input.globalVelocity);
        }
        if (pointer == _latest?.pointer) _latest = null;
      case PointerCancelInput(:final pointer):
        if (pointer == _finger) _lifted(Offset.zero);
        if (pointer == _latest?.pointer) _latest = null;
      default:
        break;
    }
    return InteractionUpdate.none;
  }

  /// Hears the scroll views of the region.
  bool scrolled(ScrollNotification notification) {
    if (_changes) return false;
    switch (notification) {
      case ScrollStartNotification(:final dragDetails?)
          when isDragOfContent(dragDetails):
        _dragged(notification);
      case ScrollEndNotification():
        // Its own drag is over, by a lift or as the app scrolled it.
        _scrolls.removeWhere(
          (scroll) => !scroll.mounted || scroll == _scrollOf(notification),
        );
        if (_scrolls.isEmpty) _finger = null;
      default:
        break;
    }
    return false;
  }

  static ScrollableState? _scrollOf(ScrollNotification notification) =>
      notification.context?.findAncestorStateOfType<ScrollableState>();

  void _dragged(ScrollStartNotification notification) {
    final latest = _latest;
    if (latest == null || notification.metrics.axis != _region.widget.axis) {
      return;
    }
    if (_finger case final finger? when finger != latest.pointer) return;
    final scroll = _scrollOf(notification);
    // A wheel keeps its drags to itself, as a picker in a sheet does on
    // iOS 27.3 (measured on the simulator).
    if (scroll == null ||
        scroll.position is HandoffScrollPosition ||
        scroll.position is FixedExtentMetrics ||
        ScrollHandoffScope.around(scroll) != _region) {
      return;
    }
    if (_finger == null) {
      final box = notification.context?.findRenderObject();
      if (box is! RenderBox) return;
      _toScroll = screenToPlane(box);
      _finger = latest.pointer;
      _at = latest.at;
      _begins = true;
      _scrolls.clear();
    }
    _scrolls.add(scroll);
  }

  void _moved(Offset at) {
    _scrolls.removeWhere((scroll) => !scroll.mounted);
    if (_scrolls.isEmpty) return _forget();
    final delta = _along(_inScroll(at) - _inScroll(_at));
    _at = at;
    if (delta == 0) return;
    final begins = _begins;
    _begins = false;
    final toStart = _towardStart(delta, _position);
    if (_holder case final holder?) {
      final kept = holder.keeps(toStart);
      if (kept != 0) _follow(holder, kept);
      if (kept == toStart || _scrolls.isEmpty) return;
      if (_holder != null) {
        _holder = null;
        tellApp(() => holder.release(0));
      }
      _scrollContent(at, _towardStart(toStart - kept, _position));
    } else {
      final handoff = _region.widget.handoff;
      // Several that scroll as one come to their starts one after another.
      var taken = toStart;
      for (final scroll in _scrolls) {
        if (taken == 0) break;
        taken = handoff.takes(scroll.position, taken, begins: begins);
      }
      if (taken == 0 && _hold == null && _drag == null) return;
      if (taken != toStart) {
        _scrollContent(at, _towardStart(toStart - taken, _position));
      }
      if (taken == 0 || _scrolls.isEmpty) return;
      _keepContent();
      _follow(handoff, taken);
    }
  }

  void _follow(ScrollHandoff handoff, double toStart) {
    _holder = handoff;
    if (!handoff.dragBy(toStart)) _holder = null;
  }

  void _scrollContent(Offset at, double delta) {
    if (_drag == null) _dragContent(at);
    _drag?.update(
      // With no time stamp the drag, which goes on, has no slop to break.
      DragUpdateDetails(
        globalPosition: at,
        delta: _offsetAlong(delta),
        primaryDelta: delta,
      ),
    );
  }

  void _lifted(Offset velocity) {
    final (hold, drag, holder) = (_hold, _drag, _holder);
    final position = _scrolls.firstOrNull?.position;
    _forget();
    if (position == null || hold == null && drag == null) return;
    final along = _along(_inScroll(_at + velocity) - _inScroll(_at));
    // As the scroll view's own recognizer tells a fling.
    final physics = position.physics;
    final speed = along.abs() < physics.minFlingVelocity
        ? 0.0
        : clampDouble(
            along,
            -physics.maxFlingVelocity,
            physics.maxFlingVelocity,
          );
    if (holder != null) {
      tellApp(() => holder.release(-_towardStart(speed, position)));
    }
    _change(() {
      hold?.cancel();
      drag?.end(
        DragEndDetails(
          velocity: Velocity(pixelsPerSecond: _offsetAlong(speed)),
          primaryVelocity: speed,
        ),
      );
    });
  }

  void _forget() {
    _finger = null;
    _scrolls.clear();
    _hold = null;
    _drag = null;
    _holder = null;
  }

  // The app scrolled the scroll view that this one held or dragged, or took it
  // away.
  void _lost() {
    if (_changes) return;
    final holder = _holder;
    _forget();
    if (holder != null) tellApp(holder.cancel);
  }

  void _keepContent() {
    if (_hold != null) return;
    _change(() => _hold = _position.hold(_lost));
    _drag = null;
  }

  void _dragContent(Offset at) {
    _change(
      () => _drag = _position.drag(
        DragStartDetails(globalPosition: at),
        _lost,
      ),
    );
    _hold = null;
  }

  void _change(VoidCallback change) {
    _changes = true;
    try {
      change();
    } finally {
      _changes = false;
    }
  }

  Offset _inScroll(Offset at) => switch (_toScroll) {
    final toScroll? => MatrixUtils.transformPoint(toScroll, at),
    null => at,
  };

  double _along(Offset offset) => switch (_region.widget.axis) {
    Axis.horizontal => offset.dx,
    Axis.vertical => offset.dy,
  };

  Offset _offsetAlong(double by) => switch (_region.widget.axis) {
    Axis.horizontal => Offset(by, 0),
    Axis.vertical => Offset(0, by),
  };

  // [by] along the axis, positive where it goes toward the content's start.
  static double _towardStart(double by, ScrollPosition position) =>
      axisDirectionIsReversed(position.axisDirection) ? -by : by;
}
