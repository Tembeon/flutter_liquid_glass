// Run with `flutter test --enable-impeller --enable-flutter-gpu`: the glass
// reads copies, which only Impeller draws.
//
// An app comes to rest once a sheet is closed, and may stay so for as long as
// it is read: what the planner holds then is held all that time.
@Tags(['composer'])
library;

import 'dart:developer';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

import 'shared.dart';

const _sheet = ValueKey('sheet');

Widget _glass({Key? key}) => LiquidGlassLayer(
  key: key,
  child: const LiquidGlass(
    shape: LiquidRoundedSuperellipse(radius: 20),
    child: SizedBox(width: 200, height: 80),
  ),
);

Widget _page({required bool sheet}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF3377AA), Color(0xFFEECC55)],
            ),
          ),
        ),
      ),
      Positioned(left: 20, top: 300, child: _glass()),
      if (sheet) Positioned(left: 40, top: 340, child: _glass(key: _sheet)),
    ],
  ),
);

// Pages of a navigator, from the first on, with those in [shown] on the screen
// and glass in each but [plain].
Widget _pages(Set<int> shown, {int? plain}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      for (final page in {0, ...shown})
        Positioned.fill(
          key: ValueKey(page),
          child: Offstage(
            offstage: !shown.contains(page),
            child: RepaintBoundary(
              child: OpaqueGround(
                color: const Color(0xFF3377AA),
                child: Center(child: page == plain ? null : _glass()),
              ),
            ),
          ),
        ),
    ],
  ),
);

// Allocates until the garbage collector went over the whole heap three times.
Future<void> _collectGarbage() async {
  final until = reachabilityBarrier + 3;
  var garbage = <Object>[];
  while (reachabilityBarrier < until) {
    await Future<void>.delayed(Duration.zero);
    garbage = [
      for (var i = 0; i < 100; i++) List.filled(30000, garbage.length),
    ];
  }
}

void main() {
  setUp(() => debugLiquidGlassReadsCopies = true);
  tearDown(() => debugLiquidGlassReadsCopies = false);

  testWidgets(
    'glass that left is let go of, though no frame follows',
    // Flutter's own debug checks of the semantics hold nodes long gone.
    semanticsEnabled: false,
    (tester) async {
      final closed = <WeakReference<RenderObject>>[];
      for (var i = 0; i < 5; i++) {
        await tester.pumpWidget(_page(sheet: true));
        await tester.pump();
        closed.add(WeakReference(tester.renderObject(find.byKey(_sheet))));
        await tester.pumpWidget(_page(sheet: false));
        await tester.pump();
      }
      await tester.runAsync(_collectGarbage);
      expect([
        for (final (i, glass) in closed.indexed)
          if (glass.target != null) i,
      ], isEmpty);
    },
  );

  testWidgets(
    'glass under a page holds none of those put in place of one another there',
    semanticsEnabled: false,
    (tester) async {
      final pages = <WeakReference<RenderObject>>[];
      await tester.pumpWidget(_pages({0}));
      for (var page = 1; page <= 5; page++) {
        // Each comes in over the last.
        await tester.pumpWidget(_pages({page - 1, page}));
        pages.add(
          WeakReference(tester.renderObject(find.byKey(ValueKey(page)))),
        );
        await tester.pumpWidget(_pages({page}));
      }
      await tester.runAsync(_collectGarbage);
      expect([
        for (final (i, page) in pages.take(4).indexed)
          if (page.target != null) i,
      ], isEmpty);
      expect(pages.last.target, isNotNull);
    },
  );

  testWidgets(
    'glass under a page of none holds no page there was between',
    semanticsEnabled: false,
    (tester) async {
      await tester.pumpWidget(_pages({0}));
      await tester.pumpWidget(_pages({0, 1}));
      final between = WeakReference(
        tester.renderObject(find.byKey(const ValueKey(1))),
      );
      await tester.pumpWidget(_pages({1}));
      for (final shown in [
        {1, 2},
        {2},
      ]) {
        await tester.pumpWidget(_pages(shown, plain: 2));
      }
      await tester.runAsync(_collectGarbage);
      expect(between.target, isNull);
    },
  );
}
