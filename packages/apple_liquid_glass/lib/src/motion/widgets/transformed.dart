import 'package:apple_liquid_glass/src/motion/animation/rect.dart';
import 'package:apple_liquid_glass/src/motion/animation/source_geometry.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

export 'package:apple_liquid_glass/motion/animation.dart' show RectVelocity;

/// The way from [box]'s plane to the screen, as a hit test goes back: a place
/// on a card turned in depth, or seen in perspective, is told by where it
/// shows, not by how deep it lies. The inverse of the whole transform of such a
/// box takes a place on the screen past the card's plane.
Matrix4 planeToScreen(RenderBox box) =>
    PointerEvent.removePerspectiveTransform(box.getTransformTo(null));

/// The way from the screen to [box]'s plane ([planeToScreen]), or null where
/// the box shows as a line.
Matrix4? screenToPlane(RenderBox box) => Matrix4.tryInvert(planeToScreen(box));

/// A [SourceGeometry] in the coordinates of a transform.
extension SourceGeometryTransform on SourceGeometry {
  /// This geometry in the coordinates [transform] maps it to: its rect as
  /// [MatrixUtils.transformRect] maps it, each radius of its corners as
  /// [transform] scales the axis it lies along, its velocity as
  /// [RectVelocityTransform.transformed] does, the rest as it is.
  SourceGeometry transformed(Matrix4 transform) => SourceGeometry(
    rect: MatrixUtils.transformRect(transform, rect),
    borderRadius: borderRadius.transformed(transform),
    velocity: velocity.transformed(transform),
    laidOutSize:
        laidOutSize == rect.size &&
            MatrixUtils.getAsTranslation(transform) != null
        ? null
        : laidOutSize,
    opacity: opacity,
  );
}

/// The way back from the screen that the motion widgets take themselves.
@internal
extension SourceGeometryInPlane on SourceGeometry {
  /// This geometry, on the screen, in the coordinates of [box]'s plane, or null
  /// where the box shows as a line.
  ///
  /// The screen has the bounds of what a turned box draws, whose bounds in the
  /// box again are larger than it: the rect is the box's own, moved and scaled
  /// as the box's bounds would have to be to become this one. It is the box's
  /// own rect where this geometry is where the box lies.
  SourceGeometry? inPlaneOf(RenderBox box) {
    final toScreen = planeToScreen(box);
    final fromScreen = Matrix4.tryInvert(toScreen);
    if (fromScreen == null) return null;
    final own = Offset.zero & box.size;
    final rest = MatrixUtils.transformRect(toScreen, own);
    if (rest.width <= 0 || rest.height <= 0) return transformed(fromScreen);
    final across = rect.width / rest.width;
    final down = rect.height / rest.height;
    final center = MatrixUtils.transformPoint(toScreen, own.center);
    // How a side of the box scales, as far as it runs across the screen and as
    // far as it runs down.
    double along(Offset side) {
      final way =
          MatrixUtils.transformPoint(toScreen, own.center + side) - center;
      final (dx, dy) = (way.dx.abs(), way.dy.abs());
      return dx + dy <= 0 ? 1 : (across * dx + down * dy) / (dx + dy);
    }

    return SourceGeometry(
      rect: Rect.fromCenter(
        center: MatrixUtils.transformPoint(
          fromScreen,
          center + (rect.center - rest.center),
        ),
        width: own.width * along(const Offset(1, 0)),
        height: own.height * along(const Offset(0, 1)),
      ),
      borderRadius: borderRadius.transformed(fromScreen),
      velocity: velocity.transformed(fromScreen),
      opacity: opacity,
    );
  }
}

/// Corners in the coordinates of a transform.
@internal
extension BorderRadiusTransform on BorderRadius {
  /// These corners as [transform] draws them: each radius as it scales the axis
  /// the radius lies along. A perspective is read at the origin.
  BorderRadius transformed(Matrix4 transform) {
    if (this == BorderRadius.zero ||
        MatrixUtils.getAsTranslation(transform) != null) {
      return this;
    }
    final across = transform.along(const Offset(1, 0)).distance;
    final down = transform.along(const Offset(0, 1)).distance;
    Radius drawn(Radius corner) =>
        Radius.elliptical(corner.x * across, corner.y * down);
    return BorderRadius.only(
      topLeft: drawn(topLeft),
      topRight: drawn(topRight),
      bottomLeft: drawn(bottomLeft),
      bottomRight: drawn(bottomRight),
    );
  }
}

extension on Matrix4 {
  // How far a way from the origin goes.
  Offset along(Offset way) => PointerEvent.transformDeltaViaPositions(
    untransformedEndPosition: way,
    untransformedDelta: way,
    transform: this,
  );
}

/// A [RectVelocity] in the coordinates of a transform.
extension RectVelocityTransform on RectVelocity {
  /// This velocity in the coordinates [transform] maps it to: the center's
  /// as the transform turns and scales a direction, the size's as it scales
  /// each axis. Exact under the translations, scales and turns of a box; a
  /// perspective is read at the origin.
  RectVelocity transformed(Matrix4 transform) {
    if (this == RectVelocity.zero) return this;
    return RectVelocity(
      center: transform.along(center),
      size: Size(
        size.width * transform.along(const Offset(1, 0)).distance,
        size.height * transform.along(const Offset(0, 1)).distance,
      ),
    );
  }
}
