// Whoever goes through a screen with Tab sees where the focus is: the picture
// changes at the stop it comes to.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/accessibility_scenes.dart';

const _shot = Key('shot');

Future<List<int>> _pixels(WidgetTester tester) async {
  final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(_shot));
  final pixels = await tester.runAsync(() async {
    final image = await box.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint8List();
  });
  return pixels!;
}

// How many pixels in [rect] are seen to differ, on a screen [width] across.
int _apart(List<int> a, List<int> b, Rect rect, int width) {
  var count = 0;
  for (var i = 0; i < a.length; i += 4) {
    final at = i ~/ 4;
    if (!rect.contains(
      Offset((at % width).toDouble(), (at ~/ width).toDouble()),
    )) {
      continue;
    }
    if ([for (var c = 0; c < 3; c++) (a[i + c] - b[i + c]).abs()].any(
      (by) => by > 20,
    )) {
      count++;
    }
  }
  return count;
}

String _nameOf(WidgetTester tester, FocusNode node) {
  final data = tester
      .getSemantics(find.byElementPredicate((e) => identical(e, node.context)))
      .getSemanticsData();
  return '"${data.label}" at ${node.rect}';
}

/// Goes through the screen with Tab, and returns the names of its stops, which
/// all have to show the focus but a text field, whose caret does.
Future<List<String>> _stops(WidgetTester tester) async {
  final seen = {FocusManager.instance.primaryFocus!};
  final names = <String>[];
  var before = await _pixels(tester);
  while (true) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.settleMotion();
    final node = FocusManager.instance.primaryFocus!;
    if (node.skipTraversal || !seen.add(node)) return names;
    names.add(_nameOf(tester, node));
    final shown = await _pixels(tester);
    if (node.context!.findAncestorWidgetOfExactType<EditableText>() == null) {
      expect(
        _apart(
          before,
          shown,
          node.rect.inflate(4),
          tester.view.physicalSize.width ~/ tester.view.devicePixelRatio,
        ),
        greaterThan(20),
        reason: names.last,
      );
    }
    before = shown;
  }
}

Future<void> _show(WidgetTester tester, Widget home) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _shot,
      child: GlassTestApp(home: home),
    ),
  );
  await tester.settleMotion();
}

void main() {
  for (final MapEntry(key: name, value: scene) in accessibilityScenes.entries) {
    testWidgets('$name shows the focus at every stop', (tester) async {
      await _show(tester, Builder(builder: (context) => scene.page()));
      await scene.enter?.call(tester);
      await _stops(tester);
      await scene.leave?.call(tester);
    });
  }

  testWidgets("the title's menu shows the focus", (tester) async {
    await _show(
      tester,
      GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: const Text('Trip'),
          titleMenu: [GlassMenuItem(title: 'Rename', onPressed: () {})],
        ),
        child: const SizedBox.expand(),
      ),
    );
    expect(await _stops(tester), contains(startsWith('"Trip"')));
  });

  testWidgets('the edit controls of a list show the focus', (tester) async {
    await _show(
      tester,
      GlassListEditing<Object?>(
        editing: true,
        child: GlassListSection(
          children: [
            GlassListRow(
              title: const Text('Fern'),
              accessories: [GlassListAccessory.delete(onPressed: () {})],
            ),
            GlassListRow(
              title: const Text('Add a plant'),
              accessories: [GlassListAccessory.insert(onPressed: () {})],
            ),
          ],
        ),
      ),
    );
    final stops = await _stops(tester);
    expect(stops, contains(startsWith('"Delete')));
    expect(stops, contains(startsWith('"Insert')));
  });

  for (final showsHandle in [true, false]) {
    testWidgets('the band at the top of a sheet '
        '${showsHandle ? 'with' : 'without'} a drag handle shows the focus', (
      tester,
    ) async {
      await _show(
        tester,
        Builder(
          builder: (context) => Center(
            child: GlassButton(
              onPressed: () => showGlassSheet<void>(
                context: context,
                detents: const [
                  GlassSheetDetent.medium,
                  GlassSheetDetent.large,
                ],
                showDragHandle: showsHandle,
                builder: (_) => const SizedBox.expand(),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.settleMotion();
      expect(await _stops(tester), contains(startsWith('"Sheet grabber')));
    });
  }
}
