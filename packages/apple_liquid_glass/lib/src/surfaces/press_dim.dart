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
    pressedOpacity: opacity,
  )..following = followsMotion(context);

  @override
  void updateRenderObject(BuildContext context, RenderPressDim renderObject) {
    renderObject
      ..dims = dims
      ..statesListenable = statesListenable
      ..pressed = pressed
      ..pressedOpacity = opacity
      ..following = followsMotion(context)
      ..lookAgain();
  }
}

/// Draws its child at the opacity of a press, from a layer of its own only
/// while it is pressed; see [PressDim].
@internal
class RenderPressDim({
  /// Whether a press dims the child.
  required var bool dims,
  required var ValueListenable<Set<WidgetState>>? _statesListenable,
  required var ValueListenable<double>? _pressed,

  /// The opacity of the child under a whole press.
  required var double pressedOpacity,
}) extends RenderProxyBox with RenderMotionFollowMixin implements MotionVeil {
  /// Dims its child under a press.
  this {
    _hear();
  }

  double _opacity = 1;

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

  void _hear() => motionFollow.hear([
    if (_pressed ?? _statesListenable case final heard?) (heard, lookAgain),
  ]);

  double get _press {
    if (!dims) return 0;
    if (_pressed case final pressed?) return pressed.value.clamp(0.0, 1.0);
    final states = _statesListenable?.value;
    return states != null && states.contains(WidgetState.pressed) ? 1 : 0;
  }

  /// Draws the child at the opacity of the press as it is now.
  ///
  /// A press that changes in the build that updates this object is heard in the
  /// next frame.
  void lookAgain() {
    final opacity = 1 - _press * (1 - pressedOpacity);
    if (opacity == _opacity) return;
    final wasWhole = _opacity == 1;
    _opacity = opacity;
    if (wasWhole || opacity == 1) {
      markNeedsCompositingBitsUpdate();
      markNeedsPaint();
    } else {
      markNeedsCompositedLayerUpdate();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    lookAgain();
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
