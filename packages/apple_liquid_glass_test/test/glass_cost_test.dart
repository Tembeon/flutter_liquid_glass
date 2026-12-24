import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';

void main() {
  final impeller = ui.ImageFilter.isShaderFilterSupported;

  Widget app(Widget overList) => WidgetsApp(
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
