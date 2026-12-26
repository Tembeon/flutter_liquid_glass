import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/list_host.dart';

void main() {
  for (final direction in TextDirection.values) {
    for (final into in [true, false]) {
      testWidgets("a row's detail takes touches where it shows, in every "
          'frame ${into ? 'into' : 'out of'} editing, ${direction.name}', (
        tester,
      ) async {
        var editing = !into;
        late StateSetter set;
        await tester.pumpWidget(
          listHost(
            Directionality(
              textDirection: direction,
              child: StatefulBuilder(
                builder: (context, setState) {
                  set = setState;
                  return GlassListEditing(
                    editing: editing,
                    child: GlassListSection(
                      children: [
                        GlassListRow(
                          title: const Text('Title'),
                          detail: Listener(
                            behavior: HitTestBehavior.opaque,
                            onPointerDown: (_) {},
                            child: const SizedBox(
                              key: ValueKey('detail'),
                              width: 30,
                              height: 20,
                            ),
                          ),
                          accessories: [
                            GlassListAccessory.delete(onPressed: () {}),
                            const GlassListAccessory.disclosureIndicator(),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.settleMotion();
        final listener = tester.renderObject(
          find
              .ancestor(
                of: find.byKey(const ValueKey('detail')),
                matching: find.byType(Listener),
              )
              .first,
        );
        withSpring(Spring.smooth, () => set(() => editing = into));
        for (var i = 0; i < 40; i++) {
          await tester.pump(glassPumpStep);
          final detail = tester.getRect(find.byKey(const ValueKey('detail')));
          for (final at in [
            detail.center,
            detail.centerLeft + const Offset(1, 0),
            detail.centerRight - const Offset(1, 0),
          ]) {
            expect(
              tester.hitTestOnBinding(at).path.map((entry) => entry.target),
              contains(listener),
              reason: 'frame $i at $at',
            );
          }
        }
      });
    }
  }
}
