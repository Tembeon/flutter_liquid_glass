import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/src/painting/rects.dart';
import 'package:liquid_glass_renderer/src/painting/screen_place.dart';
import 'package:liquid_glass_renderer/src/rendering/clip_shape.dart';
import 'package:meta/meta.dart';

/// The box with round corners that stands for [clip] where one glass of a
/// layer lies in it and another does not, in the coordinates [toLayer] maps
/// the clip's own into.
///
/// Such glass is cut pixel by pixel as it is drawn, not by a clip of the
/// canvas, and the cut knows boxes with circles for corners alone: a path and a
/// clip turned against the layer count as the box around them, a superellipse
/// and an oval as the box of their radii.
@internal
RRect shapeCutOf(ClipShape clip, Matrix4 toLayer) {
  final box = switch (clip) {
    RectClip() || PathClip() => RRect.fromRectAndRadius(
      clip.bounds,
      Radius.zero,
    ),
    RRectClip(:final rrect) => rrect,
    RSuperellipseClip(:final rsuperellipse) => RRect.fromRectAndCorners(
      rsuperellipse.outerRect,
      topLeft: rsuperellipse.tlRadius,
      topRight: rsuperellipse.trRadius,
      bottomLeft: rsuperellipse.blRadius,
      bottomRight: rsuperellipse.brRadius,
    ),
    OvalClip(:final rect) => RRect.fromRectXY(
      rect,
      rect.width / 2,
      rect.height / 2,
    ),
  };
  return mapShapeCut(toLayer, box);
}

/// [box] through [transform].
@internal
RRect mapShapeCut(Matrix4 transform, RRect box) {
  final from = finiteRect(box.outerRect);
  final RRect(:tlRadius, :trRadius, :blRadius, :brRadius) = box.scaleRadii();
  final outer = MatrixUtils.transformRect(transform, from);
  final [xx, yx, _, tiltX, xy, yy, _, tiltY, ...] = transform.storage;
  bool none(double a, double b) =>
      a.abs() < ScreenPlace.tolerance && b.abs() < ScreenPlace.tolerance;
  final staysBox = none(tiltX, tiltY) && (none(yx, xy) || none(xx, yy));
  if (box.isRect || !staysBox) {
    return RRect.fromRectAndRadius(outer, Radius.zero);
  }
  final corners = <(bool, bool), Radius>{
    for (final (corner, radius) in [
      (from.topLeft, tlRadius),
      (from.topRight, trRadius),
      (from.bottomLeft, blRadius),
      (from.bottomRight, brRadius),
    ])
      () {
        final at = MatrixUtils.transformPoint(transform, corner);
        return (at.dx < outer.center.dx, at.dy < outer.center.dy);
      }(): Radius.circular(
        min(
          (xx * radius.x).abs() + (xy * radius.y).abs(),
          (yx * radius.x).abs() + (yy * radius.y).abs(),
        ),
      ),
  };
  Radius at({required bool left, required bool top}) =>
      corners[(left, top)] ?? Radius.zero;
  return RRect.fromRectAndCorners(
    outer,
    topLeft: at(left: true, top: true),
    topRight: at(left: false, top: true),
    bottomLeft: at(left: true, top: false),
    bottomRight: at(left: false, top: false),
  );
}

/// What both [a] and [b] keep, a corner round where it is the corner of one.
@internal
RRect shapeCutIn(RRect a, RRect b) {
  final left = max(a.left, b.left);
  final top = max(a.top, b.top);
  final kept = Rect.fromLTRB(
    left,
    top,
    max(left, min(a.right, b.right)),
    max(top, min(a.bottom, b.bottom)),
  );
  Radius corner(Offset Function(Rect) of, Radius Function(RRect) radius) {
    final at = of(kept);
    final round = [
      for (final box in [a, b])
        if (of(box.outerRect) == at) radius(box),
    ];
    return round.fold(
      Radius.zero,
      (most, radius) => radius.x > most.x ? radius : most,
    );
  }

  return RRect.fromRectAndCorners(
    kept,
    topLeft: corner((box) => box.topLeft, (box) => box.tlRadius),
    topRight: corner((box) => box.topRight, (box) => box.trRadius),
    bottomLeft: corner((box) => box.bottomLeft, (box) => box.blRadius),
    bottomRight: corner((box) => box.bottomRight, (box) => box.brRadius),
  ).scaleRadii();
}

/// Whether [now] is [was] moved by [by], or both are null.
@internal
bool isShapeCutMoved(RRect? now, RRect? was, Offset by) {
  if (now == null || was == null) return now == was;
  if (!isMoveOf(now.outerRect, was.outerRect, by)) return false;
  bool near(Radius a, Radius b) => (a.x - b.x).abs() <= moveSlack;
  return near(now.tlRadius, was.tlRadius) &&
      near(now.trRadius, was.trRadius) &&
      near(now.blRadius, was.blRadius) &&
      near(now.brRadius, was.brRadius);
}

/// Whether [cut] takes nothing one could see off [silhouette], as a clip around
/// a glass alone, with the glass's own corners, takes nothing.
@internal
bool shapeCutHolds(RRect cut, RRect silhouette) {
  bool holds(
    Offset cutCorner,
    Radius cutRadius,
    Offset corner,
    Radius radius,
    Offset outward,
  ) {
    // How far out of the center of the cut's arc that of the corner lies.
    final out = (corner - cutCorner).scale(outward.dx, outward.dy);
    final x = out.dx + cutRadius.x - radius.x;
    final y = out.dy + cutRadius.x - radius.x;
    final farthest = x > 0 && y > 0 ? sqrt(x * x + y * y) : max(x, y);
    return farthest + radius.x <= cutRadius.x + _unseen;
  }

  final from = cut.outerRect;
  final box = silhouette.outerRect;
  return holds(
        from.topLeft,
        cut.tlRadius,
        box.topLeft,
        silhouette.tlRadius,
        const Offset(-1, -1),
      ) &&
      holds(
        from.topRight,
        cut.trRadius,
        box.topRight,
        silhouette.trRadius,
        const Offset(1, -1),
      ) &&
      holds(
        from.bottomLeft,
        cut.blRadius,
        box.bottomLeft,
        silhouette.blRadius,
        const Offset(-1, 1),
      ) &&
      holds(
        from.bottomRight,
        cut.brRadius,
        box.bottomRight,
        silhouette.brRadius,
        const Offset(1, 1),
      );
}

const _unseen = 0.05;

/// The box with round corners that [shape] fills in [bounds], or that holds
/// it: a superellipse lies in the circles of its radii, and a path counts as
/// its box.
@internal
RRect roundBoxOf(LiquidShape shape, Rect bounds) => switch (shape) {
  LiquidRoundedSuperellipse(:final borderRadius) ||
  LiquidRoundedRectangle(:final borderRadius) => borderRadius.toRRect(bounds),
  LiquidOval() => RRect.fromRectXY(
    bounds,
    bounds.width / 2,
    bounds.height / 2,
  ),
  LiquidPathShape() => RRect.fromRectAndRadius(bounds, Radius.zero),
};
