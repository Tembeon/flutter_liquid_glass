import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The focus of what lies around a view and answers a key for it, such as a
/// context menu's: a Tab stop of its own unless what it holds has one, from
/// which the key reaches it all the same.
///
/// [HeldStops] or [HeldStopsHost] tells assistive technology of the change.
@internal
class HeldStopNode({super.debugLabel}) extends FocusNode {
  /// Whether it may be a stop at all: not in a list with keys of its own, nor
  /// where a key would do nothing.
  bool stops = true;

  @override
  bool get skipTraversal => !stops || holdsStop(this);

  // Focus writes back what it read here at each build, which would outlast the
  // stop inside.
  @override
  set skipTraversal(bool value) {}
}

/// Whether a Tab stop lies inside [node].
@internal
bool holdsStop(FocusNode node) => node.descendants.any(
  (node) =>
      node is! FocusScopeNode && node.canRequestFocus && !node.skipTraversal,
);

/// Has what is around it up to the [anchor] say itself anew to assistive
/// technology as a Tab stop under the anchor's [stop] comes or goes, in the
/// frame it does: what the anchor says of its own focus goes by them, and a
/// node tells nothing of those under it.
@internal
mixin HeldStopsHost on RenderObject, MotionResolveHost {
  /// The anchor's focus.
  FocusNode get stop;

  /// The render object of what has the [stop].
  RenderObject? get anchor;

  bool _holds = false;

  @override
  bool get resolvesEveryFrame => holdsStop(stop) != _holds;

  @override
  void resolve() {
    _holds = holdsStop(stop);
    final anchor = this.anchor;
    for (var above = parent; above != null; above = above.parent) {
      above.markNeedsSemanticsUpdate();
      if (identical(above, anchor)) return;
    }
  }
}

/// A [HeldStopsHost] around [child].
@internal
class const HeldStops({
  required final FocusNode stop,
  required final RenderObject? Function() anchor,
  required super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderHeldStops createRenderObject(BuildContext context) =>
      RenderHeldStops(stop, anchor);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderHeldStops renderObject,
  ) => renderObject.stop = stop;
}

/// What [HeldStops] builds.
@internal
class RenderHeldStops(
  @override var FocusNode stop,
  final RenderObject? Function() _anchor,
) extends RenderProxyBox with MotionResolveHost, HeldStopsHost {
  @override
  RenderObject? get anchor => _anchor();
}
