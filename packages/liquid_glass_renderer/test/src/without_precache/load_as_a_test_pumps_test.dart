@Tags(['alone'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

import '../shared.dart';

void main() {
  testWidgets('the first glass of a run draws in full once its test has '
      'pumped', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: regularGlass,
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(liquidGlassSupport.value, isA<LiquidGlassAvailableSupport>());
    expect(glassLayerOf(tester).attached, isTrue);
  }, skip: skipProperGlassTests);

  testWidgets(
    'a later test that waits for the load goes on',
    (tester) async {
      final support = await tester.runAsync(precacheLiquidGlass);
      expect(support, isA<LiquidGlassAvailableSupport>());
    },
    skip: skipProperGlassTests,
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
