import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/trackpad.dart';

final class _List(
  final ScrollController scroll,
  final List<String> heard,
  final Rect strip,
);

Future<_List> _show(
  WidgetTester tester, {
  TextDirection direction = TextDirection.ltr,
}) async {
  final scroll = ScrollController(initialScrollOffset: 500);
  addTearDown(scroll.dispose);
  final heard = <String>[];
  await tester.pumpWidget(
    GlassTestApp(
      home: Directionality(
        textDirection: direction,
        child: GlassSectionIndex(
          titles: const ['A', 'B', 'C', 'D', 'E'],
          onSelected: (i) => heard.add('title $i'),
          child: ListView(
            controller: scroll,
            children: [
              for (var i = 0; i < 80; i++)
                InputRegion(
                  interactions: [
                    PressInteraction(onTap: (_) => heard.add('row $i')),
                    SecondaryClickInteraction(
                      onClick: (_, _) => heard.add('menu $i'),
                    ),
                  ],
                  child: SizedBox(height: 44, child: Text('Row $i')),
                ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.settleMotion();
  return _List(scroll, heard, tester.getRect(find.byType(InputRegion).last));
}

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('the wheel over the strip scrolls the list under it, '
        '${direction.name}', (tester) async {
      final list = await _show(tester, direction: direction);
      for (final (at, by) in [
        (list.strip.topCenter + const Offset(0, 20), 60.0),
        (list.strip.center, 60.0),
        (list.strip.center, -60.0),
      ]) {
        final from = list.scroll.offset;
        await tester.sendEventToBinding(
          PointerScrollEvent(position: at, scrollDelta: Offset(0, by)),
        );
        await tester.pump();
        expect(list.scroll.offset - from, by);
      }
      expect(list.heard, isEmpty);
    });

    testWidgets('two fingers on a trackpad over the strip scroll the list '
        'under it, ${direction.name}', (tester) async {
      final list = await _show(tester, direction: direction);
      final fingers = await TrackpadFingers.down(tester, list.strip.center);
      await fingers.moveBy(const Offset(0, -120));
      expect(list.scroll.offset, greaterThan(580));
      await fingers.moveBy(const Offset(0, 240));
      expect(list.scroll.offset, lessThan(480));
      await fingers.lift();
      await tester.settleMotion();
      expect(list.heard, isEmpty);
    });
  }

  testWidgets('a press on the strip stays its own: the row under it hears '
      'neither a tap nor a right click', (tester) async {
    final list = await _show(tester);
    await tester.tapAt(list.strip.center);
    await tester.settleMotion();
    expect(list.heard, ['title 2']);
    await tester.tapAt(
      list.strip.center,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    await tester.settleMotion();
    expect(list.heard, ['title 2']);
  });

  testWidgets('two fingers over the strip of an index on a sheet scroll its '
      'list and leave the sheet', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final scroll = ScrollController(initialScrollOffset: 500);
    addTearDown(scroll.dispose);
    late BuildContext page;
    await tester.pumpWidget(
      GlassTestApp(
        home: Builder(
          builder: (context) {
            page = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    unawaited(
      showGlassSheet<void>(
        context: page,
        detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
        builder: (context) => GlassSectionIndex(
          titles: const ['A', 'B', 'C'],
          child: ListView(
            controller: scroll,
            children: [
              for (var i = 0; i < 80; i++)
                SizedBox(height: 44, child: Text('Row $i')),
            ],
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final strip = find.descendant(
      of: find.byType(GlassSectionIndex),
      matching: find.byType(InputRegion),
    );
    final sheet = tester.getRect(find.byType(ListView));
    Future<double> panned(TrackpadFingers fingers) async {
      final from = scroll.offset;
      await fingers.moveBy(const Offset(0, -120));
      return scroll.offset - from;
    }

    final list = await TrackpadFingers.down(tester, sheet.center);
    final beside = await panned(list);
    await list.lift();
    await tester.settleMotion();
    scroll.jumpTo(500);
    await tester.pump();

    final fingers = await TrackpadFingers.down(tester, tester.getCenter(strip));
    expect(await panned(fingers), beside);
    expect(tester.getRect(find.byType(ListView)), sheet);
    await fingers.moveBy(const Offset(0, 240));
    expect(scroll.offset, lessThan(480));
    expect(tester.getRect(find.byType(ListView)), sheet);
    await fingers.lift();
  });
}
