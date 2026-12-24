import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drawn.dart';
import 'package:apple_liquid_glass/src/motion/widgets/resolve.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/animation.dart' show MotionPose;

/// Draws [child] in the pose [poseAt] gives it for where it stands in the
/// scroll view around it: a card that grows as it nears the middle, a photo
/// that lags behind its frame, a row that fades as it leaves.
///
/// SwiftUI: `scrollTransition(_:axis:transition:)` and `visualEffect(_:)`.
/// Flutter: a [Flow] whose delegate listens to the scroll position.
///
/// ```dart
/// PageView.builder(
///   controller: PageController(viewportFraction: 0.7),
///   itemBuilder: (context, i) => MotionScrollPosed(
///     poseAt: (place) => MotionPose(
///       scale: 1 - 0.15 * place.away,
///       opacity: 1 - 0.4 * place.away,
///     ),
///     child: cards[i],
///   ),
/// )
/// ```
///
/// It takes no controller and knows no sizes: every frame reads where layout
/// and the scroll put its own box, so items may differ in size, come and go
/// or be built lazily, and what moves them is all the same, a finger,
/// `animateTo` or a row above that grew. The pose belongs to the frame that
/// is drawn, never to the one before. [poseAt] should answer from the place
/// alone.
///
/// The scroll view is the nearest one around it, or the nearest that scrolls
/// along [axis]. Outside one the child wears the pose of the middle.
///
/// Under Reduce Motion the child wears only the opacity of its pose
/// ([MotionPose.wornUnder]).
///
/// A frame of a scroll updates one composited layer: no build, layout or
/// repaint. It takes touches where it is drawn.
///
/// See also:
///
///  * `MotionScroll`, for what stands outside the scroll view and follows
///    it, such as a header.
///  * `MotionPosed`, for a pose that follows a state.
///  * `LayoutPlanner.appears`, for rows that enter once with their page.
class const MotionScrollPosed({
  /// How the child looks at a place.
  required final MotionPose Function(MotionScrollPlace place) poseAt,

  /// The axis of the scroll view it follows, the nearest one's when null.
  final Axis? axis,

  /// The point the child scales and turns about.
  final AlignmentGeometry alignment = Alignment.center,
  super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  /// Draws [child] by its place in the scroll view around it.
  this;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderScrollPosed(
    poseAt: poseAt,
    scrollable: Scrollable.maybeOf(context, axis: axis),
    traits: MotionTraitsOverride.of(context),
    alignment: alignment,
    textDirection: Directionality.maybeOf(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderScrollPosed)
      ..poseAt = poseAt
      ..scrollable = Scrollable.maybeOf(context, axis: axis)
      ..traits = MotionTraitsOverride.of(context)
      ..alignment = alignment
      ..textDirection = Directionality.maybeOf(context);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ObjectFlagProperty.has('poseAt', poseAt))
      ..add(EnumProperty<Axis>('axis', axis, defaultValue: null))
      ..add(
        DiagnosticsProperty<AlignmentGeometry>(
          'alignment',
          alignment,
          defaultValue: Alignment.center,
        ),
      );
  }
}

/// Where a `MotionScrollPosed` stands in its scroll view, along the way it
/// scrolls: before is where the content starts, the top of a list and the
/// right of a row that reads from right to left.
///
/// SwiftUI: `ScrollTransitionPhase`, whose `value` is [phase].
///
/// See also:
///
///  * `MotionScrollPosed`, which asks for a pose at one.
@immutable
final class const MotionScrollPlace({
  /// How far the item has left the view: 0 while all of it shows, toward -1
  /// as it leaves before the start and toward 1 past the end, and -1 or 1 once
  /// none of it shows.
  ///
  /// An item larger than the view counts as showing while it fills it.
  required final double phase,

  /// How far the item's middle is from the middle of the view: 0 in the
  /// middle, -1 at the start of the view, 1 at its end, and beyond them past
  /// the edges.
  required final double center,

  /// The way the content runs, from its start to its end.
  final AxisDirection direction = AxisDirection.down,
}) {
  /// A place in a scroll view.
  this;

  /// How far the item's middle is from the middle of the view, whichever
  /// way: 0 in the middle, 1 at either edge and past it.
  double get away => center.abs().clamp(0.0, 1.0);

  /// A move by [distance] logical pixels toward the end of the content, or
  /// toward its start when negative: for `MotionPose.offset`, so that a move
  /// along the scroll turns with it, in a horizontal list read from right to
  /// left too.
  Offset along(double distance) => switch (direction) {
    AxisDirection.down => Offset(0, distance),
    AxisDirection.up => Offset(0, -distance),
    AxisDirection.right => Offset(distance, 0),
    AxisDirection.left => Offset(-distance, 0),
  };

  @override
  bool operator ==(Object other) =>
      other is MotionScrollPlace &&
      other.phase == phase &&
      other.center == center &&
      other.direction == direction;

  @override
  int get hashCode => Object.hash(phase, center, direction);

  @override
  String toString() =>
      'MotionScrollPlace(phase: $phase, center: $center, '
      'direction: ${direction.name})';
}

class _RenderScrollPosed({
  required var MotionPose Function(MotionScrollPlace place) poseAt,
  required var ScrollableState? scrollable,
  required var MotionTraits traits,
  required var AlignmentGeometry _alignment,
  required var TextDirection? _textDirection,
}) extends RenderProxyBox with MotionResolveHost, RenderMotionDrawnMixin {
  MotionPose _pose = MotionPose.identity;

  AlignmentGeometry get alignment => _alignment;
  set alignment(AlignmentGeometry value) {
    if (value == _alignment) return;
    _alignment = value;
    drawnChanged();
  }

  TextDirection? get textDirection => _textDirection;
  set textDirection(TextDirection? value) {
    if (value == _textDirection) return;
    _textDirection = value;
    drawnChanged();
  }

  // The scroll moves the box without laying it out, and so does a row above
  // it that grows.
  @override
  bool get resolvesEveryFrame => true;

  @override
  void resolve() {
    if (!hasSize) return;
    final place = _place();
    if (place == null) return;
    final pose = poseAt(place).wornUnder(traits);
    if (pose == _pose) return;
    _pose = pose;
    drawnChanged();
  }

  static const _middle = MotionScrollPlace(phase: 0, center: 0);

  // Null where the box stands nowhere, as a child a list keeps alive out of
  // view does.
  MotionScrollPlace? _place() {
    final scrollable = this.scrollable;
    if (scrollable == null || !scrollable.mounted) return _middle;
    final view = scrollable.context.findRenderObject();
    if (view is! RenderBox || !view.hasSize) return _middle;
    final box = MatrixUtils.transformRect(
      getTransformTo(view),
      Offset.zero & size,
    );
    if (!box.isFinite) return null;
    final direction = scrollable.axisDirection;
    final Size(:width, :height) = view.size;
    final (start, extent, room) = switch (direction) {
      AxisDirection.down => (box.top, box.height, height),
      AxisDirection.up => (height - box.bottom, box.height, height),
      AxisDirection.right => (box.left, box.width, width),
      AxisDirection.left => (width - box.right, box.width, width),
    };
    if (extent <= 0 || room <= 0) return null;
    // The starts at which all of it shows, or at which it fills the view.
    final slack = room - extent;
    final (first, last) = slack < 0 ? (slack, 0.0) : (0.0, slack);
    final out = start < first
        ? start - first
        : start > last
        ? start - last
        : 0.0;
    return MotionScrollPlace(
      phase: (out / (slack < 0 ? room : extent)).clamp(-1.0, 1.0),
      center: (start + extent / 2) / (room / 2) - 1,
      direction: direction,
    );
  }

  @override
  bool get isRepaintBoundary => true;

  // The pose is where the box stands now: there is nowhere else it heads.
  @override
  bool get moving => false;

  @override
  Iterable<MotionClock> get drawnClocks => const [];

  @override
  Matrix4? get drawnTransform => hasSize
      ? poseTransform(
          _pose,
          laidOutSize,
          pivot: _alignment,
          textDirection: _textDirection,
        )
      : null;

  @override
  double get drawnOpacity => _pose.opacity;

  @override
  double get drawnBlur => _pose.blur;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<MotionPose>('pose', _pose));
  }
}
