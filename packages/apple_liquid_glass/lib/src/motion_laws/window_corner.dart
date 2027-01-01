import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The law of the corners of what fills its window, a page or a sheet, as it
/// leaves its place there and as it comes back.
///
/// At rest the window itself cuts it, and away from there it is a card with the
/// display's corners. On an iPhone the two are one, so a page that a finger
/// takes has the corners it seemed to have. Where they differ, as on a desktop,
/// whose windows have corners of their own, and where a system tells none, the
/// corners turn from the one to the other by how far they are from their place:
/// at first by a point for every point, and slower as they come near.
///
/// NEAR: iOS has no such window to measure it in.
@internal
abstract final class WindowCorner() {
  /// The radius of a corner [apart] points from its place, where the window
  /// cuts it to [window], of a card with corners of [display].
  static double radius(
    double apart, {
    required double window,
    required double display,
  }) {
    final left = _left(apart, (display - window).abs());
    return display + (window - display) * left * left;
  }

  /// How fast the [radius] changes as the corner leaves its place at
  /// [apartVelocity].
  static double radiusVelocity(
    double apart, {
    required double window,
    required double display,
    required double apartVelocity,
  }) =>
      (display - window).sign *
      _left(apart, (display - window).abs()) *
      apartVelocity;

  // How much of the turn by [by] points is left, 1 to 0.
  static double _left(double apart, double by) =>
      by == 0 ? 0 : 1 - math.min(1, apart / (2 * by));

  /// How far the corner of [rect] that is the farthest from its place is from
  /// there, where [rect] at its place is [home].
  static double apart(Rect rect, Rect home) => _farthest(rect, home).distance;

  /// How fast [apart] changes as [rect] moves at [velocity].
  static double apartVelocity(Rect rect, Rect home, RectVelocity velocity) {
    final (:corner, :by, :distance) = _farthest(rect, home);
    if (distance == 0) return 0;
    final moves =
        velocity.center +
        Offset(
          corner.x * velocity.size.width / 2,
          corner.y * velocity.size.height / 2,
        );
    return (by.dx * moves.dx + by.dy * moves.dy) / distance;
  }

  static ({Alignment corner, Offset by, double distance}) _farthest(
    Rect rect,
    Rect home,
  ) => [
    for (final corner in corners)
      if (corner.withinRect(rect) - corner.withinRect(home) case final by)
        (corner: corner, by: by, distance: by.distance),
  ].reduce((a, b) => b.distance > a.distance ? b : a);

  /// The corners of a page.
  static const List<Alignment> corners = [
    Alignment.topLeft,
    Alignment.topRight,
    Alignment.bottomLeft,
    Alignment.bottomRight,
  ];
}
