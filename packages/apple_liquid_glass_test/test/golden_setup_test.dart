import 'dart:convert';
import 'dart:io';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The app's bundle, with one font that draws no letter as a box: the Roboto
/// of the Flutter SDK that runs the test.
void _bundleRoboto() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final roboto = File(
    '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
    'material_fonts/Roboto-Regular.ttf',
  );
  const manifest =
      '[{"family":"Alarm Sans","fonts":[{"asset":"fonts/alarm.ttf"}]}]';
  binding.defaultBinaryMessenger.setMockMessageHandler('flutter/assets', (
    message,
  ) async {
    final key = utf8.decode(Uint8List.sublistView(message!));
    final bytes = switch (key) {
      'FontManifest.json' => utf8.encode(manifest),
      'fonts/alarm.ttf' => await roboto.readAsBytes(),
      _ => null,
    };
    return bytes == null ? null : ByteData.sublistView(bytes);
  });
}

double _widthOf(WidgetTester tester, String text, String family) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(fontFamily: family, fontSize: 20),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  addTearDown(painter.dispose);
  return painter.width;
}

void main() {
  _bundleRoboto();
  setUpGlassGoldens(
    window: GlassTestWindows.iPhoneLandscape,
    locale: const Locale('de', 'AT'),
  );

  final clocks = <MotionClock>{};
  for (final run in ['first', 'second']) {
    testWidgets('one line gives the $run test its window, locale, fonts and a '
        'fresh clock, and takes the banner off', (tester) async {
      const window = GlassTestWindows.iPhoneLandscape;
      expect(tester.view.physicalSize, window.size * window.devicePixelRatio);
      expect(tester.platformDispatcher.locale, const Locale('de', 'AT'));
      expect(clocks.add(MotionClock.instance), isTrue);
      await tester.pumpWidget(const GlassTestApp(home: Text('Home')));
      expect(
        MediaQuery.of(tester.element(find.text('Home'))).padding,
        window.padding,
      );
      expect(find.byType(CheckedModeBanner), findsNothing);
      expect(
        _widthOf(tester, 'iii', 'Alarm Sans'),
        lessThan(_widthOf(tester, 'iii', 'Unbundled') / 2),
        reason: 'the font of the bundle, not a box a letter',
      );
      // The second test starts from none of this.
      GlassTestWindows.iPadFull.apply(tester);
    });
  }

  testWidgets('GlassTestApp draws with the renderer it is given, what a page '
      'presents too', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        renderer: const FakeGlassRenderer(),
        home: const Text('Home'),
      ),
    );
    final alert = showGlassAlert(
      context: navigator.currentContext!,
      title: const Text('Snooze?'),
      actions: const [GlassAlertAction(value: 'OK', child: Text('OK'))],
    );
    await tester.settleMotion();
    for (final shown in ['Home', 'Snooze?']) {
      expect(
        GlassRendererScope.of(tester.element(find.text(shown))),
        isA<FakeGlassRenderer>(),
      );
    }
    await tester.pickGlassAlertAction('OK');
    await alert;
  });
}
