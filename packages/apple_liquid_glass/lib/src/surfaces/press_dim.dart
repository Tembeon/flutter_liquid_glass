import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Dims what a control holds, [child], while the control is pressed: a row of
/// a sidebar, as the other lists of iOS fill a row under a finger, or the label
/// of a glass button.
///
/// It follows [pressed], a strength from 0 to 1, or else the pressed state of
/// [statesListenable], as `GlassHighlightPaint` does.
///
/// Measured on the iOS 27.3 simulator: the row of a sidebar under a finger
/// takes no gray and its content [rowOpacity], and both are as they were in the
/// frame the finger's hold opens a context menu.
@internal
class const PressDim({
  /// Whether a press dims the child.
  ///
  /// What [pressed] tells of comes back over time, so there it is asked as a
  /// press begins: a toggle an app turns on as it is let go has its label come
  /// back as it dimmed, and one it turns off keeps its own whole.
  required final bool dims,
  required super.child,

  /// The control's states as they change, where [pressed] is null.
  final ValueListenable<Set<WidgetState>>? statesListenable,

  /// How strongly the control shows its press, or null to follow its states.
  final ValueListenable<double>? pressed,

  /// The opacity of the child under a whole press.
  final double opacity = rowOpacity,
  super.key,
}) extends SingleChildRenderObjectWidget {
  /// Dims [child] under a press.
  this;

  /// The opacity of what a sidebar's row holds under a whole press.
  static const double rowOpacity = 0.4;

  @override
  RenderPressDim createRenderObject(BuildContext context) => RenderPressDim(
    dims: dims,
    statesListenable: statesListenable,
    pressed: pressed,
    copied: PressDimCopy._of(context),
    pressedOpacity: opacity,
  )..following = followsMotion(context);

  @override
  void updateRenderObject(BuildContext context, RenderPressDim renderObject) {
    renderObject
      ..dims = dims
      ..statesListenable = statesListenable
      ..pressed = pressed
      ..copied = PressDimCopy._of(context)
      ..pressedOpacity = opacity
      ..following = followsMotion(context)
      ..lookAgain();
  }
}

/// Has the [PressDim] in [child], a second build of a control, dim as the one
/// of the control itself does, where a finger still is.
@internal
class const PressDimCopy({
  /// How strongly the control shows its press ([PressDim.pressed]), or null
  /// where nothing of it dims.
  required final ValueListenable<double>? pressed,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Has what dims in [child] follow [pressed].
  this;

  static ValueListenable<double>? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PressDimCopy>()?.pressed;

  @override
  bool updateShouldNotify(PressDimCopy oldWidget) =>
      !identical(pressed, oldWidget.pressed);
}

/// A body that draws in a layer of its own while something it holds is dimmed.
///
/// What dims takes a layer as it starts, so the page around it is painted once
/// more. A body that took its own only as it starts to move, a frame later,
/// would have it painted again.
@internal
abstract interface class PressDimBody() implements RenderObject {
  /// Holds the layer of this body for one thing more that is dimmed in it.
  void holdForDim();

  /// Lets go of what [holdForDim] held.
  void letGoOfDim();
}

/// Draws its child at the opacity of a press, from a layer of its own only
/// while it is pressed; see [PressDim].
@internal
class RenderPressDim({
  /// Whether a press dims the child.
  required var bool dims,
  required var ValueListenable<Set<WidgetState>>? _statesListenable,
  required var ValueListenable<double>? _pressed,
  required var ValueListenable<double>? _copied,

  /// The opacity of the child under a whole press.
  required var double pressedOpacity,
}) extends RenderProxyBox with RenderMotionFollowMixin implements MotionVeil {
  /// Dims its child under a press.
  this {
    _hear();
  }

  double _opacity = 1;

  // The opacity of the child under a whole press of the one it shows, 1 where
  // that dims nothing, or null before the first.
  double? _floor;

  /// The control's states as they change.
  ValueListenable<Set<WidgetState>>? get statesListenable => _statesListenable;
  set statesListenable(ValueListenable<Set<WidgetState>>? value) {
    if (identical(value, _statesListenable)) return;
    _statesListenable = value;
    _hear();
  }

  /// How strongly the control shows its press, or null for its pressed state.
  ValueListenable<double>? get pressed => _pressed;
  set pressed(ValueListenable<double>? value) {
    if (identical(value, _pressed)) return;
    _pressed = value;
    _hear();
  }

  /// The press of the control this one is a second build of
  /// ([PressDimCopy.pressed]), which dims it too.
  ValueListenable<double>? get copied => _copied;
  set copied(ValueListenable<double>? value) {
    if (identical(value, _copied)) return;
    _copied = value;
    _hear();
  }

  void _hear() => motionFollow.hear([
    if (_pressed ?? _statesListenable case final heard?) (heard, lookAgain),
    if (_copied case final copied?) (copied, lookAgain),
  ]);

  double get _press => math.max(_copied?.value ?? 0, _own).clamp(0.0, 1.0);

  double get _own {
    if (_pressed case final pressed?) return pressed.value;
    final states = _statesListenable?.value;
    return states != null && states.contains(WidgetState.pressed) ? 1 : 0;
  }

  /// Draws the child at the opacity of the press as it is now.
  ///
  /// A press that changes in the build that updates this object is heard in the
  /// next frame.
  void lookAgain() {
    final press = _press;
    if (press == 0 || _pressed == null) _floor = null;
    final floor = _floor ??= dims ? pressedOpacity : 1;
    final opacity = 1 - press * (1 - floor);
    if (opacity == _opacity) return;
    final wasWhole = _opacity == 1;
    _opacity = opacity;
    if (wasWhole || opacity == 1) {
      _holdBody();
      markNeedsCompositingBitsUpdate();
      markNeedsPaint();
    } else {
      markNeedsCompositedLayerUpdate();
    }
  }

  // The body it is dimmed in, which holds its layer meanwhile.
  PressDimBody? _body;

  PressDimBody? get _bodyAround {
    for (var above = parent; above != null; above = above.parent) {
      if (above is PressDimBody) return above;
      if (above.isRepaintBoundary) return null;
    }
    return null;
  }

  void _holdBody() {
    final body = attached && _opacity < 1 ? _bodyAround : null;
    if (identical(body, _body)) return;
    _body?.letGoOfDim();
    _body = body?..holdForDim();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    lookAgain();
    _holdBody();
  }

  @override
  void detach() {
    super.detach();
    _holdBody();
  }

  @override
  bool get isRepaintBoundary => _opacity < 1;

  @override
  double fadeOf(RenderObject child) => _opacity;

  @override
  bool blursOrClips(RenderObject child) => false;

  @override
  OffsetLayer updateCompositedLayer({
    required covariant OpacityLayer? oldLayer,
  }) {
    final layer = oldLayer ?? OpacityLayer();
    layer.alpha = (_opacity * 255).round();
    return layer;
  }
}
