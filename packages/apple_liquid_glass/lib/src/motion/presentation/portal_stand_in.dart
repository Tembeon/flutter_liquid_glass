import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The place an overlay portal's child has with screen readers while it keeps
/// them from the page the portal is on.
///
/// Flutter reads the child under the portal ([OverlayPortal]), so one that
/// blocks what lies below it takes its own place away with the page, and nobody
/// reads it either. This stands on the same overlay, over the child, and says
/// that it is the portal.
@internal
class const PortalStandIn({
  /// The state of the portal, which Flutter finds the place of its child by;
  /// null until the portal has built.
  required final ValueListenable<Object?> portal,

  /// Whether the child blocks the page. The two change in one frame: a portal
  /// that is read may not have two places.
  required final bool stands,
  super.key,
}) extends LeafRenderObjectWidget {
  /// Stands in for [portal] while it [stands].
  this;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderPortalStandIn(portal, stands);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPortalStandIn renderObject,
  ) {
    assert(
      identical(renderObject.portal, portal),
      'A stand-in stays with its portal.',
    );
    renderObject.stands = stands;
  }
}

/// The render object of a [PortalStandIn].
@internal
class RenderPortalStandIn(
  /// The state of the portal.
  final ValueListenable<Object?> portal,
  var bool _stands,
) extends RenderBox {
  /// Whether it stands in for [portal].
  bool get stands => _stands;
  set stands(bool value) {
    if (value == _stands) return;
    _stands = value;
    markNeedsSemanticsUpdate();
  }

  // The portal builds after what is on the overlay already, in the same frame.
  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    portal.addListener(markNeedsSemanticsUpdate);
  }

  @override
  void detach() {
    portal.removeListener(markNeedsSemanticsUpdate);
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (!stands) return;
    config
      ..isSemanticBoundary = true
      ..traversalParentIdentifier = portal.value;
  }
}
