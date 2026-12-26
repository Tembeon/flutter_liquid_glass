import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/color_picker.dart';

void main() {
  setUp(MotionClock.debugReset);

  late Color color;

  Future<void> pump(WidgetTester tester) {
    color = const Color(0xFFFFFFFF);
    return tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: SizedBox(
            width: 240,
            child: ColorGrid(color: color, onChanged: (to) => color = to),
          ),
        ),
      ),
    );
  }

  testWidgets('a finger picks each cell it slides over', (tester) async {
    await pump(tester);
    final at = tester.getTopLeft(find.byType(ColorGrid));
    final finger = await tester.startGesture(at + const Offset(30, 90));
    await tester.pump();
    expect(color, const GridColor(4 * 12 + 1).color);
    await finger.moveTo(at + const Offset(110, 110));
    await tester.pump();
    expect(color, const GridColor(5 * 12 + 5).color);
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets('the arrow keys pick', (tester) async {
    await pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.settleMotion();
    expect(color, GridColor.values[12].color);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.settleMotion();
    expect(color, GridColor.values[13].color);
  });

  test('every color finds its own cell and has a name of its own', () {
    final names = {for (final cell in GridColor.values) cell.name};
    expect(names, hasLength(GridColor.values.length));
    for (final cell in GridColor.values) {
      expect(GridColor.nearest(cell.color).color, cell.color);
    }
  });
}
