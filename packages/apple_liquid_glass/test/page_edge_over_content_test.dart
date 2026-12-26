import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A map fills a pushed page and follows a finger anywhere on it.
void main() {
  late Offset moved;
  late Offset? first;
  late double grown;
  late GlobalKey<NavigatorState> navigator;

  Interaction pinch() => PinchInteraction(
    movesWithOneFinger: () => true,
    onUpdate: (pinch) {
      moved += pinch.focalDelta;
      grown = pinch.scale;
      first ??= pinch.focalDelta;
    },
  );

  Interaction drag() => DragInteraction(
    onUpdate: (drag) {
      moved = drag.translation;
      first ??= moved;
    },
  );

  Future<void> open(
    WidgetTester tester,
    Interaction map, {
    TextDirection direction = TextDirection.ltr,
    bool zooms = false,
  }) async {
    moved = Offset.zero;
    first = null;
    grown = 1;
    GlassTestWindows.iPhone.apply(tester);
    navigator = GlobalKey<NavigatorState>();
    final source = MotionSource();
    await tester.pumpWidget(
      GlassTestApp(
        home: Directionality(
          textDirection: direction,
          child: Navigator(
            key: navigator,
            onGenerateRoute: (_) => GlassPageRoute<void>(
              builder: (_) => Center(
                child: GlassZoomSource(
                  source: source,
                  child: const Text('Home'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    navigator.currentState!.push(
      GlassPageRoute<void>(
        source: zooms ? source : null,
        builder: (_) => InputRegion(
          interactions: [map],
          child: const ColoredBox(
            color: Color(0xFFDDDDDD),
            child: SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    expect(navigator.currentState!.canPop(), isTrue);
  }

  Future<void> pull(
    WidgetTester tester,
    Offset from,
    Offset by, {
    int steps = 40,
  }) async {
    final finger = await tester.startGesture(from);
    for (var i = 0; i < steps; i++) {
      await finger.moveBy(by / steps.toDouble());
      await tester.pump(const Duration(milliseconds: 16));
    }
    await finger.up();
    await tester.settleMotion();
  }

  for (final (name, make) in [('pinch', pinch), ('drag', drag)]) {
    testWidgets('a swipe from the edge pops a page its $name fills', (
      tester,
    ) async {
      await open(tester, make());
      await pull(tester, const Offset(4, 500), const Offset(280, 0));
      expect(navigator.currentState!.canPop(), isFalse);
      expect(moved, Offset.zero);
    });

    testWidgets('and one that zoomed in over it', (tester) async {
      await open(tester, make(), zooms: true);
      await pull(tester, const Offset(4, 500), const Offset(280, 0));
      expect(navigator.currentState!.canPop(), isFalse);
      expect(moved, Offset.zero);
    });

    testWidgets('and from the right edge in a right-to-left page ($name)', (
      tester,
    ) async {
      await open(tester, make(), direction: TextDirection.rtl);
      await pull(tester, const Offset(398, 500), const Offset(-280, 0));
      expect(navigator.currentState!.canPop(), isFalse);
      expect(moved, Offset.zero);
    });

    testWidgets('the $name keeps a finger away from the edge', (tester) async {
      await open(tester, make());
      await pull(tester, const Offset(100, 500), const Offset(280, 0));
      expect(navigator.currentState!.canPop(), isTrue);
      expect(moved.dx, greaterThan(250));
    });

    testWidgets('the $name takes a finger on the edge that goes along it or '
        'outward, without a jump', (tester) async {
      await open(tester, make());
      await pull(tester, const Offset(4, 500), const Offset(0, -200));
      expect(navigator.currentState!.canPop(), isTrue);
      expect(moved.dy, lessThan(-140));
      expect(first!.distance, lessThanOrEqualTo(10));

      await open(tester, make());
      await pull(tester, const Offset(36, 500), const Offset(-32, 0));
      expect(navigator.currentState!.canPop(), isTrue);
      expect(moved.dx, lessThan(-15));
    });
  }

  testWidgets('two fingers pinch at once, one of them on the edge', (
    tester,
  ) async {
    await open(tester, pinch());
    final edge = await tester.startGesture(const Offset(20, 500), pointer: 7);
    final other = await tester.startGesture(const Offset(80, 500), pointer: 8);
    for (var i = 0; i < 10; i++) {
      await other.moveBy(const Offset(6, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(grown, greaterThan(1.5));
    await edge.up();
    await other.up();
    await tester.settleMotion();
    expect(navigator.currentState!.canPop(), isTrue);
  });

  testWidgets('a control on the edge keeps its finger', (tester) async {
    await open(
      tester,
      DragInteraction(
        role: InteractionRole.control,
        onUpdate: (drag) => moved = drag.translation,
      ),
    );
    await pull(tester, const Offset(4, 500), const Offset(280, 0));
    expect(navigator.currentState!.canPop(), isTrue);
    expect(moved.dx, greaterThan(250));
  });
}
