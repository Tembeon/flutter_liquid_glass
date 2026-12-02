import 'dart:ui';

import 'package:apple_liquid_glass/kinesis/testing.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:flutter_test/flutter_test.dart';

// The simulator's text view: an iPhone 17 window 402 wide, line 1 of 22 pt
// text at y 207 - 235, its caret 2 x 28; the loupe's frames at 60 a second.
const _window = Rect.fromLTWH(0, 0, 402, 874);

Rect _caretAt(double x, {double top = 207}) => Rect.fromLTWH(x - 1, top, 2, 28);

TextLoupeMotion _loupe() =>
    TextLoupeMotion(clock: ManualMotionClock(frameRate: 60));

void main() {
  test('the loupe opens out of the caret: alpha replays the simulator '
      "frames to 0.01, and it rises to 75 above the line's centre at "
      '115 x 85, corner 42.5, magnifying 1.25', () {
    final loupe = _loupe()
      ..open(
        0,
        caret: _caretAt(90),
        point: const Offset(90, 221),
        bounds: _window,
      );
    expect(loupe.bodyAt(0), _caretAt(90));
    expect(loupe.opacityAt(0), 0);
    expect(loupe.zoomAt(0), TextLoupeMotion.zoomOut);
    expect(loupe.radiusAt(0), 1);
    // The simulator's first frame of the loupe draws it two frames into
    // its spring.
    const alpha = [0.10, 0.19, 0.29, 0.38, 0.47, 0.55, 0.62, 0.69, 0.74, 0.79];
    for (var i = 0; i < alpha.length; i++) {
      final t = (i + 2) / 60;
      loupe.advance(t);
      expect(loupe.opacityAt(t), closeTo(alpha[i], 0.01), reason: 'frame $i');
    }
    loupe.advance(0.33 + 1 / 60);
    expect(loupe.opacityAt(0.33 + 1 / 60), closeTo(0.97, 0.01));
    loupe.advance(2);
    final body = loupe.bodyAt(2);
    expect(body.center.dx, closeTo(90, 1e-6));
    expect(body.center.dy, closeTo(221 - 75, 0.01));
    expect(body.width, closeTo(115, 0.01));
    expect(body.height, closeTo(85, 0.01));
    expect(loupe.radiusAt(2), closeTo(42.5, 0.01));
    expect(loupe.opacityAt(2), closeTo(1, 0.002));
    expect(loupe.zoomAt(2), closeTo(1.25, 0.01));
    expect(loupe.focus, const Offset(90, 221));
  });

  test('the rise settles in about 0.35 s; it peaks 1.1 points past the lift '
      'where the simulator showed 2.2 (NEAR: the flex of its glass is not '
      'ported)', () {
    final loupe = _loupe()
      ..open(
        0,
        caret: _caretAt(90),
        point: const Offset(90, 221),
        bounds: _window,
      );
    var peak = double.infinity;
    for (var k = 1; k <= 60; k++) {
      final t = k / 60;
      loupe.advance(t);
      final y = loupe.bodyAt(t).center.dy;
      if (y < peak) peak = y;
    }
    loupe.advance(0.35);
    expect(loupe.bodyAt(0.35).center.dy, closeTo(146, 1));
    expect(146 - peak, closeTo(1.1, 0.1));
  });

  test('the loupe trails a moving caret about 0.1 s at 60 frames a second, '
      'and settles within a point 0.2 s after the caret stops', () {
    final loupe = TextLoupeMotion(clock: ManualMotionClock(frameRate: 60));
    const wide = Rect.fromLTWH(0, 0, 2000, 874);
    var x = 100.0;
    loupe.open(0, caret: _caretAt(x), point: Offset(x, 221), bounds: wide);
    var t = 0.0;
    for (var k = 1; k <= 120; k++) {
      t = k / 60;
      x += 200 / 60;
      loupe
        ..move(t, caret: _caretAt(x), point: Offset(x, 221))
        ..advance(t);
    }
    final behind = x - loupe.bodyAt(t).center.dx;
    expect(behind / 200, inInclusiveRange(0.09, 0.12));
    expect(loupe.bodyAt(t).center.dy, closeTo(146, 1e-6));
    loupe.advance(t + 0.2);
    expect(x - loupe.bodyAt(t + 0.2).center.dx, inInclusiveRange(0, 1));
    loupe.advance(t + 1);
    expect(loupe.bodyAt(t + 1).center.dx, closeTo(x, 0.1));
  });

  test('the loupe follows the finger, less where it stood from the caret '
      "at the open, along the caret's line, not the caret's steps from "
      'character to character', () {
    final loupe = _loupe()
      ..open(
        0,
        caret: _caretAt(90),
        point: const Offset(94, 230),
        bounds: _window,
      )
      ..move(0.1, caret: _caretAt(151), point: const Offset(154, 240));
    expect(loupe.focus, const Offset(150, 221));
    loupe
      ..move(0.2, caret: _caretAt(151, top: 235), point: const Offset(160, 262))
      ..advance(2);
    expect(loupe.focus, const Offset(156, 249));
    expect(
      loupe.bodyAt(2).center,
      offsetMoreOrLessEquals(const Offset(156, 249 - 75), epsilon: 0.01),
    );
  });

  test('the loupe stays 8 inside its bounds and magnifies about the point '
      'it stands over', () {
    final left = _loupe()
      ..open(
        0,
        caret: _caretAt(20),
        point: const Offset(20, 221),
        bounds: _window,
      );
    left.advance(1);
    expect(left.bodyAt(1).left, closeTo(8, 0.01));
    expect(left.focus, const Offset(8 + 115 / 2, 221));
    final right = _loupe()
      ..open(
        0,
        caret: _caretAt(395),
        point: const Offset(395, 221),
        bounds: _window,
      );
    right.advance(1);
    expect(right.bodyAt(1).right, closeTo(402 - 8, 0.01));
  });

  test('released, the loupe shrinks back into the caret on 1.0 / 0.23 and '
      'is gone; the simulator began its close about 0.05 s after the lift, '
      'not ported (NEAR: width 14 at +0.14 s where it showed 38)', () {
    final loupe = _loupe()
      ..open(
        0,
        caret: _caretAt(90),
        point: const Offset(90, 221),
        bounds: _window,
      );
    loupe
      ..advance(1)
      ..move(1, caret: _caretAt(120), point: const Offset(120, 221))
      ..advance(2)
      ..close(2);
    expect(loupe.isOpen, isFalse);
    expect(loupe.isShownAt(2), isTrue);
    // Past its start the close takes the simulator's widths: 38 and
    // alpha 0.32 at +0.14 s.
    loupe.advance(2.085);
    expect(loupe.bodyAt(2.085).width, closeTo(38, 2));
    expect(loupe.opacityAt(2.085), closeTo(0.32, 0.02));
    loupe.advance(2.14);
    expect(loupe.bodyAt(2.14).width, closeTo(14, 1));
    loupe.advance(3);
    expect(
      loupe.bodyAt(3),
      rectMoreOrLessEquals(_caretAt(120), epsilon: 0.01),
    );
    expect(loupe.opacityAt(3), closeTo(0, 0.002));
    expect(loupe.zoomAt(3), closeTo(TextLoupeMotion.zoomOut, 0.01));
    loupe.settle();
    expect(loupe.isShownAt(3), isFalse);
  });

  test('a caret that moves while the loupe opens leaves its opening shape '
      'where it started; it reopens from where its close is', () {
    final loupe = _loupe()
      ..open(
        0,
        caret: _caretAt(90),
        point: const Offset(90, 221),
        bounds: _window,
      );
    loupe
      ..advance(0.05)
      ..move(0.05, caret: _caretAt(150), point: const Offset(150, 221));
    final before = loupe.bodyAt(0.05);
    loupe.advance(0.05);
    expect(loupe.bodyAt(0.05), before);
    loupe
      ..advance(1)
      ..close(1)
      ..advance(1.05);
    final closing = loupe.bodyAt(1.05);
    loupe.open(
      1.05,
      caret: _caretAt(150),
      point: const Offset(150, 221),
      bounds: _window,
    );
    expect(loupe.bodyAt(1.05).center.dx, closeTo(closing.center.dx, 1e-6));
    expect(loupe.bodyAt(1.05).width, closeTo(closing.width, 1e-6));
  });

  test('a loupe that closes into a moved caret, or reopens at another '
      'caret while it closes, never jumps', () {
    final loupe = _loupe()
      ..open(
        0,
        caret: _caretAt(90),
        point: const Offset(90, 221),
        bounds: _window,
      );
    loupe
      ..advance(0.2)
      ..move(0.2, caret: _caretAt(120), point: const Offset(120, 221))
      ..advance(0.25);
    final open = loupe.bodyAt(0.25);
    loupe.close(0.25);
    expect(loupe.bodyAt(0.25), open);
    loupe.advance(0.3);
    final closing = loupe.bodyAt(0.3);
    loupe.open(
      0.3,
      caret: _caretAt(170),
      point: const Offset(170, 221),
      bounds: _window,
    );
    expect(loupe.bodyAt(0.3), closing);
    var last = closing;
    for (var t = 0.3 + 1 / 60; t < 1; t += 1 / 60) {
      loupe.advance(t);
      final body = loupe.bodyAt(t);
      expect((body.center - last.center).distance, lessThan(15));
      last = body;
    }
  });
}
