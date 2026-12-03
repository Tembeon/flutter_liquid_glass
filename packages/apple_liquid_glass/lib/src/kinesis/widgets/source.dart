import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/matched.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/matched_registry.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/scope.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// The identity of what a presentation grows out of, held like a
/// `LayerLink`: a [MotionSourceBox] or a zone of an `InputZones` host
/// (`InputZonesController.sourceOf`) shows it, a presentation leases it.
///
/// Its views are participants of one matched identity, as [Matched]
/// widgets are: the latest laid out answers where the source is, and one
/// that leaves hands that over to the others still laid out. While a lease
/// is held each box paints nothing, from the frame the presentation
/// commits, and stays hit-testable, as UIKit hides a zoom transition's
/// source view; a control that paints its zones itself paints a zone whose
/// source [isHidden] the same way.
///
/// See also:
///
///  * [MotionSourceBox], which shows it around a box.
///  * `InputZonesController.sourceOf`, the source of a zone.
///  * [LayerLink], which is held the same way.
final class MotionSource {
  /// Creates a source.
  MotionSource({this.debugLabel});

  /// A name for debugging.
  final String? debugLabel;

  static final MotionNamespace _namespace = MotionNamespace(
    debugLabel: 'MotionSource',
  );

  late final (MotionNamespace, Object) _identity = (_namespace, this);

  /// Whether a presentation holds the source.
  bool get isHidden => isMatchHeld(_identity);

  /// Where the source is now, or null when nothing laid out shows it.
  SourceGeometry? get geometry => matchGeometry(_identity);

  @override
  String toString() => 'MotionSource(${debugLabel ?? ''})';
}

/// What a presentation does with a [MotionSource].
@internal
extension MotionSourceInternal on MotionSource {
  /// Hides the source until the returned callback releases it; later
  /// calls of the callback do nothing.
  VoidCallback lease() => holdMatch(_identity);
}

/// A view of a [MotionSource]: a participant of its identity that shows where
/// the source is and hides while a presentation holds it.
///
/// The views of one source never take it from each other nor fly.
@internal
abstract class MotionSourceView extends MatchParticipant {
  /// A view of [source].
  MotionSourceView(MotionSource source) : _source = source;

  MotionSource _source;
  MatchMembership? _membership;
  PipelineOwner? _owner;

  /// The source shown.
  MotionSource get source => _source;
  set source(MotionSource value) {
    if (identical(value, _source)) return;
    final owner = _owner;
    leave();
    _source = value;
    join(owner);
  }

  @override
  (MotionNamespace, Object) get identity => _source._identity;

  @override
  Object get handOverGroup => MotionSource._namespace;

  @override
  RectSprings? flightSprings() => null;

  @override
  SourceGeometry? lastPresented() => null;

  @override
  void scheduleDecision() {}

  /// Shows the source in the view of [owner], or nowhere for null.
  void join(PipelineOwner? owner) {
    if (identical(owner, _owner)) return;
    leave();
    if (owner == null) return;
    _owner = owner;
    _membership = MatchMembership.join(owner, this);
  }

  /// Stops showing the source.
  void leave() {
    final membership = _membership;
    _membership = null;
    _owner = null;
    membership?.leave();
  }
}

/// Shows [source] around [child]: it reports where the source is and paints
/// nothing while a presentation leases it.
///
/// See also:
///
///  * [MotionSource], the identity it shows.
///  * [CompositedTransformTarget], the Flutter widget that marks a place to
///    follow.
class MotionSourceBox extends SingleChildRenderObjectWidget {
  /// Shows [source] with [borderRadius] corners around [child].
  const MotionSourceBox({
    required this.source,
    this.borderRadius = BorderRadius.zero,
    super.child,
    super.key,
  });

  /// The source shown.
  final MotionSource source;

  /// The source's corners.
  final BorderRadius borderRadius;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderMotionSourceBox(
        source: source,
        borderRadius: borderRadius,
        clock: MotionClockScope.of(context),
      );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as RenderMotionSourceBox)
      ..source = source
      ..borderRadius = borderRadius
      ..clock = MotionClockScope.of(context);
  }
}

/// The render object of a [MotionSourceBox].
@internal
class RenderMotionSourceBox extends RenderProxyBox {
  /// Creates the box of [source].
  RenderMotionSourceBox({
    required MotionSource source,
    required this.borderRadius,
    required this.clock,
  }) {
    _view = _BoxView(this, source);
  }

  late final _BoxView _view;

  /// The source's corners.
  BorderRadius borderRadius;

  /// The clock of the box's place.
  MotionClock clock;

  /// The source shown.
  MotionSource get source => _view.source;
  set source(MotionSource value) {
    if (identical(value, _view.source)) return;
    _view.source = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _view.join(owner);
  }

  @override
  void detach() {
    _view.leave();
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_view.source.isHidden) return;
    super.paint(context, offset);
  }
}

final class _BoxView extends MotionSourceView {
  _BoxView(this.box, super.source);

  final RenderMotionSourceBox box;

  @override
  MotionClock get clock => box.clock;

  @override
  bool get isLaidOut => box.attached && box.hasSize;

  @override
  SourceGeometry restGeometry() =>
      sourceGeometryOf(box, Offset.zero & box.size, box.borderRadius);

  @override
  void ownerChanged() => box.markNeedsPaint();
}

/// The source drawn at [rect] in [box]'s coordinates with [borderRadius], in
/// global coordinates.
@internal
SourceGeometry sourceGeometryOf(
  RenderBox box,
  Rect rect,
  BorderRadius borderRadius,
) => SourceGeometry(
  rect: MatrixUtils.transformRect(box.getTransformTo(null), rect),
  borderRadius: borderRadius,
);
