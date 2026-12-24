import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_tuning.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_rows_marks.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../presentations/support.dart';
import 'menu_stage.dart';

const _source = Key('source');

// The phone's safe area, in the view's padding and the padding alike.
const _top = 62.0;
const _bottom = 34.0;

enum _Kind() {
  anchor,
  bar,
  context,
}

Widget _home(MenuStage stage, _Kind kind) {
  final rows = [stage.item('Copy'), stage.item('Share'), stage.item('Delete')];
  return switch (kind) {
    _Kind.anchor => Align(
      alignment: const Alignment(0.5, -0.5),
      child: GlassMenuAnchor(
        controller: stage.controller,
        menuChildren: rows,
        builder: (context, controller, child) => GlassButton(
          onPressed: controller.open,
          child: const SizedBox(key: _source, width: 96, height: 44),
        ),
      ),
    ),
    _Kind.bar => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('Page'),
        trailing: [
          GlassBarItem(
            icon: const SizedBox.square(key: _source, dimension: 22),
            semanticLabel: 'Look',
            menuChildren: rows,
          ),
        ],
      ),
      child: const SizedBox.expand(),
    ),
    _Kind.context => Align(
      alignment: const Alignment(0.5, -0.5),
      child: GlassContextMenu(
        controller: stage.controller,
        menuChildren: rows,
        child: const SizedBox(
          key: _source,
          width: 120,
          height: 80,
          child: ColoredBox(color: Color(0xFF3478F6)),
        ),
      ),
    ),
  };
}

// Shows a menu of [kind] open, at rest, on a phone whose safe area is in
// the view's padding as on a device; [byKeys] opens it from the keyboard, on
// its first row.
Future<MenuStage> _opened(
  WidgetTester tester,
  _Kind kind, {
  bool byKeys = false,
}) async {
  final stage = MenuStage(tester);
  await stage.show(_home(stage, kind));
  tester.view.viewPadding = const FakeViewPadding(
    top: _top * 3,
    bottom: _bottom * 3,
  );
  await stage.runTo(0.1);
  if (byKeys) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await stage.runTo(0.15);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
  } else if (kind == _Kind.bar) {
    await stage.tap(0.2, tester.getCenter(find.byKey(_source)));
  } else {
    stage.controller.open();
  }
  await stage.runTo(1.5);
  expect(menuLayerMotion(tester)!.isOpen, isTrue, reason: '$kind');
  return stage;
}

// Where the source stands: the held view, or the control the menu grows out
// of.
Rect _sourceRect(WidgetTester tester) =>
    tester.getRect(find.byKey(_source).first);

// The rect of what lands on the source in the menu's last frame: the
// button shape for a control, the preview for a held view.
Future<({Rect source, Rect landed})> _closeOut(
  WidgetTester tester,
  MenuStage stage,
  _Kind kind,
) async {
  var source = Rect.zero;
  var landed = Rect.zero;
  for (var i = 0; i < 300; i++) {
    final motion = menuLayerMotion(tester);
    if (motion == null) break;
    source = motion.source.shape;
    landed = kind == _Kind.context
        ? tester.getRect(find.byKey(_source).last)
        : motion.buttonBlob.rect;
    await stage.runTo(stage.clock.now + 1 / 120);
  }
  expect(menuLayerMotion(tester), isNull, reason: '$kind: the menu has gone');
  return (source: source, landed: landed);
}

void main() {
  group('an open menu closes when its room changes', () {
    for (final kind in _Kind.values) {
      testWidgets('$kind: a resize closes it onto its source where it '
          'stands then', (tester) async {
        final stage = await _opened(tester, kind);
        final before = _sourceRect(tester);
        tester.view.physicalSize = const Size(600, 874) * 3;
        await stage.runTo(stage.clock.now + 2 / 120);
        expect(menuLayerMotion(tester)!.isOpen, isFalse, reason: 'closing');
        final after = _sourceRect(tester);
        expect(
          (after.center - before.center).distance,
          greaterThan(50),
          reason: 'the resize moves the source',
        );
        final last = await _closeOut(tester, stage, kind);
        expect(
          (last.source.center - after.center).distance,
          lessThan(0.5),
          reason: 'the motion takes the source where it stands',
        );
        expect(
          (last.landed.center - after.center).distance,
          lessThan(2),
          reason: 'the close lands on it',
        );
        expect(stage.chosen, isEmpty);
      });

      testWidgets('$kind: a change of the safe area closes it', (
        tester,
      ) async {
        final stage = await _opened(tester, kind);
        final before = _sourceRect(tester);
        const top = 100.0;
        tester.view.viewPadding = const FakeViewPadding(
          top: top * 3,
          bottom: _bottom * 3,
        );
        tester.view.padding = const FakeViewPadding(
          top: top * 3,
          bottom: _bottom * 3,
        );
        await stage.runTo(stage.clock.now + 2 / 120);
        expect(menuLayerMotion(tester)!.isOpen, isFalse, reason: 'closing');
        final after = _sourceRect(tester);
        final last = await _closeOut(tester, stage, kind);
        expect(
          (last.landed.center - after.center).distance,
          lessThan(2),
          reason: 'the close lands on the source',
        );
        if (kind == _Kind.bar) {
          expect(
            after.top - before.top,
            closeTo(top - _top, 0.5),
            reason: 'the bar moves with the safe area',
          );
        }
      });
    }
  });

  testWidgets('a menu opened again on its way out, in the frame its room '
      'changes, leaves at once', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    var below = 0;
    final controller = GlassMenuController();
    await tester.pumpWidget(
      GlassTestApp(
        home: Stack(
          children: [
            Align(
              alignment: const Alignment(0, -0.6),
              child: GlassPopUpButton<int>(
                value: 1,
                controller: controller,
                onChanged: (_) {},
                menuChildren: const [
                  GlassPopUpItem(value: 1, title: 'One'),
                  GlassPopUpItem(value: 2, title: 'Two'),
                ],
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => below++,
                child: const SizedBox(
                  key: Key('below'),
                  width: 200,
                  height: 60,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    controller.open();
    await tester.settleMotion();
    controller.close();
    await tester.pump(glassPumpStep);
    tester.view.physicalSize = const Size(600, 874) * 3;
    await tester.pump(glassPumpStep);
    await tester.tap(find.byType(GlassButton).first);
    await tester.pump(glassPumpStep);
    expect(tester.takeException(), isNull);
    expect(controller.isOpen, isFalse);
    await tester.tap(find.byKey(const Key('below')));
    expect(below, 1, reason: 'a menu on its way out takes no touch');
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    expect(menuLayerMotion(tester), isNull);
  });

  testWidgets('a change of the text size lays the open menu out again on its '
      'resize springs and keeps its highlight', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final stage = await _opened(tester, _Kind.anchor, byKeys: true);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await stage.runTo(stage.clock.now + 0.5);
    final highlighted = stage.highlightOn(0);
    expect(highlighted, 1, reason: 'the second row');
    final motion = menuLayerMotion(tester)!;
    final width = motion.menuWidth;
    final start = motion.visibleRootHeight;

    tester.platformDispatcher.textScaleFactorTestValue = 1.2;
    final changed = stage.clock.now;
    const tuning = MenuTuning.standard;
    final heights = <(double, double)>[];
    while (stage.clock.now < changed + 2) {
      await stage.runTo(stage.clock.now + 1 / 120);
      heights.add((stage.clock.now - changed, motion.visibleRootHeight));
    }
    expect(motion.isOpen, isTrue);
    expect(motion.menuWidth, width, reason: 'below the sizes that widen it');
    final end = motion.layout.height;
    expect(end, greaterThan(start + 10), reason: 'taller rows');
    expect(motion.visibleRootHeight, moreOrLessEquals(end, epsilon: 0.01));
    for (final (t, height) in heights) {
      if (t < tuning.growDelay) {
        expect(height, moreOrLessEquals(start), reason: 'still at $t');
      }
    }
    // The grow spring from rest, started a frame or two after the change,
    // up to where the menu's height comes to rest on its end.
    bool ridesSpring(double lag) {
      final reference = MotionValue<double>(start)
        ..retarget(lag + tuning.growDelay, end, spring: tuning.growSpring);
      return heights
          .where((entry) => (entry.$2 - end).abs() > 0.2)
          .every(
            (entry) => (reference.valueAt(entry.$1) - entry.$2).abs() < 0.05,
          );
    }

    final mid = heights.firstWhere((entry) => entry.$1 >= 0.2);
    expect(mid.$2, inExclusiveRange(start + 1, end - 1));
    expect(
      [for (var frames = 0; frames <= 3; frames++) frames / 120]
          .any(ridesSpring),
      isTrue,
      reason: 'the height rides the grow spring',
    );
    expect(stage.highlightOn(0), highlighted);
  });

  testWidgets('a change of the reading direction lays the open menu and its '
      'card out as a menu opened in it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final direction = ValueNotifier(TextDirection.ltr);
    addTearDown(direction.dispose);
    final controller = GlassMenuController();
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: direction,
        builder: (context, direction, _) => GlassTestApp(
          textDirection: direction,
          home: Center(
            child: GlassMenuAnchor(
              controller: controller,
              menuChildren: const [
                GlassMenuSection(
                  elementSize: GlassMenuElementSize.medium,
                  children: [
                    GlassMenuItem(title: 'Cut'),
                    GlassMenuItem(title: 'Copy'),
                  ],
                ),
                GlassSubmenu(
                  title: 'More',
                  icon: SizedBox.square(key: Key('icon'), dimension: 20),
                  children: [GlassMenuItem(title: 'Deep')],
                ),
              ],
              child: const SizedBox(width: 90, height: 44),
            ),
          ),
        ),
      ),
    );
    // Where the titles, the glyph and the chevrons show.
    List<Object> shown() => [
      for (final title in ['Cut', 'Copy', 'More', 'Deep'])
        for (final text in find.text(title).evaluate())
          tester.getRect(find.byElementPredicate((e) => e == text)),
      tester.getRect(find.byKey(const Key('icon')).last),
      for (final chevron
          in find
              .byWidgetPredicate(
                (widget) =>
                    widget is CustomPaint &&
                    widget.painter is SubmenuChevronPainter,
              )
              .evaluate())
        (chevron.renderObject! as RenderBox).getTransformTo(null).row0,
    ];
    Future<void> open() async {
      controller.open();
      await tester.settleMotion();
      await tester.tap(find.text('More'));
      await tester.settleMotion();
    }

    await open();
    final before = shown();
    direction.value = TextDirection.rtl;
    await tester.pump(glassPumpStep);
    expect(shown(), before, reason: 'as it is laid out until it is again');
    await tester.settleMotion();
    expect(controller.isOpen, isTrue);
    final after = shown();
    controller.close();
    await tester.settleMotion();
    await open();
    expect(after, shown());
    expect(after, isNot(before));

    // The keys read the new direction too.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.settleMotion();
    expect(menuLayerMotion(tester)!.cards, hasLength(1));
  });

  testWidgets('a tap that changes the style, the text size and the direction '
      'opens the menu laid out in them', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    GlassTestWindows.iPhone.apply(tester);
    final changed = ValueNotifier(false);
    addTearDown(changed.dispose);
    late GlassMenuController menu;
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: changed,
        builder: (context, on, _) => GlassTestApp(
          textDirection: on ? TextDirection.rtl : TextDirection.ltr,
          home: Center(
            child: GlassMenuAnchor(
              style: on
                  ? const GlassMenuStyle(
                      metrics: GlassMenuMetrics(rowHeight: 60),
                    )
                  : null,
              menuChildren: const [GlassMenuItem(title: 'Copy')],
              builder: (context, controller, _) {
                menu = controller;
                return GlassButton(
                  onPressed: () {
                    changed.value = true;
                    tester.platformDispatcher.textScaleFactorTestValue = 1.2;
                    controller.open();
                  },
                  child: const Text('Menu'),
                );
              },
            ),
          ),
        ),
      ),
    );
    (double, double) row() => (
      menuLayerMotion(tester)!.layout.elements.single.rect.height,
      tester.getTopLeft(find.text('Copy')).dx,
    );
    await tester.tap(find.byType(GlassButton));
    while (menuLayerMotion(tester) == null) {
      await tester.pump(glassPumpStep);
    }
    final height = menuLayerMotion(tester)!.visibleRootHeight;
    await tester.settleMotion();
    final opened = row();
    expect(
      menuLayerMotion(tester)!.visibleRootHeight,
      height,
      reason: 'laid out before it shows',
    );
    menu.close();
    await tester.settleMotion();
    menu.open();
    await tester.settleMotion();
    expect(opened, row());
    expect(opened.$1, greaterThan(60));
  });

  testWidgets('a menu opened again on its way out wears the style given it '
      'meanwhile, or waits for it to be gone where that is of another width', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassMenuController();
    final metrics = ValueNotifier(GlassMenuMetrics.standard);
    addTearDown(metrics.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: ValueListenableBuilder(
            valueListenable: metrics,
            builder: (context, metrics, _) => GlassMenuAnchor(
              controller: controller,
              style: GlassMenuStyle(metrics: metrics),
              menuChildren: const [GlassMenuItem(title: 'Copy')],
              child: const SizedBox(width: 90, height: 44),
            ),
          ),
        ),
      ),
    );
    Future<Size?> reopened(GlassMenuMetrics given) async {
      controller.close();
      await tester.pumpMotionFrames(3);
      metrics.value = given;
      await tester.pumpMotionFrames(3);
      controller.open();
      await tester.settleMotion();
      return menuLayerMotion(tester)?.menuRect.size;
    }

    controller.open();
    await tester.settleMotion();
    expect(
      await reopened(const GlassMenuMetrics(rowHeight: 60)),
      const Size(250, 80),
    );
    expect(await reopened(const GlassMenuMetrics(width: 220)), isNull);
    controller.open();
    await tester.settleMotion();
    expect(menuLayerMotion(tester)!.menuRect.size, const Size(220, 62));
  });

  testWidgets('text that widens the menu to its room closes it, as a change '
      'of the room', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final stage = await _opened(tester, _Kind.anchor);
    final width = menuLayerMotion(tester)!.menuWidth;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    await stage.runTo(stage.clock.now + 2 / 120);
    expect(menuLayerMotion(tester)!.isOpen, isFalse, reason: 'closing');
    expect(menuLayerMotion(tester)!.menuWidth, width);
    await _closeOut(tester, stage, _Kind.anchor);
  });

  testWidgets('a closing menu keeps the text size its rows are laid out for', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final stage = await _opened(tester, _Kind.anchor);
    double drawn() {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.text('Copy').first,
      );
      return paragraph.textScaler.scale(paragraph.text.style!.fontSize!);
    }

    expect(drawn(), 17);
    tester.platformDispatcher.textScaleFactorTestValue = 53 / 17;
    var frames = 0;
    while (menuLayerMotion(tester) != null) {
      await stage.runTo(stage.clock.now + 1 / 120);
      if (find.text('Copy').evaluate().isEmpty) break;
      expect(drawn(), 17);
      expect(tester.takeException(), isNull);
      frames++;
    }
    expect(frames, greaterThan(10));
  });

  testWidgets('on the app clock a change under the open menu asks for the '
      'frame that answers it', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassMenuController();
    await tester.pumpWidget(
      GlassTestApp(
        home: Align(
          alignment: const Alignment(0.5, -0.5),
          child: GlassMenuAnchor(
            controller: controller,
            menuChildren: const [
              GlassMenuItem(title: 'Copy'),
              GlassMenuItem(title: 'Share'),
            ],
            builder: (context, controller, child) => GlassButton(
              onPressed: controller.open,
              child: const SizedBox(width: 96, height: 44),
            ),
          ),
        ),
      ),
    );
    controller.open();
    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    final motion = menuLayerMotion(tester)!;
    expect(motion.isOpen, isTrue);
    final start = motion.visibleRootHeight;

    tester.platformDispatcher.textScaleFactorTestValue = 1.2;
    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    expect(motion.visibleRootHeight, greaterThan(start + 5));

    tester.view.physicalSize = const Size(600, 874) * 3;
    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    expect(menuLayerMotion(tester), isNull);
    expect(controller.isOpen, isFalse);
  });

  testWidgets('a menu opened from a focused search field stays open as the '
      'keyboard leaves and comes back', (tester) async {
    final stage = MenuStage(tester);
    await stage.show(
      Column(
        children: [
          const SizedBox(height: 120),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: GlassSearchField(placeholder: 'Search'),
          ),
          const SizedBox(height: 40),
          GlassMenuAnchor(
            controller: stage.controller,
            menuChildren: [stage.item('Copy'), stage.item('Share')],
            builder: (context, controller, child) => GlassButton(
              onPressed: controller.open,
              child: const SizedBox(key: _source, width: 96, height: 44),
            ),
          ),
        ],
      ),
    );
    // The keyboard as the engine reports it: the view's padding stays, the
    // padding gives way to the insets.
    void keyboard({required bool up}) {
      tester.view.viewPadding = const FakeViewPadding(
        top: _top * 3,
        bottom: _bottom * 3,
      );
      tester.view.viewInsets = FakeViewPadding(bottom: up ? 336 * 3 : 0);
      tester.view.padding = FakeViewPadding(
        top: _top * 3,
        bottom: up ? 0 : _bottom * 3,
      );
    }

    keyboard(up: false);
    await stage.runTo(0.1);
    await tester.tap(find.byType(EditableText));
    keyboard(up: true);
    await stage.runTo(0.5);
    bool fieldFocused() => tester
        .widget<EditableText>(find.byType(EditableText))
        .focusNode
        .hasFocus;
    expect(fieldFocused(), isTrue);
    stage.controller.open();
    await stage.runTo(1.5);
    expect(stage.isOpen, isTrue);
    expect(fieldFocused(), isFalse, reason: 'the menu took the focus');

    keyboard(up: false);
    await stage.runTo(2.5);
    expect(stage.isOpen, isTrue, reason: 'the keyboard left');
    expect(stage.shows('Copy'), isTrue);

    keyboard(up: true);
    await stage.runTo(3.5);
    expect(stage.isOpen, isTrue, reason: 'the keyboard came back');
  });

  testWidgets("an open context menu's dim follows a switch to dark in the "
      'next frame', (tester) async {
    expect(
      GlassColors.dimmingOpacityOf(Brightness.light),
      isNot(GlassColors.dimmingOpacityOf(Brightness.dark)),
    );
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final stage = await _opened(tester, _Kind.context);
    expect(menuLayerMotion(tester)!.dim, 1);
    expect(pageDim(tester), GlassColors.dimmingOpacityOf(Brightness.light));

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await stage.runTo(stage.clock.now + 1 / 120);
    expect(pageDim(tester), GlassColors.dimmingOpacityOf(Brightness.dark));
    expect(menuLayerMotion(tester)!.isOpen, isTrue);
  });
}
