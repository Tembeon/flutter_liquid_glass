import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Draws its child at [pressedOpacity] while [statesListenable] holds
/// [WidgetState.pressed], and whole otherwise: what a sidebar's row shows under
/// a finger, which takes no fill there.
///
/// Measured on the iOS 27.3 simulator on a row held until its menu takes the
/// finger: what it holds shows at about 0.4, and is whole again in one frame.
@internal
class const PressDim({
  /// The row's states as they change.
  required final ValueListenable<Set<WidgetState>> statesListenable,

  /// Whether a press dims the child.
  required final bool enabled,
  super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  /// Dims the child under a press.
  this;

  /// How strongly the child shows while it is pressed.
  static const double pressedOpacity = 0.4;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPressDim(statesListenable, enabled: enabled);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderPressDim)
      ..states = statesListenable
      ..enabled = enabled;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty('statesListenable', statesListenable))
      ..add(FlagProperty('enabled', value: enabled, ifFalse: 'whole'));
  }
}

class _RenderPressDim(
  var ValueListenable<Set<WidgetState>> _states, {
  required var bool _enabled,
}) extends RenderProxyBox {
  final _opacity = LayerHandle<OpacityLayer>();
  late bool _dims = _pressed;

  ValueListenable<Set<WidgetState>> get states => _states;
  set states(ValueListenable<Set<WidgetState>> value) {
    if (identical(value, _states)) return;
    if (attached) {
      _states.removeListener(_follow);
      value.addListener(_follow);
    }
    _states = value;
    _follow();
  }

  bool get enabled => _enabled;
  set enabled(bool value) {
    if (value == _enabled) return;
    _enabled = value;
    _follow();
  }

  bool get _pressed => _enabled && _states.value.contains(WidgetState.pressed);

  void _follow() {
    if (_pressed == _dims) return;
    _dims = !_dims;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _states.addListener(_follow);
    _follow();
  }

  @override
  void detach() {
    _states.removeListener(_follow);
    super.detach();
  }

  @override
  void dispose() {
    _opacity.layer = null;
    super.dispose();
  }

  @override
  bool get alwaysNeedsCompositing => _dims;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_dims) {
      _opacity.layer = null;
      super.paint(context, offset);
      return;
    }
    _opacity.layer = context.pushOpacity(
      offset,
      (PressDim.pressedOpacity * 255).round(),
      super.paint,
      oldLayer: _opacity.layer,
    );
  }
}
