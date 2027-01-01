import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/painted_fills.dart';

// What a row holds, whose opacity tells how strongly the row shows.
const _content = Color(0xFF00FF00);
const _own = Color(0xFF3366CC);
const _mark = ColoredBox(
  color: _content,
  child: SizedBox.square(dimension: 20),
);

final Finder _page = find.byType(GlassTestApp);

// How strongly what the page's rows hold shows, from the top down.
List<double> _contents(WidgetTester tester) {
  final fills = paintedFills(tester.renderObject<RenderBox>(_page), _content)
    ..sort((a, b) => a.whole.top.compareTo(b.whole.top));
  return [for (final fill in fills) _rounded(fill.opacity)];
}

// How strongly the page shows [color] where it does most.
double _shown(WidgetTester tester, Color color) => _rounded(
  paintedFills(
    tester.renderObject<RenderBox>(_page),
    color,
  ).map((fill) => fill.opacity).fold(0, math.max),
);

double _rounded(double value) => (value * 100).round() / 100;

final Color _gray = GlassColors.quaternarySystemFill.color;
final double _whole = _rounded(_gray.a);

Future<void> _show(
  WidgetTester tester,
  Widget child, {
  GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
}) async {
  tester.view
    ..physicalSize = const Size(320, 500)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GlassTestApp(
      traits: traits,
      home: GlassPageScaffold(child: child),
    ),
  );
  await tester.settleMotion();
}

Widget _section({
  GlassListStyle? style,
  int? selected,
  bool menu = false,
  GlassListLayout layout = GlassListLayout.sidebar,
}) {
  final section = GlassListSection(
    layout: layout,
    style: style,
    children: [
      for (final id in [1, 2])
        GlassListRow(
          id: id,
          leading: _mark,
          title: Text('Row $id'),
          isSelected: id == selected,
          onPressed: () {},
        ),
    ],
  );
  return ListView(
    children: [
      if (menu)
        GlassListContextMenu<int>(
          menuBuilder: (context, ids) => [
            GlassMenuItem(title: 'Delete', onPressed: () {}),
          ],
          child: section,
        )
      else
        section,
    ],
  );
}

Widget _tabs({GlassTabSidebarStyle? style}) => Align(
  alignment: Alignment.topLeft,
  child: SizedBox(
    width: 280,
    child: GlassTabSidebar(
      destinations: const [
        GlassTabDestination(icon: _mark, label: Text('Row 1')),
        GlassTabDestination(icon: _mark, label: Text('Row 2')),
        GlassTabDestination(
          icon: _mark,
          label: Text('Row 3'),
          group: GlassTabGroup(
            id: 'group',
            label: Row(children: [_mark, Text('Group')]),
          ),
        ),
      ],
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      onCollapsedGroupsChanged: (_) {},
      style: style,
    ),
  ),
);

void main() {
  for (final (brightness, gray) in [
    (Brightness.light, _gray),
    (Brightness.dark, GlassColors.quaternarySystemFill.darkColor),
  ]) {
    testWidgets('a row of a sidebar list dims what it holds under a finger and '
        'takes no gray, ${brightness.name}', (tester) async {
      await _show(
        tester,
        _section(),
        traits: GlassTraitsOverrideData(brightness: brightness),
      );
      expect(_contents(tester), [1, 1]);
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Row 1')),
      );
      await tester.pump();
      expect(_contents(tester), [1, 1]);
      await tester.pumpMotionFrames(12);
      expect(_contents(tester), [0.4, 1]);
      expect(_shown(tester, gray), 0);

      await finger.up();
      await tester.pump();
      expect(_contents(tester), [1, 1]);
      expect(_shown(tester, gray), _rounded(gray.a));
      await tester.settleMotion();
      expect(_contents(tester), [1, 1]);
      expect(_shown(tester, gray), 0);
    });
  }

  testWidgets('a scroll that takes the finger leaves the row whole at once', (
    tester,
  ) async {
    await _show(tester, _section());
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Row 1')),
    );
    await tester.pumpMotionFrames(12);
    expect(_contents(tester), [0.4, 1]);
    await finger.moveBy(const Offset(0, -40));
    await tester.pump();
    expect(_contents(tester), [1, 1]);
    expect(_shown(tester, _gray), 0);
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets('a held row is whole again in the frame its menu takes the '
      'finger, with no gray on the way', (tester) async {
    await _show(tester, _section(menu: true));
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Row 1')),
    );
    final shown = <double>[];
    for (var frame = 0; frame < 40; frame++) {
      await tester.pump(glassPumpStep);
      shown.add(_contents(tester).reduce(math.min));
      expect(_shown(tester, _gray), 0, reason: 'frame $frame');
    }
    expect(shown.toSet(), {1, 0.4});
    final first = shown.indexOf(0.4);
    final last = shown.lastIndexOf(0.4);
    expect(shown.sublist(first, last + 1).toSet(), {0.4});
    expect((last + 2) * 16, inInclusiveRange(416, 448));
    await finger.cancel();
    await tester.settleMotion();
  });

  testWidgets('a selected row keeps its capsule under a finger', (
    tester,
  ) async {
    await _show(tester, _section(selected: 1));
    expect(_shown(tester, _gray), _whole);
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Row 1')),
    );
    await tester.pumpMotionFrames(12);
    expect(_contents(tester), [0.4, 1]);
    expect(_shown(tester, _gray), _whole);
    await finger.up();
    await tester.pump();
    expect(_contents(tester), [1, 1]);
    expect(_shown(tester, _gray), _whole);
    await tester.settleMotion();
  });

  testWidgets('rows with a color of their own, and those of other lists, fill '
      'under a finger', (tester) async {
    for (final (section, color) in [
      (_section(style: GlassListSection.styleFrom(overlayColor: _own)), _own),
      (
        _section(layout: GlassListLayout.insetGrouped),
        GlassColors.systemGray4.color,
      ),
    ]) {
      await _show(tester, section);
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Row 1')),
      );
      await tester.pumpMotionFrames(12);
      expect(_contents(tester), [1, 1]);
      expect(_shown(tester, color), 1);
      await finger.up();
      await tester.settleMotion();
    }
  });

  testWidgets('a row of the tab sidebar dims what it holds under a finger, the '
      'selected one on its pill, and so does the header of a group', (
    tester,
  ) async {
    await _show(tester, _tabs());
    expect(_contents(tester), [1, 1, 1, 1]);
    for (final (title, contents) in [
      ('Row 1', [0.4, 1, 1, 1]),
      ('Row 2', [1, 0.4, 1, 1]),
      ('Group', [1, 1, 0.4, 1]),
    ]) {
      final finger = await tester.startGesture(
        tester.getCenter(find.text(title)),
      );
      await tester.pumpMotionFrames(12);
      expect(_contents(tester), contents);
      expect(_shown(tester, _gray), 0);
      expect(_shown(tester, GlassColors.systemBlue.color), 1);
      await finger.cancel();
      await tester.pumpMotionFrames(2);
      expect(_contents(tester), [1, 1, 1, 1]);
      await tester.settleMotion();
    }
  });

  testWidgets('a row of the tab sidebar with a color of its own fills under a '
      'finger', (tester) async {
    await _show(
      tester,
      _tabs(style: GlassTabSidebar.styleFrom(overlayColor: _own)),
    );
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Row 1')),
    );
    await tester.pumpMotionFrames(12);
    expect(_contents(tester), [1, 1, 1, 1]);
    expect(_shown(tester, _own), 1);
    await finger.cancel();
    await tester.settleMotion();
  });

  testWidgets('a mouse lays half of the gray under a row, and gives way to the '
      'press', (tester) async {
    for (final (sidebar, pressed) in [
      (_section(), [0.4, 1]),
      (_tabs(), [0.4, 1, 1, 1]),
    ]) {
      await _show(tester, sidebar);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.text('Row 1')));
      await tester.settleMotion();
      expect(_contents(tester).toSet(), {1});
      expect(_shown(tester, _gray), _rounded(_gray.a / 2));
      await mouse.down(tester.getCenter(find.text('Row 1')));
      await tester.pumpMotionFrames(12);
      expect(_contents(tester), pressed);
      expect(_shown(tester, _gray), 0);
      await mouse.cancel();
      await mouse.removePointer();
      await tester.settleMotion();
    }
  });
}
