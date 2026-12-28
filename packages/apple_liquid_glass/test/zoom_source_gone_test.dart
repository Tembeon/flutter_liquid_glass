import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A page or a sheet that goes back into a source which nothing shows any more,
// as a row that is taken out of its list: it lands whole where that was.

Widget _opened(BuildContext _) => const ColoredBox(
  color: Color(0xFFF0E0D0),
  child: Center(child: Text('opened')),
);

Widget _card(MotionSource source, {bool glass = false}) => GlassZoomSource(
  source: source,
  child: glass
      ? GlassButton(onPressed: () {}, child: const Text('source'))
      : const SizedBox(
          width: 180,
          height: 110,
          child: ColoredBox(
            color: Color(0xFF305070),
            child: Text('source'),
          ),
        ),
);

Route<void> _sheet(
  BuildContext context,
  MotionSource source, {
  GlassSheetDetent detent = GlassSheetDetent.large,
}) => glassSheetRoute<void>(
  context: context,
  source: source,
  detents: [detent],
  builder: _opened,
);

final _presentations =
    <(String, bool, Route<void> Function(BuildContext, MotionSource))>[
      (
        'a page',
        false,
        (_, source) => GlassPageRoute<void>(source: source, builder: _opened),
      ),
      (
        'a full screen page',
        false,
        (_, source) =>
            glassFullScreenRoute<void>(source: source, builder: _opened),
      ),
      ('a sheet', false, _sheet),
      (
        'a sheet at the medium detent',
        false,
        (context, source) =>
            _sheet(context, source, detent: GlassSheetDetent.medium),
      ),
      ('a sheet out of glass', true, _sheet),
    ];

// How much of [text] the frame on screen shows, 0 where it draws none.
double _shown(GlassContinuityProbe probe, String text) => probe.drawn
    .where((line) => line.startsWith('"$text"'))
    .map(
      (line) => double.parse(
        RegExp(r'opacity ([\d.]+)').firstMatch(line)!.group(1)!,
      ),
    )
    .fold(0, (most, opacity) => opacity > most ? opacity : most);

// What [open] shows out of a card, which is gone once [stands] says so, and
// where that stood.
Future<(NavigatorState, Rect)> _pumped(
  WidgetTester tester, {
  required ValueNotifier<bool> stands,
  required bool glass,
  required Route<void> Function(BuildContext, MotionSource) open,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  final source = MotionSource();
  final app = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    GlassTestApp(
      navigatorKey: app,
      home: Align(
        alignment: const Alignment(0, -0.5),
        child: ValueListenableBuilder(
          valueListenable: stands,
          builder: (_, shows, _) =>
              shows ? _card(source, glass: glass) : const SizedBox(),
        ),
      ),
    ),
  );
  final navigator = app.currentState!;
  final stood = source.geometry!.rect;
  unawaited(navigator.push(open(navigator.context, source)));
  await tester.settleMotion();
  return (navigator, stood);
}

void main() {
  for (final (what, glass, open) in _presentations) {
    for (final frames in [2, 8, 14]) {
      testWidgets('$what ${glass ? 'fades out on its way to' : 'lands whole'} '
          'where its source was that is gone $frames frames into the way '
          'back', (tester) async {
        final stands = ValueNotifier(true);
        addTearDown(stands.dispose);
        final (navigator, stood) = await _pumped(
          tester,
          stands: stands,
          glass: glass,
          open: open,
        );
        final probe = GlassContinuityProbe(tester);
        navigator.pop();
        await probe.pump(frames);
        stands.value = false;
        if (glass) {
          await probe.pump(90);
          expect(probe.takeJumps(), isEmpty);
          expect(find.text('opened'), findsNothing);
          return;
        }
        var seen = 0.0;
        var last = Rect.zero;
        for (;;) {
          await probe.pump(1);
          final shown = _shown(probe, 'source');
          if (shown == 0) break;
          expect(probe.takeJumps(), isEmpty);
          expect(shown, greaterThanOrEqualTo(seen));
          seen = shown;
          last = tester.getRect(find.text('source'));
        }
        expect(seen, closeTo(1, 0.01));
        expect(last, rectMoreOrLessEquals(stood, epsilon: 0.5));
        await tester.settleMotion();
        expect(find.text('opened'), findsNothing);
      });
    }

    testWidgets('$what fades out on its way back into a source that was gone '
        'before it goes', (tester) async {
      final stands = ValueNotifier(true);
      addTearDown(stands.dispose);
      final (navigator, _) = await _pumped(
        tester,
        stands: stands,
        glass: glass,
        open: open,
      );
      stands.value = false;
      await tester.settleMotion();
      final probe = GlassContinuityProbe(tester);
      navigator.pop();
      for (var frame = 0; frame < 90; frame++) {
        await probe.pump(1);
        expect(_shown(probe, 'source'), 0);
      }
      expect(find.text('opened'), findsNothing);
      expect(probe.takeJumps(), isEmpty);
    });
  }

  // As in a photo viewer over a long grid, which turned to a photo whose card
  // the grid has not built.
  for (final (what, glass, open) in _presentations) {
    testWidgets('$what whose source went over to a thing that is not built '
        'goes back without the picture of the one before', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final source = MotionSource();
      final app = GlobalKey<NavigatorState>();
      final built = ValueNotifier(true);
      final others = MotionSource();
      addTearDown(built.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: app,
          home: Align(
            alignment: const Alignment(0, -0.5),
            child: ValueListenableBuilder(
              valueListenable: built,
              builder: (_, built, _) =>
                  _card(built ? source : others, glass: glass),
            ),
          ),
        ),
      );
      final navigator = app.currentState!;
      unawaited(navigator.push(open(navigator.context, source)));
      await tester.settleMotion();
      built.value = false;
      await tester.settleMotion();
      final probe = GlassContinuityProbe(tester);
      navigator.pop();
      var faded = 0;
      for (var frame = 0; frame < 90; frame++) {
        await probe.pump(1);
        expect(
          probe.drawn.where((line) => line.startsWith('"source"')),
          hasLength(1),
          reason: 'frame $frame: the card itself alone',
        );
        final shown = _shown(probe, 'opened');
        if (shown > 0 && shown < 1) faded++;
      }
      expect(faded, greaterThan(5));
      expect(find.text('opened'), findsNothing);
      expect(probe.takeJumps(), isEmpty);
    });
  }
}
