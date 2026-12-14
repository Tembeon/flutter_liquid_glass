// Every conformance entry under every Dynamic Type size and every trait
// GlassTraitsOverrideData carries (the kit's GlassAccessibilitySettings.all):
// it builds without an error or an overflow, presents what it presents, and
// keeps its tap targets and labels. Reduce Transparency runs on liquid glass,
// the renderer that draws it.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conformance/harness.dart';
import 'conformance/registry.dart';

/// Pairs of entry and setting that fail today, with why; a pair listed here
/// that passes fails too, so the list only shrinks.
const _known = <String, String>{};

void main() {
  setUp(MotionClock.debugReset);

  // A reference control that fails checks on purpose proves the checks,
  // not the settings.
  for (final entry in registry.where((entry) => entry.fails.isEmpty)) {
    for (final setting in GlassAccessibilitySettings.all) {
      final key = '${entry.id} @ ${setting.name}';
      testWidgets(key, (tester) async {
        final reason = await _run(tester, entry, setting);
        final known = _known[key];
        if (known == null && reason != null) fail(reason);
        if (known != null && reason == null) {
          fail('passes now: drop it from _known ($known)');
        }
      });
    }
  }
}

Future<String?> _run(
  WidgetTester tester,
  Entry entry,
  GlassAccessibilitySetting setting,
) async {
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) => errors.add(reasonOf(details.exception));
  final handle = tester.ensureSemantics();
  try {
    final transparency = setting.traits.reduceTransparency ?? false;
    final probe = await pumpEntry(
      tester,
      entry,
      wrap: setting.wrap,
      renderer: transparency
          ? const LiquidGlassRenderer()
          : const FlatGlassRenderer(),
    );
    final context = tester.element(subject);
    final traits = GlassTraits.of(context);
    if (MediaQuery.textScalerOf(context) !=
            TextScaler.linear(setting.textScale) ||
        Directionality.of(context) != setting.direction ||
        traits.brightness != (setting.traits.brightness ?? Brightness.light) ||
        traits.highContrast != (setting.traits.highContrast ?? false) ||
        traits.reduceTransparency != transparency) {
      errors.add('the entry is not under ${setting.name}');
    }
    if (entry.presents) await present(tester, entry, probe);
    for (final guideline in [
      labeledTapTargetGuideline,
      iOSTapTargetGuideline,
    ]) {
      final result = await guideline.evaluate(tester);
      if (!result.passed) errors.add(result.reason!.split('\n').first);
    }
  } on Object catch (error) {
    errors.add(reasonOf(error));
  } finally {
    try {
      await tester.pumpWidget(const SizedBox());
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
    } on Object catch (error) {
      errors.add(reasonOf(error));
    }
    FlutterError.onError = previous;
    handle.dispose();
  }
  return errors.firstOrNull;
}
