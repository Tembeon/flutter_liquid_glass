import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'paint_probe.dart';

// A page paints in one layer with every control on it that has none of its
// own: a press or a hover that fades there paints the page again on each of
// its frames, and glass over the page reads it anew.
void main() {
  Future<int Function()> pumpPage(WidgetTester tester, Widget control) async {
    GlassTestWindows.iPhone.apply(tester);
    var paints = 0;
    final page = PaintProbe(() => paints++);
    await tester.pumpWidget(
      GlassTestApp(
        home: CustomPaint(
          painter: page,
          child: Center(child: SizedBox(width: 200, child: control)),
        ),
      ),
    );
    return () {
      final since = paints;
      paints = 0;
      return since;
    };
  }

  final pressed = <String, Widget>{
    'a gray button': GlassButton.gray(
      onPressed: () {},
      child: const Text('Add'),
    ),
    'a tinted button': GlassButton.tinted(
      onPressed: () {},
      child: const Text('Add'),
    ),
    'a filled button': GlassButton.filled(
      onPressed: () {},
      child: const Text('Add'),
    ),
    'a compact date': GlassCompactDatePicker(
      mode: GlassDatePickerMode.date,
      value: DateTime(2026, 11, 14),
      onChanged: (_) {},
    ),
  };

  for (final MapEntry(key: name, value: control) in pressed.entries) {
    testWidgets('$name leaves the page around it as it was painted through a '
        'press', (tester) async {
      final paints = await pumpPage(tester, control);
      final finger = await tester.createGesture();
      addTearDown(finger.removePointer);
      final at = tester.getCenter(find.byType(control.runtimeType));
      paints();
      await finger.down(at);
      await tester.pumpMotionFrames(40);
      expect(paints(), 0, reason: 'pressed');
      await finger.moveTo(at + const Offset(0, 200));
      await tester.pumpMotionFrames(40);
      expect(paints(), 0, reason: 'let go beside it');
      await finger.up();
      await tester.settleMotion();
    });
  }

  final hovered = <String, Widget>{
    'a glass button': GlassButton(onPressed: () {}, child: const Text('Add')),
    'a stepper': GlassStepper(value: 1, onChanged: (_) {}),
    'a text field': const GlassTextField(),
    'a row outside a list': GlassListRow(
      title: const Text('Sound'),
      onPressed: () {},
    ),
  };

  for (final MapEntry(key: name, value: control) in hovered.entries) {
    testWidgets('$name leaves the page around it as it was painted while a '
        'hover fades', (tester) async {
      final paints = await pumpPage(tester, control);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump(glassPumpStep);
      paints();
      await mouse.moveTo(tester.getCenter(find.byType(control.runtimeType)));
      await tester.pumpMotionFrames(40);
      expect(paints(), 1, reason: 'it takes a layer as the hover starts');
      await mouse.moveTo(Offset.zero);
      await tester.pumpMotionFrames(40);
      expect(paints(), 1, reason: 'it gives the layer back once it is over');
    });
  }
}
