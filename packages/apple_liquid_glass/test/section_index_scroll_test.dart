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

  for (final (what, handoff) in [
    ('goes along with its list', null),
    ('leaves its list alone', ScrollHandoff.none),
  ]) {
    testWidgets('two fingers over the strip of an index do what they do beside '
        'it on a sheet that $what', (tester) async {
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
          builder: (context) {
            final index = GlassSectionIndex(
              titles: const ['A', 'B', 'C'],
              child: ListView(
                controller: scroll,
                children: [
                  for (var i = 0; i < 80; i++)
                    SizedBox(height: 44, child: Text('Row $i')),
                ],
              ),
            );
            return handoff == null
                ? index
                : ScrollHandoffRegion(handoff: handoff, child: index);
          },
        ),
      );
      await tester.settleMotion();
      final strip = find.descendant(
        of: find.byType(GlassSectionIndex),
        matching: find.byType(InputRegion),
      );
      final list = find.byType(ListView);
      final sheet = tester.getRect(list);

      Future<List<({double scrolled, double sheet})>> panned(Offset at) async {
        final fingers = await TrackpadFingers.down(tester, at);
        final seen = <({double scrolled, double sheet})>[];
        for (final by in const [-120.0, 220.0]) {
          await fingers.moveBy(Offset(0, by), steps: 20);
          seen.add((
            scrolled: scroll.offset - 500,
            sheet: tester.getRect(list).top - sheet.top,
          ));
        }
        await fingers.lift();
        await tester.settleMotion();
        scroll.jumpTo(500);
        await tester.pump();
        expect(tester.getRect(list), sheet);
        return seen;
      }

      final beside = await panned(sheet.center);
      final over = await panned(tester.getCenter(strip));
      final [up, down] = beside;
      if (handoff == null) {
        expect((up.scrolled, down.scrolled), (0, 0));
        expect(up.sheet, lessThan(-60));
        expect(down.sheet, greaterThan(60));
      } else {
        expect((up.sheet, down.sheet), (0, 0));
        expect(up.scrolled, greaterThan(60));
        expect(down.scrolled, lessThan(-60));
      }
      for (final (i, seen) in over.indexed) {
        expect(seen.scrolled, beside[i].scrolled);
        expect(seen.sheet, moreOrLessEquals(beside[i].sheet, epsilon: 1));
      }
    });
  }
}
