import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:liquid_glass_renderer/src/painting/rounded_superellipse_parameters.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/painting/shape_texels.dart';
import 'package:meta/meta.dart';

/// The four quadrants of a rounded superellipse with corners of any radii, as
/// Impeller's `MakeBoundsRadii` cuts it: the radii at the ends of each side
/// split it in their own ratio, and each quadrant is one of a symmetric rounded
/// superellipse around the point where its two splits meet.
///
/// The shape is what lies in all of them and in its box, so of the edges a
/// point sees the nearest says how deep it lies (`getCornersSample` in
/// sdf.glsl, `ShapeDistances`).
@internal
@immutable
final class SquircleCorners {
  /// The quadrants of a rounded superellipse of [size] with [corners], the same
  /// object for the corners and sizes asked for last: a texture that holds its
  /// [texels] keeps them.
  factory SquircleCorners.of(BorderRadius corners, Size size) {
    final asked = (corners, size);
    final shape =
        _latest.remove(asked) ??
        SquircleCorners._(corners, size, _quadrantsOf(corners, size));
    if (_latest.length >= _kept) _latest.remove(_latest.keys.first);
    return _latest[asked] = shape;
  }

  SquircleCorners._(this.corners, this.size, this.quadrants);

  // The one asked for last at the end.
  static final Map<(BorderRadius, Size), SquircleCorners> _latest = {};
  static const int _kept = 64;

  static List<SquircleQuadrant> _quadrantsOf(BorderRadius corners, Size size) {
    final fitted = corners.toRSuperellipse(Offset.zero & size).scaleRadii();
    final Size(:width, :height) = size;
    double split(double before, double after) =>
        before + after <= 0 ? 0.5 : before / (before + after);
    final top = width * split(fitted.tlRadiusX, fitted.trRadiusX);
    final bottom = width * split(fitted.blRadiusX, fitted.brRadiusX);
    final left = height * split(fitted.tlRadiusY, fitted.blRadiusY);
    final right = height * split(fitted.trRadiusY, fitted.brRadiusY);
    final middle = size.center(Offset.zero);
    return List.unmodifiable([
      for (final (wayX, wayY, meeting, radius) in [
        (-1.0, -1.0, Offset(top, left), fitted.tlRadiusX),
        (1.0, -1.0, Offset(top, right), fitted.trRadiusX),
        (-1.0, 1.0, Offset(bottom, left), fitted.blRadiusX),
        (1.0, 1.0, Offset(bottom, right), fitted.brRadiusX),
      ])
        SquircleQuadrant._(
          wayX: wayX,
          wayY: wayY,
          center: meeting - middle,
          radius: radius,
          squircle: roundedSuperellipseParameters(
            Size(
              2 * (wayX < 0 ? meeting.dx : width - meeting.dx),
              2 * (wayY < 0 ? meeting.dy : height - meeting.dy),
            ),
            radius,
          ),
        ),
    ]);
  }

  /// The corners as they were asked for.
  final BorderRadius corners;

  /// The size of the box, in logical pixels as every length here.
  final Size size;

  /// Top left, top right, bottom left and bottom right.
  final List<SquircleQuadrant> quadrants;

  /// The quadrants as the geometry pass reads them: a row of
  /// [texelsAQuadrant] each, their [SquircleLane]s, then their
  /// [QuadrantLane]s.
  late final ShapeTexels texels = (
    samples: Float32List.fromList([
      for (final quadrant in quadrants) ...[
        ...quadrant.squircle.floats,
        ...laneRow(QuadrantLane.values, {
          QuadrantLane.centerX: quadrant.center.dx,
          QuadrantLane.centerY: quadrant.center.dy,
          QuadrantLane.radius: quadrant.radius,
          QuadrantLane.drawn: quadrant.isEmpty ? 0 : 1,
        }),
      ],
    ]),
    columns: texelsAQuadrant,
    rows: quadrantCount,
  );

  /// The columns of [texels].
  static final int texelsAQuadrant =
      (SquircleLane.values.length + QuadrantLane.values.length) ~/ 4;

  /// The rows of [texels].
  static const int quadrantCount = 4;

  @override
  bool operator ==(Object other) =>
      other is SquircleCorners &&
      other.corners == corners &&
      other.size == size;

  @override
  int get hashCode => Object.hash(corners, size);
}

/// One quadrant of [SquircleCorners].
@internal
@immutable
final class SquircleQuadrant {
  const SquircleQuadrant._({
    required this.wayX,
    required this.wayY,
    required this.center,
    required this.radius,
    required this.squircle,
  });

  /// Which way from [center] the quadrant lies, 1 or -1 along each axis.
  final double wayX;

  /// See [wayX].
  final double wayY;

  /// The center of its [squircle], from the center of the shape's box.
  final Offset center;

  /// The radius of its corner, fitted.
  final double radius;

  /// The symmetric rounded superellipse it is a quadrant of.
  final SquircleParameters squircle;

  /// How far it reaches from [center]: half the box of its [squircle].
  Size get reach => Size(squircle.top.axis, squircle.right.axis);

  /// Whether it holds nothing: another corner takes all of a side.
  bool get isEmpty => reach.isEmpty;
}
