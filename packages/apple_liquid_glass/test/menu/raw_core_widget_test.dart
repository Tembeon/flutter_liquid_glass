import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart' show GlassBody;
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _people = ['Ada', 'Ben', 'Cleo', 'Dan', 'Eva'];

final class _PersonItem(final int id, {super.onPressed}) extends GlassMenuItem {
  this : super(title: _people[id]);
}

// What the builders of one test were given.
final _rows = <String, RawGlassMenuRowDetails>{};
final _backgrounds = <bool, ValueListenable<GlassFrame>>{};
var _rowBuilds = 0;

Widget _row(BuildContext context, RawGlassMenuRowDetails details) {
  _rowBuilds++;
  final name = switch (details.entry) {
    _PersonItem(:final id) => _people[id],
    GlassMenuItem(:final title) || GlassSubmenu(:final title) => title,
    _ => '',
  };
  _rows[name] = details;
  return SizedBox.expand(
    key: ValueKey(name),
    child: Text(name, maxLines: 1),
  );
}

Widget _background(BuildContext context, RawGlassMenuBackgroundDetails now) {
  _backgrounds[now.isSubmenu] = now.frame;
  return CustomPaint(painter: _Fill(now.frame));
}

class _Fill(final ValueListenable<GlassFrame> frame) extends CustomPainter {
  this : super(repaint: frame.inFrame);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    GlassBody.of(frame.value, size).edgeInBox,
    Paint()..color = const Color(0xFFF4ECD8),
  );

  @override
  bool shouldRepaint(_Fill old) => old.frame != frame;
}

/// Places every row in a grid of [side]s.
class const _Grid({
  final int perRow = 3,
  final double side = 60,
}) extends GlassMenuLayoutDelegate {
  @override
  GlassMenuMetrics get metrics =>
      GlassMenuMetrics(width: side * perRow, cornerRadius: 20);

  @override
  MenuLayout layOut(GlassMenuCard card) {
    final cells = card.specs.whereType<MenuRowSpec>().toList();
    Rect at(int i) =>
        Offset(side * (i % perRow), side * (i ~/ perRow)) & Size.square(side);
    return MenuLayout(
      width: metrics.width,
      height: side * (cells.length / perRow).ceil(),
      elements: [
        for (final (i, cell) in cells.indexed)
          MenuPlaced(
            kind: MenuPlacedKind.medium,
            rect: at(i),
            entry: cell.entry,
            target: i,
          ),
      ],
      targets: [
        for (final (i, cell) in cells.indexed)
          MenuTarget(rect: at(i), entry: cell.entry, element: i),
      ],
    );
  }

  @override
  bool shouldRelayout(_Grid old) => old.perRow != perRow || old.side != side;
}

Widget _app(Widget home) => GlassTestApp(
  home: Align(alignment: const Alignment(0, -0.6), child: home),
);

Widget _anchor({
  required List<GlassMenuEntry> entries,
  GlassMenuLayoutDelegate layout = const GlassMenuRowsLayout(),
  RawGlassMenuHighlightBuilder? highlightBuilder,
  RawGlassMenuSourceGlassBuilder? sourceGlassBuilder,
  bool glass = false,
}) => RawGlassMenuAnchor(
  menuChildren: entries,
  layout: layout,
  rowBuilder: _row,
  backgroundBuilder: _background,
  highlightBuilder: highlightBuilder,
  sourceGlassBuilder: sourceGlassBuilder,
  builder: (context, controller, child) => glass
      ? GlassButton(
          key: const Key('opener'),
          onPressed: controller.open,
          child: const Text('Who'),
        )
      : RawGlassButton(
          key: const Key('opener'),
          onPressed: controller.open,
          builder: (context, details) => ColoredBox(
            color: const Color(0xFFF4ECD8),
            child: SizedBox(width: 120, height: 44, child: details.label),
          ),
          child: const Text('Who'),
        ),
);

Rect _placeOf(WidgetTester tester, String name) =>
    tester.getRect(find.byKey(ValueKey(name)));

Matcher _near(Rect rect) => rectMoreOrLessEquals(rect, epsilon: 0.05);

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('opener')));
  await tester.settleMotion();
}

const _card = ColoredBox(
  key: Key('card'),
  color: Color(0xFF345678),
  child: SizedBox(width: 200, height: 100),
);

void main() {
  setUp(() {
    MotionClock.debugReset();
    _rows.clear();
    _backgrounds.clear();
    _rowBuilds = 0;
  });

  testWidgets("a menu of an app's own rows hands each its entry, and runs the "
      'one chosen', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final chosen = <int>[];
    await tester.pumpWidget(
      _app(
        _anchor(
          entries: [
            for (var id = 0; id < 3; id++)
              _PersonItem(id, onPressed: () => chosen.add(id)),
          ],
          layout: const GlassMenuRowsLayout(
            metrics: GlassMenuMetrics(width: 280, rowHeight: 64),
          ),
        ),
      ),
    );
    await _open(tester);
    expect(
      _placeOf(tester, 'Ben'),
      _near(_placeOf(tester, 'Ada').bottomLeft & const Size(280, 64)),
    );
    expect(_backgrounds[false]!.value.opacity, 1);
    expect(find.byType(GlassSurface), findsNothing);
    await tester.tapAt(_placeOf(tester, 'Ben').center);
    await tester.settleMotion();
    expect(chosen, [1]);
    expect(find.byKey(const ValueKey('Ben')), findsNothing);
  });

  testWidgets('what follows the highlight hears it, and no row builds', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(_anchor(entries: [for (var id = 0; id < 3; id++) _PersonItem(id)])),
    );
    await _open(tester);
    final built = _rowBuilds;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: _placeOf(tester, 'Cleo').center);
    await mouse.moveTo(_placeOf(tester, 'Ada').center);
    await tester.pumpMotionFrames(10);
    expect(_rows['Ada']!.highlighted.value, isTrue);
    expect(_rows['Cleo']!.highlighted.value, isFalse);
    await mouse.moveTo(_placeOf(tester, 'Cleo').center);
    await tester.pumpMotionFrames(10);
    expect(_rows['Ada']!.highlighted.value, isFalse);
    expect(_rows['Cleo']!.highlighted.value, isTrue);
    expect(_rowBuilds, built);
  });

  group("a layout of the app's own", () {
    testWidgets('places the cells, and a touch and a finger sliding over them '
        'find them there', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final chosen = <int>[];
      await tester.pumpWidget(
        _app(
          _anchor(
            layout: const _Grid(),
            entries: [
              for (var id = 0; id < 5; id++)
                _PersonItem(id, onPressed: () => chosen.add(id)),
            ],
          ),
        ),
      );
      await _open(tester);
      final ada = _placeOf(tester, 'Ada');
      expect(ada, _near(ada.topLeft & const Size.square(60)));
      expect(
        _placeOf(tester, 'Cleo'),
        _near(ada.translate(120, 0)),
      );
      expect(
        _placeOf(tester, 'Eva'),
        _near(ada.translate(60, 60)),
      );
      final body = _backgrounds[false]!.value;
      expect(body.rect!.size, const Size(180, 120));
      await tester.tapAt(_placeOf(tester, 'Eva').center);
      await tester.settleMotion();
      expect(chosen, [4]);
      await tester.holdAndSlideGlassMenu(
        find.byKey(const Key('opener')),
        'Cleo',
      );
      expect(chosen, [4, 2]);
    });

    testWidgets('has the arrows go from cell to cell by where they stand', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          _anchor(
            layout: const _Grid(),
            entries: [for (var id = 0; id < 5; id++) _PersonItem(id)],
          ),
        ),
      );
      await _open(tester);
      final at = <String>[];
      for (final key in [
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowUp,
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pumpMotionFrames(2);
        at.add(
          _rows.entries.singleWhere((row) => row.value.highlighted.value).key,
        );
      }
      expect(at, ['Ada', 'Ben', 'Eva', 'Dan', 'Ada']);
    });

    testWidgets('lays an open menu out again as a build changes it, and only '
        'then', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      Widget app(_Grid layout) => _app(
        _anchor(
          layout: layout,
          entries: [for (var id = 0; id < 5; id++) _PersonItem(id)],
        ),
      );
      await tester.pumpWidget(app(const _Grid(side: 50)));
      await _open(tester);
      expect(
        _placeOf(tester, 'Ada').width,
        moreOrLessEquals(50, epsilon: 0.05),
      );
      // ignore: prefer_const_constructors, a new widget that equals the last
      await tester.pumpWidget(app(_Grid(side: 50)));
      await tester.pumpMotionFrames(2);
      expect(
        _placeOf(tester, 'Ada').width,
        moreOrLessEquals(50, epsilon: 0.05),
      );
      await tester.pumpWidget(app(const _Grid(perRow: 5, side: 30)));
      await tester.settleMotion();
      final ada = _placeOf(tester, 'Ada');
      expect(ada.width, moreOrLessEquals(30, epsilon: 0.05));
      expect(_placeOf(tester, 'Eva'), _near(ada.translate(120, 0)));
    });

    testWidgets('has the highlight on the whole of a cell', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      late ValueListenable<RRect?> lit;
      await tester.pumpWidget(
        _app(
          _anchor(
            layout: const _Grid(),
            entries: [for (var id = 0; id < 5; id++) _PersonItem(id)],
            highlightBuilder: (context, details) {
              lit = details.rrect;
              return const SizedBox.expand();
            },
          ),
        ),
      );
      await _open(tester);
      expect(lit.value, isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.settleMotion();
      expect(lit.value!.outerRect, const Rect.fromLTWH(0, 0, 60, 60));
    });
  });

  testWidgets('the glass of a control fades out by the builder that draws it', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    late ValueListenable<GlassFrame> glass;
    await tester.pumpWidget(
      _app(
        _anchor(
          glass: true,
          entries: [for (var id = 0; id < 3; id++) _PersonItem(id)],
          sourceGlassBuilder: (context, frame) {
            glass = frame;
            return GlassSurface.live(
              frame: frame,
              child: const SizedBox.expand(),
            );
          },
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('opener')));
    for (var i = 0; i < 30 && _backgrounds.isEmpty; i++) {
      await tester.pumpMotionFrames(1);
    }
    expect(glass.value.opacity, greaterThan(0.85));
    expect(_backgrounds[false]!.value.opacity, lessThan(0.15));
    await tester.settleMotion();
    expect(glass.value.opacity, 0);
    expect(_backgrounds[false]!.value.opacity, 1);
  });

  testWidgets('a submenu and a loading group work without a builder of their '
      'own', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final chosen = <String>[];
    await tester.pumpWidget(
      _app(
        _anchor(
          entries: [
            GlassMenuSection(
              title: 'Team',
              children: [
                _PersonItem(0),
                GlassSubmenu(
                  title: 'Others',
                  children: [
                    _PersonItem(1, onPressed: () => chosen.add('Ben')),
                    _PersonItem(2, onPressed: () => chosen.add('Cleo')),
                  ],
                ),
              ],
            ),
            GlassMenuDeferred(
              () => Future.delayed(
                const Duration(seconds: 1),
                () => [_PersonItem(3)],
              ),
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('opener')));
    await tester.pumpMotionFrames(40);
    expect(find.byKey(const ValueKey('Dan')), findsNothing);
    await tester.pumpMotionFrames(60);
    expect(find.byKey(const ValueKey('Dan')), findsOneWidget);
    await tester.settleMotion();
    await tester.tapAt(_placeOf(tester, 'Others').center);
    await tester.settleMotion();
    expect(_backgrounds[true]!.value.opacity, 1);
    await tester.tapAt(_placeOf(tester, 'Cleo').center);
    await tester.settleMotion();
    expect(chosen, ['Cleo']);
  });

  group('a context menu without a look', () {
    Widget app({
      VoidCallback? onPressed,
      Color? dimmingColor,
      ValueChanged<MotionSource>? onPreviewPressed,
      RawGlassContextMenuHeldBuilder? heldBuilder,
      GlassMenuLayoutDelegate layout = const GlassMenuRowsLayout(),
      Widget Function(Widget card)? around,
    }) => _app(
      RawGlassContextMenu(
        menuChildren: [
          _PersonItem(0, onPressed: onPressed),
          _PersonItem(1),
        ],
        layout: layout,
        rowBuilder: _row,
        backgroundBuilder: _background,
        dimmingColor: dimmingColor,
        onPreviewPressed: onPreviewPressed,
        heldBuilder: heldBuilder,
        child: around == null ? _card : around(_card),
      ),
    );

    testWidgets('lifts what is held and runs the row chosen', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      var chosen = 0;
      await tester.pumpWidget(app(onPressed: () => chosen++));
      await tester.openGlassContextMenu(find.byKey(const Key('card')));
      expect(
        tester.getSize(find.byKey(const Key('card')).last).width,
        greaterThan(0),
      );
      expect(find.byKey(const Key('card')), findsWidgets);
      await tester.tapAt(_placeOf(tester, 'Ada').center);
      await tester.settleMotion();
      expect(chosen, 1);
      expect(find.byKey(const Key('card')), findsOneWidget);
    });

    for (final toCells in [true, false]) {
      testWidgets(
        toCells
            ? "the finger that holds a thing to drag goes on to the app's own "
                  'cells and chooses there'
            : 'the finger that holds a thing to drag takes it along where it '
                  'goes on past the menu',
        (tester) async {
          GlassTestWindows.iPhone.apply(tester);
          var chosen = 0;
          await tester.pumpWidget(
            app(
              onPressed: () => chosen++,
              layout: const _Grid(),
              around: (card) =>
                  MotionDragSource<String>(item: 'card', child: card),
            ),
          );
          final from = tester.getCenter(find.byKey(const Key('card')));
          final finger = await tester.startGesture(from);
          await tester.pumpMotionFrames(80);
          final cell = _placeOf(tester, 'Ada');
          expect(cell.width, moreOrLessEquals(60, epsilon: 0.01));
          final to = toCells ? cell.center : from - const Offset(0, 120);
          for (var i = 1; i <= 20; i++) {
            await finger.moveTo(Offset.lerp(from, to, i / 20)!);
            await tester.pump(glassPumpStep);
          }
          await tester.pumpMotionFrames(40);
          expect(
            find.byKey(const ValueKey('Ada')),
            toCells ? findsOneWidget : findsNothing,
          );
          await finger.up();
          await tester.settleMotion();
          expect(chosen, toCells ? 1 : 0);
        },
      );
    }

    testWidgets("the app's own background and cells stretch after the finger "
        'that was on them, and what is held stays', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(app(layout: const _Grid()));
      final card = find.byKey(const Key('card'));
      final finger = await tester.startGesture(tester.getCenter(card));
      await tester.pumpMotionFrames(120);
      final home = tester.getRect(card.last);
      final cell = _placeOf(tester, 'Ada');
      final menu = _backgrounds[false]!.value.rect!;
      await finger.moveTo(cell.center);
      await tester.pumpMotionFrames(3);
      await finger.moveTo(menu.centerRight + const Offset(150, 0));
      await tester.pumpMotionFrames(60);
      final stretched = _backgrounds[false]!.value.rect!;
      expect(stretched.right - menu.right, greaterThan(3));
      expect(_placeOf(tester, 'Ada').left, greaterThan(cell.left + 1));
      expect(
        tester.getRect(card.last),
        rectMoreOrLessEquals(home, epsilon: 0.1),
      );
      await finger.up();
      await tester.settleMotion();
      expect(
        _backgrounds[false]!.value.rect,
        rectMoreOrLessEquals(menu, epsilon: 0.1),
      );
    });

    testWidgets('dims the page in the color it is given, and without one not '
        'at all', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      Iterable<ColoredBox> dims() => tester
          .widgetList<ColoredBox>(find.byType(ColoredBox))
          .where((box) => box.color == const Color(0xFF800080));
      await tester.pumpWidget(app(dimmingColor: const Color(0x66800080)));
      await tester.openGlassContextMenu(find.byKey(const Key('card')));
      expect(dims(), hasLength(1));
      await tester.dismissGlassPresentation();
      await tester.pumpWidget(app());
      await tester.openGlassContextMenu(find.byKey(const Key('card')));
      expect(dims(), isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('gives a page the preview to grow out of, and its states to '
        'what draws the held view', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      MotionSource? pressed;
      late ValueListenable<Set<WidgetState>> states;
      await tester.pumpWidget(
        app(
          onPreviewPressed: (source) => pressed = source,
          heldBuilder: (context, details) {
            states = details.states;
            return details.child;
          },
        ),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.byKey(const Key('card'))));
      await tester.pump();
      expect(states.value, contains(WidgetState.hovered));
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      await tester.openGlassContextMenu(find.byKey(const Key('card')));
      await tester.tapAt(tester.getCenter(find.byKey(const Key('card')).last));
      await tester.pumpMotionFrames(1);
      expect(pressed, isNotNull);
      await tester.settleMotion();
    });
  });

  testWidgets('a glass menu builds none of its rows again as its anchor builds '
      'with the same look', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    var built = 0;
    Widget rowOf(BuildContext context, GlassMenuRowDetails details) {
      built++;
      return GlassMenuRow(details: details);
    }

    final entries = [for (var id = 0; id < 3; id++) _PersonItem(id)];
    Widget app() => _app(
      GlassMenuAnchor(
        style: GlassMenuStyle(rowBuilder: rowOf),
        menuChildren: entries,
        builder: (context, controller, child) => GlassButton(
          key: const Key('opener'),
          onPressed: controller.open,
          child: const Text('Who'),
        ),
      ),
    );
    await tester.pumpWidget(app());
    await _open(tester);
    final before = built;
    await tester.pumpWidget(app());
    await tester.pumpMotionFrames(2);
    expect(built, before);
  });
}
