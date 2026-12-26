import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// Notes the top of [place] each time it paints.
class _Painter(
  final ValueListenable<Rect> place,
  final List<double> painted, {
  super.repaint,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => painted.add(place.value.top);

  @override
  bool shouldRepaint(_Painter oldDelegate) => false;
}

void main() {
  testWidgets("a painter given a value's inFrame paints what the frame's "
      'layout made of it, one given the value itself a frame later', (
    tester,
  ) async {
    final motion = LayoutMotion();
    const b = ValueKey('b');
    final place = motion.select(
      (motion) => motion.contains(b) ? motion.item(b).rect : Rect.zero,
    );
    final above = ValueNotifier<double>(20);
    addTearDown(above.dispose);
    final inFrame = <double>[];
    final late = <double>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            for (final (painted, repaint) in [
              (inFrame, place.inFrame),
              (late, place),
            ])
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _Painter(place, painted, repaint: repaint),
                  ),
                ),
              ),
            ValueListenableBuilder(
              valueListenable: above,
              builder: (context, above, _) => MotionLayout(
                motion: motion,
                layoutBuilder: (context, children) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: children,
                ),
                children: [
                  SizedBox(key: const ValueKey('a'), height: above),
                  const SizedBox(key: b, width: 100, height: 30),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(inFrame.last, 20);
    expect(late.last, 20);
    late.clear();
    above.value = 50;
    await tester.pump();
    expect(inFrame.last, 50);
    expect(late, isEmpty);
    await tester.pump();
    expect(late, [50]);
  });

  testWidgets('a merge of values heard in the frame is heard in it too', (
    tester,
  ) async {
    final value = MotionValue<double>(0);
    final merged = Listenable.merge([value.inFrame, ValueNotifier(0).inFrame]);
    var heard = 0;
    void listener() => heard++;
    merged.addListener(listener);
    value.snap(value.clock.now, 1);
    await tester.pump();
    expect(heard, greaterThan(0));
    merged.removeListener(listener);
    heard = 0;
    value.snap(value.clock.now, 2);
    await tester.pump();
    expect(heard, 0);
  });

  test('a listenable that is no motion is heard as it is', () {
    final notifier = ValueNotifier(0);
    addTearDown(notifier.dispose);
    expect(notifier.inFrame, same(notifier));
  });
}
