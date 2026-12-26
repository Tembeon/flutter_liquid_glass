import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FocusNode focus;
  late ScrollController controller;
  ScrollViewKeyboardDismissBehavior? read;

  setUp(() {
    focus = FocusNode();
    controller = ScrollController();
    read = null;
  });
  tearDown(() {
    focus.dispose();
    controller.dispose();
  });

  Widget page(
    GlassKeyboardDismissBehavior behavior, {
    GlassKeyboardReader? keyboard,
  }) => GlassTestApp(
    keyboardReader: keyboard,
    home: GlassContentScroll(
      keyboardDismissBehavior: behavior,
      child: Builder(
        builder: (context) {
          read = ScrollConfiguration.of(
            context,
          ).getKeyboardDismissBehavior(context);
          return ListView(
            controller: controller,
            children: [
              GlassTextField(focusNode: focus, placeholder: 'Type'),
              for (var i = 0; i < 40; i++)
                SizedBox(height: 44, child: Text('Row $i')),
            ],
          );
        },
      ),
    ),
  );

  Future<void> focused(WidgetTester tester, Widget app) async {
    tester.setGlassKeyboardInset(0);
    await tester.pumpWidget(app);
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasFocus, isTrue);
  }

  for (final bar in const [
    GlassNavigationBar(title: Text('Hut')),
    GlassNavigationBar(largeTitle: Text('Hut')),
  ]) {
    final which = bar.title == null ? 'a large title' : 'a title';
    testWidgets('a scroll view under $which keeps its position and its rows '
        'as the keyboard comes and goes', (tester) async {
      final built = <int>[];
      final positions = <ScrollPosition>{};
      final keyboard = GlassTestKeyboard();
      GlassTestWindows.iPhone.apply(tester);
      tester.setGlassKeyboardInset(0);
      await tester.pumpWidget(
        GlassTestApp(
          keyboardReader: keyboard,
          home: GlassPageScaffold(
            navigationBar: bar,
            child: CustomScrollView(
              controller: controller,
              slivers: [
                SliverSafeArea(
                  sliver: SliverList.builder(
                    itemCount: 40,
                    itemBuilder: (context, i) {
                      built.add(i);
                      // A row that asks for its scroll view, as each with a
                      // context menu does.
                      positions.add(Scrollable.of(context).position);
                      return SizedBox(height: 44, child: Text('Row $i'));
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final position = controller.position;
      var moved = 0;
      position.addListener(() => moved++);
      built.clear();
      await tester.raiseGlassKeyboard(keyboard, height: 336);
      expect(controller.position, same(position));
      expect(built, isEmpty);
      await tester.lowerGlassKeyboard(keyboard);
      expect(controller.position, same(position));
      expect(positions, {position});
      controller.jumpTo(30);
      expect(moved, greaterThan(0), reason: "the app's listener still hears");
    });
  }

  testWidgets("onDrag is the scroll behavior's: a drag lets the keyboard go, "
      'a scroll from code leaves it', (tester) async {
    await focused(tester, page(GlassKeyboardDismissBehavior.onDrag));
    expect(read, ScrollViewKeyboardDismissBehavior.onDrag);
    controller.jumpTo(300);
    await tester.pump();
    unawaited(
      controller.animateTo(
        100,
        duration: const Duration(milliseconds: 200),
        curve: Curves.linear,
      ),
    );
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue, reason: 'no drag, no dismissal');
    await tester.drag(find.text('Row 10'), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
  });

  testWidgets('interactive without tracking lets the keyboard go on a drag of '
      'a list, and not of one that says what a drag does', (tester) async {
    Widget list(ScrollViewKeyboardDismissBehavior? own) => GlassTestApp(
      home: GlassContentScroll(
        keyboardDismissBehavior: GlassKeyboardDismissBehavior.interactive,
        child: ListView(
          keyboardDismissBehavior: own,
          children: [
            GlassTextField(focusNode: focus, placeholder: 'Type'),
            for (var i = 0; i < 40; i++)
              SizedBox(height: 44, child: Text('Row $i')),
          ],
        ),
      ),
    );
    for (final (own, stays) in [
      (null, false),
      (ScrollViewKeyboardDismissBehavior.manual, true),
    ]) {
      await focused(tester, list(own));
      await tester.drag(find.text('Row 5'), const Offset(0, -100));
      await tester.pumpAndSettle();
      expect(focus.hasFocus, stays, reason: '$own');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a change of the behavior reaches the scroll views', (
    tester,
  ) async {
    await tester.pumpWidget(page(GlassKeyboardDismissBehavior.onDrag));
    expect(read, ScrollViewKeyboardDismissBehavior.onDrag);
    await tester.pumpWidget(page(GlassKeyboardDismissBehavior.manual));
    expect(read, ScrollViewKeyboardDismissBehavior.manual);
  });

  testWidgets('a scroll view whose keyboard the finger takes over, and gives '
      'back, keeps its state: its offset, a glide and the focus', (
    tester,
  ) async {
    final keyboard = GlassTestKeyboard();
    await focused(
      tester,
      page(GlassKeyboardDismissBehavior.manual, keyboard: keyboard),
    );
    controller.jumpTo(20);
    for (final behavior in [
      GlassKeyboardDismissBehavior.interactive,
      GlassKeyboardDismissBehavior.manual,
    ]) {
      final before = tester.state(find.byType(Scrollable).first);
      final from = controller.offset;
      unawaited(
        controller.animateTo(
          from + 10,
          duration: const Duration(milliseconds: 100),
          curve: Curves.linear,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(page(behavior, keyboard: keyboard));
      expect(tester.state(find.byType(Scrollable).first), same(before));
      expect(controller.offset, closeTo(from + 5, 0.5));
      await tester.pumpAndSettle();
      expect(controller.offset, from + 10, reason: '$behavior');
      expect(focus.hasFocus, isTrue, reason: '$behavior');
    }
  });

  testWidgets('interactive without tracking lets the keyboard go on a drag', (
    tester,
  ) async {
    await focused(tester, page(GlassKeyboardDismissBehavior.interactive));
    expect(read, ScrollViewKeyboardDismissBehavior.onDrag);
    await tester.drag(find.text('Row 10'), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
  });

  testWidgets('interactive under a platform that cannot track the keyboard '
      'lets it go on a drag once the platform says so', (tester) async {
    final keyboard = GlassTestKeyboard(tracks: false);
    await focused(
      tester,
      page(GlassKeyboardDismissBehavior.interactive, keyboard: keyboard),
    );
    await tester.pump();
    expect(read, ScrollViewKeyboardDismissBehavior.onDrag);
    await tester.drag(find.text('Row 10'), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
  });

  testWidgets('interactive with tracking leaves the keyboard to the finger', (
    tester,
  ) async {
    final keyboard = GlassTestKeyboard();
    await focused(
      tester,
      page(GlassKeyboardDismissBehavior.interactive, keyboard: keyboard),
    );
    expect(read, ScrollViewKeyboardDismissBehavior.manual);
    await tester.drag(find.text('Row 10'), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    expect(keyboard.armed, isNotEmpty);
  });
}
