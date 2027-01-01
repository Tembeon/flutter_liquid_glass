// A row with a menu while the finger rests on it, before the menu opens, as
// measured on the iOS 27.3 simulator: in front of its list on its own piece of
// the card, with a shadow that comes by the time the menu does.
import 'dart:typed_data';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _window = Size(402, 874);
const _names = ['Fern', 'Fig', 'Jade', 'Lily'];

/// How the rows of a list get their menus.
enum _List() {
  /// A menu for the whole list.
  one,

  /// A menu around each row.
  each,

  /// A menu for a list whose rows come and go, each on its own piece of the
  /// card.
  items,
}

class const _Plants({
  final _List list = _List.one,
  final GlassListLayout layout = GlassListLayout.insetGrouped,
  final Brightness brightness = Brightness.light,
  final TextDirection direction = TextDirection.ltr,
  final bool reduced = false,
  final bool showsPreview = false,
  final GlobalKey<NavigatorState>? navigator,
}) extends StatelessWidget {
  static final _entries = [GlassMenuItem(title: 'Water', onPressed: () {})];

  Widget _section(List<String> names) => switch (list) {
    _List.one => GlassSliverListSection(
      layout: layout,
      itemCount: names.length,
      itemBuilder: (_, i) =>
          GlassListRow(title: Text(names[i]), id: names[i], onPressed: () {}),
    ),
    _List.each => GlassSliverListSection(
      layout: layout,
      itemCount: names.length,
      itemBuilder: (_, i) => GlassContextMenu(
        menuChildren: _entries,
        previewBuilder: showsPreview
            ? (_) => const ColoredBox(
                color: Color(0xFFFFFFFF),
                child: SizedBox(width: 300, height: 200),
              )
            : null,
        child: GlassListRow(title: Text(names[i]), onPressed: () {}),
      ),
    ),
    _List.items => GlassSliverListSection(
      layout: layout,
      ids: names,
      itemCount: names.length,
      itemBuilder: (_, i) =>
          GlassListRow(title: Text(names[i]), id: names[i], onPressed: () {}),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final page = CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 200)),
        _section(_names),
        _section(['Moss', 'Rose']),
      ],
    );
    return RepaintBoundary(
      child: GlassTestApp(
        navigatorKey: navigator,
        traits: GlassTraitsOverrideData(brightness: brightness),
        textDirection: direction,
        home: MotionTraitsOverride(
          reduceMotion: reduced,
          child: GlassPageScaffold(
            backgroundColor: layout == GlassListLayout.plain
                ? GlassColors.systemBackground
                : GlassColors.systemGroupedBackground,
            child: list == _List.each
                ? page
                : GlassListContextMenu<String>(
                    menuBuilder: (context, names) => _entries,
                    child: page,
                  ),
          ),
        ),
      ),
    );
  }
}

Future<Color Function(double x, double y)> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  late ByteData data;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    data = (await image.toByteData())!;
    image.dispose();
  });
  return (double x, double y) {
    final at = (y.floor() * _window.width.toInt() + x.floor()) * 4;
    return Color.fromARGB(
      0xFF,
      data.getUint8(at),
      data.getUint8(at + 1),
      data.getUint8(at + 2),
    );
  };
}

int _level(Color color) => (color.g * 255).round();

int _apart(Color a, Color b) => [
  (a.r - b.r).abs(),
  (a.g - b.g).abs(),
  (a.b - b.b).abs(),
].map((channel) => (channel * 255).round()).reduce((a, b) => a > b ? a : b);

// How far the edge of a row [size] wide that is held since [t] seconds stands
// out of its place, above and below it.
double _grown(Size size, double t) =>
    ContextHoldMotion.growthAfter(t) / size.width * size.height / 2;

void main() {
  Future<void> show(WidgetTester tester, Widget page) async {
    tester.view
      ..physicalSize = _window
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(page);
    await tester.settleMotion();
  }

  Rect rowOf(WidgetTester tester, String name) => tester.getRect(
    find
        .ancestor(of: find.text(name), matching: find.byType(GlassListRow))
        .first,
  );

  // Holds the row [name], and calls [each] in every frame of 60 a second with
  // the time of it since the touch, until [until].
  Future<TestGesture> hold(
    WidgetTester tester,
    String name, {
    required double until,
    required Future<void> Function(double t) each,
  }) async {
    final finger = await tester.startGesture(tester.getCenter(find.text(name)));
    await tester.pump();
    for (var frame = 1; frame / 60 <= until; frame++) {
      await tester.pump(
        Duration(
          microseconds: frame * 1000000 ~/ 60 - (frame - 1) * 1000000 ~/ 60,
        ),
      );
      await each(frame / 60);
    }
    return finger;
  }

  // The time since the touch, and how dark the shadow is then 3 points out of
  // the long sides of a held row.
  const darkness = [
    (0.22, 0.0),
    (0.29, 0.01),
    (0.36, 0.04),
    (0.42, 0.075),
    (0.46, 0.095),
    (0.49, 0.12),
    (0.54, 0.134),
    (0.60, 0.14),
    (0.75, 0.14),
  ];

  for (final list in _List.values) {
    for (final (variant, direction, reduced) in [
      ('', TextDirection.ltr, false),
      (', right to left', TextDirection.rtl, false),
      (', under Reduce Motion', TextDirection.ltr, true),
    ]) {
      testWidgets('a held row casts a shadow before its menu opens, as dark '
          'above it as below, ${list.name}$variant', (tester) async {
        await show(
          tester,
          _Plants(list: list, direction: direction, reduced: reduced),
        );
        for (final name in ['Fig', 'Lily']) {
          final row = rowOf(tester, name);
          final rest = await _pixels(tester);
          final due = [...darkness];
          final finger = await hold(
            tester,
            name,
            until: 0.76,
            each: (t) async {
              if (due.isEmpty || due.first.$1 > t) return;
              final (_, dark) = due.removeAt(0);
              final now = await _pixels(tester);
              final out = reduced ? 0.0 : _grown(row.size, t);
              for (final (side, y) in [
                ('above', row.top - out - 3),
                ('below', row.bottom + out + 3),
              ]) {
                final x = row.center.dx;
                expect(
                  1 - _level(now(x, y)) / _level(rest(x, y)),
                  closeTo(dark, 0.02),
                  reason: '$name, $side, at $t',
                );
              }
            },
          );
          expect(due, isEmpty);
          expect(find.text('Water'), findsNothing);
          await finger.moveBy(const Offset(0, 60));
          await tester.pump();
          await finger.up();
          await tester.settleMotion();
          expect(find.text('Water'), findsNothing);
        }
      });
    }
  }

  for (final (layout, brightness) in [
    (GlassListLayout.insetGrouped, Brightness.light),
    (GlassListLayout.insetGrouped, Brightness.dark),
    (GlassListLayout.grouped, Brightness.light),
    (GlassListLayout.plain, Brightness.light),
  ]) {
    testWidgets('a held row stands in front of its list on its piece of the '
        'card, in one frame without the gray of its press, ${layout.name}, '
        '${brightness.name}', (tester) async {
      await show(tester, _Plants(layout: layout, brightness: brightness));
      final row = rowOf(tester, 'Fig');
      final first = rowOf(tester, 'Fern');
      final rest = await _pixels(tester);
      final ground = rest(row.center.dx, row.center.dy);
      final grays = <double>[];
      final finger = await hold(
        tester,
        'Fig',
        until: 0.76,
        each: (t) async {
          final now = await _pixels(tester);
          final body = now(row.center.dx, row.center.dy);
          if (_apart(body, ground) > 2) {
            grays.add(t);
            expect(_apart(body, ground), greaterThan(20), reason: 'at $t');
          }
          if (t < 0.2) return;
          final out = _grown(row.size, t);
          for (final (x, y) in [
            (row.center.dx, row.top - out + 2),
            (row.center.dx, row.bottom + out - 3),
            if (layout == GlassListLayout.insetGrouped) ...[
              (row.left + 1, row.top + 1),
              (row.right - 2, row.bottom - 2),
            ],
          ]) {
            expect(_apart(now(x, y), body), lessThan(4), reason: '$x, $y, $t');
          }
          final side = ContextHoldMotion.growthAfter(t) / 2;
          if (layout != GlassListLayout.insetGrouped || side < 3) return;
          for (final (edge, way) in [(row.left, -1), (row.right - 1, 1)]) {
            final y = row.center.dy;
            expect(
              _apart(now(edge + way * (side - 1.5), y), body),
              lessThan(4),
            );
            expect(now(edge + way * (side + 3), y), isNot(body));
          }
        },
      );
      expect(grays.first, closeTo(0.16, 0.02));
      expect(grays.last, closeTo(0.42, 0.02));
      await finger.moveBy(const Offset(0, 60));
      await tester.pump();
      final back = await _pixels(tester);
      for (var y = first.top - 20; y < row.bottom + 60; y += 3) {
        for (var x = 1.0; x < _window.width; x += 20) {
          expect(_apart(back(x, y), rest(x, y)), lessThan(2), reason: '$x, $y');
        }
      }
      await finger.up();
      await tester.settleMotion();
    });
  }

  for (final list in [_List.one, _List.each]) {
    for (final showsPreview in [false, if (list == _List.each) true]) {
      testWidgets('the shadow of a held row goes on as its menu opens, '
          '${list.name}${showsPreview ? ', with a preview' : ''}', (
        tester,
      ) async {
        await show(tester, _Plants(list: list, showsPreview: showsPreview));
        final row = rowOf(tester, 'Fig');
        int? before;
        final finger = await hold(
          tester,
          'Fig',
          until: 1,
          each: (t) async {
            if (t < 0.6) return;
            // Beside the first frames of the preview, which grows from there.
            final now = await _pixels(tester);
            final level = _level(now(row.left - 12, row.center.dy));
            if (before case final before? when t < 0.84) {
              expect((level - before).abs(), lessThan(6), reason: 'at $t');
            }
            before = level;
          },
        );
        expect(find.text('Water'), findsOneWidget);
        await finger.up();
        await tester.settleMotion();
      });
    }
  }

  testWidgets('a held row is not in front of a page that comes', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await show(tester, _Plants(navigator: navigator));
    final row = rowOf(tester, 'Fig');
    final finger = await hold(
      tester,
      'Fig',
      until: 0.35,
      each: (_) async {},
    );
    navigator.currentState!
        .push(
          PageRouteBuilder<void>(
            transitionDuration: const Duration(milliseconds: 1),
            pageBuilder: (_, _, _) =>
                const ColoredBox(color: Color(0xFF00FF00)),
          ),
        )
        .ignore();
    await tester.pump();
    for (var frame = 0; frame < 4; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final now = await _pixels(tester);
    for (final y in [row.top - 5, row.center.dy, row.bottom + 5]) {
      expect(now(row.center.dx, y), const Color(0xFF00FF00));
    }
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets('a list that goes under the finger takes the held row along', (
    tester,
  ) async {
    await show(tester, const _Plants());
    final finger = await hold(
      tester,
      'Fig',
      until: 0.35,
      each: (_) async {},
    );
    await tester.pumpWidget(
      const RepaintBoundary(
        child: GlassTestApp(home: ColoredBox(color: Color(0xFF00FF00))),
      ),
    );
    await tester.pump();
    final now = await _pixels(tester);
    expect(now(200, 300), const Color(0xFF00FF00));
    await finger.up();
    await tester.settleMotion();
  });
}
