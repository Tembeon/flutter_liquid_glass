import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart';
import 'package:liquid_glass_renderer/src/painting/shape_distances.dart';
import 'package:liquid_glass_renderer/src/painting/shape_row.dart';

const _pill = LiquidRoundedSuperellipse(radius: 30);

LiquidGlassPlacedShape _placed(
  Rect rect, {
  LiquidShape shape = _pill,
  double turn = 0,
  double scale = 1,
}) => LiquidGlassPlacedShape(
  shape,
  size: rect.size,
  transform: Matrix4.translationValues(rect.center.dx, rect.center.dy, 0)
    ..rotateZ(turn)
    ..scaleByDouble(scale, scale, 1, 1)
    ..translateByDouble(-rect.width / 2, -rect.height / 2, 0, 1),
);

// How tall [outline] stands along the line x = [at].
double _tallAt(Path outline, double at) {
  final cut = Path.combine(
    PathOperation.intersect,
    outline,
    Path()..addRect(Rect.fromLTRB(at - 0.05, -1000, at + 0.05, 1000)),
  ).getBounds();
  return cut.isEmpty ? 0 : cut.height;
}

Iterable<Offset> _along(Path outline) sync* {
  for (final metric in outline.computeMetrics()) {
    for (var at = 0.0; at < metric.length; at += 0.5) {
      yield metric.getTangentForOffset(at)!.position;
    }
  }
}

Future<ui.Color Function(Offset at)> _painted(
  WidgetTester tester,
  void Function(Canvas canvas) paint,
) async {
  const size = Size(300, 200);
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final picture = recorder.endRecording();
  final (image, bytes) = (await tester.runAsync(() async {
    final image = await picture.toImage(
      size.width.toInt(),
      size.height.toInt(),
    );
    return (
      image,
      await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba),
    );
  }))!;
  picture.dispose();
  image.dispose();
  return (Offset at) {
    final offset = (at.dy.floor() * size.width.toInt() + at.dx.floor()) * 4;
    return ui.Color.fromARGB(
      bytes!.getUint8(offset + 3),
      bytes.getUint8(offset),
      bytes.getUint8(offset + 1),
      bytes.getUint8(offset + 2),
    );
  };
}

void main() {
  const left = Rect.fromLTWH(20, 60, 100, 60);

  test('the neck of two capsules is as tall as in the glass', () {
    // As the glass of island_neck_host_test.dart stands, a pixel off at most.
    for (final (gap, tall) in [
      (4.0, 39.0),
      (8.0, 34.0),
      (16.0, 20.0),
      (24.0, 0.0),
    ]) {
      final fusion = LiquidGlassFusion.of([
        _placed(left),
        _placed(Rect.fromLTWH(120 + gap, 60, 140, 60)),
      ], blend: 40).single;
      expect(fusion.members, [0, 1]);
      expect(
        _tallAt(fusion.outline, 120 + gap / 2),
        closeTo(tall, 1.5),
        reason: 'gap $gap',
      );
      // One body, and the two of them where they do not reach each other.
      expect(fusion.outline.computeMetrics(), hasLength(tall > 0 ? 1 : 2));
    }
  });

  test('shapes fuse with those within the blend, and with theirs', () {
    List<List<int>> membersOf(List<double> lefts, {double blend = 40}) => [
      for (final fusion in LiquidGlassFusion.of([
        for (final at in lefts) _placed(Rect.fromLTWH(at, 60, 100, 60)),
      ], blend: blend))
        fusion.members,
    ];
    expect(membersOf([20, 128]), [
      [0, 1],
    ]);
    expect(membersOf([20, 161]), isEmpty);
    expect(membersOf([20, 128], blend: 0), isEmpty);
    expect(membersOf([20, 236, 128, 400]), [
      [0, 1, 2],
    ]);
    expect(membersOf([236, 500, 128, 608]), [
      [0, 2],
      [1, 3],
    ]);
    // What draws nothing takes no part.
    expect(
      LiquidGlassFusion.of([
        _placed(left),
        _placed(const Rect.fromLTWH(124, 60, 0, 60)),
        _placed(const Rect.fromLTWH(128, 60, 100, 60)),
      ], blend: 40).single.members,
      [0, 2],
    );
  });

  test('the outline lies where the glass has its edge', () {
    // Pairs moved against each other in small steps, so that their edge crosses
    // the nodes at every place between them.
    final apart = [
      for (var i = 0; i < 40; i++)
        (
          'capsules $i apart',
          0.1,
          [
            _placed(left.shift(Offset(i * 0.13, i * 0.31))),
            _placed(Rect.fromLTWH(124 + i * 0.7, 60 + i * 0.23, 140, 60)),
          ],
        ),
    ];
    Path blob(Size size) => Path()
      ..addOval(Offset.zero & size)
      ..addRect(Rect.fromLTWH(0, 0, size.width / 2, size.height / 2));
    for (final (name, off, shapes) in [
      ...apart,
      (
        'a panel, a button and an oval',
        0.12,
        [
          _placed(
            const Rect.fromLTWH(10, 10, 260, 180),
            shape: const LiquidRoundedSuperellipse.vertical(
              top: 38,
              bottom: 24,
            ),
          ),
          _placed(const Rect.fromLTWH(282, 20, 44, 44)),
          _placed(
            const Rect.fromLTWH(60, 200, 90, 50),
            shape: const LiquidOval(),
          ),
        ],
      ),
      (
        'turned and scaled ones',
        0.1,
        [
          _placed(left, turn: 0.3, scale: 1.1),
          _placed(
            const Rect.fromLTWH(130, 80, 90, 60),
            shape: const LiquidRoundedRectangle(radius: 16),
            turn: -0.2,
          ),
        ],
      ),
      // Its square corner comes back as round as two nodes make it.
      (
        'a path',
        0.45,
        [
          _placed(left),
          _placed(
            const Rect.fromLTWH(126, 40, 90, 90),
            shape: LiquidPathShape(blob),
          ),
        ],
      ),
    ]) {
      const blend = 30.0;
      final fusion = LiquidGlassFusion.of(shapes, blend: blend).single;
      expect(fusion.members, hasLength(shapes.length), reason: name);
      final distances = ShapeDistances([
        for (final shape in shapes) shape.rowForTest(blend),
      ]);
      var worst = 0.0;
      for (final at in _along(fusion.outline)) {
        distances.sampleUnion(fusion.members, at.dx, at.dy, blend);
        worst = math.max(worst, distances.distance.abs());
      }
      expect(worst, lessThan(off), reason: name);
    }
  });

  testWidgets('each shape colors its own part, and the parts mix between', (
    tester,
  ) async {
    const red = Color(0xFFFF0000);
    const blue = Color(0x800000FF);
    final fusion = LiquidGlassFusion.of([
      _placed(left),
      _placed(const Rect.fromLTWH(128, 60, 140, 60)),
    ], blend: 40).single;
    final colorAt = await _painted(tester, (canvas) {
      canvas
        ..saveLayer(null, Paint())
        ..drawPath(fusion.outline, Paint());
      fusion.paintColors(canvas, [red, blue], blendMode: BlendMode.srcIn);
      canvas.restore();
    });
    expect(colorAt(const Offset(50, 90)), isSameColorAs(red));
    expect(
      colorAt(const Offset(220, 90)),
      isSameColorAs(blue, threshold: 0.01),
    );
    final middle = colorAt(const Offset(124, 90));
    expect(middle.a, closeTo(0.75, 0.02));
    expect(middle.r / (middle.r + middle.b), closeTo(2 / 3, 0.03));
    // The layer holds the body alone.
    expect(colorAt(const Offset(124, 62)).a, 0);
    expect(colorAt(const Offset(290, 190)).a, 0);
  });

  testWidgets('what lies past a body takes the color of its nearest shape', (
    tester,
  ) async {
    final fusion = LiquidGlassFusion.of([
      _placed(const Rect.fromLTWH(100, 80, 40, 40)),
      _placed(const Rect.fromLTWH(150, 80, 40, 40)),
    ], blend: 20).single;
    final colorAt = await _painted(
      tester,
      (canvas) => fusion.paintColors(canvas, const [
        Color(0xFF00FF00),
        Color(0xFF0000FF),
      ]),
    );
    expect(colorAt(const Offset(1, 1)), isSameColorAs(const Color(0xFF00FF00)));
    expect(
      colorAt(const Offset(298, 198)),
      isSameColorAs(const Color(0xFF0000FF)),
    );
  });
}

extension on LiquidGlassPlacedShape {
  ShapeRow rowForTest(double blend) {
    final path = switch (shape) {
      final LiquidPathShape path => path.bodyIn(size),
      _ => null,
    };
    return ShapeRow.of(
      shape,
      size: size,
      center: MatrixUtils.transformPoint(transform, size.center(Offset.zero)),
      basis: shapeBasisOf(
        (point) => MatrixUtils.transformPoint(transform, point),
      )!,
      devicePixelRatio: 1,
      blend: blend,
      startsGroup: true,
      measured: path == null
          ? null
          : (field: path.fieldFusing(blend)!, bounds: path.bounds),
    );
  }
}
