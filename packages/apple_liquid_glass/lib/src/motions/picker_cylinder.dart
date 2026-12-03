import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// The cylinder an iOS 27 picker wheel turns its rows on (`UIPickerView`).
///
/// A wheel [height] points tall with rows [row] apart turns n =
/// ceil(2 height / row) rows a full turn, on a radius of 1.05 height / pi:
/// a row whose center lies d along the wheel from the middle turns by
/// 2 pi d / row / n and sits R sin of that from the middle (picker
/// passport, read from UIKit's code: 14 rows a turn and a radius of 72.19
/// for 216 and 32, the first neighbour 31.3 from the middle, as measured).
@immutable
final class GlassPickerCylinder {
  /// The cylinder of a wheel [height] points tall with rows [row] apart.
  const GlassPickerCylinder({required this.height, required this.row});

  /// The cylinder of a picker [height] points tall: rows 32 apart, 24
  /// under 216.
  factory GlassPickerCylinder.of(double height) =>
      GlassPickerCylinder(height: height, row: height < 216 ? 24 : 32);

  /// The wheel's height.
  final double height;

  /// The distance between two rows along the wheel.
  final double row;

  /// The rows one full turn holds.
  int get rowsPerTurn => (2 * height / row).ceil();

  /// The cylinder's radius.
  double get radius => 1.05 * height / math.pi;

  /// The angle between two rows, in radians.
  double get rowAngle => 2 * math.pi / rowsPerTurn;

  /// How far from the middle the center of a row [distance] along the wheel
  /// from it sits.
  double offsetOf(double distance) =>
      radius * math.sin(distance / row * rowAngle);

  /// The diameter over the height of a list wheel [extent] tall that turns
  /// on this cylinder.
  double diameterRatioIn(double extent) => 2 * radius / extent;

  /// The squeeze that turns a list wheel [extent] tall by [rowAngle] a row,
  /// where its diameter ratio is under 1.
  double squeezeIn(double extent) => row * rowsPerTurn / (2 * extent);

  @override
  bool operator ==(Object other) =>
      other is GlassPickerCylinder &&
      other.height == height &&
      other.row == row;

  @override
  int get hashCode => Object.hash(height, row);
}
