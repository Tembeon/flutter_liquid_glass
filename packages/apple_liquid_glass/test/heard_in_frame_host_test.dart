import 'dart:typed_data';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _side = 100;

// The first line of pixels [boundary] shows red in, in the middle.
Future<int> _top(WidgetTester tester, Finder boundary) async {
  final image = tester
      .renderObject<RenderRepaintBoundary>(boundary)
      .toImageSync();
  late ByteData pixels;
  await tester.runAsync(() async {
    pixels = (await image.toByteData())!;
  });
  image.dispose();
  for (var y = 0; y < _side; y++) {
    if (pixels.getUint8((y * _side + _side ~/ 2) * 4) > 128) return y;
  }
  return _side;
}

void main() {
  testWidgets('a clip to a body the layout moves is cut anew in that frame', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 400);
    addTearDown(tester.view.reset);
    final motion = LayoutMotion();
    final frame = motion.select(
      (motion) => GlassFrame(
        shape: const LiquidRoundedRectangle(radius: 0),
        rect: motion.contains(const ValueKey('b'))
            ? motion.item(const ValueKey('b')).rect
            : null,
      ),
    );
    final above = ValueNotifier<double>(20);
    addTearDown(above.dispose);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: GlassTestScope(
          child: Align(
            alignment: Alignment.topLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RepaintBoundary(
                  key: boundary,
                  child: SizedBox.square(
                    dimension: _side.toDouble(),
                    child: GlassClip.live(
                      frame: frame,
                      child: const ColoredBox(color: Color(0xFFFF0000)),
                    ),
                  ),
                ),
                SizedBox(
                  width: _side.toDouble(),
                  child: ValueListenableBuilder(
                    valueListenable: above,
                    builder: (context, above, _) => MotionLayout(
                      motion: motion,
                      layoutBuilder: (context, children) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: children,
                      ),
                      children: [
                        SizedBox(key: const ValueKey('a'), height: above),
                        const SizedBox(
                          key: ValueKey('b'),
                          width: 100,
                          height: 30,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(await _top(tester, find.byKey(boundary)), 20);
    above.value = 50;
    await tester.pump();
    expect(await _top(tester, find.byKey(boundary)), 50);
  });
}
