import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/registry.g.dart';
import 'package:glass_docs_demos/src/record/stage_demo.dart';
import 'package:glass_docs_demos/src/stage/host.dart';

void main() {
  testWidgets('the sheet of the map rests as tall as its search field at every '
      'text size', (tester) async {
    await tester.runAsync(loadFonts);
    tester.view
      ..physicalSize = const Size(402, 874)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final scale in [1.0, 28 / 17, 53 / 17]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await tester.pumpWidget(
        DemoHost(key: ValueKey(scale), demo: demos['apps/map_sheet']!),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Search the town'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'text at $scale');
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
  });
}
