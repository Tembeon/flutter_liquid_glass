// Run with `flutter test --enable-impeller --enable-flutter-gpu`.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

import 'shared.dart';

const _side = 80.0;
const _glass = Size(60, 44);

const _tints = {
  'blue': Color(0xFF0088FF),
  'red': Color(0xFFFF383C),
  'yellow': Color(0xFFFFCC00),
  'grey': Color(0xFF8E8E93),
};

class _Glass extends StatelessWidget {
  const _Glass({
    required this.settings,
    required this.data,
    required this.page,
    required this.tint,
  });

  final LiquidGlassSettings settings;
  final LiquidGlassThemeData data;
  final Color page;
  final Color tint;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: LiquidGlassTheme(
      data: data,
      child: ColoredBox(
        color: page,
        child: Center(
          child: LiquidGlassLayer(
            settings: settings,
            child: LiquidGlass(
              shape: const LiquidRoundedSuperellipse(radius: 22),
              tint: tint,
              child: SizedBox.fromSize(size: _glass),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  Future<List<int>> middleOf(WidgetTester tester, Widget glass) async {
    final image = await pumpViewImage(tester, glass);
    final (:r, :g, :b, a: _) = image.rgbaAt(_side ~/ 2, _side ~/ 2);
    return [r, g, b];
  }

  for (final (name, settings, brightness, page) in const [
    (
      'light glass over a white page',
      LiquidGlassSettings.ios27Regular(),
      Brightness.light,
      Color(0xFFFFFFFF),
    ),
    (
      'dark glass over a black page',
      LiquidGlassSettings.ios27Regular(),
      Brightness.dark,
      Color(0xFF000000),
    ),
    (
      'clear glass over grey',
      LiquidGlassSettings.ios27Clear(),
      Brightness.light,
      Color(0xFF808080),
    ),
  ]) {
    for (final (setting, data) in [
      ('', LiquidGlassThemeData(brightness: brightness)),
      (
        ' with Increase Contrast',
        LiquidGlassThemeData(brightness: brightness, highContrast: true),
      ),
      (
        ' with Reduce Transparency',
        LiquidGlassThemeData(brightness: brightness, reduceTransparency: true),
      ),
    ]) {
      testWidgets('fake $name$setting takes the tint full glass does', (
        tester,
      ) async {
        useView(tester, const Size.square(_side), pixelRatio: 1);
        for (final MapEntry(key: color, value: tint) in _tints.entries) {
          Widget glass(LiquidGlassFallback fallback) => _Glass(
            settings: settings,
            data: data.copyWith(
              fallback: fallback,
              standIn: LiquidGlassStandIn.fake,
            ),
            page: page,
            tint: tint,
          );
          final full = await middleOf(
            tester,
            glass(LiquidGlassFallback.whereUnavailable),
          );
          final fake = await middleOf(
            tester,
            glass(LiquidGlassFallback.always),
          );
          final worst = [
            for (var c = 0; c < 3; c++) (full[c] - fake[c]).abs(),
          ].reduce(math.max);
          expect(
            worst,
            lessThanOrEqualTo(2),
            reason: '$color: full $full, fake $fake',
          );
        }
      }, skip: skipProperGlassTests);
    }
  }
}
