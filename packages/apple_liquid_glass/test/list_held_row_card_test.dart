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
  final List<String> names = _names,

  // Whether the rows have ids, by which they come and go, and whether a finger
  // drags them too.
  final bool hasIds = false,
  final bool drags = false,
  final bool reduceMotion = false,
  super.key,
}) extends StatelessWidget {
  static final _entries = [GlassMenuItem(title: 'Water', onPressed: () {})];

  @override
  Widget build(BuildContext context) {
    final section = GlassListSection(
      layout: layout,
      ids: hasIds ? names : null,
      drag: drags ? const GlassListDrag<Object>(onDrop: null) : null,
      style: GlassListStyle(
        backgroundColor: card == null ? null : WidgetStatePropertyAll(card),
      ),
      children: [
        for (final name in names)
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
        traits: GlassTraitsOverrideData(
          brightness: brightness,
          reduceMotion: reduceMotion,
        ),
        textDirection: direction,
        home: GlassPageScaffold(
          backgroundColor: switch (layout) {
            GlassListLayout.plain => GlassColors.systemBackground,
            GlassListLayout.sidebar => GlassColors.secondarySystemBackground,
            _ => GlassColors.systemGroupedBackground,
          },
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

  Future<void> open(WidgetTester tester, [String name = 'Fig']) async {
    final finger = await tester.startGesture(
      tester.getCenter(find.text(name)),
    );
    await tester.pumpMotionFrames(60);
    await finger.up();
    await tester.settleMotion();
    expect(find.text('Water'), findsOneWidget);
  }

  // The lifted row, past its text and over the menu below it.
  Rect lifted(WidgetTester tester, [String name = 'Fig']) => tester.getRect(
    find.ancestor(
      of: find.text(name).last,
      matching: find.byType(RawGlassListRow),
    ),
  );

  for (final (layout, brightness, color) in [
    (GlassListLayout.insetGrouped, Brightness.light, 0xFFFFFF),
    (GlassListLayout.insetGrouped, Brightness.dark, 0x2C2C2E),
    (GlassListLayout.grouped, Brightness.light, 0xFFFFFF),
    (GlassListLayout.plain, Brightness.light, 0xFFFFFF),
    (GlassListLayout.plain, Brightness.dark, 0x1C1C1E),
    (GlassListLayout.sidebar, Brightness.light, 0xF2F2F7),
    (GlassListLayout.sidebar, Brightness.dark, 0x1C1C1E),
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

  // Where a corner of 13 points has the row's ground and one of 26 has none.
  bool isRoundBy26(_Pixels at, Rect row, int ground) {
    final short = [
      for (final corner in [
        row.topLeft + const Offset(5, 5),
        row.topRight + const Offset(-6, 5),
        row.bottomLeft + const Offset(5, -6),
        row.bottomRight + const Offset(-6, -6),
      ])
        at(corner) != ground,
    ];
    expect(short.toSet(), hasLength(1), reason: 'all four alike');
    return short.first;
  }

  for (final (layout, name, isWide) in [
    (GlassListLayout.insetGrouped, 'Fern', true),
    (GlassListLayout.insetGrouped, 'Fig', false),
    (GlassListLayout.insetGrouped, 'Lily', true),
    (GlassListLayout.plain, 'Fern', false),
    (GlassListLayout.plain, 'Fig', false),
    (GlassListLayout.plain, 'Lily', false),
  ]) {
    testWidgets('the row $name of a list, ${layout.name}, lifts with corners '
        'of ${isWide ? 26 : 13} points, within 16 points of the sides', (
      tester,
    ) async {
      await show(tester, _Plants(layout: layout));
      final rest = lifted(tester, name);
      await open(tester, name);
      final row = lifted(tester, name);
      expect(row.left, moreOrLessEquals(16, epsilon: 0.5));
      expect(row.width, moreOrLessEquals(370, epsilon: 0.5));
      expect(
        row.height,
        moreOrLessEquals(rest.height * 370 / rest.width, epsilon: 0.5),
      );
      final at = await _pixels(tester);
      expect(isRoundBy26(at, row, 0xFFFFFF), isWide);
    });
  }

  testWidgets('the only row of a card lifts with its corners', (tester) async {
    await show(tester, const _Plants(names: ['Fig']));
    await open(tester);
    final at = await _pixels(tester);
    expect(isRoundBy26(at, lifted(tester), 0xFFFFFF), isTrue);
  });

  testWidgets('a lifted row casts a shadow all around, as far down as up', (
    tester,
  ) async {
    for (final layout in [
      GlassListLayout.insetGrouped,
      GlassListLayout.plain,
    ]) {
      await show(tester, _Plants(key: UniqueKey(), layout: layout));
      await open(tester);
      final row = lifted(tester);
      final at = await _pixels(tester);
      int shade(double y) => at(Offset(row.center.dx, y)) & 0xFF;
      // The row above it, dimmed, by its far side.
      final dimmed = shade(row.top - 45);
      // Past the lines between the rows.
      final above = [
        for (final by in [6, 12, 20]) shade(row.top - by),
      ];
      final below = [
        for (final by in [6, 12]) shade(row.bottom + by - 1),
      ];
      expect(above[0], lessThan(dimmed - 20));
      expect(above[0], lessThan(above[1]));
      expect(above[1], lessThan(above[2]));
      expect(above[2], lessThan(dimmed));
      for (final (i, level) in below.indexed) {
        expect(level, closeTo(above[i], 3));
      }
    }
  });

  for (final (brightness, color) in [
    (Brightness.light, 0xF7A8AC),
    (Brightness.dark, 0x661718),
  ]) {
    testWidgets('a row one can see through lifts on the color of its page, '
        '${brightness.name}', (tester) async {
      await show(
        tester,
        _Plants(card: const Color(0x66FF383C), brightness: brightness),
      );
      await open(tester);
      final row = lifted(tester);
      final at = await _pixels(tester);
      expect(_apart(at(row.center), color), lessThan(3));
    });
  }

  // How far a color is from gray, which the page is, under the dim and the
  // shadow as well, and the card is not.
  int colorful(int color) {
    final levels = [
      for (final shift in [0, 8, 16]) color >> shift & 0xFF,
    ]..sort();
    return levels.last - levels.first;
  }

  // Those whose rows lie square on the card of their section.
  for (final layout in const [
    GlassListLayout.insetGrouped,
    GlassListLayout.grouped,
    GlassListLayout.plain,
  ]) {
    for (final (name, card, hasIds, drags) in const [
      ('', Color(0xFF008000), false, false),
      (' one can see through', Color(0xA0008000), false, false),
      (' whose rows come and go', Color(0xFF008000), true, false),
      (' whose rows can be dragged', Color(0xFF008000), true, true),
    ]) {
      testWidgets('the page shows where a row has lifted out of a card$name, '
          '${layout.name}', (tester) async {
        final page = _Plants(
          layout: layout,
          card: card,
          hasIds: hasIds,
          drags: drags,
        );
        await show(tester, page);
        final row = lifted(tester);
        // The lifted row is round here, or stands in from the sides.
        final corners = [
          row.topLeft + const Offset(1, 2),
          row.topRight + const Offset(-2, 2),
          row.bottomLeft + const Offset(1, -3),
          row.bottomRight + const Offset(-2, -3),
        ];
        final rest = await _pixels(tester);
        for (final corner in corners) {
          expect(colorful(rest(corner)), greaterThan(60));
        }
        await open(tester);
        final at = await _pixels(tester);
        for (final corner in corners) {
          expect(colorful(at(corner)), lessThan(10), reason: 'at $corner');
        }
        // The rows beside it stay on their card.
        expect(
          colorful(at(row.topLeft + const Offset(1, -6))),
          greaterThan(30),
        );

        await tester.tapAt(const Offset(200, 60));
        await tester.settleMotion();
        final back = await _pixels(tester);
        for (final corner in corners) {
          expect(back(corner), rest(corner), reason: 'at $corner');
        }
      });
    }
  }

  testWidgets('a row that stays under its preview with Reduce Motion stays on '
      'its card', (tester) async {
    await show(
      tester,
      const _Plants(card: Color(0xFF008000), reduceMotion: true),
    );
    final row = lifted(tester);
    await open(tester);
    final at = await _pixels(tester);
    expect(colorful(at(row.topLeft + const Offset(1, 2))), greaterThan(30));
  });

  for (final (name, page) in [
    ('of the stock color', const _Plants()),
    ('in dark', const _Plants(brightness: Brightness.dark)),
    (
      'as wide as the page',
      const _Plants(layout: GlassListLayout.plain),
    ),
    (
      'of a sidebar',
      const _Plants(layout: GlassListLayout.sidebar),
    ),
    ('one can see through', const _Plants(card: Color(0x80FF0000))),
    ('whose rows come and go', const _Plants(hasIds: true)),
    (
      'whose rows can be dragged',
      const _Plants(hasIds: true, drags: true),
    ),
    ('with Reduce Motion', const _Plants(reduceMotion: true)),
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
        // Beside the card lies the page, darker where the shadow falls.
        for (final x in [
          if (page.preview == null && row.width < _window.width) ...[
            row.left - 4,
            row.right + 3,
          ],
        ]) {
          final beside = now(Offset(x, row.center.dy));
          final apart = now(Offset(x, row.top - row.height / 2));
          for (final shift in [0, 8, 16]) {
            expect(
              beside >> shift & 0xFF,
              lessThanOrEqualTo(apart >> shift & 0xFF),
            );
          }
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
