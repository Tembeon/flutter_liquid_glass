import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _letters = [
  for (var c = 'A'.codeUnitAt(0); c <= 'Z'.codeUnitAt(0); c++)
    String.fromCharCode(c),
];

Widget _app(List<int> picked) => MediaQuery(
  data: const MediaQueryData(
    size: Size(402, 874),
    padding: EdgeInsets.only(top: 62, bottom: 34),
  ),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassScope(
      renderer: const FlatGlassRenderer(),
      child: GlassSectionIndex(
        titles: _letters,
        onSelected: picked.add,
        child: ListView(
          children: [
            for (var i = 0; i < 80; i++)
              SizedBox(height: 44, child: Text('Row $i')),
          ],
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('a 15 point strip at the trailing edge of the safe area holds '
      'the titles 13.79 apart around its middle', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app([]));
    final strip = tester.getRect(find.byType(InputRegion).last);
    expect(strip, const Rect.fromLTRB(387, 62, 402, 840));
    final a = tester.getCenter(find.text('A'));
    final z = tester.getCenter(find.text('Z'));
    expect(z.dy - a.dy, moreOrLessEquals(25 * 13.79, epsilon: 0.01));
    expect((a.dy + z.dy) / 2, moreOrLessEquals(strip.center.dy));
    final style = tester.widget<Text>(find.text('M')).style!;
    expect(style.fontSize, 11);
    expect(style.fontWeight, FontWeight.w600);
  });

  testWidgets('a touch picks the title under it at once, a slide picks each '
      'it passes, past the ends the first and the last, beyond the strip '
      'nothing', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final picked = <int>[];
    await tester.pumpWidget(_app(picked));
    final strip = tester.getRect(find.byType(InputRegion).last);
    final first = strip.center.dy - 13 * 13.56;
    Offset at(double y) => Offset(strip.center.dx, y);

    final gesture = await tester.startGesture(at(first + 13 * 13.56 + 2));
    await tester.pump();
    expect(picked, [13]);
    for (final y in [
      first + 14 * 13.56 + 2,
      first + 15 * 13.56 + 2,
      first + 15 * 13.56 + 6,
    ]) {
      await gesture.moveTo(at(y));
      await tester.pump();
    }
    expect(picked, [13, 14, 15]);
    await gesture.moveTo(at(strip.top + 4));
    await tester.pump();
    expect(picked.last, 0);
    await gesture.moveTo(at(strip.top - 20));
    await tester.pump();
    await gesture.moveTo(at(strip.bottom - 4));
    await tester.pump();
    expect(picked.last, 25);
    final count = picked.length;
    await gesture.up();
    await tester.pump();
    expect(picked, hasLength(count));
  });
}
