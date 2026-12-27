import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Bar = ({
  bool search,
  bool ownGlass,
  TextDirection direction,
});

Widget _tabs(
  _Bar bar,
  GlassSearchController search, {
  Widget? accessory,
  GlassTabBarAction? action,
}) => GlassTestApp(
  textDirection: bar.direction,
  home: GlassTabScaffold(
    minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
    search: bar.search ? GlassTabBarSearch(controller: search) : null,
    searchBuilder: bar.search ? (_) => const SizedBox() : null,
    bottomAccessory: accessory,
    accessoryBuilder: bar.ownGlass
        ? (_, details) => ValueListenableBuilder(
            valueListenable: details.frame,
            builder: (_, frame, child) => Stack(
              children: [Positioned.fromRect(rect: frame.rect!, child: child!)],
            ),
            child: details.child,
          )
        : null,
    action: action,
    tabs: [
      for (final name in ['One', 'Two', 'Three'])
        GlassTab(
          id: name,
          icon: const SizedBox.square(dimension: 24),
          label: Text(name),
          builder: (_) => const GlassPageScaffold(child: SizedBox.expand()),
        ),
    ],
  ),
);

void main() {
  late GlassSearchController search;
  late FocusNode focus;
  setUp(() {
    search = GlassSearchController();
    focus = FocusNode(debugLabel: 'leaving');
  });
  tearDown(() {
    search.dispose();
    focus.dispose();
  });

  for (final (name, bar) in <(String, _Bar)>[
    (
      'a bar that minimizes',
      (search: false, ownGlass: false, direction: TextDirection.ltr),
    ),
    (
      'a bar with a search',
      (search: true, ownGlass: false, direction: TextDirection.ltr),
    ),
    (
      'a bar with a search, right to left',
      (search: true, ownGlass: false, direction: TextDirection.rtl),
    ),
    (
      'a bar whose accessory has glass of the app',
      (search: true, ownGlass: true, direction: TextDirection.ltr),
    ),
  ]) {
    group('the accessory taken away from $name', () {
      var taps = 0;
      setUp(() => taps = 0);

      Widget app({required bool shown}) => _tabs(
        bar,
        search,
        accessory: shown
            ? GlassButton(
                onPressed: () => taps++,
                focusNode: focus,
                child: const Text('Song'),
              )
            : null,
      );

      final song = find.text('Song');

      Future<void> leave(WidgetTester tester) async {
        await tester.pumpWidget(app(shown: false));
        await tester.pump(const Duration(milliseconds: 100));
        expect(song, findsOneWidget, reason: 'it still fades');
      }

      testWidgets('takes no tap, focus or screen reader while it fades', (
        tester,
      ) async {
        GlassTestWindows.iPhone.apply(tester);
        await tester.pumpWidget(app(shown: true));
        await tester.settleMotion();
        await tester.tap(song);
        await tester.settleMotion();
        expect(taps, 1);
        focus.requestFocus();
        await tester.pump();
        expect(focus.hasFocus, isTrue);
        expect(find.semantics.byLabel('Song'), findsOne);

        await leave(tester);
        await tester.tap(song, warnIfMissed: false);
        await tester.pump();
        expect(song, findsOneWidget, reason: 'it still fades');
        expect(taps, 1);
        expect(focus.hasFocus, isFalse);
        expect(find.semantics.byLabel('Song'), findsNothing);

        await tester.settleMotion();
        expect(song, findsNothing);
      });

      testWidgets('takes them again as the app gives it back', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        await tester.pumpWidget(app(shown: true));
        await tester.settleMotion();
        await leave(tester);

        await tester.pumpWidget(app(shown: true));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(song);
        focus.requestFocus();
        await tester.settleMotion();
        expect(taps, 1);
        expect(focus.hasFocus, isTrue);
        expect(find.semantics.byLabel('Song'), findsOne);
      });

      testWidgets('ends a tap that was down on it as it stood', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        await tester.pumpWidget(app(shown: true));
        await tester.settleMotion();
        final finger = await tester.startGesture(tester.getCenter(song));
        await tester.pump(const Duration(milliseconds: 16));
        await leave(tester);
        await finger.up();
        await tester.settleMotion();
        expect(taps, 1);
      });
    });
  }

  testWidgets("a scaffold's action taken away takes no tap, focus or screen "
      'reader while its circle fades', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    var taps = 0;
    Widget app({required bool shown}) => _tabs(
      (search: false, ownGlass: false, direction: TextDirection.ltr),
      search,
      action: shown
          ? GlassTabBarAction(
              icon: const SizedBox.square(key: Key('glyph'), dimension: 24),
              semanticLabel: 'Compose',
              onPressed: () => taps++,
              focusNode: focus,
            )
          : null,
    );
    final glyph = find.byKey(const Key('glyph'));
    await tester.pumpWidget(app(shown: true));
    await tester.settleMotion();
    await tester.tap(glyph);
    await tester.settleMotion();
    expect(taps, 1);
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasFocus, isTrue);
    expect(find.semantics.byLabel('Compose'), findsOne);

    await tester.pumpWidget(app(shown: false));
    await tester.pump(const Duration(milliseconds: 50));
    expect(glyph, findsOneWidget, reason: 'it still fades');
    await tester.tap(glyph, warnIfMissed: false);
    await tester.pump();
    expect(taps, 1);
    expect(focus.hasFocus, isFalse);
    expect(find.semantics.byLabel('Compose'), findsNothing);
    await tester.settleMotion();
    expect(glyph, findsNothing);
  });
}
