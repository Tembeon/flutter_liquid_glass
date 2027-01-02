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
  Future<int Function()> pumpPage(
    WidgetTester tester,
    Widget control, {
    GlassRenderer renderer = const FlatGlassRenderer(),
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    var paints = 0;
    final page = PaintProbe(() => paints++);
    await tester.pumpWidget(
      GlassTestApp(
        renderer: renderer,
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

  // Glass of the layer kinds always draws in a layer. Flat glass takes one as
  // the press first moves it.
  final glass = <GlassRenderer, int>{
    const LiquidGlassRenderer(): 0,
    const FakeGlassRenderer(): 0,
    const FlatGlassRenderer(): 1,
  };

  // The first of two draws what they run together into, the other is pressed.
  final pair = Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      GlassButton(onPressed: () {}, child: const Text('Remove')),
      GlassButton(onPressed: () {}, child: const Text('Add')),
    ],
  );
  final buttons = <String, Widget>{
    'a glass button': GlassButton(onPressed: () {}, child: const Text('Add')),
    'two glass buttons that run together': GlassContainer(
      spacing: 40,
      child: pair,
    ),
    'two glass buttons that run together in a clip': GlassContainer(
      spacing: 40,
      child: ClipRect(
        child: Padding(padding: const EdgeInsets.all(40), child: pair),
      ),
    ),
  };

  for (final MapEntry(key: renderer, value: turns) in glass.entries) {
    for (final MapEntry(key: name, value: control) in buttons.entries) {
      testWidgets('$name of $renderer leaves the page around it as it was '
          'painted through a press', (tester) async {
        final paints = await pumpPage(
          tester,
          FittedBox(fit: BoxFit.none, child: control),
          renderer: renderer,
        );
        await tester.settleMotion();
        final label = find.text('Add');
        final body = tester.getRect(label);
        paints();
        final finger = await tester.startGesture(tester.getCenter(label));
        await tester.pumpMotionFrames(40);
        expect(tester.getRect(label), isNot(body));
        expect(paints(), turns, reason: 'pressed');
        for (var i = 0; i < 10; i++) {
          await finger.moveBy(const Offset(2, 1));
          await tester.pump(glassPumpStep);
        }
        expect(paints(), 0, reason: 'the finger pulls it');
        await finger.up();
        await tester.settleMotion();
        expect(tester.getRect(label), body);
        expect(paints(), turns, reason: 'it came to rest');
      });

      testWidgets('$name of $renderer leaves the page around it as it was '
          'painted through a press under Reduce Motion', (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        final paints = await pumpPage(
          tester,
          FittedBox(fit: BoxFit.none, child: control),
          renderer: renderer,
        );
        await tester.settleMotion();
        final label = find.text('Add');
        paints();
        final finger = await tester.startGesture(tester.getCenter(label));
        await tester.pumpMotionFrames(40);
        expect(paints(), turns, reason: 'pressed');
        await finger.up();
        await tester.settleMotion();
        expect(paints(), turns, reason: 'it came to rest');
      });
    }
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

  testWidgets('a tapped row leaves the page around it as it was painted while '
      'its fill fades', (tester) async {
    final row = GlassListRow(title: const Text('Sound'), onPressed: () {});
    final paints = await pumpPage(tester, row);
    await tester.pump(glassPumpStep);
    paints();
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(GlassListRow)),
    );
    await tester.pumpMotionFrames(20);
    expect(paints(), 1, reason: 'the fill shows');
    await finger.up();
    await tester.pumpMotionFrames(20);
    expect(paints(), 1, reason: 'it takes a layer as the fade starts');
    await tester.pumpMotionFrames(40);
    expect(paints(), 1, reason: 'it gives the layer back once it is over');
  });
}
