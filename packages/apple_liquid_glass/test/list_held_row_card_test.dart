import 'dart:typed_data';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _names = ['Fern', 'Fig', 'Jade', 'Lily'];
const _window = Size(402, 874);

class const _Plants({
  final GlassListLayout layout = GlassListLayout.insetGrouped,
  final Brightness brightness = Brightness.light,
  final TextDirection direction = TextDirection.ltr,

  // The color of the cards, the stock one when null.
  final Color? card,

  // Whether the cards lie on glass.
  final bool onGlass = false,

  // Whether each row has a menu of its own, rather than the list one for all.
  final bool each = false,
  final WidgetBuilder? preview,
}) extends StatelessWidget {
  static final _entries = [GlassMenuItem(title: 'Water', onPressed: () {})];

  @override
  Widget build(BuildContext context) {
    final section = GlassListSection(
      layout: layout,
      style: GlassListStyle(
        backgroundColor: card == null ? null : WidgetStatePropertyAll(card),
      ),
      children: [
        for (final name in _names)
          if (each)
            GlassContextMenu(
              menuChildren: _entries,
              previewBuilder: preview,
              child: GlassListRow(title: Text(name)),
            )
          else
            GlassListRow(title: Text(name), id: name),
      ],
    );
    final list = each
        ? section
        : GlassListContextMenu<String>(
            menuBuilder: (context, names) => _entries,
            child: section,
          );
    return RepaintBoundary(
      child: GlassTestApp(
        traits: GlassTraitsOverrideData(brightness: brightness),
        textDirection: direction,
        home: GlassPageScaffold(
          backgroundColor: layout == GlassListLayout.plain
              ? GlassColors.systemBackground
              : GlassColors.systemGroupedBackground,
          child: Center(
            child: onGlass
                ? GlassMaterialScope(
                    glass: const AlwaysStoppedAnimation(1),
                    child: list,
                  )
                : list,
          ),
        ),
      ),
    );
  }
}

typedef _Pixels = int Function(Offset at);

Future<_Pixels> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  late ByteData data;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    data = (await image.toByteData())!;
    image.dispose();
  });
  return (Offset at) {
    final offset = (at.dy.floor() * _window.width.toInt() + at.dx.floor()) * 4;
    return data.getUint8(offset) << 16 |
        data.getUint8(offset + 1) << 8 |
        data.getUint8(offset + 2);
  };
}

int _apart(int a, int b) => [
  for (final shift in [0, 8, 16])
    ((a >> shift & 0xFF) - (b >> shift & 0xFF)).abs(),
].reduce((a, b) => a > b ? a : b);

void main() {
  Future<void> show(WidgetTester tester, Widget page) async {
    tester.view
      ..physicalSize = _window
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(page);
    await tester.settleMotion();
  }

  Future<void> open(WidgetTester tester) async {
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Fig')),
    );
    await tester.pumpMotionFrames(60);
    await finger.up();
    await tester.settleMotion();
    expect(find.text('Water'), findsOneWidget);
  }

  // The lifted row, past its text and over the menu below it.
  Rect lifted(WidgetTester tester) => tester.getRect(
    find.ancestor(
      of: find.text('Fig').last,
      matching: find.byType(RawGlassListRow),
    ),
  );

  for (final (layout, brightness, color) in [
    (GlassListLayout.insetGrouped, Brightness.light, 0xFFFFFF),
    (GlassListLayout.insetGrouped, Brightness.dark, 0x1C1C1E),
    (GlassListLayout.grouped, Brightness.light, 0xFFFFFF),
    (GlassListLayout.plain, Brightness.light, 0xFFFFFF),
  ]) {
    for (final each in [false, true]) {
      for (final direction in TextDirection.values) {
        testWidgets('a held row lifts with its piece of the card, '
            '${layout.name}, ${brightness.name}, ${direction.name}, '
            '${each ? 'a menu for each row' : 'one for the list'}', (
          tester,
        ) async {
          await show(
            tester,
            _Plants(
              layout: layout,
              brightness: brightness,
              direction: direction,
              each: each,
            ),
          );
          await open(tester);
          final row = lifted(tester);
          final at = await _pixels(tester);
          for (var y = row.top + 1; y < row.bottom - 1; y++) {
            expect(at(Offset(row.center.dx, y)), color, reason: 'at $y');
          }
          for (final corner in [
            row.topLeft + const Offset(2, 2),
            row.topRight + const Offset(-3, 2),
            row.bottomLeft + const Offset(2, -3),
            row.bottomRight + const Offset(-3, -3),
          ]) {
            expect(at(corner), isNot(color), reason: 'round at $corner');
          }
        });
      }
    }
  }

  for (final (name, page) in [
    ('of the stock color', const _Plants()),
    ('one can see through', const _Plants(card: Color(0x80FF0000))),
    ('on glass', const _Plants(onGlass: true)),
    (
      'of its own color on glass',
      const _Plants(card: Color(0xFFFF8080), onGlass: true),
    ),
    (
      'under a preview of its own',
      _Plants(
        each: true,
        preview: (_) => const ColoredBox(
          color: Color(0xFFFFFFFF),
          child: SizedBox(width: 370, height: 53),
        ),
      ),
    ),
  ]) {
    testWidgets('a row on a card $name lifts out of it and lands in it without '
        'a jump, within the sides of the card', (tester) async {
      await show(tester, page);
      final row = tester.getRect(
        find.ancestor(
          of: find.text('Fig'),
          matching: find.byType(RawGlassListRow),
        ),
      );
      final card = row.center;
      _Pixels? before;
      Future<void> frame() async {
        await tester.pump(const Duration(milliseconds: 16));
        final now = await _pixels(tester);
        // A preview of the app's own grows out of the held row as it was drawn.
        for (final x in [
          if (page.preview == null) ...[row.left - 4, row.right + 3],
        ]) {
          expect(
            now(Offset(x, row.center.dy)),
            now(Offset(x, row.top - row.height / 2)),
          );
        }
        if (before case final before?) {
          expect(_apart(now(card), before(card)), lessThan(16));
        }
        before = now;
      }

      final finger = await tester.startGesture(
        tester.getCenter(find.text('Fig')),
      );
      while (find.text('Water').evaluate().isEmpty) {
        await frame();
      }
      for (var i = 0; i < 40; i++) {
        await frame();
      }
      await finger.up();
      await tester.settleMotion();
      before = await _pixels(tester);
      await tester.tapAt(const Offset(200, 60));
      while (tester.binding.hasScheduledFrame) {
        await frame();
      }
      expect(find.text('Water'), findsNothing);
    });
  }

  testWidgets('the line under a row fades as it lifts, and comes back', (
    tester,
  ) async {
    await show(tester, const _Plants());
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Fig')),
    );
    await probe.pump(90);
    await finger.up();
    await probe.pump(3);
    await tester.tapAt(const Offset(200, 60));
    await probe.pump(90);
    expect(probe.takeJumps(), isEmpty);
    expect(find.text('Water'), findsNothing);
  });

  testWidgets('a part of a row that has a menu of its own lifts alone', (
    tester,
  ) async {
    await show(
      tester,
      RepaintBoundary(
        child: GlassTestApp(
          home: Center(
            child: GlassListSection(
              children: [
                GlassListRow(
                  title: const Text('Fern'),
                  detail: GlassContextMenu(
                    menuChildren: _Plants._entries,
                    child: const SizedBox(
                      width: 60,
                      height: 30,
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Text('Fig'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final below =
        tester.getRect(find.text('Fig')).topLeft + const Offset(55, 27);
    await open(tester);
    expect((await _pixels(tester))(below), isNot(0xFFFFFF));
  });
}
