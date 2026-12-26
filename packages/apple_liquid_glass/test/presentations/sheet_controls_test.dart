import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

final _letters = [
  for (var c = 'A'.codeUnitAt(0); c <= 'Z'.codeUnitAt(0); c++)
    String.fromCharCode(c),
];

const _pitch = 13.56;

void main() {
  for (final (name, detents) in [
    ('large', const [GlassSheetDetent.large]),
    ('medium', const [GlassSheetDetent.medium, GlassSheetDetent.large]),
  ]) {
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      for (final (from, to) in const [(10, 20), (15, 5)]) {
        testWidgets(
          'a ${kind.name} that slides from letter $from to letter $to '
          'of the index in a sheet at the $name detent picks the letters on '
          'its way, however fast, and moves neither the sheet nor the '
          'list',
          (tester) async {
            GlassTestWindows.iPhone.apply(tester);
            final picked = <int>[];
            final scroll = ScrollController();
            addTearDown(scroll.dispose);
            await presentSheet(
              tester,
              (context) => showGlassSheet<void>(
                context: context,
                detents: detents,
                builder: (_) => GlassSectionIndex(
                  key: sheetContentKey,
                  titles: _letters,
                  onSelected: picked.add,
                  child: ListView.builder(
                    controller: scroll,
                    itemCount: 80,
                    itemBuilder: (context, i) =>
                        SizedBox(height: 44, child: Text('Row $i')),
                  ),
                ),
              ),
            );
            final rest = sheetRect(tester);
            final strip = tester.getRect(
              find.descendant(
                of: find.byType(GlassSectionIndex),
                matching: find.byType(InputRegion),
              ),
            );
            final way = (to - from).sign;
            for (final letters in const [0.25, 1.0, 2.5]) {
              picked.clear();
              final finger = await tester.startGesture(
                strip.center + Offset(0, (from - 12.5) * _pitch),
                kind: kind,
              );
              await tester.pump(glassPumpStep);
              for (var gone = 0.0; gone < 10; gone += letters) {
                await finger.moveBy(Offset(0, letters * _pitch * way));
                await tester.pump(glassPumpStep);
                expect(
                  sheetRect(tester).center,
                  offsetMoreOrLessEquals(rest.center, epsilon: 0.1),
                  reason: '$letters letters a frame, $gone gone',
                );
              }
              expect((picked.first, picked.last), (from, to));
              expect(picked, hasLength(letters < 1 ? 11 : 10 / letters + 1));
              await finger.up();
              await tester.settleMotion();
              expect(sheetRect(tester), rest);
              expect(scroll.offset, 0);
            }
          },
        );
      }
    }
  }
}
