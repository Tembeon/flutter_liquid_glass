// What a screen reader is told of live glass on the move: where it rests, not
// each frame on the way.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

void main() {
  testWidgets('live glass that moves is read once, where it rests', (
    tester,
  ) async {
    const shape = LiquidRoundedSuperellipse(radius: 20);
    LiquidGlassShapeFrame at(double x) => LiquidGlassShapeFrame(
      shape: shape,
      rect: Rect.fromLTWH(x, 0, 80, 40),
    );
    final frame = ValueNotifier(at(0));
    addTearDown(frame.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LiquidGlassLayer(
          child: Align(
            alignment: Alignment.topLeft,
            child: LiquidGlass.live(
              frame: frame,
              child: Semantics(
                container: true,
                label: 'moves',
                child: const SizedBox(width: 80, height: 40),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 10));
    var updates = 0;
    void count() => updates++;
    final semantics = tester.binding.renderViews.single.owner!.semanticsOwner!
      ..addListener(count);
    addTearDown(() => semantics.removeListener(count));
    for (var i = 1; i <= 20; i++) {
      tester.binding.scheduleFrameCallback((_) {
        frame.value = at(i.toDouble());
        if (i < 20) tester.binding.scheduleFrame();
      });
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(updates, 1);
    final node = tester.getSemantics(find.bySemanticsLabel('moves'));
    expect(
      node.transform!.getTranslation().x,
      20 * tester.view.devicePixelRatio,
    );
  });
}
