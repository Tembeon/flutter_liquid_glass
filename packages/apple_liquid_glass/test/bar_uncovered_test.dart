// The bars as a page of another kind, which has none of them, goes from between
// two glass pages: the one that lay over it is on its way out by then, and may
// still have the bars in sight.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

GlassBarItem _icon(String name) => GlassBarItem(
  key: ValueKey(name),
  icon: SizedBox.square(key: ValueKey('icon $name'), dimension: 20),
  semanticLabel: name,
  onPressed: () {},
);

GlassBarItem _words(String name) => GlassBarItem(
  key: ValueKey(name),
  label: Text(name),
  onPressed: () {},
);

Widget _home({bool bar = true, bool toolbar = true}) => GlassPageScaffold(
  navigationBar: bar
      ? GlassNavigationBar(
          title: const Text('Mail'),
          trailing: [_icon('flag'), _words('Edit')],
        )
      : null,
  toolbar: toolbar ? GlassToolbar(items: [_words('Write')]) : null,
  child: const SizedBox.expand(),
);

Widget _letter({bool bar = true, bool toolbar = true}) => GlassPageScaffold(
  navigationBar: bar
      ? GlassNavigationBar(
          title: const Text('Letter'),
          trailing: [_icon('back'), _icon('on')],
        )
      : null,
  toolbar: toolbar ? GlassToolbar(items: [_words('Answer all')]) : null,
  child: const SizedBox.expand(),
);

final _source = MotionSource();

Route<void> _other() => PageRouteBuilder<void>(
  pageBuilder: (_, _, _) => ColoredBox(
    color: const Color(0xFFFFFFFF),
    child: Center(
      child: GlassZoomSource(
        source: _source,
        child: const SizedBox.square(dimension: 80),
      ),
    ),
  ),
  transitionsBuilder: (_, animation, _, child) =>
      FadeTransition(opacity: animation, child: child),
);

void main() {
  late GlobalKey<NavigatorState> navigator;
  setUp(() => navigator = GlobalKey());

  void push(Route<void> route) =>
      unawaited(navigator.currentState!.push(route));

  Future<void> show(
    WidgetTester tester, {
    required Widget home,
    TextDirection direction = TextDirection.ltr,
    bool reduceMotion = false,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        key: UniqueKey(),
        navigatorKey: navigator,
        textDirection: direction,
        traits: GlassTraitsOverrideData(reduceMotion: reduceMotion),
        home: home,
      ),
    );
    await tester.settleMotion();
  }

  // What stands in the bars in each frame of a pop to the first page.
  Future<List<Map<String, Rect>>> popToFirst(WidgetTester tester) async {
    navigator.currentState!.popUntil((route) => route.isFirst);
    final frames = <Map<String, Rect>>[];
    for (var i = 0; i < 60; i++) {
      await tester.pump(glassPumpStep);
      frames.add({
        for (final (name, item) in [
          for (final name in ['flag', 'back', 'on'])
            (name, find.byKey(ValueKey('icon $name'))),
          for (final name in ['Edit', 'Write', 'Answer all'])
            (name, find.text(name)),
        ])
          if (item.evaluate().isNotEmpty) name: tester.getRect(item),
      });
    }
    return frames;
  }

  testWidgets('a pop to the first page changes them as a pop of the page over '
      'it does', (tester) async {
    await show(tester, home: _home());
    push(GlassPageRoute<void>(builder: (_) => _letter()));
    await tester.settleMotion();
    final alone = await popToFirst(tester);
    push(_other());
    await tester.settleMotion();
    push(GlassPageRoute<void>(builder: (_) => _letter()));
    await tester.settleMotion();
    final both = await popToFirst(tester);
    for (final (i, items) in both.indexed) {
      expect(items.keys, alone[i].keys, reason: 'frame $i');
      for (final MapEntry(:key, :value) in items.entries) {
        expect(
          value,
          rectMoreOrLessEquals(alone[i][key]!),
          reason: '$key in frame $i',
        );
      }
    }
  });

  for (final (
        what,
        home,
        letter,
        direction: direction,
        reduceMotion: reduceMotion,
        zooms: zooms,
      )
      in [
        (
          'with bars alike',
          _home(),
          _letter(),
          direction: TextDirection.ltr,
          reduceMotion: false,
          zooms: false,
        ),
        (
          'right to left',
          _home(),
          _letter(),
          direction: TextDirection.rtl,
          reduceMotion: false,
          zooms: false,
        ),
        (
          'under Reduce Motion',
          _home(),
          _letter(),
          direction: TextDirection.ltr,
          reduceMotion: true,
          zooms: false,
        ),
        (
          'as the page over them zooms back',
          _home(),
          _letter(),
          direction: TextDirection.ltr,
          reduceMotion: false,
          zooms: true,
        ),
        (
          'as the page over them has no navigation bar',
          _home(),
          _letter(bar: false),
          direction: TextDirection.ltr,
          reduceMotion: false,
          zooms: false,
        ),
        (
          'as the page over them has no toolbar',
          _home(),
          _letter(toolbar: false),
          direction: TextDirection.ltr,
          reduceMotion: false,
          zooms: false,
        ),
        (
          'as the page they come back to has a toolbar alone',
          _home(bar: false),
          _letter(),
          direction: TextDirection.ltr,
          reduceMotion: false,
          zooms: false,
        ),
      ]) {
    testWidgets('they go on from where they are $what', (tester) async {
      await show(
        tester,
        home: home,
        direction: direction,
        reduceMotion: reduceMotion,
      );
      for (final frames in [0, 1, 4, 8, 12, 16, 20, 24, 28, 36]) {
        push(_other());
        await tester.settleMotion();
        push(
          GlassPageRoute<void>(
            source: zooms ? _source : null,
            builder: (_) => letter,
          ),
        );
        await tester.settleMotion();
        final probe = GlassContinuityProbe(tester)
          ..cuts = (jump) => !jump.widget.contains('_BarIslands');
        await probe.pump(4);
        navigator.currentState!.pop();
        await probe.pump(frames);
        navigator.currentState!.pop();
        await probe.pump(90);
        expect(probe.takeJumps(), isEmpty, reason: '$frames frames later');
      }
    });
  }

  testWidgets('they stand under what goes over their page once the page over '
      'that has taken the last ones out of sight', (tester) async {
    await show(tester, home: _home());
    push(_other());
    await tester.settleMotion();
    push(GlassPageRoute<void>(builder: (_) => _letter()));
    await tester.settleMotion();
    navigator.currentState!.pop();
    await tester.pumpMotionFrames(24);
    expect(find.byKey(const ValueKey('icon flag')), findsNothing);
    navigator.currentState!.pop();
    await tester.pump(glassPumpStep);
    final flag = tester.getRect(find.byKey(const ValueKey('icon flag')));
    expect(
      ModalRoute.of(tester.element(find.byKey(const ValueKey('icon flag'))))!
          .isFirst,
      isTrue,
    );
    await tester.settleMotion();
    expect(tester.getRect(find.byKey(const ValueKey('icon flag'))), flag);
  });

  testWidgets('a page popped before its first frame has them until it goes', (
    tester,
  ) async {
    await show(tester, home: _home());
    push(_other());
    await tester.settleMotion();
    push(GlassPageRoute<void>(builder: (_) => _letter()));
    navigator.currentState!.popUntil((route) => route.isFirst);
    await tester.pumpMotionFrames(20);
    expect(find.byKey(const ValueKey('icon on')), findsOneWidget);
    expect(find.byKey(const ValueKey('icon flag')), findsNothing);
    await tester.settleMotion();
    expect(find.byKey(const ValueKey('icon on')), findsNothing);
    expect(find.byKey(const ValueKey('icon flag')), findsOneWidget);
  });
}
