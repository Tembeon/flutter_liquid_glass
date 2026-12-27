import 'dart:convert';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/src/windows.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/rendering.dart'
    show debugResetLiquidGlass;

/// Sets a test file up for goldens of an app, in one line at the top of its
/// `main`, or of the `testExecutable` of its `flutter_test_config.dart`:
///
/// ```dart
/// void main() {
///   setUpGlassGoldens(window: GlassTestWindows.iPhone);
///
///   testWidgets('the alarms page', (tester) async {
///     await tester.pumpWidget(const GlassTestApp(home: AlarmPage()));
///     await tester.expectGlassGolden(
///       find.byType(AlarmPage),
///       'goldens/alarms.png',
///     );
///   });
/// }
/// ```
///
/// Before the first test it
///
///  * loads every font the app bundles, its packages' icon fonts among them,
///    so text and icons in them are drawn as letters and glyphs. Text in the
///    system's font, which a test does not have, stays a box a letter;
///  * loads the glass (`precacheGlass`), which a golden of liquid glass waits
///    for;
///  * takes the debug banner off.
///
/// Before each test it starts a fresh motion clock (`MotionClock.debugReset`),
/// has liquid glass draw as if no test had drawn any before
/// (`debugResetLiquidGlass`), lays the view out as [window] where one is given
/// ([GlassTestWindow.apply]) and gives the platform the [locale], which an app
/// that pumps its own shell picks its language by. The last two reset at the
/// test's end.
///
/// A picture is the same in every run where the screen is, the test alone or
/// after others: a date it reads
/// from `DateTime.now` is the app's to give it. How the glass draws is the
/// scope's: flat in a `GlassTestApp` unless its `renderer` says otherwise.
///
/// See also:
///
///  * `GlassTester.expectGlassGolden`, which takes the golden.
void setUpGlassGoldens({GlassTestWindow? window, Locale? locale}) {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final banner = WidgetsApp.debugAllowBannerOverride;
  setUpAll(() async {
    WidgetsApp.debugAllowBannerOverride = false;
    await _loadBundledFonts();
    await precacheGlass();
  });
  tearDownAll(() => WidgetsApp.debugAllowBannerOverride = banner);
  setUp(() {
    MotionClock.debugReset();
    debugResetLiquidGlass();
    final platform = binding.platformDispatcher;
    if (window != null) layOutAs(window, platform.implicitView!);
    if (locale != null) {
      platform
        ..localeTestValue = locale
        ..localesTestValue = [locale];
      addTearDown(() {
        platform
          ..clearLocaleTestValue()
          ..clearLocalesTestValue();
      });
    }
  });
}

// The fonts of the app's bundle, which the engine loads from it on a device
// and leaves out under a test.
Future<void> _loadBundledFonts() async {
  final families = jsonDecode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<Object?>;
  for (final family in families.cast<Map<String, Object?>>()) {
    final loader = FontLoader(family['family']! as String);
    final fonts = family['fonts']! as List<Object?>;
    for (final font in fonts.cast<Map<String, Object?>>()) {
      loader.addFont(rootBundle.load(font['asset']! as String));
    }
    await loader.load();
  }
}
