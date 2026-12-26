import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart';

import 'path_outlines.dart';

/// How much of the box of [size] one of [a] and [b] fills and the other does
/// not.
double _apart(Path a, Path b, Size size) {
  var apart = 0;
  var all = 0;
  for (var y = 0.5; y < size.height; y++) {
    for (var x = 0.5; x < size.width; x++) {
      all++;
      if (a.contains(Offset(x, y)) != b.contains(Offset(x, y))) apart++;
    }
  }
  return apart / all;
}

double _areaOf(Path path, Size size) {
  var inside = 0;
  for (var y = 0.5; y < size.height; y++) {
    for (var x = 0.5; x < size.width; x++) {
      if (path.contains(Offset(x, y))) inside++;
    }
  }
  return inside.toDouble();
}

void main() {
  const size = Size(120, 90);
  const box = Rect.fromLTWH(0, 0, 120, 90);

  test('its outline is its path in the rect it is given', () {
    const shape = LiquidPathShape(bubblePath);
    final path = shape.getOuterPath(const Offset(10, 20) & size);
    expect(
      _apart(path.shift(const Offset(-10, -20)), bubblePath(size), size),
      0,
    );
  });

  test('two of one function are equal, and one of another is not', () {
    const shape = LiquidPathShape(bubblePath);
    // ignore: prefer_const_constructors, a second one is asked for.
    final same = LiquidPathShape(bubblePath);
    expect(same, shape);
    expect(same.hashCode, shape.hashCode);
    expect(const LiquidPathShape(starPath), isNot(shape));
    expect(shape.copyWith(side: const BorderSide()), isNot(shape));
  });

  test('a path a caller changes stays its own', () {
    const shape = LiquidPathShape(bubblePath);
    shape.getOuterPath(box).addRect(box);
    expect(_apart(shape.getOuterPath(box), bubblePath(size), size), 0);

    final kept = Path()..addOval(box);
    final ofKept = LiquidPathShape((_) => kept);
    final before = ofKept.bodyIn(size).path;
    kept.addRect(box);
    expect(_apart(before, Path()..addOval(box), size), 0);
  });

  test('glass of one outline and one size shares what was measured', () {
    final a = const LiquidPathShape(bubblePath).bodyIn(size);
    // ignore: prefer_const_constructors, a second one is asked for.
    final b = LiquidPathShape(bubblePath).bodyIn(size);
    expect(b.field, same(a.field));
    // A size that moving the glass rounded off is that size.
    expect(
      const LiquidPathShape(bubblePath).bodyIn(const Size(120 + 1e-9, 90)),
      same(a),
    );
    expect(
      const LiquidPathShape(bubblePath).bodyIn(const Size(121, 90)),
      isNot(same(a)),
    );
  });

  test('a path that encloses nothing measures nothing', () {
    for (final (name, path) in [
      ('empty', Path()),
      ('a point', Path()..moveTo(4, 4)),
      (
        'a line',
        Path()
          ..moveTo(4, 4)
          ..lineTo(40, 30),
      ),
    ]) {
      final shape = LiquidPathShape((_) => path);
      expect(shape.bodyIn(size).field, isNull, reason: name);
    }
    expect(const LiquidPathShape(bubblePath).bodyIn(Size.zero).field, isNull);
  });

  group('a morph', () {
    const bubble = LiquidPathShape(bubblePath);
    const star = LiquidPathShape(starPath);
    const ring = LiquidPathShape(ringPath);

    test('begins and ends as the shapes themselves', () {
      expect(ShapeBorder.lerp(bubble, star, 0), bubble);
      expect(ShapeBorder.lerp(bubble, star, 1), star);
      const oval = LiquidOval();
      expect(ShapeBorder.lerp(oval, star, 0), oval);
      expect(ShapeBorder.lerp(star, oval, 1), oval);
    });

    test('nears each end as it goes there, corners and all', () {
      for (final (from, to) in <(LiquidShape, LiquidShape)>[
        (bubble, star),
        (star, const LiquidOval()),
        (const LiquidRoundedSuperellipse(radius: 20), bubble),
        (ring, star),
        (bubble, ring),
      ]) {
        for (final (t, end) in [(1e-6, from), (1 - 1e-6, to)]) {
          final path = ShapeBorder.lerp(from, to, t)!.getOuterPath(box);
          expect(
            _apart(path, end.getOuterPath(box), size),
            lessThan(0.002),
            reason: '$from to $to at $t',
          );
        }
      }
    });

    test('moves a little each frame and stays one body', () {
      for (final (from, to) in [(bubble, star), (star, ring), (ring, bubble)]) {
        Path? last;
        final least =
            math.min(
              _areaOf(from.getOuterPath(box), size),
              _areaOf(to.getOuterPath(box), size),
            ) *
            0.6;
        for (var frame = 0; frame <= 40; frame++) {
          final path = ShapeBorder.lerp(
            from,
            to,
            frame / 40,
          )!.getOuterPath(box);
          if (last != null) {
            expect(
              _apart(last, path, size),
              lessThan(0.05),
              reason: '$from to $to, frame $frame',
            );
          }
          expect(_areaOf(path, size), greaterThan(least), reason: '$frame');
          last = path;
        }
      }
    });

    test('goes on from where another was stopped', () {
      final stopped = ShapeBorder.lerp(bubble, star, 0.4)!;
      final on = ShapeBorder.lerp(stopped, ring, 1e-6)!;
      expect(
        _apart(on.getOuterPath(box), stopped.getOuterPath(box), size),
        lessThan(0.002),
      );
    });

    test('stopped in every frame holds no more than its last stops', () {
      // As under a finger that has a card take another shape as it moves, in
      // a box that changes too: each frame then asked all those before it.
      var from = 0;
      Path begins(Size size) {
        from++;
        return bubblePath(size);
      }

      LiquidShape at = LiquidPathShape(begins);
      for (var frame = 0; frame < 60; frame++) {
        final box = Rect.fromLTWH(0, 0, 120 + frame / 8, 90);
        final before = at.getOuterPath(box);
        final to = frame.isEven ? star : const LiquidOval();
        at = ShapeBorder.lerp(at, to, 0.05)! as LiquidShape;
        final path = at.getOuterPath(box);
        expect(
          _apart(before, path, box.size),
          lessThan(0.05),
          reason: 'frame $frame',
        );
      }
      expect(from, lessThan(6));
    });

    test('is equal to one at the same place', () {
      expect(
        ShapeBorder.lerp(bubble, star, 0.5),
        ShapeBorder.lerp(bubble, star, 0.5),
      );
      expect(
        ShapeBorder.lerp(bubble, star, 0.5),
        isNot(ShapeBorder.lerp(bubble, star, 0.6)),
      );
    });
  });

  test('as a border it strokes its side inside, outside or across', () async {
    for (final (align, inside, outside) in [
      (BorderSide.strokeAlignInside, true, false),
      (BorderSide.strokeAlignCenter, true, true),
      (BorderSide.strokeAlignOutside, false, true),
    ]) {
      final recorder = ui.PictureRecorder();
      LiquidPathShape(
        (size) => Path()..addRect(Offset.zero & size),
        side: BorderSide(
          color: const Color(0xFFFF0000),
          width: 8,
          strokeAlign: align,
        ),
      ).paint(Canvas(recorder), const Rect.fromLTWH(20, 20, 60, 60));
      final image = await recorder.endRecording().toImage(100, 100);
      final bytes = (await image.toByteData())!;
      image.dispose();
      int alphaAt(int x, int y) => bytes.getUint8((y * 100 + x) * 4 + 3);
      expect(alphaAt(22, 50), inside ? 255 : 0, reason: '$align');
      expect(alphaAt(17, 50), outside ? 255 : 0, reason: '$align');
      expect(alphaAt(50, 50), 0);
      expect(alphaAt(8, 50), 0);
    }
  });
}
