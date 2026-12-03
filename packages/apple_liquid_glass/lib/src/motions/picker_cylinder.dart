import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// The cylinder an iOS 27 picker wheel turns its rows on, `UIPickerView`'s
/// and `UIDatePicker`'s wheels alike.
///
/// UIKit lays the rows of a wheel [height] points tall out in a table
/// [tableHeight] tall, 37.5 points past the wheel at either end, and turns
/// them on that table: n = ceil(2 tableHeight / row) rows a full turn, on
/// a radius of 1.05 tableHeight / pi. A row whose center lies d along the
/// wheel from the middle turns by 2 pi d / row / n about the wheel's axis,
/// R sin of that out from the middle and R (1 - cos) of it back, seen
/// through [perspective]. A 216 point picker with rows 32 apart turns them
/// in a table 291 tall: 19 rows a turn, 18.95 degrees apart, on a radius
/// of 97.26.
///
/// Fidelity. The law is UIKit's code (picker passport, "Wheel geometry
/// from UIKit's code"), on the table UIKit's picker layout makes 75 points
/// taller than the wheel (read from its code), as the iOS 27.2 simulator's
/// transforms show it ("Wheel law"): a 216 point wheel's radius of 97.27,
/// and, with the table where UIKit puts it, its rows' angles and depths and
/// its first row's label 24.79 points tall, each within 0.01. It holds the
/// tilts of the 50 and 44 point rows in that passport too, and the iPhone
/// 16 Pro's 172 point time wheels (date picker passport: rows 31.3, 56.7
/// and 71.9 points from the middle at 0.905 and 0.647 of the selected
/// row's height, here 31.4, 56.9 and 72.2 at 0.904 and 0.646). UIKit's
/// table lands on the pixel grid, a sixth of a point below the middle on a
/// 3x screen, which turns its rows 0.1 degrees; this cylinder is centered.
@immutable
final class GlassPickerCylinder {
  /// The cylinder of a wheel [height] points tall with rows [row] apart.
  const GlassPickerCylinder({required this.height, required this.row});

  /// The cylinder of a picker [height] points tall: rows 32 apart, 24
  /// under 216.
  factory GlassPickerCylinder.of(double height) =>
      GlassPickerCylinder(height: height, row: height < 216 ? 24 : 32);

  /// How strongly the wheel recedes from the viewer: UIKit's m34 of
  /// -0.0011 on the table.
  static const double perspective = 0.0011;

  static const double _tableOverhang = 75;

  /// The wheel's height.
  final double height;

  /// The distance between two rows along the wheel.
  final double row;

  /// The height of the table the rows turn on.
  double get tableHeight => height + _tableOverhang;

  /// The rows one full turn holds.
  int get rowsPerTurn => (2 * tableHeight / row).ceil();

  /// The cylinder's radius.
  double get radius => 1.05 * tableHeight / math.pi;

  /// The angle between two rows, in radians.
  double get rowAngle => 2 * math.pi / rowsPerTurn;

  /// How far from the middle of the wheel, as seen, the center of a row
  /// [distance] along the wheel from it sits.
  double offsetOf(double distance) {
    final angle = distance / row * rowAngle;
    final depth = radius * (1 - math.cos(angle));
    return radius * math.sin(angle) / (1 + perspective * depth);
  }

  /// The diameter over the height of a list wheel [extent] tall that turns
  /// on this cylinder.
  double diameterRatioIn(double extent) => 2 * radius / extent;

  /// The squeeze that turns a list wheel [extent] tall by [rowAngle] a row.
  double squeezeIn(double extent) {
    final ratio = diameterRatioIn(extent);
    final visible = ratio < 1 ? math.pi / 2 : math.asin(1 / ratio);
    return 2 * row * visible / (extent * rowAngle);
  }

  @override
  bool operator ==(Object other) =>
      other is GlassPickerCylinder &&
      other.height == height &&
      other.row == row;

  @override
  int get hashCode => Object.hash(height, row);
}
