import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'menu/menu_stage.dart';
import 'motion/fixtures/resolve_rounds.dart';
import 'presentations/support.dart';

const _held = Key('held');

Widget _app({
  required List<String> log,
  WidgetBuilder? previewBuilder,
  VoidCallback? onTap,
  Widget? held,
  Alignment alignment = const Alignment(0, -0.5),
  GlassMenuOrder order = GlassMenuOrder.automatic,
  VoidCallback? onOpen,
  VoidCallback? onClose,
  WidgetStatesController? statesController,
  FocusNode? focusNode,
  ValueNotifier<int>? tick,
}) => GlassTestApp(
  home: ColoredBox(
    color: const Color(0xFFF2F2F7),
    child: _ticking(
      tick,
      Align(
        alignment: alignment,
        child: GlassContextMenu(
          previewBuilder: previewBuilder,
          menuOrder: order,
          onOpen: onOpen,
          onClose: onClose,
          statesController: statesController,
          focusNode: focusNode,
          menuChildren: [
            for (final title in ['Copy', 'Share', 'Delete'])
              GlassMenuItem(title: title, onPressed: () => log.add(title)),
          ],
          child:
              held ??
              GestureDetector(
                onTap: onTap,
                child: const SizedBox(
                  key: _held,
                  width: 120,
                  height: 80,
                  child: ColoredBox(color: Color(0xFF3478F6)),
                ),
              ),
        ),
      ),
    ),
  ),
);

Widget _ticking(ValueNotifier<int>? tick, Widget child) =>
    tick == null ? child : withRepaintTick(tick, child);

void main() {
  testWidgets('the lifted view keeps the size it lies in its page with, though '
      'the page scales under its menu', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    final controller = GlassMenuController();
    final names = ValueNotifier('Copy');
    addTearDown(names.dispose);
    const row = Key('row');
    await tester.pumpWidget(
      GlassTestApp(
        home: Navigator(
          key: navigator,
          onGenerateRoute: (_) => GlassPageRoute<void>(
            builder: (_) => Center(
              child: ValueListenableBuilder(
                valueListenable: names,
                builder: (_, name, _) => GlassContextMenu(
                  controller: controller,
                  menuChildren: [GlassMenuItem(title: name, onPressed: () {})],
                  child: const SizedBox(key: row, width: 300, height: 80),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    controller.open();
    await tester.settleMotion();
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          style: const GlassPageStyle(
            motion: GlassPresentationMotionStyle(
              transition: ContentTransition.scale(scale: 0.2),
            ),
          ),
          builder: (_) => const SizedBox.expand(),
        ),
      ),
    );
    for (var i = 0; i < 12; i++) {
      names.value = 'Copy $i';
      await tester.pump(glassPumpStep);
      final rows = tester.renderObjectList<RenderBox>(
        find.byKey(row, skipOffstage: false),
      );
      expect(rows, hasLength(2));
      for (final lies in rows) {
        expect(
          lies.size,
          within(distance: 0.01, from: const Size(300, 80)),
        );
      }
    }
    controller.close();
    await tester.settleMotion();
  });

  testWidgets(
    'a menu opened while its page still grows takes the view where it '
    'is drawn, and lands on it',
    (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      final controller = GlassMenuController();
      const row = Key('row');
      await tester.pumpWidget(
        GlassTestApp(
          home: Navigator(
            key: navigator,
            onGenerateRoute: (_) =>
                GlassPageRoute<void>(builder: (_) => const SizedBox.expand()),
          ),
        ),
      );
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            style: const GlassPageStyle(
              motion: GlassPresentationMotionStyle(
                transition: ContentTransition.scale(scale: 0.2),
              ),
            ),
            builder: (_) => Align(
              alignment: const Alignment(-0.6, -0.6),
              child: GlassContextMenu(
                controller: controller,
                menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
                child: const SizedBox(key: row, width: 200, height: 80),
              ),
            ),
          ),
        ),
      );
      await tester.pumpMotionFrames(6);
      final held = find.byKey(row);
      Rect drawn(Finder of) {
        final box = tester.renderObject<RenderBox>(of);
        return MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        );
      }

      expect(drawn(held).width, lessThan(180));
      controller.open();
      await tester.pump();
      await tester.pump();
      expect(held, findsNWidgets(2));
      // The copy, drawn over the page, starts on the view it was lifted from.
      expect(
        drawn(held.last),
        rectMoreOrLessEquals(drawn(held.first), epsilon: 3),
      );
      await tester.settleMotion();
      // Lifted from the size it has in its page.
      expect(drawn(held.last).width, moreOrLessEquals(226, epsilon: 0.5));
      controller.close();
      var last = Rect.zero;
      while (held.evaluate().length > 1) {
        last = drawn(held.last);
        await tester.pump(glassPumpStep);
      }
      expect(last, rectMoreOrLessEquals(drawn(held), epsilon: 1));
    },
  );

  testWidgets('an emoji in a cell keeps its size where the cell does, at the '
      'largest text size', (tester) async {
    await tester.pumpWidget(
      GlassTestApp(
        builder: (context, page) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(53 / 17)),
          child: page!,
        ),
        home: Center(
          child: GlassContextMenu(
            menuChildren: [
              for (final (size, mark, palette) in const [
                (GlassMenuElementSize.large, 'P', true),
                (GlassMenuElementSize.small, 'S', false),
                (GlassMenuElementSize.medium, 'M', false),
              ])
                GlassMenuSection(
                  palette: palette,
                  elementSize: size,
                  children: [
                    for (var i = 0; i < 3; i++)
                      GlassMenuItem(
                        title: '$mark $i',
                        icon: Text('$mark$i'),
                        onPressed: () {},
                      ),
                  ],
                ),
            ],
            child: const SizedBox(key: _held, width: 120, height: 80),
          ),
        ),
      ),
    );
    await tester.openGlassContextMenu(find.byKey(_held));
    for (final mark in ['P0', 'S0', 'M0']) {
      expect(
        tester.getSize(find.text(mark)).height,
        lessThan(30),
        reason: mark,
      );
    }
  });

  testWidgets('a list row under the menu carries its actions and the long '
      'press that opens it on the node a screen reader reads', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    final log = <String>[];
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => GlassTestScope(
          child: Center(
            child: GlassContextMenu(
              menuChildren: [
                GlassMenuItem(
                  title: 'Water',
                  onPressed: () => log.add('Water'),
                ),
              ],
              child: GlassListSection(
                children: [
                  GlassListRow(title: const Text('Fern'), onPressed: () {}),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final node = tester.getSemantics(find.text('Fern'));
    final data = node.getSemanticsData();
    final ids = data.customSemanticsActionIds ?? [];
    expect(
      [for (final id in ids) CustomSemanticsAction.getAction(id)!.label],
      ['Water'],
    );
    expect(data.hasAction(SemanticsAction.longPress), isTrue);
    node.owner!.performAction(node.id, SemanticsAction.customAction, ids.first);
    await tester.pump();
    expect(log, ['Water']);
    semantics.dispose();
  });

  testWidgets('a list row a screen reader reads carries the actions its menu '
      'has now', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    Future<List<String?>> actionsOf(List<String> titles) async {
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: GlassContextMenu(
              menuChildren: [
                for (final title in titles)
                  GlassMenuItem(title: title, onPressed: () {}),
              ],
              child: GlassListSection(
                children: [
                  GlassListRow(title: const Text('Fern'), onPressed: () {}),
                ],
              ),
            ),
          ),
        ),
      );
      final data = tester.getSemantics(find.text('Fern')).getSemanticsData();
      return [
        for (final id in data.customSemanticsActionIds ?? const <int>[])
          CustomSemanticsAction.getAction(id)!.label,
      ];
    }

    expect(await actionsOf(['Water']), ['Water']);
    expect(await actionsOf(['Water', 'Prune']), ['Water', 'Prune']);
    expect(await actionsOf([]), isEmpty);
    semantics.dispose();
  });

  testWidgets("screen readers find the menu's items on the held widget as "
      'custom actions that run them without opening the menu', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    final log = <String>[];
    await tester.pumpWidget(_app(log: log));
    final node = tester.getSemantics(find.byKey(_held));
    final ids = node.getSemanticsData().customSemanticsActionIds ?? [];
    final labels = [
      for (final id in ids) CustomSemanticsAction.getAction(id)!.label,
    ];
    expect(labels, ['Copy', 'Share', 'Delete']);
    node.owner!.performAction(node.id, SemanticsAction.customAction, ids[1]);
    await tester.pump();
    expect(log, ['Share']);
    expect(find.text('Copy'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a hold grows the view, then opens the menu beside its lifted '
      'preview; let go there, the menu stays open', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final log = <String>[];
    await tester.pumpWidget(_app(log: log));
    final rest = tester.getRect(find.byKey(_held));
    final gesture = await tester.startGesture(rest.center);
    await tester.pumpMotionFrames(20);
    expect(tester.getRect(find.byKey(_held)).width, greaterThan(rest.width));
    expect(find.text('Copy'), findsNothing);
    await tester.pumpMotionFrames(40);
    expect(find.text('Copy'), findsOneWidget);
    await gesture.up();
    await tester.settleMotion();
    expect(find.text('Copy'), findsOneWidget);
    final preview = tester.getRect(find.byKey(_held).last);
    expect(preview.width, closeTo(120 * 1.15, 0.5));
    final copy = tester.getRect(find.text('Copy'));
    expect(copy.top, greaterThan(preview.bottom));
    await tester.tapAt(tester.getCenter(find.text('Share')));
    await tester.settleMotion();
    expect(log, ['Share']);
    expect(find.text('Copy'), findsNothing);
  });

  testWidgets('a menu above its preview keeps its rows in order; a '
      'priority order puts the first next to the preview', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    for (final (order, reversed) in [
      (GlassMenuOrder.automatic, false),
      (GlassMenuOrder.priority, true),
    ]) {
      await tester.pumpWidget(
        _app(log: [], alignment: const Alignment(0, 0.8), order: order),
      );
      await tester.openGlassContextMenu(find.byKey(_held));
      final preview = tester.getRect(find.byKey(_held).last);
      final copy = tester.getRect(find.text('Copy'));
      final share = tester.getRect(find.text('Share'));
      expect(copy.bottom, lessThan(preview.top));
      expect(copy.top > share.top, reversed, reason: order.name);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.settleMotion();
    }
  });

  testWidgets('under Reduce Motion the held view keeps its size until the '
      'menu opens', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      MotionTraitsOverride(
        reduceMotion: true,
        child: _app(log: []),
      ),
    );
    final rest = tester.getRect(find.byKey(_held));
    final gesture = await tester.startGesture(rest.center);
    await tester.pumpMotionFrames(40);
    expect(find.text('Copy'), findsNothing);
    expect(tester.getRect(find.byKey(_held)), rest);
    await tester.pumpMotionFrames(20);
    expect(find.text('Copy'), findsOneWidget);
    await gesture.up();
    await tester.settleMotion();
  });

  testWidgets('under Reduce Motion the held view hides under the open menu, '
      'which closes at its size, fading and sliding toward the preview', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      MotionTraitsOverride(
        reduceMotion: true,
        child: _app(log: []),
      ),
    );
    await tester.openGlassContextMenu(find.byKey(_held));
    expect(_heldHidden(tester), isTrue);
    final rest = menuPanels(tester).firstOrNull!.rect!;
    final preview = tester.getRect(find.byKey(_held).last);
    final toward = rest.center.dy < preview.center.dy ? 1.0 : -1.0;
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    final slides = <double>[];
    final opacities = <double>[];
    for (var i = 0; i < 120; i++) {
      await tester.pump(glassPumpStep);
      final frame = menuPanels(tester).firstOrNull;
      if (frame == null) break;
      final rect = frame.rect!;
      expect(rect.width, closeTo(rest.width, 1e-6));
      expect(rect.height, closeTo(rest.height, 1e-6));
      expect(rect.left, closeTo(rest.left, 1e-6));
      slides.add((rect.top - rest.top) * toward);
      opacities.add(frame.opacity);
      expect(slides.last, closeTo(16 * (1 - frame.opacity), 1e-6));
    }
    expect(menuPanels(tester).firstOrNull, isNull);
    expect(slides.length, greaterThan(10));
    for (var i = 1; i < opacities.length; i++) {
      expect(opacities[i], lessThanOrEqualTo(opacities[i - 1]));
    }
    expect(slides.last, greaterThan(14));
  });

  for (final reduceMotion in [false, true]) {
    for (final own in [false, true]) {
      testWidgets('the held view shows nowhere but in its preview, from the '
          'press until the menu has gone, with '
          '${own ? "the app's own preview" : 'a copy for a preview'}'
          '${reduceMotion ? ', under Reduce Motion' : ''}', (tester) async {
        // The menu has no room below the view nor above it: the preview leaves
        // its place for it.
        const window = Size(402, 360);
        const preview = Key('preview');
        tester.view
          ..physicalSize = window
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MotionTraitsOverride(
            reduceMotion: reduceMotion,
            child: _app(
              log: [],
              alignment: Alignment.center,
              previewBuilder: own
                  ? (_) => const SizedBox(
                      key: preview,
                      width: 60,
                      height: 60,
                      child: ColoredBox(color: Color(0xFFC04020)),
                    )
                  : null,
            ),
          ),
        );
        final home = tester.getRect(find.byKey(_held));

        // The pixels the held view colors blue, away from its preview.
        Future<int> astray() async {
          final shown = [
            for (final key in [_held, preview])
              if (find.byKey(key).evaluate().isNotEmpty)
                tester.getRect(find.byKey(key).last).inflate(1),
          ];
          final layer =
              tester.binding.renderViews.single.debugLayer! as OffsetLayer;
          return (await tester.runAsync(() async {
            final image = await layer.toImage(Offset.zero & window);
            final pixels = (await image.toByteData())!;
            image.dispose();
            var count = 0;
            for (var y = 0; y < window.height; y++) {
              for (var x = 0; x < window.width; x++) {
                final at = (y * window.width.toInt() + x) * 4;
                final blue = pixels.getUint8(at + 2) - pixels.getUint8(at);
                final pixel = Offset(x + 0.5, y + 0.5);
                if (blue > 12 && !shown.any((rect) => rect.contains(pixel))) {
                  count++;
                }
              }
            }
            return count;
          }))!;
        }

        final finger = await tester.startGesture(home.center);
        for (var frame = 0; frame < 72; frame++) {
          await tester.pumpMotionFrames(1);
          if (frame % 4 == 0) {
            expect(await astray(), 0, reason: 'frame $frame of the hold');
          }
        }
        await finger.up();
        await tester.settleMotion();
        final lifted = tester.getCenter(find.byKey(own ? preview : _held).last);
        expect(lifted.dy, lessThan(home.center.dy - 20));
        expect(await astray(), 0, reason: 'open');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        for (var frame = 0; frame < 48; frame++) {
          await tester.pumpMotionFrames(1);
          if (frame % 4 == 0) {
            expect(await astray(), 0, reason: 'frame $frame of the close');
          }
        }
        await tester.settleMotion();
        expect(find.text('Copy'), findsNothing);
        expect(tester.getRect(find.byKey(_held)), home);
      });
    }
  }

  testWidgets('a menu that closes as a scroll moves its view lands its '
      'preview on the view where it stands', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, child) => GlassScope(child: child!),
        home: ListView(
          controller: scroll,
          children: [
            const SizedBox(height: 300),
            Center(
              child: GlassContextMenu(
                menuChildren: [
                  for (final title in ['Copy', 'Share'])
                    GlassMenuItem(title: title, onPressed: () {}),
                ],
                child: const SizedBox(
                  key: _held,
                  width: 200,
                  height: 60,
                  child: ColoredBox(color: Color(0xFF3478F6)),
                ),
              ),
            ),
            const SizedBox(height: 3000),
          ],
        ),
      ),
    );
    await tester.openGlassContextMenu(find.byKey(_held));
    await tester.settleMotion();
    await tester.tapAt(const Offset(4, 4));
    Rect? preview;
    Rect? view;
    for (var i = 1; i <= 60; i++) {
      scroll.jumpTo(i * 6.0);
      await tester.pump(const Duration(milliseconds: 16));
      final motion = menuLayerMotion(tester);
      if (motion == null) break;
      view = tester.getRect(find.byKey(_held).first);
      expect(
        motion.source.shape,
        rectMoreOrLessEquals(view, epsilon: 1e-6),
        reason: 'frame $i',
      );
      preview = tester.getRect(find.byKey(_held).last);
    }
    expect(preview, rectMoreOrLessEquals(view!, epsilon: 0.5));
  });

  testWidgets('onOpen and onClose bracket the menu, and a menu that goes '
      'with its anchor reports it closed', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final calls = <String>[];
    Widget app() => _app(
      log: [],
      onOpen: () => calls.add('open'),
      onClose: () => calls.add('close'),
    );
    await tester.pumpWidget(app());
    await tester.openGlassContextMenu(find.byKey(_held));
    expect(calls, ['open']);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(calls, ['open', 'close']);
    await tester.openGlassContextMenu(find.byKey(_held));
    expect(calls, ['open', 'close', 'open']);
    await tester.pumpWidget(const SizedBox());
    expect(calls, ['open', 'close', 'open', 'close']);
  });

  testWidgets('a held finger slides onto a row and chooses it on release', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final log = <String>[];
    await tester.pumpWidget(_app(log: log));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_held)),
    );
    await tester.pumpMotionFrames(60);
    await gesture.moveTo(tester.getCenter(find.text('Delete')));
    await tester.pumpMotionFrames(2);
    await gesture.up();
    await tester.settleMotion();
    expect(log, ['Delete']);
  });

  testWidgets('a finger that still holds circles the preview: the menu stays '
      'where it is, unlit, while the preview gives a little', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final log = <String>[];
    await tester.pumpWidget(_app(log: log));
    final held = tester.getCenter(find.byKey(_held));
    final gesture = await tester.startGesture(held);
    await tester.pumpMotionFrames(200);
    final menu = menuPanels(tester).firstOrNull!.rect;
    final copy = tester.getRect(find.text('Copy'));
    final preview = tester.getRect(find.byKey(_held).last);
    var pulled = 0.0;
    for (var i = 0; i < 90; i++) {
      await gesture.moveTo(held + Offset.fromDirection(i * math.pi / 30, 50));
      await tester.pump(glassPumpStep);
      final frame = menuPanels(tester).firstOrNull!;
      expect(frame.rect, rectMoreOrLessEquals(menu!, epsilon: 1e-6));
      expect(frame.glow, isNull);
      expect(tester.getRect(find.text('Copy')), copy);
      final now = tester.getRect(find.byKey(_held).last);
      expect(now.size, within(distance: 1e-6, from: preview.size));
      expect(now.top, lessThan(preview.top + 0.1), reason: 'toward the menu');
      pulled = math.max(pulled, (now.center - preview.center).distance);
    }
    expect(pulled, inInclusiveRange(2, 12));
    await gesture.up();
    await tester.settleMotion();
    expect(
      tester.getRect(find.byKey(_held).last),
      rectMoreOrLessEquals(preview, epsilon: 0.1),
    );
    expect(find.text('Copy'), findsOneWidget);
    expect(log, isEmpty);
  });

  for (final (where, y) in [('below', -0.5), ('above', 0.8)]) {
    testWidgets('the lifted view stays where it is while the finger that holds '
        'has been on the menu $where it, which stretches after it past its '
        'side', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final log = <String>[];
      await tester.pumpWidget(_app(log: log, alignment: Alignment(0, y)));
      Rect view() => tester.getRect(find.byKey(_held).last);
      final held = tester.getCenter(find.byKey(_held));
      final gesture = await tester.startGesture(held);
      await tester.pumpMotionFrames(120);
      final home = view();
      final menu = menuPanels(tester).firstOrNull!.rect!;
      expect(menu.center.dy > home.center.dy, where == 'below');
      Future<void> go(Offset from, Offset to) async {
        for (var i = 1; i <= 20; i++) {
          await gesture.moveTo(Offset.lerp(from, to, i / 20)!);
          await tester.pump(glassPumpStep);
        }
      }

      Future<void> across(Rect stays) async {
        for (var i = -9; i <= 9; i++) {
          await gesture.moveTo(Alignment(i / 10, i / 20).withinRect(menu));
          await tester.pumpMotionFrames(3);
          expect(view(), rectMoreOrLessEquals(stays, epsilon: 0.1));
        }
      }

      await go(held, menu.center);
      await across(home);

      final row = tester.getRect(find.text('Copy'));
      final beside = menu.centerRight + const Offset(60, 0);
      await go(menu.center, beside);
      await tester.pumpMotionFrames(60);
      expect(view(), rectMoreOrLessEquals(home, epsilon: 0.1));
      final stretched = menuPanels(tester).firstOrNull!;
      expect(stretched.rect!.right - menu.right, inInclusiveRange(3, 6));
      expect(stretched.rect!.left, greaterThan(menu.left + 1));
      expect(stretched.glow, isNull);
      expect(tester.getRect(find.text('Copy')).left, greaterThan(row.left + 1));

      await go(beside, menu.centerRight - const Offset(10, 0));
      await across(home);

      await gesture.up();
      await tester.settleMotion();
      expect(log, hasLength(1));
    });
  }

  testWidgets('a held finger that has opened a submenu stretches the menu past '
      'its side and chooses in the card once it is back', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final log = <String>[];
    await tester.pumpWidget(
      GlassTestApp(
        home: Align(
          alignment: const Alignment(0, -0.5),
          child: GlassContextMenu(
            menuChildren: [
              const GlassMenuItem(title: 'Copy'),
              GlassSubmenu(
                title: 'Sort by',
                children: [
                  for (final title in ['Date', 'Name'])
                    GlassMenuItem(
                      title: title,
                      onPressed: () => log.add(title),
                    ),
                ],
              ),
            ],
            child: const SizedBox(
              key: _held,
              width: 120,
              height: 80,
              child: ColoredBox(color: Color(0xFF3478F6)),
            ),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_held)),
    );
    await tester.pumpMotionFrames(120);
    final home = tester.getRect(find.byKey(_held).last);
    await gesture.moveTo(tester.getCenter(find.text('Sort by')));
    await tester.pumpMotionFrames(120);
    final name = tester.getCenter(find.text('Name'));
    await gesture.moveTo(name);
    await tester.pumpMotionFrames(60);
    final menu = menuPanels(tester).firstOrNull!.rect!;
    await gesture.moveTo(menu.centerLeft - const Offset(60, 0));
    await tester.pumpMotionFrames(60);
    expect(
      menu.left - menuPanels(tester).firstOrNull!.rect!.left,
      inInclusiveRange(2, 6),
    );
    expect(tester.getCenter(find.text('Name')).dx, lessThan(name.dx - 1));
    expect(
      tester.getRect(find.byKey(_held).last),
      rectMoreOrLessEquals(home, epsilon: 0.1),
    );
    await gesture.moveTo(name);
    await tester.pumpMotionFrames(10);
    await gesture.up();
    await tester.settleMotion();
    expect(log, ['Name']);
  });

  testWidgets('a menu that a finger stretched is at rest again once that lifts '
      'beside it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final log = <String>[];
    await tester.pumpWidget(_app(log: log));
    final held = tester.getCenter(find.byKey(_held));
    final gesture = await tester.startGesture(held);
    await tester.pumpMotionFrames(120);
    final menu = menuPanels(tester).firstOrNull!.rect!;
    await gesture.moveTo(menu.center);
    await tester.pumpMotionFrames(3);
    await gesture.moveTo(menu.bottomCenter + const Offset(0, 120));
    await tester.pumpMotionFrames(60);
    expect(
      menuPanels(tester).firstOrNull!.rect!.bottom,
      greaterThan(menu.bottom + 3),
    );
    await gesture.up();
    await tester.settleMotion();
    expect(
      menuPanels(tester).firstOrNull!.rect,
      rectMoreOrLessEquals(menu, epsilon: 0.1),
    );
    expect(log, isEmpty);
  });

  testWidgets('a new finger drags the open preview without closing the menu '
      'and chooses the row it slides onto; a tap there closes it', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final log = <String>[];
    await tester.pumpWidget(_app(log: log));
    await tester.openGlassContextMenu(find.byKey(_held));
    final preview = tester.getRect(find.byKey(_held).last);
    var drag = await tester.startGesture(preview.center);
    for (var i = 1; i <= 20; i++) {
      await drag.moveTo(preview.center - Offset(0, i * 5));
      await tester.pump(glassPumpStep);
    }
    expect(
      tester.getRect(find.byKey(_held).last).top,
      lessThan(preview.top - 3),
    );
    await drag.up();
    await tester.settleMotion();
    expect(find.text('Copy'), findsOneWidget);

    await tester.tapAt(preview.center);
    await tester.settleMotion();
    expect(find.text('Copy'), findsNothing);

    await tester.openGlassContextMenu(find.byKey(_held));
    final share = tester.getCenter(find.text('Share'));
    drag = await tester.startGesture(preview.center);
    for (var i = 1; i <= 20; i++) {
      await drag.moveTo(Offset.lerp(preview.center, share, i / 20)!);
      await tester.pump(glassPumpStep);
    }
    await drag.up();
    await tester.settleMotion();
    expect(log, ['Share']);
    expect(find.text('Copy'), findsNothing);
  });

  testWidgets('a finger on the menu outlasts a frame that jumps the clock '
      'far from zero, and chooses its row on release', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final log = <String>[];
    await tester.pumpWidget(_app(log: log));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_held)),
    );
    await tester.pumpMotionFrames(60);
    await gesture.moveTo(tester.getCenter(find.text('Share')));
    await tester.pumpMotionFrames(2);
    await gesture.moveBy(const Offset(0, 6));
    await tester.pump(const Duration(seconds: 1000000000));
    await gesture.moveBy(const Offset(0, 6));
    await tester.pumpMotionFrames(10);
    await gesture.moveTo(tester.getCenter(find.text('Delete')));
    await tester.pumpMotionFrames(10);
    await gesture.up();
    await tester.settleMotion();
    expect(log, ['Delete']);
  });

  testWidgets('a tap reaches the view; a finger that moves before the commit '
      'drops the hold', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final log = <String>[];
    var taps = 0;
    await tester.pumpWidget(_app(log: log, onTap: () => taps++));
    await tester.tap(find.byKey(_held));
    await tester.settleMotion();
    expect(taps, 1);
    expect(find.text('Copy'), findsNothing);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_held)),
    );
    await tester.pumpMotionFrames(10);
    await gesture.moveBy(const Offset(0, 40));
    await tester.pumpMotionFrames(60);
    expect(find.text('Copy'), findsNothing);
    await gesture.up();
  });

  testWidgets('the hold drops past the touch slop and holds within it', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    Future<bool> opensAfterMoving(double distance) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(log: []));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_held)),
      );
      await tester.pumpMotionFrames(10);
      await gesture.moveBy(Offset(0, distance));
      await tester.pumpMotionFrames(60);
      final opened = find.text('Copy').evaluate().isNotEmpty;
      await gesture.up();
      await tester.settleMotion();
      return opened;
    }

    expect(await opensAfterMoving(24), isFalse);
    tester.view.gestureSettings = const ui.GestureSettings(
      physicalTouchSlop: 30 * 3,
    );
    expect(await opensAfterMoving(24), isTrue);
  });

  testWidgets('Escape closes the menu and the preview lands home', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(_app(log: <String>[]));
    final rest = tester.getRect(find.byKey(_held));
    await tester.openGlassContextMenu(find.byKey(_held));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(await tester.settleMotion(), lessThan(90));
    expect(find.text('Copy'), findsNothing);
    expect(tester.getRect(find.byKey(_held)), rest);
  });

  testWidgets('a preview builder draws the open preview', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(
        log: <String>[],
        previewBuilder: (context) => const Text('Preview'),
      ),
    );
    await tester.openGlassContextMenu(find.byKey(_held));
    expect(find.text('Preview'), findsOneWidget);
  });

  group("an app's own preview", () {
    const preview = Key('preview');
    Future<(Rect preview, Rect menu)> open(
      WidgetTester tester,
      Widget content, {
      Size held = const Size(200, 120),
      GlassTestWindow window = GlassTestWindows.iPhone,
    }) async {
      window.apply(tester);
      await tester.pumpWidget(
        _app(
          log: <String>[],
          alignment: Alignment.center,
          held: SizedBox.fromSize(key: _held, size: held),
          previewBuilder: (_) => KeyedSubtree(key: preview, child: content),
        ),
      );
      await tester.openGlassContextMenu(find.byKey(_held));
      return (
        tester.getRect(find.byKey(preview)),
        menuPanels(tester).single.rect!,
      );
    }

    // The corner radius of the clip as wide as the preview.
    double corners(WidgetTester tester, double width) => tester.layers
        .whereType<ClipRSuperellipseLayer>()
        .map((layer) => layer.clipRSuperellipse!)
        .singleWhere((clip) => (clip.width - width).abs() < 0.01)
        .tlRadiusX;

    void matches(Rect got, Rect want) {
      expect(got.left, closeTo(want.left, 0.01), reason: '$got');
      expect(got.top, closeTo(want.top, 0.01), reason: '$got');
      expect(got.right, closeTo(want.right, 0.01), reason: '$got');
      expect(got.bottom, closeTo(want.bottom, 0.01), reason: '$got');
    }

    testWidgets('keeps its own size, centered on the held view, the menu 16 '
        'points from it', (tester) async {
      final (shown, menu) = await open(
        tester,
        const SizedBox(width: 300, height: 200),
      );
      matches(
        shown,
        Rect.fromCenter(
          center: const Offset(201, 437),
          width: 300,
          height: 200,
        ),
      );
      expect(menu.top - shown.bottom, closeTo(16, 0.01));
      final clip = tester.layers
          .whereType<ClipRSuperellipseLayer>()
          .where((layer) => layer.clipRSuperellipse!.width == 300)
          .single;
      expect(clip.clipRSuperellipse!.tlRadiusX, closeTo(32, 0.1));
    });

    testWidgets('that takes all the room it gets is laid out 402 by 574 in a '
        '402 point window and fitted to 370 by 528', (tester) async {
      late BoxConstraints given;
      final (shown, menu) = await open(
        tester,
        LayoutBuilder(
          builder: (context, constraints) {
            given = constraints;
            return const SizedBox.expand();
          },
        ),
      );
      expect(given.biggest, const Size(402, 574));
      expect(shown.width, closeTo(370, 0.01));
      expect(shown.height, closeTo(528.3, 0.1));
      expect(shown.center.dx, closeTo(201, 0.01));
      expect(menu.top - shown.bottom, closeTo(16, 0.01));
      expect(corners(tester, 370), closeTo(32 * 370 / 402, 0.1));
    });

    testWidgets('is never offered more than the window', (tester) async {
      final given = <Size>{};
      final (shown, _) = await open(
        tester,
        LayoutBuilder(
          builder: (context, constraints) {
            given.add(constraints.biggest);
            return const SizedBox(width: 300, height: 640);
          },
        ),
      );
      expect(given, isNotEmpty);
      for (final size in given) {
        expect(size.width, lessThanOrEqualTo(402));
        expect(size.height, lessThanOrEqualTo(874));
      }
      expect(shown.width / shown.height, closeTo(300 / 640, 0.001));
    });

    testWidgets('that is a list builds the rows of its own room alone', (
      tester,
    ) async {
      final built = <int>{};
      final (shown, _) = await open(
        tester,
        ListView.builder(
          padding: EdgeInsets.zero,
          itemExtent: 64,
          scrollCacheExtent: const ScrollCacheExtent.pixels(0),
          itemBuilder: (_, i) {
            built.add(i);
            return Text('$i');
          },
        ),
      );
      expect(shown.width / shown.height, closeTo(402 / 574, 0.001));
      expect(built, hasLength((574 / 64).ceil()));
    });

    for (final (height, laid) in [(640.0, 640.0), (900.0, 874.0)]) {
      testWidgets('$height points tall keeps its height, up to the window', (
        tester,
      ) async {
        final (shown, _) = await open(
          tester,
          SizedBox(width: 300, height: height),
        );
        expect(shown.width / shown.height, closeTo(300 / laid, 0.001));
      });
    }

    testWidgets('that has no size at all, as a bare color, stands at the '
        "lifted view's", (tester) async {
      final (shown, _) = await open(
        tester,
        const ColoredBox(color: Color(0xFF34C759)),
      );
      expect(shown.size.width, closeTo(226, 0.01));
      expect(shown.size.height, closeTo(120 * 1.13, 0.01));
    });

    testWidgets('that changes its size takes the menu along in that frame', (
      tester,
    ) async {
      final height = ValueNotifier<double>(100);
      addTearDown(height.dispose);
      final (before, _) = await open(
        tester,
        ValueListenableBuilder(
          valueListenable: height,
          builder: (_, height, _) => SizedBox(width: 300, height: height),
        ),
      );
      expect(before.height, closeTo(100, 0.01));
      height.value = 240;
      await tester.pump();
      final shown = tester.getRect(find.byKey(preview));
      expect(shown.size.height, closeTo(240, 0.01));
      expect(
        menuPanels(tester).single.rect!.top - shown.bottom,
        closeTo(16, 0.01),
      );
    });

    testWidgets('that gets its size while the menu is open, as a picture that '
        'loads, takes the menu along', (tester) async {
      final size = ValueNotifier(Size.zero);
      addTearDown(size.dispose);
      final (before, _) = await open(
        tester,
        ValueListenableBuilder(
          valueListenable: size,
          builder: (_, size, _) => SizedBox.fromSize(size: size),
        ),
      );
      expect(before.width, closeTo(226, 0.01));
      for (final loaded in const [Size(300, 240), Size(100, 80)]) {
        size.value = Size.zero;
        await tester.pump();
        size.value = loaded;
        await tester.pump();
        final shown = tester.getRect(find.byKey(preview));
        expect(shown.width, closeTo(loaded.width, 0.01));
        expect(shown.height, closeTo(loaded.height, 0.01));
        expect(
          menuPanels(tester).single.rect!.top - shown.bottom,
          closeTo(16, 0.01),
        );
      }
    });

    testWidgets('grows out of the held view and lands on it, in proportion '
        'all the way', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          log: <String>[],
          alignment: Alignment.center,
          held: const SizedBox(key: _held, width: 200, height: 120),
          previewBuilder: (_) =>
              const SizedBox(key: preview, width: 150, height: 300),
        ),
      );
      void inProportion() {
        final rect = tester.getRect(find.byKey(preview));
        expect(rect.height / rect.width, closeTo(2, 1e-6));
        expect(rect.center.dx, closeTo(201, 0.01));
      }

      final hold = await tester.startGesture(
        tester.getCenter(find.byKey(_held)),
      );
      var frames = 0;
      while (frames < 80) {
        await tester.pump(glassPumpStep);
        if (find.byKey(preview).evaluate().isEmpty) continue;
        frames++;
        inProportion();
      }
      await hold.up();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      while (find.byKey(preview).evaluate().isNotEmpty) {
        inProportion();
        await tester.pump(glassPumpStep);
      }
    });
  });

  testWidgets('the glass comes in with the opening menu and is gone before a '
      'closing one leaves', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(_app(log: <String>[]));
    final rest = tester.getRect(find.byKey(_held));
    final gesture = await tester.startGesture(rest.center);
    final opening = <double>[0];
    for (var i = 0; i < 60; i++) {
      await tester.pump(glassPumpStep);
      if (menuPanels(tester).firstOrNull case final frame?) {
        opening.add(frame.opacity);
      }
    }
    expect(opening[1], lessThan(0.1));
    for (var i = 1; i < opening.length; i++) {
      if (opening[i - 1] == 1) break;
      expect(opening[i], greaterThan(opening[i - 1]));
    }
    await gesture.up();
    await tester.settleMotion();
    expect(menuPanels(tester).firstOrNull!.opacity, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    final closing = <double>[];
    for (var i = 0; i < 120; i++) {
      await tester.pump(glassPumpStep);
      final frame = menuPanels(tester).firstOrNull;
      if (frame == null) break;
      closing.add(frame.opacity);
    }
    expect(menuPanels(tester).firstOrNull, isNull);
    for (var i = 1; i < closing.length; i++) {
      expect(closing[i], lessThanOrEqualTo(closing[i - 1] + 1e-9));
    }
    expect(closing.last, lessThan(0.02));
  });

  for (final (name, press) in <(String, Future<void> Function(WidgetTester))>[
    (
      'the context menu key',
      (tester) => tester.sendKeyEvent(LogicalKeyboardKey.contextMenu),
    ),
    (
      'Shift+F10',
      (tester) async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.f10);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      },
    ),
  ]) {
    testWidgets('$name on the focused view opens the menu beside its lifted '
        'preview', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_app(log: <String>[]));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await press(tester);
      await tester.settleMotion();
      expect(find.text('Copy'), findsOneWidget);
      final held = tester.getRect(find.byKey(_held).first);
      expect(tester.getRect(find.text('Copy')).top, greaterThan(held.top));
    });
  }

  testWidgets("an app's states controller keeps the states it sets through a "
      "hover and a hold, and an app's focus node is the Tab stop where the "
      'context menu key opens the menu', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final states = WidgetStatesController({WidgetState.selected});
    final focus = FocusNode(debugLabel: 'app');
    addTearDown(states.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      _app(log: <String>[], statesController: states, focusNode: focus),
    );
    Set<WidgetState> shown() => tester
        .widget<GlassHighlightPaint>(find.byType(GlassHighlightPaint))
        .statesListenable!
        .value;
    final center = tester.getCenter(find.byKey(_held));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: center);
    addTearDown(mouse.removePointer);
    await tester.pump();
    expect(states.value, {WidgetState.selected, WidgetState.hovered});
    expect(shown(), {WidgetState.selected, WidgetState.hovered});
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(states.value, {WidgetState.selected});

    final finger = await tester.startGesture(center);
    await tester.pumpMotionFrames(20);
    expect(states.value, contains(WidgetState.selected));
    expect(shown(), contains(WidgetState.selected));
    await finger.cancel();
    await tester.pumpMotionFrames(30);
    expect(states.value, {WidgetState.selected});

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, same(focus));
    expect(states.value, {WidgetState.selected, WidgetState.focused});
    await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
    await tester.settleMotion();
    expect(find.text('Copy'), findsOneWidget);
  });

  testWidgets('a view with no Tab stop inside is the one stop', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(_app(log: <String>[]));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final first = FocusManager.instance.primaryFocus!;
    expect(
      find.descendant(
        of: find.byType(GlassContextMenu),
        matching: find.ancestor(
          of: find.byKey(_held),
          matching: find.byElementPredicate(
            (element) => identical(element, first.context),
          ),
        ),
      ),
      findsOneWidget,
      reason: "the menu's own stop, around the view it holds",
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, same(first));
  });

  testWidgets('a view takes the Tab stop back from a control inside once that '
      'is disabled, and gives it up again', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    Future<String?> stopWith({required bool enabled}) async {
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: GlassContextMenu(
              menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
              child: GlassButton(
                onPressed: enabled ? () {} : null,
                child: const Text('Held'),
              ),
            ),
          ),
        ),
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      return FocusManager.instance.primaryFocus!.debugLabel;
    }

    const anchor = 'GlassContextMenu';
    expect(await stopWith(enabled: true), isNot(anchor));
    expect(await stopWith(enabled: true), isNot(anchor));
    expect(await stopWith(enabled: false), anchor);
    await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
    await tester.settleMotion();
    expect(find.text('Copy'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(await stopWith(enabled: true), isNot(anchor));
    semantics.dispose();
  });

  testWidgets('a row under the menu is the one Tab stop: Enter presses it, '
      'the menu key opens the menu, and only the row shows the focus', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        log: log,
        held: SizedBox(
          width: 360,
          child: GlassListSection(
            children: [
              GlassListRow(
                title: const Text('Row'),
                onPressed: () => log.add('row'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final first = FocusManager.instance.primaryFocus;
    expect(
      find.descendant(
        of: find.byType(GlassListRow),
        matching: find.byWidgetPredicate(
          (widget) => widget is Focus && widget.focusNode == first,
        ),
      ),
      findsOneWidget,
    );
    final anchor = tester.widget<GlassHighlightPaint>(
      find
          .ancestor(
            of: find.byType(GlassListRow),
            matching: find.byType(GlassHighlightPaint),
          )
          .last,
    );
    expect(
      anchor.statesListenable!.value,
      isNot(contains(WidgetState.focused)),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: tester.getCenter(find.text('Row')));
    await tester.pump();
    expect(
      anchor.statesListenable!.value,
      isNot(contains(WidgetState.hovered)),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, same(first));

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpMotionFrames(30);
    expect(log, ['row']);
    expect(find.text('Copy'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
    await tester.settleMotion();
    expect(find.text('Copy'), findsOneWidget);
  });

  testWidgets('a secondary click opens the menu alone at the pointer, at '
      'once: the view stays in place, with no preview and no dim', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final log = <String>[];
    await tester.pumpWidget(_app(log: log));
    final rest = tester.getRect(find.byKey(_held));
    final click = rest.topLeft + const Offset(20, 10);
    await _secondaryClick(tester, click);
    await tester.pump();
    expect(_heldHidden(tester), isFalse);
    await tester.settleMotion();
    expect(find.text('Copy'), findsOneWidget);
    expect(find.byKey(_held), findsOneWidget);
    expect(tester.getRect(find.byKey(_held)), rest);
    expect(_heldHidden(tester), isFalse);
    expect(pageDim(tester), 0);
    final menu = menuPanels(tester).firstOrNull!.rect!;
    expect(menu.top, closeTo(click.dy + 16, 0.5));
    expect(menu.center.dx, closeTo(click.dx, 0.5));

    await tester.tap(find.text('Share'));
    await tester.settleMotion();
    expect(log, ['Share']);
    expect(find.text('Copy'), findsNothing);
  });

  testWidgets("a secondary click after a hold with the app's own preview opens "
      'the menu at the pointer, as the first one does', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(
        log: [],
        previewBuilder: (_) => const SizedBox(width: 240, height: 160),
      ),
    );
    final click = tester.getCenter(find.byKey(_held));
    Future<Rect> clicked() async {
      await _secondaryClick(tester, click);
      await tester.settleMotion();
      final menu = menuPanels(tester).single.rect!;
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.settleMotion();
      return menu;
    }

    final first = await clicked();
    expect(first.top, closeTo(click.dy + 16, 0.5));
    await tester.openGlassContextMenu(find.byKey(_held));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(await clicked(), first);
  });

  testWidgets('a menu over a list that keeps the focus out of its rows has the '
      'keys, not the list', (tester) async {
    final heard = <LogicalKeyboardKey>[];
    final list = FocusNode();
    addTearDown(list.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Focus(
          focusNode: list,
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent) heard.add(event.logicalKey);
            return KeyEventResult.handled;
          },
          child: ExcludeFocus(
            child: Center(
              child: GlassContextMenu(
                menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
                child: const SizedBox.square(dimension: 80, child: Text('Row')),
              ),
            ),
          ),
        ),
      ),
    );
    list.requestFocus();
    await tester.pump();
    await _secondaryClick(tester, tester.getCenter(find.text('Row')));
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.settleMotion();
    expect(heard, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(find.text('Copy'), findsNothing);
    expect(heard, isEmpty);
    expect(list.hasPrimaryFocus, isTrue);
  });

  testWidgets('the secondary button held on slides over the rows and chooses '
      'where it lifts; lifted near its press it leaves the menu open', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final log = <String>[];
    await tester.pumpWidget(_app(log: log));
    final rest = tester.getRect(find.byKey(_held));
    Future<TestGesture> press() => tester.startGesture(
      rest.center,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );

    var mouse = await press();
    await tester.pumpMotionFrames(30);
    await mouse.moveBy(const Offset(3, 2));
    await tester.pumpMotionFrames(2);
    await mouse.up();
    await tester.settleMotion();
    expect(find.text('Share'), findsOneWidget);
    expect(log, isEmpty);
    await mouse.removePointer();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();

    mouse = await press();
    await tester.pumpMotionFrames(30);
    final menu = menuPanels(tester).firstOrNull!.rect!;
    final to = tester.getCenter(find.text('Share'));
    for (var i = 1; i <= 8; i++) {
      await mouse.moveTo(Offset.lerp(rest.center, to, i / 8)!);
      await tester.pump(glassPumpStep);
    }
    expect(menuPanels(tester).firstOrNull!.rect!.top, closeTo(menu.top, 4));
    await mouse.up();
    await tester.settleMotion();
    expect(log, ['Share']);
    expect(find.text('Share'), findsNothing);

    // Again, so the touch left nothing behind.
    await mouse.removePointer();
    await _secondaryClick(tester, rest.center);
    await tester.settleMotion();
    expect(find.text('Share'), findsOneWidget);
  });

  testWidgets('a hold after a secondary click opens the menu beside its '
      'preview again, and a click after a hold at the pointer', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(_app(log: <String>[]));
    final rest = tester.getRect(find.byKey(_held));
    await _secondaryClick(tester, rest.center);
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(find.text('Copy'), findsNothing);

    await tester.openGlassContextMenu(find.byKey(_held));
    expect(find.text('Copy'), findsOneWidget);
    expect(
      tester.getRect(find.byKey(_held).last).width,
      closeTo(120 * 1.15, 0.5),
    );
    expect(pageDim(tester), closeTo(0.2, 1e-6));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();

    final click = rest.bottomRight - const Offset(10, 10);
    await _secondaryClick(tester, click);
    await tester.settleMotion();
    expect(find.byKey(_held), findsOneWidget);
    expect(pageDim(tester), 0);
    expect(
      menuPanels(tester).firstOrNull!.rect!.top,
      closeTo(click.dy + 16, 0.5),
    );
  });

  testWidgets('an open context menu at rest runs no resolve round in frames '
      'drawn for something else', (tester) async {
    final tick = ValueNotifier(0);
    addTearDown(tick.dispose);
    await tester.pumpWidget(_app(log: [], tick: tick));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_held)),
    );
    await tester.pumpMotionFrames(60);
    await gesture.up();
    await tester.settleMotion();
    expect(menuLayerMotion(tester)!.isOpen, isTrue);

    expect(
      await viewFlushesPerFrame(
        tester,
        frames: 4,
        frame: () => frameDrivenElsewhere(tester),
      ),
      [1, 1, 1, 1],
      reason: 'frames driven elsewhere',
    );
    expect(
      await viewFlushesPerFrame(
        tester,
        frames: 4,
        frame: () {
          tick.value++;
          return tester.pump(const Duration(milliseconds: 16));
        },
      ),
      [1, 1, 1, 1],
      reason: 'another repaint boundary repaints',
    );
  });

  testWidgets('a row whose menu deletes it still tells the app the menu '
      'closed', (tester) async {
    var deleted = false;
    var closes = 0;
    await tester.pumpWidget(
      GlassTestApp(
        home: StatefulBuilder(
          builder: (context, setState) => Column(
            children: [
              const SizedBox(height: 200),
              Text('closed $closes'),
              if (!deleted)
                GlassContextMenu(
                  onClose: () => setState(() => closes++),
                  menuChildren: [
                    GlassMenuItem(
                      title: 'Delete',
                      onPressed: () => setState(() => deleted = true),
                    ),
                  ],
                  child: const SizedBox(
                    width: 200,
                    height: 60,
                    child: Text('Row'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.longPress(find.text('Row'));
    await tester.settleMotion();
    await tester.tap(find.text('Delete'));
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    expect(find.text('Row'), findsNothing);
    expect(find.text('closed 1'), findsOneWidget);
  });

  testWidgets('the lifted copy of a row holds its text on the way back to a '
      'row the window made narrower', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(402, 874);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassContextMenu(
            menuChildren: [GlassMenuItem(title: 'Open', onPressed: () {})],
            child: GlassListRow(
              title: const Text('Letter'),
              subtitle: const Text('Regards from number 2'),
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    await tester.longPress(find.text('Letter'));
    await tester.settleMotion();
    tester.view.physicalSize = const Size(320, 568);
    // Each frame of the way: the text turns to two lines in the middle of it.
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(glassPumpStep);
      expect(tester.takeException(), isNull, reason: 'frame $frame');
    }
  });

  testWidgets('the lifted copy of a row whose text its menu changes is as tall '
      'as the row', (tester) async {
    final words = ValueNotifier('One line');
    addTearDown(words.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: SizedBox(
            width: 200,
            child: GlassContextMenu(
              menuChildren: [
                GlassMenuItem(
                  title: 'Longer',
                  keepsMenuOpen: true,
                  onPressed: () => words.value = 'Three lines ' * 6,
                ),
              ],
              child: ValueListenableBuilder(
                valueListenable: words,
                builder: (context, text, _) => Column(
                  key: _held,
                  mainAxisSize: MainAxisSize.min,
                  children: [Text(text)],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.longPress(find.byKey(_held));
    await tester.settleMotion();
    final short = tester.getSize(find.byKey(_held).last).height;
    await tester.tap(find.text('Longer'));
    await tester.settleMotion();
    final [page, copy] = [
      for (final held in tester.renderObjectList<RenderBox>(find.byKey(_held)))
        held.size,
    ];
    expect(page.height, greaterThan(short * 2));
    expect(copy, page);
  });
}

Future<void> _secondaryClick(WidgetTester tester, Offset position) async {
  final mouse = await tester.startGesture(
    position,
    kind: PointerDeviceKind.mouse,
    buttons: kSecondaryButton,
  );
  await mouse.up();
  await mouse.removePointer();
}

// Whether a presentation hides the held view where it rests.
bool _heldHidden(WidgetTester tester) => tester
    .widget<MotionSourceBox>(
      find.ancestor(
        of: find.byKey(_held).first,
        matching: find.byType(MotionSourceBox),
      ),
    )
    .source
    .isHidden;
