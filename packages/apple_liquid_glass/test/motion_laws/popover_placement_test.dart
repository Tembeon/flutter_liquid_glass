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
        // Below a source over the room's top it stands right below that.
        final top = placement.arrowDirection == below && !c.overlap
            ? math.min(c.padding.top, c.source.bottom + 13)
            : c.padding.top;
        expect(
          content.top,
          greaterThanOrEqualTo(top - slack),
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
      bool sourceMoves = true,
      Size screen = _portrait,
      EdgeInsets padding = _portraitSafe,
    }) => placeShownPopover(
      shownOn: on,
      sourceMoves: sourceMoves,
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

    // The y of a 120 x 44 button in a page that scrolls, and where iOS 27.3 has
    // its popover then, 220 wide and 180 tall, in frames that follow.
    test('goes with a button that scrolls to the top as on iOS: squeezed to '
        '87 points above it, then whole below it and off the screen', () {
      const size = Size(220, 180);
      GlassPopoverArrowDirection? on;
      for (final (y, side, top, height) in [
        (300.0, above, 107.0, 180.0),
        (280.0, above, 87.0, 180.0),
        (255.3, above, 62.3, 180.0),
        (254.7, above, 62.0, 179.7),
        (220.0, above, 62.0, 145.0),
        (180.0, above, 62.0, 105.0),
        (164.0, above, 62.0, 89.0),
        (160.7, below, 217.7, 180.0),
        (150.0, below, 207.0, 180.0),
        (120.0, below, 177.0, 180.0),
        (40.7, below, 97.7, 180.0),
        (-0.3, below, 56.7, 180.0),
        (-47.3, below, 9.7, 180.0),
        (-148.7, below, -91.7, 180.0),
        (-1100.0, below, -1043.0, 180.0),
        (200.0, below, 257.0, 180.0),
        (240.0, below, 297.0, 180.0),
        (254.7, below, 311.7, 180.0),
        (255.3, above, 62.3, 180.0),
        (260.0, above, 67.0, 180.0),
      ]) {
        final placement = shown(size, Rect.fromLTWH(141, y, 120, 44), on);
        on = placement.arrowDirection;
        expect(on, side, reason: '$y');
        final Rect(:left, top: at, width: wide, height: tall) =
            placement.content;
        expect(left, 91);
        expect(at, closeTo(top, 0.05), reason: '$y');
        expect(wide, 220);
        expect(tall, closeTo(height, 0.05), reason: '$y');
      }
    });

    test('of any height leaves the place above its button at 87 points, and '
        'goes back where that holds it whole', () {
      for (final (height, last, first, back) in [
        (120.0, 162.3, 162.0, 195.0),
        (180.0, 164.0, 160.7, 255.0),
        (300.0, 163.0, 162.0, 375.0),
      ]) {
        GlassPopoverArrowDirection side(
          double y,
          GlassPopoverArrowDirection on,
        ) => shown(
          Size(220, height),
          Rect.fromLTWH(141, y, 120, 44),
          on,
        ).arrowDirection;
        expect(side(last, above), above, reason: '$height');
        expect(side(first, above), below, reason: '$height');
        expect(side(back - 0.3, below), below, reason: '$height');
        expect(side(back, below), above, reason: '$height');
      }
    });

    test('goes with a button that scrolls to the bottom as on iOS, as far as '
        '41 points from the edge of the screen, and stands whole there', () {
      const size = Size(220, 180);
      for (final (y, top) in [
        (800.0, 607.0),
        (845.0, 652.0),
        (850.0, 653.0),
        (874.0, 653.0),
        (1000.0, 653.0),
      ]) {
        final placement = shown(size, Rect.fromLTWH(141, y, 120, 44), above);
        expect(placement.arrowDirection, above, reason: '$y');
        expect(
          placement.content,
          Rect.fromLTWH(91, top, 220, 180),
          reason: '$y',
        );
      }
    });

    test('stays where it turned to, however its button trembles', () {
      const size = Size(240, 300);
      Rect at(double y) => Rect.fromLTWH(150, y, 102, 44);
      for (final size in [size, const Size(240, 60)]) {
        var side = shown(size, at(420), null).arrowDirection;
        final sides = [side];
        for (var y = 420.0; y > 62; y -= 1) {
          for (final by in const [0.0, 2.0, -2.0, 0.0]) {
            side = shown(size, at(y + by), side).arrowDirection;
            if (side != sides.last) sides.add(side);
          }
        }
        expect(sides, [above, below], reason: '$size');
      }
    });

    test('whose content or window changes leaves a side that cuts it for one '
        'that shows more of it, but not for a little more', () {
      const source = Rect.fromLTWH(150, 200, 102, 44);
      GlassPopoverArrowDirection side(double height, double bottom) => shown(
        Size(240, height),
        source,
        above,
        sourceMoves: false,
        padding: EdgeInsets.only(top: 62, bottom: bottom),
      ).arrowDirection;
      // Above the source there are 125 points for it.
      expect(side(125, 34), above);
      expect(side(130, 34), above);
      expect(side(140, 34), below);
      expect(side(140, 874 - 257 - 130), above);
    });

    test(
      'comes to stand whole in the window beside a source far out of it',
      () {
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
          final PopoverPlacement(:content) = shown(size, source, null);
          expect(content.size, size, reason: '$source');
          expect(room.expandToInclude(content), room, reason: '$source');
        }
      },
    );

    test('above or below a source that leaves the window stays whole in it, '
        'but below one past the top it leaves too', () {
      const size = Size(240, 160);
      final room = _portraitSafe.deflateRect(Offset.zero & _portrait);
      for (final source in const [
        Rect.fromLTWH(150, -900, 102, 44),
        Rect.fromLTWH(150, 1800, 102, 44),
        Rect.fromLTWH(-900, 400, 102, 44),
        Rect.fromLTWH(1300, 400, 102, 44),
      ]) {
        for (final on in const [above, below]) {
          final PopoverPlacement(:content, :arrowDirection) = shown(
            size,
            source,
            on,
          );
          expect(content.size, size, reason: '$source, shown on $on');
          if (arrowDirection == below && source.top < 0) {
            expect(content.top, source.bottom + 13);
          } else {
            expect(room.expandToInclude(content), room, reason: '$source $on');
          }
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
