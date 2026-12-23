import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

import '../shared.dart';

void main() {
  testWidgets('a glass starts to load full glass in a test that ends before '
      'it has', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: regularGlass,
      ),
    );
    expect(liquidGlassSupport.value, isA<LiquidGlassPendingSupport>());
  }, skip: skipProperGlassTests);

  testWidgets(
    'a later test loads it all the same',
    (tester) async {
      final support = await tester.runAsync(precacheLiquidGlass);
      expect(support, isA<LiquidGlassAvailableSupport>());
      expect(liquidGlassSupport.value, support);
    },
    skip: skipProperGlassTests,
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
