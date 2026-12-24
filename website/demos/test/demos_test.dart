import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/registry.g.dart';
import 'package:glass_docs_demos/script.dart';
import 'package:glass_docs_demos/src/record/stage_demo.dart';
import 'package:glass_docs_demos/src/stage/demo.dart';
import 'package:glass_docs_demos/src/stage/host.dart';

import '../record/registry.g.dart';
import 'src/takes.dart';

const _fps = 30;

// Body text of 53 points for 17, the last of iOS's sizes.
const _largestText = 53 / 17;

/// The cards of a grouped list are white in light, so they show only on a
/// page of the grouped background, or of a color of its own.
void _expectCardsShow(WidgetTester tester, String id) {
  for (final list in find.byType(GlassListSection).evaluate()) {
    if ((list.widget as GlassListSection).layout == GlassListLayout.plain) {
      continue;
    }
    final page = list.findAncestorWidgetOfExactType<GlassPageScaffold>();
    if (page == null) continue;
    expect(page.backgroundColor, isNotNull, reason: '$id has cards on white');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadFonts();
    drawOnlyWhatIsRead();
  });

  test('every script has its demo', () {
    expect(scripts.keys.toSet().difference(demos.keys.toSet()), isEmpty);
  });

  for (final MapEntry(key: id, value: demo) in demos.entries) {
    testWidgets('$id has its room on a phone', (tester) async {
      const width = 350.0;
      final Size(width: wide, :height) = demo.size;
      final least = demo.frame == DemoFrame.phone
          ? wide
          : math.min(demo.narrowest * demo.zoom, wide);
      tester.view.physicalSize = Size(
        width,
        math.min(height, width * height / least),
      );
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(DemoHost(demo: demo));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 6));
    });
    if (demo.frame == DemoFrame.phone) {
      testWidgets('$id has its room at the largest text', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = _largestText;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final script = scripts[id] ?? const Script(seconds: 0);
        try {
          final player = await stageDemo(
            tester,
            demo: demo,
            script: Script(seconds: script.seconds, steps: script.steps),
            brightness: Brightness.light,
            fps: _fps,
            density: 1,
          );
          for (var frame = 0; frame <= script.seconds * _fps; frame++) {
            try {
              await player.play(frame);
              // ignore: avoid_catching_errors, the player's own answer
            } on StateError {
              // What the script taps next may stand off the page now, which
              // scrolls.
            }
            await tester.pump(const Duration(microseconds: 1000000 ~/ _fps));
            _expectCardsShow(tester, id);
          }
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 6));
        } finally {
          debugDisableShadows = true;
        }
      });
    }
    for (final brightness in Brightness.values) {
      testWidgets('$id plays in ${brightness.name}', (tester) async {
        final script = scripts[id] ?? const Script(seconds: 0);
        final player = await stageDemo(
          tester,
          demo: demo,
          script: script,
          brightness: brightness,
          fps: _fps,
          density: 1,
        );
        // Put back whatever a script throws, or every test after it fails.
        try {
          for (var frame = 0; frame <= script.seconds * _fps; frame++) {
            await player.play(frame);
            await tester.pump(const Duration(microseconds: 1000000 ~/ _fps));
          }
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 6));
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}
