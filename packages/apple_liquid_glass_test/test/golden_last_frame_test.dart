// Run with `flutter test --enable-impeller --enable-flutter-gpu`.
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// Keeps the pixels a golden is compared by.
final class _Keeping() extends GoldenFileComparator {
  final shots = <Uint8List>[];

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    shots.add(imageBytes);
    return true;
  }

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) async {}
}

Widget _screen(double width) => GlassTestApp(
  builder: (context, page) =>
      GlassRendererScope(renderer: const LiquidGlassRenderer(), child: page!),
  home: Stack(
    fit: StackFit.expand,
    children: [
      for (var i = 0; i < 12; i++)
        Positioned(
          left: i * 25,
          top: 0,
          bottom: 0,
          width: 12,
          child: const ColoredBox(color: Color(0xFF007AFF)),
        ),
      Center(
        child: TweenAnimationBuilder(
          tween: Tween(end: width),
          duration: const Duration(milliseconds: 100),
          builder: (context, width, _) => GlassSurface(
            child: SizedBox(width: width, height: 80),
          ),
        ),
      ),
    ],
  ),
);

void main() {
  testWidgets(
    'a golden shows the glass of the last frame, whose shape it changed',
    skip: !ui.ImageFilter.isShaderFilterSupported,
    (tester) async {
      tester.view
        ..physicalSize = const Size(300, 200)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final comparator = goldenFileComparator;
      final kept = goldenFileComparator = _Keeping();
      addTearDown(() => goldenFileComparator = comparator);
      final said = <String>[];
      final print = debugPrint;
      debugPrint = (message, {wrapWidth}) => said.add('$message');
      addTearDown(() => debugPrint = print);

      await tester.pumpWidget(_screen(120));
      await tester.expectGlassGolden(find.byType(GlassTestApp), 'first.png');
      // Its shape changes as the golden waits for the motion to rest.
      await tester.pumpWidget(_screen(200));
      await tester.expectGlassGolden(find.byType(GlassTestApp), 'moved.png');
      // Nothing changes any more: the geometry was drawn long ago.
      await tester.expectGlassGolden(find.byType(GlassTestApp), 'rested.png');
      debugPrint = print;
      expect(
        said.where((message) => message.contains('an image was taken')),
        isEmpty,
        reason: 'it takes the whole view, where such glass is right',
      );
      expect(kept.shots, hasLength(3));
      expect(kept.shots[1], isNot(kept.shots[0]));
      expect(kept.shots[1], kept.shots[2]);
    },
  );

  testWidgets(
    'a golden holds all of a page whose last frost lies in a frosted panel',
    skip: !ui.ImageFilter.isShaderFilterSupported,
    (tester) async {
      tester.view
        ..physicalSize = const Size(300, 200)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final comparator = goldenFileComparator;
      final kept = goldenFileComparator = _Keeping();
      addTearDown(() => goldenFileComparator = comparator);
      // Taken as Flutter takes an image, most of these came out with a hole on
      // Linux.
      for (var i = 0; i < 12; i++) {
        await tester.pumpWidget(_frostedPanel(left: 20.0 + i));
        await tester.expectGlassGolden(find.byType(GlassTestApp), '$i.png');
      }
      final lost = [
        for (final shot in kept.shots)
          await tester.runAsync(() => _seeThroughPixels(shot)),
      ];
      expect(lost, everyElement(0));
    },
  );
}

Widget _frostedPanel({required double left}) => GlassTestApp(
  builder: (context, page) =>
      GlassRendererScope(renderer: const LiquidGlassRenderer(), child: page!),
  home: Stack(
    children: [
      const Positioned.fill(child: ColoredBox(color: Color(0xFF007AFF))),
      Positioned(
        left: left,
        top: 40,
        width: 200,
        height: 120,
        child: const _Frost(
          child: Stack(
            alignment: Alignment.center,
            children: [
              GlassSurface(child: SizedBox(width: 120, height: 60)),
              _Frost(child: Text('Frosted')),
            ],
          ),
        ),
      ),
    ],
  ),
);

class const _Frost({required final Widget child}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ClipRect(
    child: BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
      child: child,
    ),
  );
}

Future<int> _seeThroughPixels(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  final bytes = (await image.toByteData())!;
  image.dispose();
  codec.dispose();
  return [
    for (var alpha = 3; alpha < bytes.lengthInBytes; alpha += 4)
      if (bytes.getUint8(alpha) != 255) alpha,
  ].length;
}
