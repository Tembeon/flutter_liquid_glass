import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

enum _From() {
  card,
  glass,
}

final class _App(
  final WidgetTester tester, {
  required final _From from,
  required var GlassSheetDetent detent,
}) {
  final navigator = GlobalKey<NavigatorState>();
  final source = MotionSource();
  late final probe = GlassContinuityProbe(tester);

  Future<void> pumpApp(
    TextDirection direction, {
    bool onSheet = false,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    final stood = Align(
      alignment: const AlignmentDirectional(-0.5, 0.1),
      child: GlassZoomSource(
        source: source,
        child: switch (from) {
          _From.card => const SizedBox(
            width: 180,
            height: 90,
            child: ColoredBox(
              color: Color(0xFF204060),
              child: Text('source'),
            ),
          ),
          _From.glass => GlassButton(
            onPressed: () {},
            child: const Text('source'),
          ),
        },
      ),
    );
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        textDirection: direction,
        home: onSheet ? const SizedBox.expand() : stood,
      ),
    );
    if (onSheet) {
      final state = navigator.currentState!;
      unawaited(
        state.push<void>(
          glassSheetRoute<void>(context: state.context, builder: (_) => stood),
        ),
      );
    }
    await tester.settleMotion();
  }

  void show() {
    final state = navigator.currentState!;
    final place = tester.element(find.byType(GlassZoomSource).first);
    unawaited(
      state.push<void>(
        glassSheetRoute<void>(
          context: place,
          source: source,
          detents: [detent],
          builder: (_) => const Center(child: Text('sheet')),
        ),
      ),
    );
  }

  void pop() => navigator.currentState!.pop();

  int get drawn => probe.drawn
      .where((line) => line.startsWith('"sheet"') && !line.contains('y 0.00'))
      .length;

  Future<List<int>> pump(int frames) async {
    final sheets = <int>[];
    for (var i = 0; i < frames; i++) {
      await tester.pump(glassPumpStep);
      probe.sample();
      sheets.add(drawn);
    }
    return sheets;
  }
}

void main() {
  for (final from in _From.values) {
    for (final (name, detent) in [
      ('large', GlassSheetDetent.large),
      ('medium', GlassSheetDetent.medium),
    ]) {
      for (final direction in TextDirection.values) {
        // A sheet that is back in its button by then opens as from rest: the
        // fusion that sets in narrows the button's glass in a frame.
        for (final gap in [1, 5, 13, if (from == _From.card) 20]) {
          testWidgets('a $name sheet out of a ${from.name} shown again $gap '
              'frames into its way back is the one that turns around, '
              '${direction.name}', (tester) async {
            final app = _App(tester, from: from, detent: detent);
            await app.pumpApp(direction);
            await app.pump(3);
            app.show();
            await app.pump(90);
            final rest = tester.getRect(find.text('sheet'));
            app.pop();
            await app.pump(gap);
            app.show();
            expect(await app.pump(90), everyElement(lessThan(2)));
            expect(app.probe.takeJumps(), isEmpty);
            expect(tester.getRect(find.text('sheet')), rest);
            app.pop();
            await app.pump(90);
            expect(find.text('sheet'), findsNothing);
            expect(app.source.isHidden, isFalse);
            expect(app.probe.takeJumps(), isEmpty);
          });
        }
      }
    }

    testWidgets('a sheet out of a ${from.name} shown again and popped in the '
        'same frame goes on back into it', (tester) async {
      final app = _App(tester, from: from, detent: GlassSheetDetent.large);
      await app.pumpApp(TextDirection.ltr);
      await app.pump(3);
      app.show();
      await app.pump(90);
      app.pop();
      await app.pump(8);
      app
        ..show()
        ..pop();
      final sheets = await app.pump(90);
      expect(sheets.take(4), everyElement(1));
      expect(app.probe.takeJumps(), isEmpty);
      expect(find.text('sheet'), findsNothing);
      expect(app.source.isHidden, isFalse);
    });

    testWidgets('a sheet out of a ${from.name} shown again at another detent '
        'heads there from where the last one was', (tester) async {
      final app = _App(tester, from: from, detent: GlassSheetDetent.large);
      await app.pumpApp(TextDirection.ltr);
      await app.pump(3);
      app.show();
      await app.pump(90);
      app.pop();
      await app.pump(8);
      app
        ..detent = GlassSheetDetent.medium
        ..show();
      expect(await app.pump(90), everyElement(lessThan(2)));
      expect(app.probe.takeJumps(), isEmpty);
      expect(tester.getRect(find.text('sheet')).top, greaterThan(500));
    });

    testWidgets('the sheet under one out of a ${from.name} that is shown again '
        'stays pressed back as far as it was', (tester) async {
      final app = _App(tester, from: from, detent: GlassSheetDetent.large);
      await app.pumpApp(TextDirection.ltr, onSheet: true);
      await app.pump(3);
      app.show();
      await app.pump(90);
      for (final gap in [1, 6, 14]) {
        app.pop();
        await app.pump(gap);
        app.show();
        expect(await app.pump(90), everyElement(lessThan(2)));
        expect(app.probe.takeJumps(), isEmpty, reason: '$gap');
      }
    });

    testWidgets('under Reduce Motion a sheet out of a ${from.name} shown again '
        'slides in as any other', (tester) async {
      final app = _App(tester, from: from, detent: GlassSheetDetent.large);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await app.pumpApp(TextDirection.ltr);
      app.show();
      await app.pump(90);
      final rest = tester.getRect(find.text('sheet'));
      app.pop();
      await app.pump(8);
      app.show();
      await app.pump(90);
      expect(tester.getRect(find.text('sheet')), rest);
      app.pop();
      await app.pump(90);
      expect(find.text('sheet'), findsNothing);
    });
  }
}
