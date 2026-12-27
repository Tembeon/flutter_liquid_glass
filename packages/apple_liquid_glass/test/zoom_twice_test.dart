import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// Two zooms back one soon after the other: the upper page lands in a source on
// the lower one, which is on its way out itself.

Widget _card(String text) => SizedBox(
  width: 180,
  height: 110,
  child: ColoredBox(
    color: const Color(0xFF305070),
    child: Center(child: Text(text)),
  ),
);

// The opacity [text] is drawn at in the frame on screen, 0 where it is not.
double _shown(GlassContinuityProbe probe, String text) => probe.drawn
    .where((line) => line.startsWith('"$text"'))
    .map(
      (line) => double.parse(
        RegExp(r'opacity ([\d.]+)').firstMatch(line)!.group(1)!,
      ),
    )
    .fold(0, (most, opacity) => opacity > most ? opacity : most);

Future<NavigatorState> _twoIn(WidgetTester tester) async {
  GlassTestWindows.iPhone.apply(tester);
  final navigator = GlobalKey<NavigatorState>();
  final sources = [MotionSource(), MotionSource()];
  Widget page(int depth) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(title: Text('Depth $depth')),
    child: Column(
      children: [
        Text('page $depth'),
        const Spacer(),
        if (depth < 2)
          GlassZoomSource(source: sources[depth], child: _card('into $depth')),
        const Spacer(),
      ],
    ),
  );
  await tester.pumpWidget(
    GlassTestApp(
      home: Navigator(
        key: navigator,
        onGenerateInitialRoutes: (_, _) => [
          GlassPageRoute<void>(builder: (_) => page(0)),
        ],
      ),
    ),
  );
  for (final depth in [1, 2]) {
    navigator.currentState!.push<void>(
      GlassPageRoute<void>(
        builder: (_) => page(depth),
        source: sources[depth - 1],
      ),
    );
    await tester.settleMotion();
  }
  return navigator.currentState!;
}

void main() {
  for (final gap in [1, 5, 13, 20]) {
    testWidgets('two pages that zoom back $gap frames apart: the card of the '
        'inner one goes with the page it stands on', (tester) async {
      final navigator = await _twoIn(tester);
      final probe = GlassContinuityProbe(tester);
      navigator.pop();
      await probe.pump(gap);
      navigator.pop();
      var last = 1.0;
      var goneWith = false;
      for (var frame = 0; frame < 90; frame++) {
        await probe.pump(1);
        final card = _shown(probe, 'into 1');
        if (_shown(probe, 'page 1') < 0.02) {
          expect(card, lessThanOrEqualTo(last), reason: 'frame $frame');
          if (frame > 14) expect(card, lessThan(0.05), reason: 'frame $frame');
          last = card;
          goneWith = true;
        }
      }
      expect(goneWith, isTrue);
      expect(last, 0);
      expect(probe.takeJumps(), isEmpty);
      expect(find.text('page 0'), findsOneWidget);
    });
  }
}
