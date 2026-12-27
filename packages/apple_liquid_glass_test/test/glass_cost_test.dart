import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart'
    show precacheLiquidGlass;

void main() {
  final impeller = ui.ImageFilter.isShaderFilterSupported;

  Widget app(Widget overList, {Widget? comes}) => WidgetsApp(
    color: const Color(0xFF000000),
    pageRouteBuilder: <T>(settings, builder) =>
        GlassPageRoute<T>(builder: builder, settings: settings),
    builder: (context, page) => GlassScope(child: page!),
    home: Stack(
      children: [
        ListView.builder(
          itemBuilder: (_, i) => Container(
            height: 60,
            color: i.isEven ? const Color(0xFF884422) : const Color(0xFFEEEEEE),
          ),
        ),
        Center(child: overList),
        if (comes != null) Align(alignment: Alignment.topLeft, child: comes),
      ],
    ),
  );

  Future<GlassCost> scroll(WidgetTester tester) => tester.watchGlassCost(
    // Beside the button in the list's middle, which would take the touch.
    () => tester.dragFrom(const Offset(400, 500), const Offset(0, -200)),
  );

  Widget button() => GlassButton(onPressed: () {}, child: const Text('Go'));

  testWidgets('a button over a list takes one read of it', (tester) async {
    await tester.pumpWidget(app(button()));
    final cost = await scroll(tester);
    expect(cost.reads, 1, reason: '$cost');
    expect(cost.backdropReads, 0, reason: '$cost');
    expect(cost.passes, inInclusiveRange(1, 4), reason: '$cost');
    expect('$cost', contains('passes ${cost.passes}/'));
    expect(debugLiquidGlassReadsCopies, isFalse, reason: 'put back');
  }, skip: !impeller);

  testWidgets('a turned one takes the whole screen', (tester) async {
    await tester.pumpWidget(app(Transform.rotate(angle: 0.2, child: button())));
    final cost = await scroll(tester);
    expect(cost.backdropReads, 1, reason: '$cost');
    expect('$cost', contains('turned'));
  }, skip: !impeller);

  testWidgets('glass at rest takes no pass in the frame where other glass '
      'comes, as on a device', (tester) async {
    final gap = ValueNotifier<double>(10);
    addTearDown(gap.dispose);
    final comes = ValueNotifier(false);
    addTearDown(comes.dispose);
    // The surface rests over a button whose read the islands share. They move,
    // so its geometry is drawn in every frame.
    await tester.pumpWidget(
      app(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 290,
              child: ValueListenableBuilder(
                valueListenable: gap,
                builder: (context, value, _) => GlassContainer(
                  spacing: 40,
                  child: Column(
                    children: [
                      const GlassIsland(
                        child: SizedBox(width: 200, height: 60),
                      ),
                      SizedBox(height: value),
                      const GlassIsland(
                        child: SizedBox(width: 200, height: 60),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Stack(
              alignment: Alignment.center,
              children: [
                button(),
                const GlassSurface(child: SizedBox(width: 200, height: 160)),
              ],
            ),
          ],
        ),
        comes: ValueListenableBuilder(
          valueListenable: comes,
          builder: (context, value, _) => value
              ? Stack(
                  alignment: Alignment.center,
                  children: [
                    for (var side = 160.0; side > 40; side -= 40)
                      GlassSurface(child: SizedBox.square(dimension: side)),
                  ],
                )
              : const SizedBox(),
        ),
      ),
    );
    await tester.runAsync(precacheLiquidGlass);
    Future<void> move(int frames) async {
      for (var i = 0; i < frames; i++) {
        gap.value = 10 + (gap.value - 9) % 20;
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    final cost = await tester.watchGlassCost(() async {
      await move(20);
      comes.value = true;
      await move(10);
    });
    // The passes of the glass that came, or of the surface at first.
    expect(cost.passes, 3, reason: '$cost');
  }, skip: !impeller);

  testWidgets('a cost nobody measured fails', (tester) async {
    await tester.pumpWidget(GlassTestApp(home: button()));
    await expectLater(
      tester.watchGlassCost(() async {}),
      throwsA(
        isA<TestFailure>().having(
          (failure) => failure.message,
          'message',
          contains(impeller ? 'draw glass flat' : '--enable-impeller'),
        ),
      ),
    );
  });
}
