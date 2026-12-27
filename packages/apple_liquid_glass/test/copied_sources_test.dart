import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// What a presentation draws a second time is where it was: the copy of the held
// view under a preview of the app's own, and the look of what a page zooms out
// of.

const _row = Key('row');
const _tile = Key('tile');

Widget _square(BuildContext _) => const SizedBox.square(
  dimension: 260,
  child: ColoredBox(color: Color(0xFFFF9500)),
);

Widget _rowOf(Widget cover) => SizedBox(
  key: _row,
  width: 360,
  height: 60,
  child: Align(alignment: Alignment.centerLeft, child: cover),
);

const _cover = SizedBox.square(
  key: _tile,
  dimension: 40,
  child: ColoredBox(color: Color(0xFF3478F6)),
);

// Pumps frames in which [source] is to be where its own tile in the first page
// is, and tells whether a second tile was drawn in any of them.
Future<bool> _staysWithItsRow(WidgetTester tester, MotionSource source) async {
  var copied = false;
  await tester.pump();
  for (var frame = 0; frame < 120; frame++) {
    await tester.pump(glassPumpStep);
    final tiles = find.byKey(_tile, skipOffstage: false);
    copied |= tiles.evaluate().length > 1;
    expect(
      source.geometry?.rect,
      rectMoreOrLessEquals(tester.getRect(tiles.first), epsilon: 0.01),
    );
  }
  return copied;
}

void main() {
  testWidgets('a source in a row stays there while a context menu shows a '
      "preview of the app's own over it", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final source = MotionSource();
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassContextMenu(
            previewBuilder: _square,
            menuChildren: [GlassMenuItem(title: 'Open', onPressed: () {})],
            child: _rowOf(MotionSourceBox(source: source, child: _cover)),
          ),
        ),
      ),
    );
    final rest = tester.getRect(find.byKey(_tile));
    expect(source.geometry?.rect, rest);

    final hold = await tester.startGesture(tester.getCenter(find.byKey(_row)));
    expect(await _staysWithItsRow(tester, source), isTrue);
    await hold.up();
    await tester.settleMotion();
    expect(source.geometry?.rect, rest);

    await tester.tapAt(const Offset(200, 860));
    expect(await _staysWithItsRow(tester, source), isTrue);
    expect(find.text('Open'), findsNothing);
    expect(source.geometry?.rect, rest);
  });

  testWidgets(
    'a cover flies from its row to where the menu over it has put it',
    (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final playing = ValueNotifier(false);
      addTearDown(playing.dispose);
      const cover = Matched(id: 'cover', child: _cover);
      await tester.pumpWidget(
        GlassTestApp(
          home: ValueListenableBuilder(
            valueListenable: playing,
            builder: (context, isPlaying, _) => Stack(
              children: [
                Center(
                  child: GlassContextMenu(
                    previewBuilder: _square,
                    menuChildren: [
                      GlassMenuItem(
                        title: 'Play',
                        onPressed: () => playing.value = true,
                      ),
                    ],
                    child: _rowOf(isPlaying ? const SizedBox() : cover),
                  ),
                ),
                if (isPlaying)
                  const Positioned(
                    key: Key('bar'),
                    left: 20,
                    top: 780,
                    child: cover,
                  ),
              ],
            ),
          ),
        ),
      );
      final flying = find.descendant(
        of: find.byKey(const Key('bar')),
        matching: find.byKey(_tile),
      );
      final rest = tester.getRect(find.byKey(_tile));
      await tester.openGlassContextMenu(find.byKey(_row));
      await tester.tap(find.text('Play').last);
      while (flying.evaluate().isEmpty) {
        await tester.pump(glassPumpStep);
      }
      // The held view stands a little larger under its menu.
      expect(
        tester.getRect(flying),
        rectMoreOrLessEquals(rest, epsilon: 12),
      );
      await tester.settleMotion();
      expect(tester.getRect(flying), const Rect.fromLTWH(20, 780, 40, 40));
    },
  );

  testWidgets('a source in the look of what a page zooms out of stays in the '
      'page below', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final card = MotionSource();
    final source = MotionSource();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: Center(
          child: GlassZoomSource(
            source: card,
            child: _rowOf(MotionSourceBox(source: source, child: _cover)),
          ),
        ),
      ),
    );
    final rest = tester.getRect(find.byKey(_tile));
    navigator.currentState!.push(
      GlassPageRoute<void>(
        source: card,
        builder: (_) => const ColoredBox(color: Color(0xFFFFFFFF)),
      ),
    );
    expect(await _staysWithItsRow(tester, source), isTrue);
    navigator.currentState!.pop();
    expect(await _staysWithItsRow(tester, source), isTrue);
    expect(source.geometry?.rect, rest);
  });
}
