import 'dart:typed_data';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/painted_fills.dart';

const _window = Size(320, 500);

Finder _row(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(GlassListRow));

int _separators(WidgetTester tester) => paintedFills(
  tester.renderObject<RenderBox>(find.byType(GlassListSection)),
  GlassColors.separator.color,
).where((fill) => fill.shown.height > 0).length;

Future<int Function(Offset at)> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  late ByteData data;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    data = (await image.toByteData())!;
    image.dispose();
  });
  return (Offset at) =>
      data.getUint32(
        (at.dy.floor() * _window.width.toInt() + at.dx.floor()) * 4,
      ) >>
      8;
}

void main() {
  Future<void> show(
    WidgetTester tester,
    Widget list, {
    Brightness brightness = Brightness.light,
    TextDirection direction = TextDirection.ltr,
  }) async {
    tester.view
      ..physicalSize = _window
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        child: GlassTestApp(
          traits: GlassTraitsOverrideData(brightness: brightness),
          textDirection: direction,
          home: GlassPageScaffold(
            backgroundColor: GlassColors.secondarySystemBackground,
            // Below the banner of a debug build.
            child: ListView(
              padding: const EdgeInsets.only(top: 60),
              children: [list],
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
  }

  for (final direction in TextDirection.values) {
    testWidgets('a sidebar section has the sizes of the iOS sidebar list, '
        '${direction.name}', (tester) async {
      await show(
        tester,
        const GlassListSection(
          layout: GlassListLayout.sidebar,
          header: Text('Mailboxes'),
          footer: Text('Updated'),
          children: [
            GlassListRow(title: Text('Plain')),
            GlassListRow(
              leading: SizedBox(key: Key('symbol'), width: 20, height: 20),
              title: Text('Symbol'),
            ),
            GlassListRow(title: Text('Title'), subtitle: Text('Subtitle')),
            GlassListRow(header: true, title: Text('Header row')),
          ],
        ),
        direction: direction,
      );
      // From the leading side.
      (double, double) across(Finder finder) {
        final rect = tester.getRect(finder);
        return direction == TextDirection.ltr
            ? (rect.left, rect.right)
            : (_window.width - rect.right, _window.width - rect.left);
      }

      final section = tester.getRect(find.byType(GlassListSection));
      final plain = tester.getRect(_row('Plain'));
      expect(plain.top - section.top, moreOrLessEquals(44, epsilon: 0.5));
      expect(across(_row('Plain')), (16, 304));
      expect(plain.height, 44);
      expect(tester.getSize(_row('Symbol')).height, 44);
      // 62 in the system's font, whose lines are 20.33 and 15.67 tall.
      expect(tester.getSize(_row('Title')).height, 11 + 17 + 4 + 13 + 11);
      expect(tester.getSize(_row('Header row')).height, 44);
      expect(across(find.text('Mailboxes')).$1, 32);
      expect(across(find.text('Plain')).$1, 32);
      expect(across(find.text('Header row')).$1, 32);
      expect(across(find.text('Updated')).$1, 32);
      final (symbol, symbolEnd) = across(find.byKey(const Key('symbol')));
      expect((symbol + symbolEnd) / 2, 46);
      expect(across(find.text('Symbol')).$1, 70);
      expect(
        tester.getTopLeft(find.text('Subtitle')).dy -
            tester.getBottomLeft(find.text('Title')).dy,
        moreOrLessEquals(4, epsilon: 0.5),
      );
      final last = tester.getRect(_row('Header row')).bottom;
      expect(
        tester.getTopLeft(find.text('Updated')).dy - last,
        moreOrLessEquals(8, epsilon: 0.5),
      );
      expect(
        section.bottom - last,
        moreOrLessEquals(8 + 13 + 6 + 10, epsilon: 0.5),
      );
      expect(_separators(tester), 0);
    });
  }

  testWidgets('a sidebar section with no header starts with its first row, and '
      'shows separators where it is asked to', (tester) async {
    await show(
      tester,
      const GlassListSection(
        layout: GlassListLayout.sidebar,
        showsSeparators: true,
        children: [
          GlassListRow(title: Text('One')),
          GlassListRow(title: Text('Two')),
        ],
      ),
    );
    final section = tester.getRect(find.byType(GlassListSection));
    expect(tester.getRect(_row('One')).top, section.top);
    expect(section.bottom - tester.getRect(_row('Two')).bottom, 10);
    expect(_separators(tester), 1);
  });

  for (final (brightness, page, fill) in [
    (Brightness.light, 0xF2F2F7, 0xE8E8EE),
    (Brightness.dark, 0x1C1C1E, 0x2C2C30),
  ]) {
    testWidgets('a selected row stands on a capsule, the others and the space '
        'around it on the page, ${brightness.name}', (tester) async {
      await show(
        tester,
        const GlassListSection(
          layout: GlassListLayout.sidebar,
          children: [
            GlassListRow(title: Text('One')),
            GlassListRow(title: Text('Two'), isSelected: true),
            GlassListRow(title: Text('Three')),
          ],
        ),
        brightness: brightness,
      );
      final at = await _pixels(tester);
      final row = tester.getRect(_row('Two'));
      expect(at(row.center + const Offset(0, -18)), fill);
      expect(at(row.centerLeft + const Offset(1, 0)), fill);
      expect(at(row.centerRight - const Offset(2, 0)), fill);
      for (final corner in [
        row.topLeft + const Offset(4, 4),
        row.topRight + const Offset(-5, 4),
        row.bottomLeft + const Offset(4, -5),
        row.bottomRight + const Offset(-5, -5),
        row.centerLeft - const Offset(2, 0),
        tester.getCenter(_row('One')) + const Offset(0, -18),
        tester.getCenter(_row('Three')) + const Offset(0, 18),
      ]) {
        expect(at(corner), page, reason: 'at $corner');
      }
    });
  }

  testWidgets('a mouse over a row shows as half of a selection, with a menu '
      'on the row as without one', (tester) async {
    Widget section(Widget Function(Widget section) around) => around(
      GlassListSection(
        layout: GlassListLayout.sidebar,
        children: [
          GlassListRow(id: 1, title: const Text('One'), onPressed: () {}),
        ],
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    for (final around in <Widget Function(Widget)>[
      (section) => section,
      (section) => GlassListContextMenu<int>(
        menuBuilder: (context, ids) => [
          GlassMenuItem(title: 'Delete', onPressed: () {}),
        ],
        child: section,
      ),
    ]) {
      await show(tester, section(around));
      final row = tester.getRect(_row('One'));
      await mouse.moveTo(row.center);
      await tester.settleMotion();
      final at = await _pixels(tester);
      expect(at(row.center + const Offset(0, -18)), 0xEDEDF2);
      expect(at(row.topLeft + const Offset(4, 4)), 0xF2F2F7);
      await mouse.moveTo(Offset.zero);
    }
  });

  testWidgets('a row in the hand is a capsule of its own on the color of the '
      'page', (tester) async {
    await show(
      tester,
      GlassListEditing(
        editing: true,
        child: GlassListSection(
          layout: GlassListLayout.sidebar,
          ids: const [1, 2, 3],
          onReorderItem: (_, _) {},
          children: const [
            GlassListRow(title: Text('One')),
            GlassListRow(title: Text('Two')),
            GlassListRow(title: Text('Three')),
          ],
        ),
      ),
    );
    final rest = tester.getRect(_row('One'));
    final finger = await tester.startGesture(
      rest.centerRight - const Offset(28, 0),
    );
    await tester.pump();
    await finger.moveBy(const Offset(0, 22));
    await tester.pump(glassPumpStep);
    await tester.pumpMotionFrames(30);
    final row = tester.getRect(_row('One'));
    expect(row.top, rest.top + 22);
    final at = await _pixels(tester);
    expect(at(row.center + const Offset(0, -18)), 0xF2F2F7);
    for (final corner in [
      row.topLeft + const Offset(3, 3),
      row.topRight + const Offset(-4, 3),
      row.bottomLeft + const Offset(3, -4),
      row.bottomRight + const Offset(-4, -4),
    ]) {
      expect(at(corner) & 0xFF, lessThan(0xF7), reason: 'shadow at $corner');
    }
    await finger.up();
    await tester.settleMotion();
  });
}
