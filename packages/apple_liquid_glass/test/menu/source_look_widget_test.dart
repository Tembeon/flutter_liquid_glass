// What the control an open menu grew out of shows as the menu closes: the
// control as it is by then, though it changed while the menu hid it.
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/capturing_view.dart';

const _screen = Key('screen');

/// The control's own look, as the last frame drew it.
Map<String, ({Rect rect, String color})> _look(GlassContinuityProbe probe) {
  final line = RegExp(
    r'^(.+?) \(.*GlassSourceContent.*\): '
    r'([\d.-]+), ([\d.-]+), ([\d.-]+) x ([\d.-]+) opacity .* color (.*)$',
  );
  return {
    for (final match in probe.drawn.map(line.firstMatch).nonNulls)
      match[1]!: (
        rect: Rect.fromLTWH(
          double.parse(match[2]!),
          double.parse(match[3]!),
          double.parse(match[4]!),
          double.parse(match[5]!),
        ),
        color: match[6]!,
      ),
  };
}

Future<GlassContinuityProbe> _show(
  WidgetTester tester,
  Widget child, {
  bool reduced = false,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _screen,
      child: GlassTestApp(
        home: MotionTraitsOverride(
          reduceMotion: reduced,
          prefersCrossFade: reduced,
          child: child,
        ),
      ),
    ),
  );
  await tester.settleMotion();
  return GlassContinuityProbe(tester);
}

/// The control's look in each frame until the menu that closes is gone.
Future<List<Map<String, ({Rect rect, String color})>>> _closing(
  WidgetTester tester,
  GlassContinuityProbe probe,
) async {
  final looks = <Map<String, ({Rect rect, String color})>>[];
  for (var i = 0; i < 90; i++) {
    await probe.pump(1);
    if (_look(probe) case final look when look.isNotEmpty) looks.add(look);
  }
  expect(find.text('Rename'), findsNothing);
  expect(looks, hasLength(greaterThan(60)));
  return looks;
}

void main() {
  for (final reduced in [false, true]) {
    final suffix = reduced ? ' under Reduce Motion' : '';

    testWidgets('a title chosen in its menu is the one the menu closes '
        'with$suffix', (tester) async {
      var value = 'Medium';
      final probe = await _show(
        tester,
        reduced: reduced,
        Center(
          child: StatefulBuilder(
            builder: (_, setState) => GlassPopUpButton<String>(
              value: value,
              onChanged: (chosen) => setState(() => value = chosen),
              menuChildren: const [
                GlassPopUpItem(value: 'Medium', title: 'Medium'),
                GlassPopUpItem(value: 'Rename', title: 'Rename'),
              ],
            ),
          ),
        ),
      );
      await probe.pump(1);
      expect(_look(probe), contains('"Medium"'));
      await tester.tap(find.text('Medium'));
      await tester.settleMotion();
      await tester.tap(find.text('Rename'));
      for (var i = 0; i < 90; i++) {
        await probe.pump(1);
        expect(_look(probe), isNot(contains('"Medium"')), reason: 'frame $i');
      }
      expect(_look(probe), contains('"Rename"'));
    });

    testWidgets('a menu open as the appearance turns closes with the control '
        'in the new one$suffix', (tester) async {
      final controller = GlassMenuController();
      final probe = await _show(
        tester,
        reduced: reduced,
        Center(
          child: GlassPopUpButton<String>(
            controller: controller,
            value: 'Medium',
            onChanged: (_) {},
            menuChildren: const [
              GlassPopUpItem(value: 'Rename', title: 'Rename'),
            ],
          ),
        ),
      );
      await probe.pump(1);
      final light = _look(probe)['stroke']!.color;
      controller.open();
      await tester.settleMotion();
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.settleMotion();
      controller.close();
      final looks = await _closing(tester, probe);
      final dark = looks.last['stroke']!.color;
      expect(dark, isNot(light));
      for (final (i, look) in looks.indexed) {
        expect(look['stroke']!.color, dark, reason: 'frame $i');
      }
    });

    testWidgets("a title's menu open as the reading direction turns closes "
        'with the title as it reads then$suffix', (tester) async {
      final direction = ValueNotifier(TextDirection.rtl);
      addTearDown(direction.dispose);
      final page = GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: const Text('Draft'),
          titleMenu: [GlassMenuItem(title: 'Rename', onPressed: () {})],
        ),
        child: const SizedBox.expand(),
      );
      final probe = await _show(
        tester,
        reduced: reduced,
        ValueListenableBuilder(
          valueListenable: direction,
          builder: (_, direction, page) =>
              Directionality(textDirection: direction, child: page!),
          child: page,
        ),
      );
      double glyphFromTitle(Map<String, ({Rect rect, String color})> look) =>
          look['stroke']!.rect.center.dx - look['"Draft"']!.rect.center.dx;

      await probe.pump(1);
      expect(glyphFromTitle(_look(probe)), isNegative);
      await tester.tap(find.text('Draft'));
      await tester.settleMotion();
      direction.value = TextDirection.ltr;
      await tester.settleMotion();
      await tester.tapAt(const Offset(20, 800));
      for (final (i, look) in (await _closing(tester, probe)).indexed) {
        expect(glyphFromTitle(look), isPositive, reason: 'frame $i');
      }
    });
  }

  testWidgets('a title pressed while its faded menu still goes rises under the '
      'finger once Reduce Motion is off', (tester) async {
    final reduced = ValueNotifier(true);
    addTearDown(reduced.dispose);
    final probe = await _show(
      tester,
      ValueListenableBuilder(
        valueListenable: reduced,
        builder: (_, reduced, page) => MotionTraitsOverride(
          reduceMotion: reduced,
          prefersCrossFade: false,
          child: page!,
        ),
        child: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Draft'),
            titleMenu: [GlassMenuItem(title: 'Rename', onPressed: () {})],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await probe.pump(1);
    double width() => _look(probe)['"Draft"']!.rect.width;
    final rest = width();
    final title = tester.getCenter(find.text('Draft'));
    await tester.tapAt(title);
    await tester.settleMotion();
    await tester.tapAt(const Offset(20, 800));
    reduced.value = false;
    await probe.pump(20);
    expect(find.text('Rename'), findsOneWidget);
    expect(width(), rest);
    probe.takeJumps();
    final finger = await tester.startGesture(title);
    final widths = <double>[];
    for (var i = 0; i < 12; i++) {
      await probe.pump(1);
      widths.add(width());
    }
    expect(widths[6], greaterThan(rest * 1.08));
    expect(widths.last, greaterThan(rest * 1.12));
    for (final (i, now) in widths.indexed.skip(1)) {
      expect((now - widths[i - 1]).abs(), lessThan(4), reason: 'frame $i');
    }
    expect(probe.takeJumps(), isEmpty);
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets('a label that changes in the middle of a control as its menu '
      'closes stays in the middle', (tester) async {
    final controller = GlassMenuController();
    final label = ValueNotifier('Two');
    addTearDown(label.dispose);
    await _show(
      tester,
      Center(
        child: GlassMenuAnchor(
          controller: controller,
          menuChildren: [GlassMenuItem(title: 'Rename', onPressed: () {})],
          builder: (_, _, _) => GlassSource(
            description: const GlassSourceDescription(),
            child: SizedBox(
              width: 240,
              height: 44,
              child: GlassSurface(
                child: Center(
                  child: GlassSourceContent(
                    child: ValueListenableBuilder(
                      valueListenable: label,
                      builder: (_, label, _) => Text(label),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final control = tester.getRect(find.byType(GlassSurface));
    // The label's ink across the control, whose glyphs are black boxes here.
    Future<({double left, double right})> ink() async {
      final pixels = await boundaryPixels(tester, find.byKey(_screen));
      final dark = [
        for (var x = control.left.ceil(); x < control.right; x++)
          if (pixels.rgbaAt(x, control.center.dy.round())
              case (
                :final r,
                g: _,
                b: _,
                :final a,
              )
              when a > 200 && r < 60)
            x,
      ];
      return (left: dark.first.toDouble(), right: dark.last + 1.0);
    }

    controller.open();
    await tester.settleMotion();
    controller.close();
    for (var i = 0; i < 16; i++) {
      await tester.pump(glassPumpStep);
    }
    expect((await ink()).right - (await ink()).left, lessThan(70));
    label.value = 'Hundreds';
    for (var i = 0; i < 30; i++) {
      await tester.pump(glassPumpStep);
      if (i % 5 != 0) continue;
      final (:left, :right) = await ink();
      expect(right - left, greaterThan(120), reason: 'frame $i');
      expect(
        (left + right) / 2,
        moreOrLessEquals(control.center.dx, epsilon: 1.5),
        reason: 'frame $i',
      );
    }
  });
}
