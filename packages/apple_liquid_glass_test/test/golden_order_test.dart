import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Keeps the pictures the goldens would be compared with.
final class _Pictures() extends GoldenFileComparator {
  final taken = <Uint8List>[];

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    taken.add(imageBytes);
    return true;
  }

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) =>
      compare(imageBytes, golden);
}

Widget _page({required int islands}) => GlassTestApp(
  renderer: const LiquidGlassRenderer(),
  home: Stack(
    children: [
      for (var i = 0; i < 40; i++)
        Positioned(
          left: 0,
          right: 0,
          top: i * 22,
          height: 11,
          child: ColoredBox(color: Color(0xFF000000 + i * 0x061309)),
        ),
      GlassContainer(
        spacing: 24,
        child: Stack(
          children: [
            for (var i = 0; i < islands; i++)
              Positioned(
                left: 24.3 + (i % 5) * 61.7,
                top: 142.1 + (i ~/ 5) * 63.4,
                child: GlassIsland(
                  id: i,
                  child: SizedBox(width: 40.0 + i % 3 * 7.3, height: 48),
                ),
              ),
          ],
        ),
      ),
    ],
  ),
);

void main() {
  setUpGlassGoldens(window: GlassTestWindows.iPhone);

  final pictures = _Pictures();
  final comparator = goldenFileComparator;
  setUp(() => goldenFileComparator = pictures);
  tearDown(() => goldenFileComparator = comparator);

  for (final (name, islands) in [
    ('a picture of liquid glass', 4),
    ('a picture of much more of it', 40),
    ('the first picture after that is the same to the bit', 4),
  ]) {
    testWidgets(name, (tester) async {
      await tester.pumpWidget(_page(islands: islands));
      await tester.expectGlassGolden(find.byType(Stack).first, 'page.png');
      if (islands == 4) expect(pictures.taken.last, pictures.taken.first);
    }, skip: !ui.ImageFilter.isShaderFilterSupported);
  }
}
