import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_route.dart'
    show ZoomSourceLook;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// What a presentation draws of its source is laid out as the source is, however
// large the source shows at the moment, and is drawn as large as it shows.

const _card = Key('card');
const _cardSize = Size(200, 80);

// Two lines at the card's own width, and more at a narrower one.
const _words = 'Ranunculus asiaticus, the Persian buttercup, in a pot';

final _look = find.byType(ZoomSourceLook);

Widget _opened(BuildContext _) =>
    const ColoredBox(color: Color(0xFFFFFFFF), child: SizedBox.expand());

Widget _cardOf(MotionSource source, [Size size = _cardSize]) => GlassZoomSource(
  source: source,
  child: SizedBox.fromSize(
    size: size,
    child: const ColoredBox(
      key: _card,
      color: Color(0xFF3478F6),
      child: Text(_words),
    ),
  ),
);

Route<void> _sheet(BuildContext context, MotionSource source) =>
    glassSheetRoute<void>(context: context, source: source, builder: _opened);

final _presentations =
    <(String, Route<void> Function(BuildContext, MotionSource))>[
      ('a sheet', _sheet),
      (
        'a sheet at the medium detent',
        (context, source) => glassSheetRoute<void>(
          context: context,
          source: source,
          detents: const [GlassSheetDetent.medium],
          builder: _opened,
        ),
      ),
      (
        'a page',
        (_, source) => GlassPageRoute<void>(source: source, builder: _opened),
      ),
      (
        'a full screen page',
        (_, source) =>
            glassFullScreenRoute<void>(source: source, builder: _opened),
      ),
    ];

// The sizes the look is laid out at, frame by frame until the motion rests; a
// sheet at rest gives it none.
Future<Set<Size>> _laid(WidgetTester tester) async {
  final sizes = <Size>{};
  for (var frame = 0; frame < 120; frame++) {
    await tester.pump(glassPumpStep);
    for (final look in _look.evaluate()) {
      if (!look.size!.isEmpty) sizes.add(look.size!);
    }
  }
  await tester.settleMotion();
  return sizes;
}

void main() {
  for (final (what, open) in _presentations) {
    for (final scale in [0.8, 1.0, 1.13]) {
      testWidgets('$what zooms out of a source shown at $scale of its size and '
          'back, its look laid out as the source is and drawn as it shows', (
        tester,
      ) async {
        GlassTestWindows.iPhone.apply(tester);
        final source = MotionSource();
        final app = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          GlassTestApp(
            navigatorKey: app,
            home: Align(
              alignment: const Alignment(0, -0.5),
              child: Transform.scale(scale: scale, child: _cardOf(source)),
            ),
          ),
        );
        final navigator = app.currentState!;
        final shown = tester.getRect(find.byKey(_card));
        expect(shown.width, moreOrLessEquals(_cardSize.width * scale));

        unawaited(navigator.push(open(navigator.context, source)));
        await tester.pump();
        await tester.pump();
        expect(tester.getRect(_look), rectMoreOrLessEquals(shown));
        expect(await _laid(tester), {_cardSize});

        navigator.pop();
        expect(await _laid(tester), {_cardSize});
        expect(tester.getRect(find.byKey(_card)), shown);
      });
    }
  }

  for (final (what, inBar) in [('a card', false), ('a bar button', true)]) {
    testWidgets('a sheet zooms out of $what in a sheet that recedes under it '
        'and back, its look laid out as the source is', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final source = MotionSource();
      final app = GlobalKey<NavigatorState>();
      final page = GlobalKey();
      await tester.pumpWidget(
        GlassTestApp(navigatorKey: app, home: const SizedBox.expand()),
      );
      final navigator = app.currentState!;
      unawaited(
        navigator.push(
          glassSheetRoute<void>(
            context: navigator.context,
            builder: (_) => GlassPageScaffold(
              key: page,
              navigationBar: GlassNavigationBar(
                title: const Text('Plants'),
                trailing: [
                  if (inBar)
                    GlassBarButton(
                      zoomSource: source,
                      onPressed: () {},
                      label: const Text('Compose'),
                    ),
                ],
              ),
              child: Center(child: inBar ? null : _cardOf(source)),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final rest = source.geometry!.rect;

      unawaited(navigator.push(_sheet(page.currentContext!, source)));
      expect(await _laid(tester), {rest.size});
      expect(source.geometry!.rect.width, lessThan(0.95 * rest.width));

      navigator.pop();
      expect(await _laid(tester), {rest.size});
      expect(source.geometry!.rect, rest);
    });
  }

  for (final (what, open) in [
    ..._presentations,
    (
      'a page with the thing the source shows in it, larger than itself',
      (BuildContext _, MotionSource source) => GlassPageRoute<void>(
        source: source,
        builder: (_) => const ColoredBox(
          color: Color(0xFFFFFFFF),
          child: OverflowBox(
            maxWidth: 1600,
            maxHeight: 900,
            child: GlassZoomTarget(child: SizedBox(width: 1600, height: 900)),
          ),
        ),
      ),
    ),
  ]) {
    for (final changes in [4, 12, 30]) {
      testWidgets(
        'a source that takes another size $changes frames after $what '
        'opens is laid out so the whole way back',
        (tester) async {
          GlassTestWindows.iPhone.apply(tester);
          final source = MotionSource();
          final app = GlobalKey<NavigatorState>();
          final card = ValueNotifier(_cardSize);
          addTearDown(card.dispose);
          await tester.pumpWidget(
            GlassTestApp(
              navigatorKey: app,
              home: Center(
                child: ValueListenableBuilder(
                  valueListenable: card,
                  builder: (_, size, _) => _cardOf(source, size),
                ),
              ),
            ),
          );
          final navigator = app.currentState!;
          unawaited(navigator.push(open(navigator.context, source)));
          for (var frame = 0; frame < changes; frame++) {
            await tester.pump(glassPumpStep);
          }
          card.value = const Size(120, 160);
          for (var frame = changes; frame < 40; frame++) {
            await tester.pump(glassPumpStep);
          }
          navigator.pop();
          expect(await _laid(tester), {const Size(120, 160)});
        },
      );
    }
  }

  for (final (what, open) in _presentations) {
    testWidgets('a source that grows under $what on its way in leaves its look '
        'as it is, which the parts the two share go by', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final source = MotionSource();
      final app = GlobalKey<NavigatorState>();
      final card = ValueNotifier(_cardSize);
      addTearDown(card.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: app,
          home: Center(
            child: ValueListenableBuilder(
              valueListenable: card,
              builder: (_, size, _) => _cardOf(source, size),
            ),
          ),
        ),
      );
      final navigator = app.currentState!;
      unawaited(navigator.push(open(navigator.context, source)));
      for (var frame = 0; frame < 20; frame++) {
        if (frame == 12) card.value = const Size(320, 200);
        await tester.pump(glassPumpStep);
        expect(tester.getSize(_look), _cardSize, reason: 'frame $frame');
      }
      navigator.pop();
      await tester.settleMotion();
    });
  }

  testWidgets('the look that shows beside a page goes on at the size it is '
      'drawn at as the page leaves before it is in, its source grown '
      'meanwhile', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final source = MotionSource();
    final app = GlobalKey<NavigatorState>();
    final card = ValueNotifier(const Size(160, 120));
    addTearDown(card.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: app,
        home: Center(
          child: ValueListenableBuilder(
            valueListenable: card,
            builder: (_, size, _) => _cardOf(source, size),
          ),
        ),
      ),
    );
    unawaited(
      app.currentState!.push(
        GlassPageRoute<void>(
          source: source,
          builder: (_) => const SizedBox.expand(
            child: FittedBox(
              fit: BoxFit.cover,
              child: GlassZoomTarget(child: SizedBox(width: 800, height: 600)),
            ),
          ),
        ),
      ),
    );
    final widths = <double>[];
    for (var frame = 0; frame < 30; frame++) {
      if (frame == 6) card.value = const Size(320, 240);
      if (frame == 18) app.currentState!.pop();
      await tester.pump(glassPumpStep);
      if (frame > 0) widths.add(tester.getSize(_look).width);
    }
    expect(widths.take(17), everyElement(160));
    expect(widths.last, greaterThan(200));
    for (final (i, next) in widths.skip(1).indexed) {
      expect(next / widths[i], inInclusiveRange(0.9, 1.2), reason: '$i');
    }
  });

  for (final (what, open) in _presentations) {
    for (final (way, goes) in [('comes', false), ('goes', true)]) {
      for (final (how, away) in [
        ('grows', false),
        ('is away and comes back larger', true),
      ]) {
        testWidgets('the look of a source that $how as $what $way out of it '
            'goes on at the size it is drawn at', (tester) async {
          GlassTestWindows.iPhone.apply(tester);
          final source = MotionSource();
          final app = GlobalKey<NavigatorState>();
          final card = ValueNotifier<Size?>(_cardSize);
          addTearDown(card.dispose);
          await tester.pumpWidget(
            GlassTestApp(
              navigatorKey: app,
              home: Align(
                alignment: const Alignment(0, -0.5),
                child: ValueListenableBuilder(
                  valueListenable: card,
                  builder: (_, size, _) =>
                      size == null ? const SizedBox() : _cardOf(source, size),
                ),
              ),
            ),
          );
          final navigator = app.currentState!;
          unawaited(navigator.push(open(navigator.context, source)));
          if (goes) {
            await tester.settleMotion();
            navigator.pop();
          }
          await tester.pump();

          // Of the page's own card nothing is drawn meanwhile.
          final probe = GlassContinuityProbe(tester);
          final drawn = <double>[];
          for (var frame = 0; frame < 120; frame++) {
            if (frame == 4 && away) card.value = null;
            if (frame == (away ? 7 : 4)) card.value = const Size(320, 200);
            await probe.pump(1, step: glassPumpStep ~/ 2);
            if (!probe.drawn.any((line) => line.startsWith('"$_words"'))) {
              continue;
            }
            for (final look in _look.evaluate()) {
              drawn.add(look.renderObject!.getTransformTo(null).entry(0, 0));
            }
          }
          expect(drawn.length, greaterThan(12));
          for (final (i, next) in drawn.skip(1).indexed) {
            expect(next / drawn[i], inInclusiveRange(0.9, 1.1), reason: '$i');
          }
          await tester.settleMotion();
          if (goes) {
            expect(tester.getSize(find.byKey(_card)), const Size(320, 200));
          }
        });
      }
    }
  }
}
