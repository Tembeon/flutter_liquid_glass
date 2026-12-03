import 'dart:math' as math;

import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/src/foundation/keyboard.dart';
import 'package:apple_liquid_glass/src/motions/sheet_motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The height a bar that rides on the keyboard stands at over the bottom
/// of its box, in each frame.
///
/// While the keyboard moves as UIKit announces it
/// ([GlassKeyboardPhase.showing] and [GlassKeyboardPhase.hiding]) the ride
/// heads where the keyboard comes to rest in the box ([GlassKeyboard.of]),
/// on the keyboard's own spring as a sheet was measured on it
/// ([SheetMotionInternal.keyboardSpring]) from where it stands, as UIKit
/// lays out inside the keyboard's animation, aimed at its end frame, what
/// follows
/// the keyboard; at once for a move that takes no time.
/// Elsewhere it is the keyboard's height in each frame
/// ([GlassKeyboard.heightOf]): where nothing reports the keyboard, while a
/// finger drags it and until it rests after the drag
/// ([GlassKeyboardInternal.followedOf]), and while it rests, where the ride
/// settles on the spring first if it still moves.
///
/// A host [read]s the keyboard where its context reads it, whenever that
/// changes, and lays out from [value]: the ride tells its listeners in the
/// frame it changes, from a build that moved it as well as from the motion
/// clock's frames.
@internal
final class KeyboardRide extends ChangeNotifier
    implements ValueListenable<double> {
  /// Creates a ride at the bottom, stepped on `clock`.
  KeyboardRide({required this._clock});

  final MotionClock _clock;
  late final _motion = MotionValue<double>(
    0,
    spring: SheetMotionInternal.keyboardSpring,
    restDistance: () => MotionRest.length,
    clock: _clock,
  );
  bool _springing = false;
  bool _read = false;
  bool _held = false;
  double _still = 0;
  double _target = 0;

  @override
  double get value => _springing ? _motion.value : _still;

  /// Where the latest [read] sends the ride.
  double get target => _target;

  /// Whether the ride stands where it is, taking reads without following
  /// them; let go, it is at once where the latest [read] sends it.
  bool get held => _held;
  set held(bool value) {
    if (value == _held) return;
    _held = value;
    _stand(value ? this.value : _target);
  }

  /// Takes the keyboard where [context] reads it. With [jump] the ride is
  /// there at once, for a host whose own motion carries what rides on it,
  /// as a search field's focus transition carries the field.
  void read(BuildContext context, {bool jump = false}) {
    final live = GlassKeyboard.heightOf(context);
    final keyboard = GlassKeyboard.of(context);
    final follows = GlassKeyboardInternal.followedOf(context);
    final first = !_read;
    _read = true;
    final aims =
        !follows &&
        (keyboard.phase == GlassKeyboardPhase.showing ||
            keyboard.phase == GlassKeyboardPhase.hiding);
    _target = aims ? keyboard.restHeight : live;
    if (_held) return;
    if (first ||
        jump ||
        follows ||
        (aims ? keyboard.duration == Duration.zero : !_springing)) {
      _stand(_target);
    } else {
      _springTo(_target);
    }
  }

  void _stand(double value) {
    final was = this.value;
    if (_springing) {
      _springing = false;
      _motion.removeListener(_stepped);
    }
    _still = value;
    if (value != was) notifyListeners();
  }

  void _springTo(double target) {
    final t = _clock.now;
    if (!_springing) {
      if (_still == target) return;
      _motion.snap(t, _still);
      _springing = true;
      _motion.addListener(_stepped);
    } else if (_motion.target == target) {
      return;
    }
    _motion.retarget(t, target);
  }

  void _stepped() {
    if (_motion.restsAt(_clock.now)) {
      _springing = false;
      _motion.removeListener(_stepped);
      _still = _motion.target;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    if (_springing) _motion.removeListener(_stepped);
    super.dispose();
  }
}

/// A box's tight constraints that carry how far from the box's edge the
/// content keeps clear of a bar at that edge, measured in the same layout,
/// as a `Scaffold`'s body learns its bars' heights: the content builds in
/// layout with its padding grown to it.
@internal
final class BarRoomConstraints extends BoxConstraints {
  /// Constraints tight to [size] that carry [room].
  BarRoomConstraints.tight(Size size, {required this.room})
    : super(
        minWidth: size.width,
        maxWidth: size.width,
        minHeight: size.height,
        maxHeight: size.height,
      );

  /// How far the content keeps clear of the bar.
  final double room;

  @override
  bool operator ==(Object other) =>
      super == other && other is BarRoomConstraints && other.room == room;

  @override
  int get hashCode => Object.hash(super.hashCode, room);
}

/// Seats [bar] at the bottom of its box on the keyboard: [gap] above the
/// keyboard in the box, where it rides ([KeyboardRide]), and [rest] above
/// the box's bottom where that stands higher, as it does with no keyboard.
///
/// With [content] the seat fills its box and lays the content out under
/// the bar, built in layout with how far above the box's bottom the bar's
/// top stands; without, it is as tall as the bar stands above its bottom.
/// The bar takes the box's width and lays out as tall as it is.
@internal
class KeyboardSeat extends StatefulWidget {
  /// Seats [bar] [gap] above the keyboard, at least [rest] above the bottom.
  const KeyboardSeat({
    required this.gap,
    required this.rest,
    required this.bar,
    this.content,
    super.key,
  });

  /// The space between the keyboard and the bar.
  final double gap;

  /// How far the bar stands above the box's bottom at the least.
  final double rest;

  /// The bar.
  final Widget bar;

  /// Builds what lies under the bar, given how far above the box's bottom
  /// the bar's top stands; null for a seat as tall as the bar stands.
  final Widget Function(BuildContext context, double room)? content;

  /// How far above its box's bottom a bar seated [gap] above a keyboard
  /// [keyboard] high stands, at least [rest] above it.
  static double barBottom({
    required double keyboard,
    required double gap,
    required double rest,
  }) => math.max(keyboard + gap, rest);

  @override
  State<KeyboardSeat> createState() => _KeyboardSeatState();
}

class _KeyboardSeatState extends State<KeyboardSeat> {
  late final _ride = KeyboardRide(clock: MotionClockScope.of(context));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ride.read(context);
  }

  @override
  void dispose() {
    _ride.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = widget.content;
    return _Seat(
      ride: _ride,
      gap: widget.gap,
      rest: widget.rest,
      following: followsMotion(context),
      bar: widget.bar,
      content: content == null
          ? null
          : LayoutBuilder(
              builder: (context, constraints) =>
                  content(context, (constraints as BarRoomConstraints).room),
            ),
    );
  }
}

enum _SeatSlot { content, bar }

class _Seat extends SlottedMultiChildRenderObjectWidget<_SeatSlot, RenderBox> {
  const _Seat({
    required this.ride,
    required this.gap,
    required this.rest,
    required this.following,
    required this.bar,
    required this.content,
  });

  final ValueListenable<double> ride;
  final double gap;
  final double rest;
  final bool following;
  final Widget bar;
  final Widget? content;

  @override
  Iterable<_SeatSlot> get slots => _SeatSlot.values;

  @override
  Widget? childForSlot(_SeatSlot slot) => switch (slot) {
    _SeatSlot.content => content,
    _SeatSlot.bar => bar,
  };

  @override
  _RenderSeat createRenderObject(BuildContext context) => _RenderSeat(
    ride: ride,
    gap: gap,
    rest: rest,
    following: following,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderSeat renderObject) =>
      renderObject
        ..ride = ride
        ..gap = gap
        ..rest = rest
        ..following = following;
}

class _RenderSeat extends RenderBox
    with
        SlottedContainerRenderObjectMixin<_SeatSlot, RenderBox>,
        RenderMotionFollowMixin {
  _RenderSeat({
    required this._ride,
    required this._gap,
    required this._rest,
    required bool following,
  }) {
    this.following = following;
    motionFollow.hear([(_ride, markNeedsLayout)]);
  }

  ValueListenable<double> _ride;
  ValueListenable<double> get ride => _ride;
  set ride(ValueListenable<double> value) {
    if (identical(value, _ride)) return;
    _ride = value;
    motionFollow.hear([(value, markNeedsLayout)]);
    markNeedsLayout();
  }

  double _gap;
  double get gap => _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  double _rest;
  double get rest => _rest;
  set rest(double value) {
    if (value == _rest) return;
    _rest = value;
    markNeedsLayout();
  }

  RenderBox? get _bar => childForSlot(_SeatSlot.bar);
  RenderBox? get _content => childForSlot(_SeatSlot.content);

  double get _barBottom =>
      KeyboardSeat.barBottom(keyboard: _ride.value, gap: _gap, rest: _rest);

  static BoxConstraints _barConstraints(BoxConstraints constraints) =>
      BoxConstraints(
        minWidth: constraints.maxWidth,
        maxWidth: constraints.maxWidth,
        maxHeight: constraints.maxHeight,
      );

  @override
  double computeMinIntrinsicWidth(double height) =>
      _bar?.getMinIntrinsicWidth(height) ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _bar?.getMaxIntrinsicWidth(height) ?? 0;

  @override
  double computeMinIntrinsicHeight(double width) =>
      _barBottom + (_bar?.getMinIntrinsicHeight(width) ?? 0);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _barBottom + (_bar?.getMaxIntrinsicHeight(width) ?? 0);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    if (_content != null) return constraints.biggest;
    final bar = _bar?.getDryLayout(_barConstraints(constraints)).height ?? 0;
    return constraints.constrain(
      Size(constraints.maxWidth, _barBottom + bar),
    );
  }

  @override
  void performLayout() {
    final constraints = this.constraints;
    final bar = _bar;
    var height = 0.0;
    if (bar != null) {
      bar.layout(_barConstraints(constraints), parentUsesSize: true);
      height = bar.size.height;
    }
    final bottom = _barBottom;
    final content = _content;
    size = content != null
        ? constraints.biggest
        : constraints.constrain(Size(constraints.maxWidth, bottom + height));
    if (bar != null) {
      (bar.parentData! as BoxParentData).offset = Offset(
        0,
        size.height - bottom - height,
      );
    }
    if (content != null) {
      content.layout(BarRoomConstraints.tight(size, room: bottom + height));
      (content.parentData! as BoxParentData).offset = Offset.zero;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in [_content, _bar]) {
      if (child == null) continue;
      context.paintChild(
        child,
        offset + (child.parentData! as BoxParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in [_bar, _content]) {
      if (child == null) continue;
      final hit = result.addWithPaintOffset(
        offset: (child.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, transformed) =>
            child.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }
}
