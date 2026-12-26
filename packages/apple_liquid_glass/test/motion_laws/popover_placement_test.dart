import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion_laws/popover_motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _portrait = Size(402, 874);
const _portraitSafe = EdgeInsets.only(top: 62, bottom: 34);

PopoverPlacement _place(
  Size size,
  Rect source, {
  Size screen = _portrait,
  EdgeInsets padding = _portraitSafe,
  TextDirection textDirection = TextDirection.ltr,
  bool overlap = false,
}) => placePopover(
  size: size,
  source: source,
  screen: screen,
  padding: padding,
  textDirection: textDirection,
  canOverlapSource: overlap,
);

Rect _mirrored(Rect rect, double width) => Rect.fromLTRB(
  width - rect.right,
  rect.top,
  width - rect.left,
  rect.bottom,
);

void main() {
  const above = GlassPopoverArrowDirection.down;
  const below = GlassPopoverArrowDirection.up;
  const rightOf = GlassPopoverArrowDirection.left;
  const leftOf = GlassPopoverArrowDirection.right;

  group('the side of the source that leaves the popover most of its area', () {
    GlassPopoverArrowDirection side(Size size, Rect source) =>
        _place(size, source).arrowDirection;

    test('a 240 x 160 popover leaves the side of a 102 x 44 source for the '
        'place above it at 56 from the edge, and below it at 41', () {
      const size = Size(240, 160);
      for (final (y, vertical, from) in [
        (400.0, above, 56.0),
        (100.0, below, 41.0),
      ]) {
        Rect at(double x) => Rect.fromLTWH(x, y, 102, 44);
        expect(side(size, at(from - 1)), rightOf, reason: '$vertical');
        expect(side(size, at(from)), vertical);
        expect(side(size, _mirrored(at(from), 402)), vertical);
        expect(side(size, _mirrored(at(from - 1), 402)), leftOf);
      }
    });

    test('a 320 x 300 popover stands beside a 44 x 44 button as far as 82 '
        'from the edge', () {
      const size = Size(320, 300);
      Rect at(double x) => Rect.fromLTWH(x, 400, 44, 44);
      for (var x = 37.0; x <= 82; x++) {
        expect(side(size, at(x)), rightOf, reason: '$x');
      }
      expect(side(size, at(83)), above);
      expect(side(size, at(275)), above);
      for (var x = 276.0; x <= 321; x++) {
        expect(side(size, at(x)), leftOf, reason: '$x');
      }
    });

    test('in landscape the popover stands above its source and reaches the '
        "safe area's edge", () {
      final placement = _place(
        const Size(240, 160),
        const Rect.fromLTWH(643.33, 258.67, 102, 44),
        screen: const Size(874, 402),
        padding: const EdgeInsets.only(left: 62, right: 62, bottom: 21),
      );
      expect(placement.arrowDirection, above);
      expect(placement.content.left, closeTo(572, 0.01));
      expect(placement.content.top, closeTo(85.67, 0.01));
    });
  });

  group('wherever its source is, a popover', () {
    // Windows from a phone to a tablet, sources on and off them, contents
    // from a tip to a page.
    Iterable<
      ({
        Size size,
        Rect source,
        Size screen,
        EdgeInsets padding,
        bool overlap,
      })
    >
    cases() sync* {
      final random = math.Random(27);
      double within(double low, double high) =>
          low + random.nextDouble() * (high - low);
      for (var i = 0; i < 20000; i++) {
        final (screen, safe) = switch (random.nextInt(4)) {
          0 => (_portrait, _portraitSafe),
          1 => (
            const Size(874, 402),
            const EdgeInsets.fromLTRB(62, 0, 62, 21),
          ),
          2 => (const Size(1024, 768), const EdgeInsets.fromLTRB(0, 24, 0, 20)),
          _ => (Size(within(200, 1400), within(200, 1400)), EdgeInsets.zero),
        };
        final keyboard = random.nextInt(4) == 0 ? screen.height * 0.4 : 0.0;
        final source = Size(within(1, 200), within(1, 120));
        yield (
          size: Size(within(40, 500), within(30, 900)),
          source:
              Offset(
                within(0, math.max(0, screen.width - source.width)),
                within(0, math.max(0, screen.height - source.height)),
              ) &
              source,
          screen: screen,
          padding: safe.copyWith(bottom: math.max(safe.bottom, keyboard)),
          overlap: random.nextBool(),
        );
      }
    }

    test('stays in the room, no larger than asked, its arrow clear of its '
        'corners', () {
      for (final c in cases()) {
        final placement = _place(
          c.size,
          c.source,
          screen: c.screen,
          padding: c.padding,
          overlap: c.overlap,
        );
        final content = placement.content;
        const slack = 1e-6;
        final reason = '$c $placement';
        final left = math.max(10, c.padding.left);
        final right = c.screen.width - math.max(10, c.padding.right);
        expect(
          content.left,
          greaterThanOrEqualTo(left - slack),
          reason: reason,
        );
        expect(content.right, lessThanOrEqualTo(right + slack), reason: reason);
        expect(
          content.top,
          greaterThanOrEqualTo(c.padding.top - slack),
          reason: reason,
        );
        expect(
          content.bottom,
          lessThanOrEqualTo(c.screen.height - c.padding.bottom + slack),
          reason: reason,
        );
        expect(content.width, inInclusiveRange(0, c.size.width + slack));
        expect(content.height, inInclusiveRange(0, c.size.height + slack));
        final (low, high) = switch (placement.arrowDirection) {
          above || below => (content.left, content.right),
          rightOf || leftOf => (content.top, content.bottom),
        };
        final clear = math.min(49, (high - low) / 2) - slack;
        // The arrow leaves the source only where no place its corners allow
        // is on it.
        final (near, far) = switch (placement.arrowDirection) {
          above || below => (c.source.left, c.source.right),
          rightOf || leftOf => (c.source.top, c.source.bottom),
        };
        if (low + clear <= far && high - clear >= near) {
          expect(
            placement.arrowCenter,
            inInclusiveRange(near - 1e-3, far + 1e-3),
            reason: reason,
          );
        }
        expect(
          placement.arrowCenter,
          inInclusiveRange(low + clear, high - clear),
          reason: reason,
        );
      }
    });

    test('as tall as the room stands beside its source, however the heights '
        'round', () {
      for (var height = 300.0; height < 400; height += 0.7) {
        final placement = placePopover(
          size: Size(320, height - (24.1 + 20.3)),
          source: Rect.fromLTWH(400, height / 2 - 22, 100, 44),
          screen: Size(1024, height),
          padding: const EdgeInsets.only(top: 24.1, bottom: 20.3),
        );
        expect(placement.arrowDirection, rightOf);
        expect(placement.content.left, 513, reason: '$height');
      }
    });

    test('mirrors right to left', () {
      for (final c in cases()) {
        final ltr = _place(
          c.size,
          c.source,
          screen: c.screen,
          padding: c.padding,
          overlap: c.overlap,
        );
        final rtl = _place(
          c.size,
          _mirrored(c.source, c.screen.width),
          screen: c.screen,
          padding: c.padding,
          textDirection: TextDirection.rtl,
          overlap: c.overlap,
        );
        final reason = '$c $ltr $rtl';
        expect(rtl.arrowDirection, switch (ltr.arrowDirection) {
          rightOf => leftOf,
          leftOf => rightOf,
          final vertical => vertical,
        }, reason: reason);
        final back = _mirrored(rtl.content, c.screen.width);
        expect(
          (back.topLeft - ltr.content.topLeft).distance,
          lessThan(1e-6),
          reason: reason,
        );
        expect(
          (back.bottomRight - ltr.content.bottomRight).distance,
          lessThan(1e-6),
          reason: reason,
        );
      }
    });

    test('keeps its side while the source moves, or the window is resized, '
        'between two sides that hold as much of it', () {
      // Scrolled past every fraction of a point where above, beside and
      // below all hold it.
      final scrolled = {
        for (var y = 240.0; y < 510; y += 0.1)
          _place(
            const Size(240, 160.3),
            Rect.fromLTWH(290.7, y, 87.1, 43.3),
            screen: const Size(1024, 768),
          ).arrowDirection,
      };
      expect(scrolled, {above});
      // Centered in a window whose sides both cut it.
      final resized = {
        for (var width = 380.0; width < 430; width += 0.1)
          _place(
            const Size(300, 700),
            Rect.fromLTWH(width / 2 - 21.85, 428, 43.7, 44),
            screen: Size(width, 874),
          ).arrowDirection,
      };
      expect(resized, {rightOf});
    });

    test('turns over once, at most, on a way across the window', () {
      for (final size in const [Size(240, 160), Size(320, 300)]) {
        for (final y in const [100.0, 400.0, 750.0]) {
          final sides = <GlassPopoverArrowDirection>[];
          for (var x = 0.0; x <= 358; x += 0.25) {
            final side = _place(
              size,
              Rect.fromLTWH(x, y, 44, 44),
            ).arrowDirection;
            if (sides.lastOrNull != side) sides.add(side);
          }
          expect(sides, hasLength(3), reason: '$size at $y: $sides');
          expect(sides.first, rightOf);
          expect(sides.last, leftOf);
        }
      }
    });
    test('glides on its side: a point of the source moves no edge of it by '
        'more than two', () {
      final random = math.Random(4);
      for (final c in cases().take(1200)) {
        final step = Offset.fromDirection(random.nextDouble() * 2 * math.pi);
        for (final edge in GlassPopoverArrowDirection.values) {
          Rect? last;
          for (var i = 0; i < 40; i++) {
            final content = placePopover(
              size: c.size,
              source: c.source.shift(step * i.toDouble()),
              screen: c.screen,
              padding: c.padding,
              permittedArrowDirections: {edge},
              canOverlapSource: c.overlap,
            ).content;
            if (last != null) {
              for (final moved in [
                content.left - last.left,
                content.top - last.top,
                content.right - last.right,
                content.bottom - last.bottom,
              ]) {
                expect(moved.abs(), lessThan(2 + 1e-6), reason: '$edge $c $i');
              }
            }
            last = content;
          }
        }
      }
    });
  });

  group('an open popover', () {
    PopoverPlacement shown(
      Size size,
      Rect source,
      GlassPopoverArrowDirection? on, {
      Size screen = _portrait,
      EdgeInsets padding = _portraitSafe,
    }) => placeShownPopover(
      shownOn: on,
      size: size,
      source: source,
      screen: screen,
      padding: padding,
      textDirection: TextDirection.ltr,
      permittedArrowDirections: GlassPopoverArrowDirection.any,
      canOverlapSource: false,
    );

    test(
      'starts on the measured side and keeps it while it holds it whole',
      () {
        const size = Size(240, 160);
        Rect at(double x) => Rect.fromLTWH(x, 400, 102, 44);
        expect(shown(size, at(56), null).arrowDirection, above);
        for (var x = 56.0; x >= 0; x--) {
          final placement = shown(size, at(x), above);
          expect(placement.arrowDirection, above, reason: '$x');
          expect(placement.content.size, size);
        }
      },
    );

    test('leaves a side that cuts it for one that shows more of it, and does '
        'not tremble back', () {
      const size = Size(240, 300);
      Rect at(double y) => Rect.fromLTWH(150, y, 102, 44);
      var side = shown(size, at(420), null).arrowDirection;
      expect(side, above);
      final sides = [side];
      // Up the screen, a tremble of two points at every step.
      for (var y = 420.0; y > 62; y -= 1) {
        for (final by in const [0.0, 2.0, -2.0, 0.0]) {
          side = shown(size, at(y + by), side).arrowDirection;
          if (side != sides.last) sides.add(side);
        }
      }
      expect(sides, [above, below]);
    });

    test('stands whole in the window beside a source far out of it, also where '
        'its side was the one that has no room left', () {
      const size = Size(240, 160);
      final room = _portraitSafe.deflateRect(Offset.zero & _portrait);
      for (final source in const [
        Rect.fromLTWH(150, -900, 102, 44),
        Rect.fromLTWH(150, 1800, 102, 44),
        Rect.fromLTWH(-900, 400, 102, 44),
        Rect.fromLTWH(1300, 400, 102, 44),
        Rect.fromLTWH(-900, -900, 102, 44),
        Rect.fromLTWH(1300, 1800, 102, 44),
      ]) {
        for (final on in [null, ...GlassPopoverArrowDirection.values]) {
          final PopoverPlacement(:content) = shown(size, source, on);
          expect(content.size, size, reason: '$source, shown on $on');
          expect(room.expandToInclude(content), room, reason: '$source $on');
        }
      }
    });

    test('never swings between two sides on a straight way, wherever it '
        'goes', () {
      final random = math.Random(8);
      for (var i = 0; i < 3000; i++) {
        final size = Size(
          60 + random.nextDouble() * 400,
          40 + random.nextDouble() * 700,
        );
        final step = Offset.fromDirection(random.nextDouble() * 2 * math.pi);
        final from = Offset(
          random.nextDouble() * 340,
          random.nextDouble() * 820,
        );
        final sides = <GlassPopoverArrowDirection>[];
        for (var k = 0; k < 300; k++) {
          final source = (from + step * k.toDouble()) & const Size(62, 44);
          final side = shown(
            size,
            source,
            sides.lastOrNull,
          ).arrowDirection;
          if (sides.lastOrNull != side) sides.add(side);
        }
        expect(sides.toSet(), hasLength(sides.length), reason: '$size $sides');
      }
    });
  });
}
