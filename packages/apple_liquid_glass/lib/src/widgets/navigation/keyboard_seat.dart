import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_motion.dart'
    show keyboardSpring;
import 'package:apple_liquid_glass/src/raw/keyboard_guide.dart';
import 'package:apple_liquid_glass/src/raw/text_place.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A box's tight constraints that carry how far from the box's edge the
/// content keeps clear of a bar at that edge, measured in the same layout,
/// as a `Scaffold`'s body learns its bars' heights: the content builds in
/// layout with its padding grown to it.
@internal
final class const BarRoomConstraints._(
  double width,
  double height, {

  /// How far the content keeps clear of the bar.
  required final double room,
}) extends BoxConstraints {
  this : super.tightFor(width: width, height: height);

  /// Constraints tight to [size] that carry [room].
  factory BarRoomConstraints.tight(Size size, {required double room}) =>
      BarRoomConstraints._(size.width, size.height, room: room);

  @override
  bool operator ==(Object other) =>
      super == other && other is BarRoomConstraints && other.room == room;

  @override
  int get hashCode => Object.hash(super.hashCode, room);
}

/// Seats [bar] at the bottom of its box on the keyboard: [gap] above the
/// keyboard in the box, where it rides ([GlassKeyboardGuide]), and [rest] above
/// the box's bottom where that stands higher, as it does with no keyboard.
///
/// With [content] the seat fills its box and lays the content out under
/// the bar, built in layout with how far above the box's bottom the bar's
/// top stands; without, it is as tall as the bar stands above its bottom.
/// The bar takes the box's width and lays out as tall as it is.
///
/// A [panel] takes the keyboard's place under the bar ([_PanelRide]).
@internal
class const KeyboardSeat({
  /// The space between the keyboard and the bar.
  required final double gap,

  /// How far the bar stands above the box's bottom at the least.
  required final double rest,

  /// The bar.
  required final Widget bar,

  /// Builds what lies under the bar, given how far above the box's bottom
  /// the bar's top stands; null for a seat as tall as the bar stands.
  final Widget Function(BuildContext context, double room)? content,

  /// What stands in the keyboard's place, or null for the keyboard.
  final Widget? panel,

  /// How tall [panel] is, or null for the keyboard's height.
  final double? panelHeight,

  /// Called when the keyboard comes back over [panel].
  final VoidCallback? onPanelDismissed,
  super.key,
}) extends StatefulWidget {
  /// Seats [bar] [gap] above the keyboard, at least [rest] above the bottom.
  this;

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

class _KeyboardSeatState() extends State<KeyboardSeat> {
  late final _keyboard = GlassKeyboardGuide(
    clock: MotionClockScope.of(context),
  );
  late final _ride = _PanelRide(
    _keyboard,
    clock: MotionClockScope.of(context),
    onRaised: _revealCaret,
  );

  // The panel, and on its way out the last one.
  Widget? _panel;
  bool _told = false;

  @override
  void initState() {
    super.initState();
    _panel = widget.panel;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final first = !_ride.hasRead;
    _keyboard.read(context);
    _ride.read(MediaQuery.sizeOf(context), at: _panelHeight);
    if (first && widget.panel != null) _open();
    if (!_ride.keyboardReturned) {
      _told = false;
    } else if (widget.panel != null && !_told) {
      _told = true;
      tellApp(() => widget.onPanelDismissed?.call());
    }
  }

  @override
  void didUpdateWidget(KeyboardSeat oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.panel != null) {
      _panel = widget.panel;
      if (oldWidget.panel == null) {
        _open();
      } else if (oldWidget.panelHeight != widget.panelHeight) {
        _ride.resize(_panelHeight);
      }
    } else if (oldWidget.panel != null) {
      _close();
    }
  }

  double get _panelHeight =>
      widget.panelHeight ?? _ride.keyboardHeightIn(MediaQuery.sizeOf(context));

  // The text keeps its focus, its caret and its connection to the input
  // method, as under a UIKit input view: only the keyboard goes.
  void _open() {
    _told = false;
    _ride.open(_panelHeight);
    if (_editing != null) {
      unawaited(
        SystemChannels.textInput.invokeMethod<void>('TextInput.hide'),
      );
    }
  }

  void _close() {
    final text = _editing;
    _ride.close(keyboardComes: text != null && !_ride.keyboardReturned);
    text?.requestKeyboard();
  }

  EditableTextState? get _editing {
    final text = editableTextOf(FocusManager.instance.primaryFocus);
    return text == null || text.widget.readOnly ? null : text;
  }

  // Flutter shows the caret as the view's insets grow, and a panel moves none.
  void _revealCaret() {
    // After the frame: the bar covers what it does once it is laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final text = _editing;
      if (text == null) return;
      if (rectOfText(text, null) case final caret?) {
        text.renderEditable.showOnScreen(
          rect: text.widget.scrollPadding.inflateRect(caret),
        );
      }
    });
  }

  @override
  void dispose() {
    _ride.dispose();
    _keyboard.dispose();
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
      panel: ListenableBuilder(
        listenable: _ride.shown,
        builder: (context, _) {
          if (!_ride.shown.value) return const SizedBox.shrink();
          final leaving = widget.panel == null;
          return ExcludeFocus(
            excluding: leaving,
            child: ExcludeSemantics(
              excluding: leaving,
              child: IgnorePointer(ignoring: leaving, child: _panel),
            ),
          );
        },
      ),
      content: content == null
          ? null
          : LayoutBuilder(
              builder: (context, constraints) =>
                  content(context, (constraints as BarRoomConstraints).room),
            ),
    );
  }
}

/// Where the bar stands with a panel in the keyboard's place: at the higher of
/// the keyboard and the panel, in each frame.
///
/// A panel that opens while the keyboard shows stands at its height at once,
/// under it, and the bar stays as the keyboard leaves. One that closes with
/// the keyboard to come stays up until the keyboard has covered it, so the
/// bar stays again. With no keyboard before or after, the panel comes and
/// goes on the keyboard's own spring.
final class _PanelRide(
  final GlassKeyboardGuide _keyboard, {
  required final MotionClock _clock,

  /// Called in each frame that a panel raises the bar by itself.
  required final VoidCallback _onRaised,
}) extends ChangeNotifier implements ValueListenable<double> {
  this {
    _keyboard.addListener(_moved);
    _panel.addListener(_moved);
  }

  /// A lower one is the row of shortcuts an iPad shows over a hardware
  /// keyboard.
  static const _leastKeyboard = 150.0;

  /// The height with no keyboard seen yet, that of an iPhone in portrait, and
  /// at most this part of a window; not measured.
  static const _firstHeight = 336.0;
  static const _mostOfWindow = 0.6;

  /// How long a closed panel waits for a keyboard that does not move, as none
  /// comes with a hardware keyboard; not measured.
  static const _patience = 0.5;

  late final _panel = MotionValue<double>(
    0,
    spring: keyboardSpring,
    converter: MotionConverter.length,
    clock: _clock,
  );

  /// Whether any of the panel shows.
  ValueListenable<bool> get shown => _shown;
  final _shown = ValueNotifier(false);

  bool _open = false;
  bool _waits = false;
  double _was = 0;
  double _lowest = 0;
  Size? _seenIn;
  double _seen = 0;

  bool get hasRead => _hasRead;
  bool _hasRead = false;

  /// Whether the keyboard has come up again since the panel opened.
  bool get keyboardReturned => _open && _returned;
  bool _returned = false;

  /// The height the keyboard last had in a window of [size].
  double keyboardHeightIn(Size size) => _seenIn == size
      ? _seen
      : math.min(_firstHeight, size.height * _mostOfWindow);

  /// Hears the keyboard, which the guide has just read, in a window of
  /// [size]; the panel is to be [at] high.
  void read(Size size, {required double at}) {
    _hasRead = true;
    final target = _keyboard.target;
    // The highest since it came up: one that follows its height frame by
    // frame tells no rest.
    if (target < _leastKeyboard) {
      _rises = true;
    } else if (_rises || size != _seenIn || target > _seen) {
      _rises = false;
      _seenIn = size;
      _seen = target;
    }
    if (_open) {
      _lowest = math.min(_lowest, target);
      if (target >= _leastKeyboard && target > _lowest + 1) _returned = true;
      if (_shown.value && _panel.target != at && size != _openIn) {
        _openIn = size;
        resize(at);
      }
    }
    if (_waits) _wait();
  }

  bool _rises = true;
  Size? _openIn;

  void open(double height) {
    _height = height;
    _open = true;
    _waits = false;
    _returned = false;
    _openIn = _seenIn;
    _lowest = _keyboard.target;
    final t = _clock.now;
    final stands = math.max(_keyboard.value, _panel.value);
    _shown.value = true;
    if (stands >= height) {
      _panel.snap(t, height);
    } else {
      if (_keyboard.value > _panel.value) _panel.snap(t, _keyboard.value);
      _panel.animate(t, height, animation: keyboardSpring);
    }
    _moved();
  }

  void resize(double height) {
    _height = height;
    _panel.animate(_clock.now, height, animation: keyboardSpring);
  }

  void close({required bool keyboardComes}) {
    _open = false;
    _waits = keyboardComes || _keyboard.target >= _leastKeyboard;
    if (_waits) {
      _wait();
    } else {
      _panel.animate(_clock.now, 0, animation: keyboardSpring);
    }
    _moved();
  }

  // Anew with each move of the keyboard: a frame's height says nothing of the
  // next.
  void _wait() => _panel.animate(
    _clock.now,
    0,
    animation: keyboardSpring,
    delay: _patience,
  );

  @override
  double get value => math.max(_keyboard.value, _panel.value);

  /// How tall the panel is.
  double get panelHeight => _height;
  double _height = 0;

  /// How far the panel stands above the bottom of the box.
  double get panel => _panel.value;

  void _moved() {
    final panel = _panel.value;
    if (!_open && _shown.value) {
      if (_waits && _keyboard.value >= panel) {
        // Covered: nobody sees it go.
        _waits = false;
        _panel.snap(_clock.now, 0);
        _shown.value = false;
      } else if (panel <= 0 && _panel.restsAt(_clock.now)) {
        _waits = false;
        _shown.value = false;
      }
    }
    final now = value;
    if (now == _was) return;
    if (now > _was && panel > _keyboard.value) _onRaised();
    _was = now;
    notifyListeners();
  }

  @override
  void dispose() {
    _keyboard.removeListener(_moved);
    _panel.removeListener(_moved);
    _shown.dispose();
    super.dispose();
  }
}

enum _SeatSlot() {
  content,
  panel,
  bar,
}

class const _Seat({
  required final _PanelRide ride,
  required final double gap,
  required final double rest,
  required final bool following,
  required final Widget bar,
  required final Widget panel,
  required final Widget? content,
}) extends SlottedMultiChildRenderObjectWidget<_SeatSlot, RenderBox> {
  @override
  Iterable<_SeatSlot> get slots => _SeatSlot.values;

  @override
  Widget? childForSlot(_SeatSlot slot) => switch (slot) {
    _SeatSlot.content => content,
    _SeatSlot.panel => panel,
    _SeatSlot.bar => bar,
  };

  @override
  _RenderSeat createRenderObject(BuildContext context) => _RenderSeat(
    ride: ride,
    gap: gap,
    rest: rest,
  )..following = following;

  @override
  void updateRenderObject(BuildContext context, _RenderSeat renderObject) =>
      renderObject
        ..ride = ride
        ..gap = gap
        ..rest = rest
        ..following = following;
}

class _RenderSeat({
  required var _PanelRide _ride,
  required var double _gap,
  required var double _rest,
}) extends RenderBox
    with
        SlottedContainerRenderObjectMixin<_SeatSlot, RenderBox>,
        RenderMotionFollowMixin {
  this {
    motionFollow.hear([(_ride, markNeedsLayout)]);
  }

  _PanelRide get ride => _ride;
  set ride(_PanelRide value) {
    if (identical(value, _ride)) return;
    _ride = value;
    motionFollow.hear([(value, markNeedsLayout)]);
    markNeedsLayout();
  }

  double get gap => _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  double get rest => _rest;
  set rest(double value) {
    if (value == _rest) return;
    _rest = value;
    markNeedsLayout();
  }

  RenderBox? get _bar => childForSlot(_SeatSlot.bar);
  RenderBox? get _panel => childForSlot(_SeatSlot.panel);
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
    if (_panel case final panel?) {
      // At its own height all along: it slides, and is laid out once.
      final height = math.min(_ride.panelHeight, constraints.maxHeight);
      panel.layout(BoxConstraints.tightFor(width: size.width, height: height));
      (panel.parentData! as BoxParentData).offset = Offset(
        0,
        size.height - _ride.panel,
      );
    }
    if (content != null) {
      content.layout(BarRoomConstraints.tight(size, room: bottom + height));
      (content.parentData! as BoxParentData).offset = Offset.zero;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in [_content, _panel, _bar]) {
      if (child == null) continue;
      context.paintChild(
        child,
        offset + (child.parentData! as BoxParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in [_bar, _panel, _content]) {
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
