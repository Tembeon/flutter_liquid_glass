import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'menu_stage.dart';

void main() {
  late List<String> chosen;
  late GlassMenuController controller;
  late ValueNotifier<int> count;

  GlassMenuItem item(String title) =>
      GlassMenuItem(title: title, onPressed: () => chosen.add(title));

  // The card of a submenu of thirty rows, the last a submenu, open on a
  // phone.
  Future<void> open(WidgetTester tester, {bool keys = false}) async {
    chosen = [];
    controller = GlassMenuController();
    count = ValueNotifier(30);
    addTearDown(count.dispose);
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: Align(
          alignment: const Alignment(0, -0.6),
          child: ValueListenableBuilder(
            valueListenable: count,
            builder: (context, count, _) => GlassMenuAnchor(
              controller: controller,
              menuChildren: [
                item('Copy'),
                GlassSubmenu(
                  title: 'Move to',
                  children: [
                    for (var i = 0; i < count - 1; i++) item('Folder $i'),
                    GlassSubmenu(title: 'Other', children: [item('New')]),
                  ],
                ),
                GlassSubmenu(
                  title: 'Tag',
                  children: [for (var i = 0; i < 30; i++) item('Tag $i')],
                ),
              ],
              child: const SizedBox(width: 90, height: 44),
            ),
          ),
        ),
      ),
    );
    controller.open();
    await tester.settleMotion();
    if (keys) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    } else {
      await tester.tap(find.text('Move to'));
    }
    await tester.settleMotion();
  }

  // Card [index] where it shows.
  Rect cardOf(WidgetTester tester, [int index = 1]) {
    final motion = menuLayerMotion(tester)!;
    return motion.cards[index].rect.shift(motion.menuRect.topLeft);
  }

  Rect rectOf(WidgetTester tester, String title) =>
      tester.getRect(find.text(title).last);

  testWidgets('a drag on a card taller than the menu scrolls its rows under '
      'its header and chooses nothing; a tap then takes the row it shows', (
    tester,
  ) async {
    await open(tester);
    final card = cardOf(tester);
    expect(card.height, GlassMenuMetrics.ios.maxHeight);
    final header = rectOf(tester, 'Move to');
    final before = rectOf(tester, 'Folder 9');

    await tester.dragFrom(before.center, const Offset(0, -220));
    await tester.settleMotion();
    expect(chosen, isEmpty);
    expect(controller.isOpen, isTrue);
    expect(rectOf(tester, 'Folder 9').top, lessThan(before.top - 150));
    expect(rectOf(tester, 'Move to'), header);

    await tester.tap(find.text('Folder 9'));
    await tester.settleMotion();
    expect(chosen, ['Folder 9']);
    expect(controller.isOpen, isFalse);
  });

  testWidgets('a finger that stops the gliding rows chooses the one under it '
      'as it lifts, and one that goes on scrolls them', (tester) async {
    await open(tester);
    final at = rectOf(tester, 'Folder 5').center;
    final list = tester.state<ScrollableState>(find.byType(Scrollable).last);
    Future<TestGesture> stop() async {
      await tester.flingFrom(at, const Offset(0, -150), 1200);
      for (var i = 0; i < 7; i++) {
        await tester.pump(glassPumpStep);
      }
      expect(list.position.isScrollingNotifier.value, isTrue);
      final finger = await tester.startGesture(at);
      for (var i = 0; i < 5; i++) {
        await tester.pump(glassPumpStep);
      }
      return finger;
    }

    final caught = await stop();
    final from = list.position.pixels;
    for (var i = 0; i < 6; i++) {
      await caught.moveBy(const Offset(0, 20));
      await tester.pump(glassPumpStep);
    }
    expect(list.position.pixels, inInclusiveRange(from - 120, from - 80));
    await tester.pump(const Duration(milliseconds: 200));
    await caught.up();
    await tester.settleMotion();
    expect(chosen, isEmpty);
    expect(controller.isOpen, isTrue);

    final stops = await stop();
    final stopped = list.position.pixels;
    final under = [
      for (var i = 0; i < 40; i++)
        if (find.text('Folder $i').evaluate().isNotEmpty &&
            (rectOf(tester, 'Folder $i').center.dy - at.dy).abs() < 20)
          'Folder $i',
    ];
    await stops.up();
    expect(list.position.pixels, stopped);
    await tester.settleMotion();
    expect(chosen, [under.first]);
    expect(controller.isOpen, isFalse);
  });

  testWidgets('the header sends a scrolled card back, over the row that lies '
      'under it', (tester) async {
    await open(tester);
    await tester.dragFrom(cardOf(tester).center, const Offset(0, -220));
    await tester.settleMotion();
    await tester.tapAt(rectOf(tester, 'Move to').center);
    await tester.settleMotion();
    expect(chosen, isEmpty);
    expect(menuLayerMotion(tester)!.cards, hasLength(1));
  });

  testWidgets('the wheel scrolls it to its last row, whose card grows out of '
      'the row where it shows; another card starts at its top', (tester) async {
    await open(tester);
    final mouse = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(cardOf(tester).center);
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 5000)));
    await tester.settleMotion();
    final other = rectOf(tester, 'Other');
    expect(cardOf(tester).contains(other.center), isTrue);

    await tester.tapAt(other.center);
    while (menuLayerMotion(tester)!.cards.length < 3) {
      await tester.pump(glassPumpStep);
    }
    expect(cardOf(tester, 2).center.dy, closeTo(other.center.dy, 25));
    await tester.settleMotion();
    expect(rectOf(tester, 'New').height, greaterThan(0));

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(rectOf(tester, 'Other').center.dy, closeTo(other.center.dy, 0.5));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    await tester.tap(find.text('Tag'));
    await tester.settleMotion();
    expect(
      rectOf(tester, 'Tag 0').center.dy - cardOf(tester).top,
      closeTo(62 + 10 + 21, 1),
    );
  });

  testWidgets('the arrow keys bring each row into view, clear of the header', (
    tester,
  ) async {
    await open(tester, keys: true);
    final header = GlassMenuMetrics.ios.cardHeaderHeight;
    void shows(int row) {
      final title = row < 29 ? 'Folder $row' : 'Other';
      final card = cardOf(tester);
      final rect = rectOf(tester, title);
      expect(rect.top, greaterThan(card.top + header), reason: title);
      expect(rect.bottom, lessThan(card.bottom), reason: title);
      expect(
        menuLayerMotion(tester)!.rowAt(rect.center),
        row + 1,
        reason: title,
      );
    }

    for (var i = 0; i < 29; i++) {
      shows(i);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.settleMotion();
    }
    shows(29);
    for (var i = 28; i >= 0; i--) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.settleMotion();
      shows(i);
    }
  });

  testWidgets('a screen reader finds the rows past its edge and under its '
      'header hidden, and shows one it asks for', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    SemanticsNode node(String title) =>
        find.semantics.byLabel(title).evaluate().single;
    bool hidden(String title) => node(title).flagsCollection.isHidden;
    expect(hidden('Folder 0'), isFalse);
    expect(hidden('Folder 25'), isTrue);
    final far = node('Folder 25');
    far.owner!.performAction(far.id, SemanticsAction.showOnScreen);
    await tester.settleMotion();
    expect(hidden('Folder 25'), isFalse);
    expect(hidden('Folder 0'), isTrue);
    expect(
      cardOf(tester).contains(rectOf(tester, 'Folder 25').center),
      isTrue,
    );
    semantics.dispose();
  });

  testWidgets('a free-form row of a card keeps its state as another card '
      'covers it and goes back', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    controller = GlassMenuController();
    var made = 0;
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassMenuAnchor(
            controller: controller,
            menuChildren: [
              GlassSubmenu(
                title: 'Move to',
                children: [
                  GlassMenuWidget(
                    height: 44,
                    builder: (_) => _Made(onMade: () => made++),
                  ),
                  const GlassSubmenu(
                    title: 'Other',
                    children: [GlassMenuItem(title: 'New')],
                  ),
                ],
              ),
            ],
            child: const SizedBox(width: 90, height: 44),
          ),
        ),
      ),
    );
    controller.open();
    await tester.settleMotion();
    await tester.tap(find.text('Move to'));
    await tester.settleMotion();
    await tester.tap(find.text('Other'));
    await tester.settleMotion();
    expect(find.text('New'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(find.text('New'), findsNothing);
    expect(made, 1);
  });

  testWidgets('a scrolled card that loses rows takes a tap where they show', (
    tester,
  ) async {
    await open(tester);
    await tester.dragFrom(cardOf(tester).center, const Offset(0, -220));
    await tester.settleMotion();
    count.value = 12;
    await tester.settleMotion();
    final motion = menuLayerMotion(tester)!;
    final row = rectOf(tester, 'Folder 5');
    expect(cardOf(tester).contains(row.center), isTrue);
    expect(motion.rowAt(row.center), 6);
    count.value = 3;
    await tester.settleMotion();
    expect(motion.rowAt(rectOf(tester, 'Folder 0').center), 1);
    await tester.tapAt(rectOf(tester, 'Folder 1').center);
    await tester.settleMotion();
    expect(chosen, ['Folder 1']);
  });

  testWidgets('a scrolled card opened again on its way back beside another '
      'keeps its rows where they are', (tester) async {
    await open(tester);
    await tester.dragFrom(cardOf(tester).center, const Offset(0, -220));
    await tester.settleMotion();
    final scrolled = rectOf(tester, 'Folder 9').top;
    final motion = menuLayerMotion(tester)!;
    void openRow(int row) => motion.openCard(motion.clock.now, row);
    motion.back(motion.clock.now);
    await tester.pump(const Duration(milliseconds: 40));
    openRow(2);
    await tester.pump(const Duration(milliseconds: 32));
    motion.back(motion.clock.now);
    await tester.pump(const Duration(milliseconds: 16));
    final before = rectOf(tester, 'Folder 9').top;
    openRow(1);
    await tester.pump(const Duration(milliseconds: 8));
    expect(rectOf(tester, 'Folder 9').top, closeTo(before, 12));
    await tester.settleMotion();
    expect(rectOf(tester, 'Folder 9').top, closeTo(scrolled, 0.5));
  });

  testWidgets('a list that scrolls tells the rows where they lie once a '
      'frame', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassMenuController();
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassMenuAnchor(
            controller: controller,
            menuChildren: [
              for (var i = 0; i < 60; i++) GlassMenuItem(title: 'Row $i'),
            ],
            child: const SizedBox(width: 90, height: 44),
          ),
        ),
      ),
    );
    controller.open();
    await tester.settleMotion();
    final zones = tester.widget<InputZones<int>>(
      find.byWidgetPredicate(
        (widget) => widget is InputZones<int> && widget.zones.length == 60,
      ),
    );
    var told = 0;
    void hear() => told++;
    zones.frames.addListener(hear);
    addTearDown(() => zones.frames.removeListener(hear));
    final list = tester.state<ScrollableState>(find.byType(Scrollable).last);
    for (var i = 1; i <= 10; i++) {
      list.position.jumpTo(i * 20);
      await tester.pump(glassPumpStep);
    }
    expect(told, 10);
  });
}

class const _Made({required final VoidCallback onMade}) extends StatefulWidget {
  @override
  State<_Made> createState() => _MadeState();
}

class _MadeState() extends State<_Made> {
  @override
  void initState() {
    super.initState();
    widget.onMade();
  }

  @override
  Widget build(BuildContext context) => const SizedBox(height: 44);
}
