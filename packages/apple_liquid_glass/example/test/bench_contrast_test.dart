import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:apple_liquid_glass_example/app.dart';
import 'package:apple_liquid_glass_example/backdrop.dart';
import 'package:apple_liquid_glass_example/components/alert_page.dart';
import 'package:apple_liquid_glass_example/components/bench.dart';
import 'package:apple_liquid_glass_example/components/surface_page.dart';
import 'package:apple_liquid_glass_example/components/tab_bar_page.dart';
import 'package:apple_liquid_glass_example/components/toast_page.dart';
import 'package:apple_liquid_glass_example/settings.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// The panel of a component's page is glass, and most of the pages stand on a
// photo: what the panel says has to read over it, and so does a label on
// glass. The text is the solid blocks
// flutter_tester draws, read against the glass right around them.

double _contrast(double a, double b) =>
    (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);

Future<double> _contrastOf(WidgetTester tester, Finder text) async {
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  final rect = tester.getRect(text).inflate(_around);
  final inside = <double>[];
  final around = <double>[];
  await tester.runAsync(() async {
    final image = await layer.toImage(rect);
    final bytes = (await image.toByteData())!;
    final (width, height) = (image.width, image.height);
    image.dispose();
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final at = (y * width + x) * 4;
        final edge = math.min(
          math.min(x, width - 1 - x),
          math.min(y, height - 1 - y),
        );
        (edge < _around - 1 ? around : inside).add(
          Color.fromARGB(
            255,
            bytes.getUint8(at),
            bytes.getUint8(at + 1),
            bytes.getUint8(at + 2),
          ).computeLuminance(),
        );
      }
    }
  });
  around.sort();
  final glass = around[around.length ~/ 2];
  final contrasts = [for (final one in inside) _contrast(one, glass)]..sort();
  // Most of the text's block, whatever a pixel at its edge mixes.
  return contrasts[contrasts.length * 7 ~/ 10];
}

const _around = 3.0;

void main() {
  for (final brightness in Brightness.values) {
    for (final (page, wallpaper) in const [
      (AlertPage(), Wallpaper.alpine),
      (ToastPage(), Wallpaper.dunes),
      (TabBarPage(), Wallpaper.aurora),
    ]) {
      testWidgets('what the panel says reads over ${wallpaper.name} in '
          '${brightness.name}', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        tester.view.devicePixelRatio = 1;
        // Tall enough for the panel's first cards to clear its lower edge.
        tester.view.physicalSize = const Size(402, 1400);
        await tester.pumpWidget(
          GalleryApp(
            settings: GallerySettings(brightness: brightness),
            home: page,
          ),
        );
        await tester.runAsync(
          () => precacheImage(
            wallpaper.image,
            tester.element(find.byWidgetPredicate((w) => w is BenchPage)),
          ),
        );
        await tester.settleMotion();
        final bench = tester.widget<BenchPage>(
          find.byWidgetPredicate((w) => w is BenchPage),
        );
        for (final said in [bench.summary, bench.levels.first.title]) {
          expect(
            await _contrastOf(tester, find.text(said)),
            greaterThanOrEqualTo(4.5),
            reason: said,
          );
        }
      }, skip: !ui.ImageFilter.isShaderFilterSupported);
    }

    testWidgets('a label on regular glass reads over the photo in '
        '${brightness.name}', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(402, 874);
      await tester.pumpWidget(
        GalleryApp(
          settings: GallerySettings(brightness: brightness),
          home: const SurfacePage(),
        ),
      );
      await tester.runAsync(
        () => precacheImage(
          Wallpaper.coast.image,
          tester.element(find.byType(SurfacePage)),
        ),
      );
      await tester.settleMotion();
      expect(
        await _contrastOf(tester, find.text('Glass').first),
        // Text of 20 semibold is large: 3 is enough for it.
        greaterThanOrEqualTo(brightness == Brightness.light ? 4.5 : 3),
      );
    }, skip: !ui.ImageFilter.isShaderFilterSupported);
  }
}
