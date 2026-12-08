// Every conformance entry under every Dynamic Type size and every
// accessibility setting iOS has: it builds without an error or an overflow,
// presents what it presents, and keeps its tap targets and labels.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conformance/harness.dart';
import 'conformance/registry.dart';

/// The Dynamic Type sizes besides Large, as the body style's size over
/// Large's 17 points.
const _sizes = {
  'xSmall': 14 / 17,
  'small': 15 / 17,
  'medium': 16 / 17,
  'xLarge': 19 / 17,
  'xxLarge': 21 / 17,
  'xxxLarge': 23 / 17,
  'AX1': 28 / 17,
  'AX2': 33 / 17,
  'AX3': 40 / 17,
  'AX4': 47 / 17,
  'AX5': 53 / 17,
};

/// One setting of the matrix.
typedef _Setting = ({
  double textScale,
  Brightness brightness,
  TextDirection direction,
  GlassTraitsOverrideData traits,
});

final _settings = <String, _Setting>{
  for (final MapEntry(key: name, value: scale) in _sizes.entries)
    name: (
      textScale: scale,
      brightness: Brightness.light,
      direction: TextDirection.ltr,
      traits: const GlassTraitsOverrideData(),
    ),
  'Bold Text': (
    textScale: 1.0,
    brightness: Brightness.light,
    direction: TextDirection.ltr,
    traits: const GlassTraitsOverrideData(boldText: true),
  ),
  'Increase Contrast': (
    textScale: 1.0,
    brightness: Brightness.light,
    direction: TextDirection.ltr,
    traits: const GlassTraitsOverrideData(highContrast: true),
  ),
  'Reduce Transparency': (
    textScale: 1.0,
    brightness: Brightness.light,
    direction: TextDirection.ltr,
    traits: const GlassTraitsOverrideData(reduceTransparency: true),
  ),
  'Button Shapes': (
    textScale: 1.0,
    brightness: Brightness.light,
    direction: TextDirection.ltr,
    traits: const GlassTraitsOverrideData(showBorders: true),
  ),
  'elevated': (
    textScale: 1.0,
    brightness: Brightness.light,
    direction: TextDirection.ltr,
    traits: const GlassTraitsOverrideData(
      interfaceLevel: GlassInterfaceLevel.elevated,
    ),
  ),
  'dark': (
    textScale: 1.0,
    brightness: Brightness.dark,
    direction: TextDirection.ltr,
    traits: const GlassTraitsOverrideData(),
  ),
  'right to left': (
    textScale: 1.0,
    brightness: Brightness.light,
    direction: TextDirection.rtl,
    traits: const GlassTraitsOverrideData(),
  ),
  'AX5 bold dark right to left': (
    textScale: 53 / 17,
    brightness: Brightness.dark,
    direction: TextDirection.rtl,
    traits: const GlassTraitsOverrideData(boldText: true, highContrast: true),
  ),
};

/// Pairs of entry and setting that fail today, with why; a pair listed here
/// that passes fails too, so the list only shrinks.
const _known = <String, String>{};

void main() {
  setUp(MotionClock.debugReset);

  // A reference control that fails checks on purpose proves the checks,
  // not the settings.
  for (final entry in registry.where((entry) => entry.fails.isEmpty)) {
    for (final MapEntry(key: name, value: setting) in _settings.entries) {
      final key = '${entry.id} @ $name';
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
  _Setting setting,
) async {
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) => errors.add(reasonOf(details.exception));
  final handle = tester.ensureSemantics();
  try {
    final probe = await pumpEntry(
      tester,
      entry,
      brightness: setting.brightness,
      direction: setting.direction,
      textScale: setting.textScale,
      traits: setting.traits,
    );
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
