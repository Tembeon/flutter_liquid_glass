import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_route.dart'
    show ZoomSourceLook;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// The card a page or a sheet grew out of is another one by the time it goes
// back, as where a photo viewer turned to another photo: it goes back into that
// one, and nothing shows the first one again.

final _presentations =
    <
      (
        String,
        Route<void> Function(
          BuildContext context,
          MotionSource source,
          WidgetBuilder builder,
        ),
      )
    >[
      (
        'a page',
        (_, source, builder) =>
            GlassPageRoute<void>(source: source, builder: builder),
      ),
      (
        'a full screen page',
        (_, source, builder) =>
            glassFullScreenRoute<void>(source: source, builder: builder),
      ),
      (
        'a sheet',
        (context, source, builder) => glassSheetRoute<void>(
          context: context,
          source: source,
          builder: builder,
        ),
      ),
    ];

// A card that says when it is painted.
class _Card(final int card, final Set<int> painted) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    painted.add(card);
    canvas.drawRect(Offset.zero & size, Paint());
  }

  @override
  bool shouldRepaint(_Card oldDelegate) => true;
}

void main() {
  for (final (what, open) in _presentations) {
    late WidgetTester tester;
    late GlobalKey<NavigatorState> navigator;
    late ValueNotifier<int> shown;
    late Set<int> painted;

    Future<void> show(WidgetTester of) async {
      tester = of;
      GlassTestWindows.iPhone.apply(tester);
      navigator = GlobalKey<NavigatorState>();
      final source = MotionSource();
      shown = ValueNotifier(0);
      painted = {};
      addTearDown(shown.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          home: ValueListenableBuilder(
            valueListenable: shown,
            builder: (context, shown, _) => Column(
              children: [
                const SizedBox(height: 200),
                for (var i = 0; i < 3; i++)
                  if (i == shown)
                    GlassZoomSource(
                      key: ValueKey(i),
                      source: source,
                      child: CustomPaint(
                        size: const Size(200, 90),
                        painter: _Card(i, painted),
                      ),
                    )
                  else
                    SizedBox(key: ValueKey(i), width: 200, height: 90),
              ],
            ),
          ),
        ),
      );
      final state = navigator.currentState!;
      unawaited(
        state.push(
          open(
            state.context,
            source,
            (_) => const ColoredBox(
              color: Color(0xFFFFFFFF),
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.settleMotion();
    }

    // The page's own card is hidden all the way, so only the look is painted.
    Future<void> goBack() async {
      navigator.currentState!.pop();
      final seen = <int>[];
      var frames = 0;
      while (find.byType(ZoomSourceLook).evaluate().isNotEmpty) {
        painted.clear();
        await tester.pump(glassPumpStep);
        frames++;
        expect(painted, isNot(contains(0)), reason: 'frame $frames');
        if (painted.contains(1)) seen.add(frames);
      }
      expect(frames, greaterThan(20));
      expect(seen.first, lessThanOrEqualTo(3));
      await tester.settleMotion();
    }

    for (final before in [0, 1, 3, 10, 200]) {
      testWidgets('$what goes back into the card its source is by then and '
          'shows nothing of the one it came out of, changed $before frames '
          'before', (tester) async {
        await show(tester);
        shown.value = 1;
        for (var i = 0; i < before; i++) {
          await tester.pump(glassPumpStep);
        }
        await goBack();
      });
    }
  }
}
