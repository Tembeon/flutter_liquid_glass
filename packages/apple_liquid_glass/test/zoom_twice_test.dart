import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// Two zooms back one soon after the other: the upper page lands in a source on
// the lower page or sheet, which is on its way out itself.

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

Future<NavigatorState> _twoIn(
  WidgetTester tester, {
  required bool outOfBar,
  bool slidesFirst = false,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  final navigator = GlobalKey<NavigatorState>();
  final sources = [MotionSource(), MotionSource()];
  Widget page(int depth) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: Text('Depth $depth'),
      trailing: [
        if (outOfBar && depth == 1)
          GlassBarButton(
            label: Text('into $depth'),
            onPressed: () {},
            zoomSource: sources[depth],
          ),
      ],
    ),
    child: Column(
      children: [
        Text('page $depth'),
        const Spacer(),
        if (depth < (outOfBar ? 1 : 2))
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
        source: slidesFirst && depth == 1 ? null : sources[depth - 1],
      ),
    );
    await tester.settleMotion();
  }
  return navigator.currentState!;
}

void main() {
  for (final (what, outOfBar, gap) in [
    for (final gap in [1, 5, 13, 20]) ('card', false, gap),
    for (final gap in [1, 5, 13]) ('bar button', true, gap),
  ]) {
    testWidgets('two pages that zoom back $gap frames apart: the $what of the '
        'inner one goes with the page it stands on', (tester) async {
      final navigator = await _twoIn(tester, outOfBar: outOfBar);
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
          if (frame > (outOfBar ? 20 : 14)) {
            expect(card, lessThan(0.05), reason: 'frame $frame');
          }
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

  testWidgets('a page out of a bar button, popped with the page the button '
      'stands on, is gone as that one has slid out', (tester) async {
    final navigator = await _twoIn(tester, outOfBar: true, slidesFirst: true);
    final probe = GlassContinuityProbe(tester);
    navigator.pop();
    await probe.pump(5);
    navigator.pop();
    var last = 1.0;
    for (var frame = 0; frame < 90; frame++) {
      await probe.pump(1);
      final button = _shown(probe, 'into 1');
      // It takes the place of the page that zooms back for a moment more.
      if (frame > 1) {
        expect(button, lessThanOrEqualTo(last), reason: 'frame $frame');
      }
      if (frame > 20) expect(button, lessThan(0.05), reason: 'frame $frame');
      last = button;
    }
  });

  for (final (what, glass) in [('a card', false), ('a glass button', true)]) {
    for (final gap in [1, 5, 13]) {
      testWidgets('a page and the sheet under it, out of $what, that zoom back '
          '$gap frames apart: the card of the page goes with the content of '
          'the sheet', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final app = GlobalKey<NavigatorState>();
        final [outer, inner] = [MotionSource(), MotionSource()];
        await tester.pumpWidget(
          GlassTestApp(
            navigatorKey: app,
            home: Center(
              child: GlassZoomSource(
                source: outer,
                child: glass
                    ? GlassButton(onPressed: () {}, child: const Text('Open'))
                    : _card('Open'),
              ),
            ),
          ),
        );
        final navigator = app.currentState!;
        navigator.push<void>(
          glassSheetRoute<void>(
            context: navigator.context,
            source: outer,
            builder: (_) => Center(
              child: GlassZoomSource(source: inner, child: _card('into 1')),
            ),
          ),
        );
        await tester.settleMotion();
        navigator.push<void>(
          GlassPageRoute<void>(
            source: inner,
            builder: (_) => const ColoredBox(
              color: Color(0xFFFFFFFF),
              child: Center(child: Text('page 2')),
            ),
          ),
        );
        await tester.settleMotion();

        final probe = GlassContinuityProbe(tester);
        navigator.pop();
        await probe.pump(gap);
        navigator.pop();
        var last = 0.0;
        var falls = false;
        var most = 0.0;
        for (var frame = 0; frame < 90; frame++) {
          await probe.pump(1);
          final card = _shown(probe, 'into 1');
          if (falls) {
            expect(card, lessThanOrEqualTo(last), reason: 'frame $frame');
          }
          if (frame > 16) expect(card, lessThan(0.05), reason: 'frame $frame');
          falls = falls || card < last;
          last = card;
          most = math.max(most, card);
        }
        expect(most, greaterThan(0.4));
        expect(probe.takeJumps(), isEmpty);
        expect(_shown(probe, 'Open'), 1);
      });
    }
  }

  for (final (what, glass) in [('a card', false), ('a glass button', true)]) {
    for (final detent in [GlassSheetDetent.medium, GlassSheetDetent.large]) {
      for (final gap in [1, 5, 13]) {
        testWidgets('a sheet at the ${detent.isLarge ? 'large' : 'medium'} '
            'detent out of $what on a page, that zoom back $gap frames apart: '
            'the sheet goes with the page it lands on', (tester) async {
          GlassTestWindows.iPhone.apply(tester);
          final app = GlobalKey<NavigatorState>();
          final [outer, inner] = [MotionSource(), MotionSource()];
          await tester.pumpWidget(
            GlassTestApp(
              navigatorKey: app,
              home: Center(
                child: GlassZoomSource(source: outer, child: _card('Open')),
              ),
            ),
          );
          final navigator = app.currentState!;
          navigator.push<void>(
            GlassPageRoute<void>(
              source: outer,
              builder: (_) => ColoredBox(
                color: const Color(0xFFFFFFFF),
                child: Column(
                  children: [
                    const SizedBox(height: 460),
                    const Text('page 1'),
                    GlassZoomSource(
                      source: inner,
                      child: glass
                          ? GlassButton(
                              onPressed: () {},
                              child: const Text('into 1'),
                            )
                          : _card('into 1'),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.settleMotion();
          navigator.push<void>(
            glassSheetRoute<void>(
              context: navigator.context,
              source: inner,
              detents: [detent],
              builder: (_) => const Center(child: Text('sheet')),
            ),
          );
          await tester.settleMotion();

          final probe = GlassContinuityProbe(tester);
          navigator.pop();
          await probe.pump(gap);
          navigator.pop();
          var most = 0.0;
          var last = 1.0;
          for (var frame = 0; frame < 90; frame++) {
            await probe.pump(1);
            final into = _shown(probe, 'into 1');
            most = math.max(most, into);
            if (_shown(probe, 'page 1') < 0.02) {
              expect(into, lessThanOrEqualTo(last), reason: 'frame $frame');
              if (frame > 16) {
                expect(into, lessThan(0.05), reason: 'frame $frame');
              }
              last = into;
            }
          }
          expect(most, greaterThan(0));
          expect(probe.takeJumps(), isEmpty);
          expect(_shown(probe, 'Open'), 1);
        });
      }
    }
  }
}
