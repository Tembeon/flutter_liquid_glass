import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

/// What the frames of a layout change draw, with [onLayout] hearing it.
Future<List<List<int>>> _frames(
  WidgetTester tester,
  ValueChanged<LayoutChange> onLayout, {
  required bool animated,
}) async {
  final screen = GlobalKey();
  Widget at(double width) => RepaintBoundary(
    key: screen,
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: MotionLayout(
          onLayout: onLayout,
          layoutBuilder: (context, children) => Row(children: children),
          children: [
            SizedBox(key: const ValueKey(0), width: width, height: 50),
            const SizedBox(
              key: ValueKey(1),
              width: 50,
              height: 50,
              child: ColoredBox(color: Color(0xFFFF0000)),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpWidget(at(50));
  await tester.pumpMotionFrames(5);
  if (animated) withSpring(Spring.snappy, () {});
  await tester.pumpWidget(at(300));
  final frames = <List<int>>[];
  for (var i = 0; i < 4; i++) {
    if (i > 0) await tester.pump(glassPumpStep);
    final boundary =
        screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData();
      image.dispose();
      return data!.buffer.asUint8List();
    });
    frames.add(bytes!);
  }
  await tester.pumpWidget(const SizedBox());
  return frames;
}

void main() {
  for (final animated in [true, false]) {
    testWidgets('a layout ${animated ? 'on a spring' : 'that jumps'} draws '
        'the same whose onLayout throws', (tester) async {
      final sound = await _frames(tester, (_) {}, animated: animated);
      final onError = FlutterError.onError;
      FlutterError.onError = (_) {};
      final List<List<int>> failing;
      try {
        failing = await _frames(
          tester,
          (_) => throw const InjectedError('layout'),
          animated: animated,
        );
      } finally {
        FlutterError.onError = onError;
      }
      for (var i = 0; i < sound.length; i++) {
        expect(failing[i], orderedEquals(sound[i]), reason: 'frame $i');
      }
    });
  }
}
