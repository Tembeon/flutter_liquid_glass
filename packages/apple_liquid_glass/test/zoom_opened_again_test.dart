import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A page or a sheet opened out of a source while the last one still goes back
// into it: that one is gone in the frame the new one comes, which grows out of
// the source as from rest, and what lies below goes on from where it was.

typedef _Open = Route<void> Function(
  BuildContext context,
  MotionSource source,
  WidgetBuilder builder,
);

_Open _sheetAt(GlassSheetDetent detent) =>
    (context, source, builder) => glassSheetRoute<void>(
      context: context,
      source: source,
      detents: [detent],
      builder: builder,
    );

final _presentations = <(String, bool, _Open)>[
  (
    'a page',
    false,
    (_, source, builder) =>
        GlassPageRoute<void>(source: source, builder: builder),
  ),
  (
    'a full screen page',
    false,
    (_, source, builder) =>
        glassFullScreenRoute<void>(source: source, builder: builder),
  ),
  for (final (of, glass) in [('a card', false), ('glass', true)])
    for (final detent in [GlassSheetDetent.large, GlassSheetDetent.medium])
      (
        'a ${detent.isLarge ? 'large' : 'medium'} sheet out of $of',
        glass,
        _sheetAt(detent),
      ),
];

final class _App(
  final WidgetTester tester, {
  required final bool glass,
  required var _Open open,
}) {
  final navigator = GlobalKey<NavigatorState>();
  final source = MotionSource();
  late final probe = GlassContinuityProbe(tester);
  int _opened = 0;

  Future<void> pumpApp({
    TextDirection direction = TextDirection.ltr,
    bool onSheet = false,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    final stood = Align(
      alignment: const AlignmentDirectional(-0.5, 0.1),
      child: GlassZoomSource(
        source: source,
        child: glass
            ? GlassButton(onPressed: () {}, child: const Text('source'))
            : const SizedBox(
                width: 180,
                height: 90,
                child: ColoredBox(
                  color: Color(0xFF204060),
                  child: Text('source'),
                ),
              ),
      ),
    );
    final below = Stack(
      children: [
        const Positioned(left: 20, top: 100, child: Text('below')),
        Positioned.fill(child: stood),
      ],
    );
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        textDirection: direction,
        home: onSheet ? const SizedBox.expand() : below,
      ),
    );
    if (onSheet) {
      final state = navigator.currentState!;
      unawaited(
        state.push<void>(
          glassSheetRoute<void>(context: state.context, builder: (_) => below),
        ),
      );
    }
    await tester.settleMotion();
    await pump(3);
  }

  void show() {
    final state = navigator.currentState!;
    final place = tester.element(find.byType(GlassZoomSource).first);
    final name = 'opened ${++_opened}';
    unawaited(
      state.push<void>(
        open(
          place,
          source,
          (_) => ColoredBox(
            color: const Color(0xFFF0E0D0),
            child: Center(child: Text(name)),
          ),
        ),
      ),
    );
  }

  void pop() => navigator.currentState!.pop();

  Future<void> pump(int frames) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(glassPumpStep);
      probe.sample();
    }
  }

  // How much of [text] the frame on screen shows, 0 where it draws none.
  double shown(String text) => probe.drawn
      .where((line) => line.startsWith('"$text"') && !line.contains('y 0.00'))
      .map(
        (line) => double.parse(
          RegExp(r'opacity ([\d.]+)').firstMatch(line)!.group(1)!,
        ),
      )
      .fold(0, (most, opacity) => opacity > most ? opacity : most);

  Rect rectOf(String text) => tester.getRect(find.text(text));
}

void main() {
  for (final (what, glass, open) in _presentations) {
    for (final direction in TextDirection.values) {
      testWidgets(
        '$what opened again on its way back starts from the source as '
        'the last one is gone, ${direction.name}',
        (tester) async {
          for (final gap in [1, 5, 13]) {
            await tester.pumpWidget(const SizedBox());
            final app = _App(tester, glass: glass, open: open);
            await app.pumpApp(direction: direction);
            app.show();
            await app.pump(90);
            final rest = app.rectOf('opened 1');
            app.pop();
            await app.pump(gap);
            expect(app.shown('opened 1'), greaterThan(0), reason: '$gap');
            expect(app.probe.takeJumps(), isEmpty, reason: '$gap');
            final below = app.rectOf('below');
            app.show();
            await tester.pump(glassPumpStep);
            app.probe.sample(cut: true);

            expect(app.shown('opened 1'), 0, reason: '$gap');
            // The source's picture lies over it.
            expect(
              app.shown('opened 2') * (1 - app.shown('source')),
              lessThan(0.05),
              reason: '$gap',
            );
            expect(
              app.rectOf('opened 2').width / rest.width,
              lessThan(0.55),
              reason: '$gap',
            );
            expect(
              app.rectOf('opened 2').center.dx,
              closeTo(app.source.geometry!.rect.center.dx, 1),
              reason: '$gap',
            );
            expect(app.source.isHidden, isTrue);
            expect(
              app.rectOf('below'),
              rectMoreOrLessEquals(below, epsilon: 4),
              reason: 'what lies below goes on, $gap',
            );

            for (var frame = 0; frame < 90; frame++) {
              await app.pump(1);
              expect(app.shown('opened 1'), 0, reason: '$gap');
            }
            expect(app.probe.takeJumps(), isEmpty, reason: '$gap');
            expect(app.rectOf('opened 2'), rest);
            app.pop();
            await app.pump(90);
            expect(find.textContaining('opened'), findsNothing);
            expect(app.source.isHidden, isFalse);
            expect(app.probe.takeJumps(), isEmpty, reason: '$gap');
          }
        },
      );
    }
  }

  for (final (what, glass, open) in _presentations.skip(2)) {
    testWidgets('$what opened again and popped in the same frame leaves the '
        'last one on its way back', (tester) async {
      final app = _App(tester, glass: glass, open: open);
      await app.pumpApp();
      app.show();
      await app.pump(90);
      app.pop();
      await app.pump(8);
      app
        ..show()
        ..pop();
      await app.pump(1);
      expect(app.shown('opened 1'), greaterThan(0));
      await app.pump(90);
      expect(app.probe.takeJumps(), isEmpty);
      expect(find.textContaining('opened'), findsNothing);
      expect(app.source.isHidden, isFalse);
    });

    testWidgets('the sheet under $what that is opened again stays pressed back '
        'as far as it was', (tester) async {
      final app = _App(tester, glass: glass, open: open);
      await app.pumpApp(onSheet: true);
      app.show();
      await app.pump(90);
      for (final gap in [1, 6, 14]) {
        app.pop();
        await app.pump(gap);
        app.show();
        await app.pump(90);
        expect(
          app.probe.takeJumps().where((jump) => '$jump'.contains('"below"')),
          isEmpty,
          reason: '$gap',
        );
      }
    });

    testWidgets(
      'under Reduce Motion $what opened again slides in as any other',
      (
        tester,
      ) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        final app = _App(tester, glass: glass, open: open);
        await app.pumpApp();
        app.show();
        await app.pump(90);
        final rest = app.rectOf('opened 1');
        app.pop();
        await app.pump(8);
        app.show();
        await app.pump(90);
        expect(app.rectOf('opened 2'), rest);
        app.pop();
        await app.pump(90);
        expect(find.textContaining('opened'), findsNothing);
      },
    );
  }
}
