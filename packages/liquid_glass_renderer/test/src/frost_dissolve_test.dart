import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/painting/frost_dissolve.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_backdrop_effect.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';

void main() {
  test('a frost dissolves smoothly between its rows, top or bottom', () {
    const down = FrostDissolve(100, 140);
    expect(down.at(90), 1);
    expect(down.at(100), 1);
    expect(down.at(120), closeTo(0.5, 1e-9));
    expect(down.at(140), 0);
    expect(down.at(150), 0);
    // No slope where it starts or ends, so no line shows there.
    expect(down.at(100.5), closeTo(1, 1e-4));
    expect(down.at(139.5), closeTo(0, 1e-4));
    const up = FrostDissolve(140, 100);
    expect(up.at(150), 1);
    expect(up.at(110), closeTo(1 - down.at(110), 1e-9));
  });

  test('a frost with no rows is whole everywhere and stays so mapped', () {
    expect(FrostDissolve.none.at(0), 1);
    expect(FrostDissolve.none.at(-500), 1);
    expect(FrostDissolve.none.mapped(40, 3).isNone, isTrue);
  });

  test('a frost with a floor keeps that much of itself past where it '
      'dissolves, on the same ease, and keeps it mapped', () {
    const down = FrostDissolve(100, 140, floor: 0.25);
    expect(down.at(90), 1);
    expect(down.at(120), closeTo(0.25 + 0.75 * 0.5, 1e-9));
    expect(down.at(140), 0.25);
    expect(down.at(500), 0.25);
    expect(down.mapped(-20, 2), const FrostDissolve(160, 240, floor: 0.25));
    expect(down, isNot(const FrostDissolve(100, 140)));
  });

  test('rows map to the pixels of a copy', () {
    expect(
      const FrostDissolve(100, 140).mapped(-20, 2),
      const FrostDissolve(160, 240),
    );
  });

  test('the blurs of a frost mix to the variance its mask asks, whatever it '
      'keeps where it is gone', () {
    const tapers = [
      LiquidGlassFrostTaper.followsMask,
      LiquidGlassFrostTaper(
        atZero: 0.1,
        atQuarter: 0.4,
        atHalf: 0.7,
        atThreeQuarters: 0.9,
      ),
    ];
    for (final taper in tapers) {
      for (final fadesOut in [false, true]) {
        for (var floor = 0.0; floor < 1; floor += 0.05) {
          final frost = FrostDissolve(
            100,
            140,
            floor: floor,
            taper: taper,
            fadesOut: fadesOut,
          );
          for (final most in [2, 3, 4]) {
            final stops = frost.blurStops(most: most);
            final reason = '$taper $floor $fadesOut $most $stops';
            expect(stops.length, lessThanOrEqualTo(most), reason: reason);
            expect(stops.last, 1, reason: reason);
            for (var i = 1; i < stops.length; i++) {
              expect(stops[i], greaterThan(stops[i - 1]), reason: reason);
            }
            final least = taper.at(floor);
            if (!fadesOut && least > 0) {
              expect(stops.first, least, reason: reason);
            }
            for (var row = 90.0; row < 150; row += 0.5) {
              final mask = frost.at(row);
              if (fadesOut && mask < bandFadeMask) continue;
              var variance = 0.0;
              for (final (i, stop) in stops.indexed) {
                final share = frost.blurShareAt(stops, i, mask);
                variance += (stop * stop - variance) * share;
              }
              final asked = max(
                taper.at(mask),
                fadesOut ? 0.0 : stops.first,
              );
              expect(
                variance,
                closeTo(asked * asked, 1e-9),
                reason: '$reason $row',
              );
            }
          }
        }
      }
    }
  });

  test('rows moved are a move of what they were, by that much alone', () {
    const rows = FrostDissolve(100, 140, floor: 0.25);
    final moved = rows.movedBy(7.3);
    expect(moved.whole, closeTo(107.3, 1e-5));
    expect(moved.gone, closeTo(147.3, 1e-5));
    expect(moved.isMoveOf(rows, 7.3), isTrue);
    expect(moved.isMoveOf(rows, 7), isFalse);
    expect(const FrostDissolve(107, 141).isMoveOf(rows, 7), isFalse);
    expect(const FrostDissolve(107, 147).isMoveOf(rows, 7), isFalse);
    expect(FrostDissolve.none.movedBy(7), FrostDissolve.none);
    expect(FrostDissolve.none.isMoveOf(FrostDissolve.none, 7), isTrue);
    expect(rows.isMoveOf(FrostDissolve.none, 0), isFalse);
    expect(
      FrostDissolve(rows.whole, FrostDissolve.none.gone).isNone,
      isFalse,
    );
  });
}
