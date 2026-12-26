// The way of a navigation bar's inline title to the room its bar's items leave
// it.
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a title that changes its own width stands at once, whatever '
      'the items beside it did before', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Future<void> show({required int items, required double width}) =>
        tester.pumpWidget(
          GlassTestApp(
            home: GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                title: SizedBox(
                  key: const Key('title'),
                  width: width,
                  height: 20,
                ),
                trailing: [
                  for (var i = 0; i < items; i++)
                    GlassBarItem(
                      key: ValueKey(i),
                      icon: const SizedBox.square(dimension: 20),
                      semanticLabel: 'item $i',
                      onPressed: () {},
                    ),
                ],
              ),
              child: const SizedBox.expand(),
            ),
          ),
        );
    double left() => tester.getTopLeft(find.byKey(const Key('title'))).dx;

    await show(items: 1, width: 60);
    await tester.settleMotion();
    // The room is another one, and the title fits in the middle of it still.
    await show(items: 2, width: 60);
    await tester.settleMotion();
    expect(left(), 171);
    await show(items: 2, width: 100);
    expect(left(), 151);
    await tester.pump(glassPumpStep);
    expect(left(), 151);
  });
}
