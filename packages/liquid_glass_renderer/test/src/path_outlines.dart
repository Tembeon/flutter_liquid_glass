import 'dart:math' as math;
import 'dart:ui';

/// A speech bubble whose tail hangs from its lower left.
Path bubblePath(Size size) {
  final bottom = size.height - 16;
  return Path()
    ..addRRect(
      RRect.fromLTRBR(0, 0, size.width, bottom, const Radius.circular(20)),
    )
    ..moveTo(56, bottom - 4)
    ..lineTo(22, size.height)
    ..lineTo(28, bottom - 4)
    ..close();
}

/// A star of five points.
Path starPath(Size size) => Path()
  ..addPolygon([
    for (var corner = 0; corner < 10; corner++)
      size.center(Offset.zero) +
          Offset.fromDirection(
            corner * math.pi / 5 - math.pi / 2,
            size.shortestSide / 2 * (corner.isEven ? 1 : 0.5),
          ),
  ], true);

/// A ring, its hole two fifths of it across.
Path ringPath(Size size) => Path()
  ..fillType = PathFillType.evenOdd
  ..addOval(Offset.zero & size)
  ..addOval((Offset.zero & size).deflate(size.shortestSide * 0.3));

/// The oval that fills the box.
Path ovalPath(Size size) => Path()..addOval(Offset.zero & size);

/// A box with two of its corners cut, across from each other.
Path cutPath(Size size) {
  final cut = size.shortestSide * 0.3;
  return Path()..addPolygon([
    Offset(cut, 0),
    Offset(size.width, 0),
    Offset(size.width, size.height - cut),
    Offset(size.width - cut, size.height),
    Offset(0, size.height),
    Offset(0, cut),
  ], true);
}
