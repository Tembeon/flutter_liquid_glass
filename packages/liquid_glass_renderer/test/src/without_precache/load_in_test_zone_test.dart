@Tags(['alone'])
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

import '../shared.dart';

void main() {
  testWidgets('a test starts to load full glass and ends before it has', (
    tester,
  ) async {
    // In the order declared nothing has loaded yet; in another one another test
    // may have finished it.
    unawaited(precacheLiquidGlass());
  }, skip: skipProperGlassTests);

  testWidgets('the glass of a later test loads it all the same', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: regularGlass,
      ),
    );
    await tester.pump();
    expect(liquidGlassSupport.value, isA<LiquidGlassAvailableSupport>());
  }, skip: skipProperGlassTests);

  testWidgets(
    'a later test that waits for it goes on',
    (tester) async {
      final support = await tester.runAsync(precacheLiquidGlass);
      expect(support, isA<LiquidGlassAvailableSupport>());
      expect(liquidGlassSupport.value, support);
    },
    skip: skipProperGlassTests,
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
