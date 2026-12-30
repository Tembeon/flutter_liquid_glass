import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _navigator = GlobalKey<NavigatorState>();

Widget _page(String title) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(largeTitle: Text(title)),
  child: ListView(children: const [SizedBox(height: 60)]),
);

Widget _app(double? rate, {Widget? home}) => GlassApp(
  navigatorKey: _navigator,
  maxMotionFrameRate: rate,
  home: home ?? _page('Home'),
);

/// Draws [vsyncs] of a 120 Hz display; returns how many something asked for.
Future<int> _drawn(
  WidgetTester tester,
  int vsyncs, {
  Future<void> Function(int vsync)? each,
}) async {
  final clock = tester.binding.clock;
  final from = clock.now();
  var drawn = 0;
  for (var i = 1; i <= vsyncs; i++) {
    final at = from.add(Duration(microseconds: (i * 1e6 / 120).round()));
    await tester.binding.delayed(at.difference(clock.now()));
    if (tester.binding.hasScheduledFrame) {
      drawn++;
      await tester.pump();
    }
    await each?.call(i);
  }
  return drawn;
}

void main() {
  setUp(() {
    final display =
        TestWidgetsFlutterBinding.instance.platformDispatcher.displays.first
          ..refreshRate = 120;
    addTearDown(display.resetRefreshRate);
  });

  testWidgets('at half the rate of the display sheets, pages and alerts come '
      'and go in about half the frames, and in as much time', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Future<List<int>> journey(double? rate) async {
      await tester.pumpWidget(_app(rate));
      await tester.pumpAndSettle();
      final frames = <int>[];
      for (final open in <void Function()>[
        () => showGlassSheet<void>(
          context: _navigator.currentContext!,
          builder: (context) => const SizedBox(height: 300, child: Text('Up')),
        ).ignore(),
        () => _navigator.currentState!
            .push(GlassPageRoute<void>(builder: (_) => _page('Up')))
            .ignore(),
        () => showGlassAlert<bool>(
          context: _navigator.currentContext!,
          title: const Text('Up'),
        ).ignore(),
      ]) {
        open();
        frames.add(await _drawn(tester, 120));
        expect(find.text('Up'), findsWidgets);
        expect(MotionClock.instance.isSettled, isTrue);
        _navigator.currentState!.pop();
        frames.add(await _drawn(tester, 120));
        expect(find.text('Up'), findsNothing);
        expect(MotionClock.instance.isSettled, isTrue);
      }
      return frames;
    }

    final all = await journey(null);
    final half = await journey(60);
    for (final (i, frames) in all.indexed) {
      expect(frames, greaterThan(40));
      expect(half[i], inInclusiveRange(frames ~/ 2, frames * 0.65));
    }
  });

  testWidgets('a slider follows the finger in every frame at a third of the '
      "display's rate", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final level = ValueNotifier<double>(0.2);
    addTearDown(level.dispose);
    final at = <double>{};
    await tester.pumpWidget(
      _app(
        40,
        home: Center(
          child: ValueListenableBuilder(
            valueListenable: level,
            builder: (context, value, _) {
              at.add(value);
              return GlassSlider(
                value: value,
                semanticLabel: 'Level',
                onChanged: (value) => level.value = value,
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final box = tester.getRect(find.byType(GlassSlider));
    final finger = await tester.startGesture(
      Offset(box.left + box.width * 0.2, box.center.dy),
    );
    Future<void> move(int _) => finger.moveBy(const Offset(3, 0));
    await _drawn(tester, 10, each: move);
    at.clear();
    expect(await _drawn(tester, 40, each: move), 40);
    expect(at, hasLength(40));
    await finger.up();
    await tester.pumpAndSettle();
  });
}
