import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A search moves the page up out of its bar's way. The page still ends where
// the window does, or where the keyboard starts, in every frame of it.
void main() {
  Widget rows({
    ScrollController? controller,
    ScrollPhysics? physics,
    bool reverse = false,
  }) => ListView(
    controller: controller,
    physics: physics,
    reverse: reverse,
    children: [
      for (var i = 0; i < 40; i++) SizedBox(height: 50, child: Text('Row $i')),
    ],
  );

  Future<void> show(
    WidgetTester tester, {
    required bool toolbar,
    required Widget child,
    GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
  }) async {
    final search = GlassSearchController();
    addTearDown(search.dispose);
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        traits: traits,
        home: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            largeTitle: const Text('Notes'),
            searchField: toolbar ? null : const GlassSearchField(),
          ),
          toolbar: toolbar
              ? GlassToolbar(items: [GlassBarItem.search(controller: search)])
              : null,
          child: child,
        ),
      ),
    );
    await tester.settleMotion();
  }

  Future<void> eachFrame(
    WidgetTester tester,
    Future<void> Function() act,
    void Function() look,
  ) async {
    await act();
    do {
      await tester.pump(const Duration(milliseconds: 16));
      look();
    } while (tester.binding.hasScheduledFrame);
  }

  Future<void> focus(WidgetTester tester) => tester.tap(
    find.descendant(
      of: find.byType(GlassSearchField),
      matching: find.byType(EditableText),
    ),
  );

  Future<void> cancel(WidgetTester tester) =>
      tester.tapAt(tester.getCenter(find.byType(GlassCloseIcon)));

  for (final toolbar in [false, true]) {
    final where = toolbar ? "a toolbar's" : "a navigation bar's";
    for (final reduceMotion in [false, true]) {
      testWidgets('$where search leaves no gap under the page as it opens and '
          'closes${reduceMotion ? ', under Reduce Motion' : ''}', (
        tester,
      ) async {
        await show(
          tester,
          toolbar: toolbar,
          child: rows(),
          traits: GlassTraitsOverrideData(reduceMotion: reduceMotion),
        );
        final window = tester.view.physicalSize / tester.view.devicePixelRatio;
        void ends() => expect(
          tester.getRect(find.byType(ListView)).bottom,
          moreOrLessEquals(window.height, epsilon: 0.01),
        );
        final rest = tester.getRect(find.byType(ListView));
        await eachFrame(tester, () => focus(tester), ends);
        expect(tester.getRect(find.byType(ListView)).top, lessThan(-40));
        await eachFrame(tester, () => cancel(tester), ends);
        expect(tester.getRect(find.byType(ListView)), rest);
      });
    }

    testWidgets('a row at the bottom of the page takes a tap while $where '
        'search is open', (tester) async {
      var taps = 0;
      await show(
        tester,
        toolbar: toolbar,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
            child: const SizedBox(width: double.infinity, height: 150),
          ),
        ),
      );
      await tester.openGlassSearch();
      final window = tester.view.physicalSize / tester.view.devicePixelRatio;
      await tester.tapAt(Offset(20, window.height - (toolbar ? 100 : 20)));
      expect(taps, 1);
    });

    testWidgets('the page ends at the keyboard while $where search is open', (
      tester,
    ) async {
      await show(tester, toolbar: toolbar, child: rows());
      await tester.openGlassSearch();
      final window = tester.view.physicalSize / tester.view.devicePixelRatio;
      tester.view.viewInsets = FakeViewPadding(
        bottom: 336 * tester.view.devicePixelRatio,
      );
      await tester.settleMotion();
      expect(
        tester.getRect(find.byType(ListView)).bottom,
        moreOrLessEquals(window.height - 336, epsilon: 0.01),
      );
    });
  }

  // The keyboard comes and goes with the search, over as many frames.
  Future<void> turnSearch(
    WidgetTester tester, {
    required bool open,
    double keyboard = 0,
    void Function()? look,
  }) async {
    final ratio = tester.view.devicePixelRatio;
    var frame = 0;
    await eachFrame(tester, () => open ? focus(tester) : cancel(tester), () {
      look?.call();
      if (keyboard == 0 || frame == 20) return;
      final way = ++frame / 20;
      tester.view.viewInsets = FakeViewPadding(
        bottom: keyboard * (open ? way : 1 - way) * ratio,
      );
    });
  }

  // iOS 27.3: a search in the toolbar has the page go up by its bar, and by
  // the large title where that shows.
  for (final reverse in [false, true]) {
    for (final (past, lift) in [
      (0.0, 106.0),
      (20.0, 86.0),
      (52.0, 54.0),
      (500.0, 54.0),
      (double.infinity, 54.0),
    ]) {
      final list = reverse ? 'a list that grows from the bottom' : 'a list';
      testWidgets("a toolbar's search has $list scrolled by $past go up by "
          '$lift as it opens, and back as it closes', (tester) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        await show(
          tester,
          toolbar: true,
          child: rows(controller: scroll, reverse: reverse),
        );
        final end = scroll.position.maxScrollExtent;
        final from = math.min(past, end);
        scroll.jumpTo(reverse ? end - from : from);
        await tester.settleMotion();
        final rest = {
          for (var i = 0; i < 40; i++)
            if (find.text('Row $i').evaluate().isNotEmpty)
              i: tester.getRect(find.text('Row $i')).top,
        };
        double page() => tester.getRect(find.byType(ListView)).top;
        void goes() {
          for (final MapEntry(key: row, value: top) in rest.entries) {
            final text = find.text('Row $row');
            if (text.evaluate().isEmpty) continue;
            expect(
              tester.getRect(text).top,
              moreOrLessEquals(
                top + page() + math.min(from, -page() * 52 / 106),
                epsilon: 0.01,
              ),
              reason: 'row $row',
            );
          }
        }

        await turnSearch(tester, open: true, look: goes);
        final row = rest.keys.elementAt(rest.length ~/ 2);
        expect(
          tester.getRect(find.text('Row $row')).top,
          moreOrLessEquals(rest[row]! - lift),
        );
        await turnSearch(tester, open: false, look: goes);
        expect(page(), 0);
        expect(scroll.offset, moreOrLessEquals(reverse ? end - from : from));
      });
    }
  }

  testWidgets('a list scrolled to its top while a search is open stands under '
      'the status bar', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await show(tester, toolbar: true, child: rows(controller: scroll));
    scroll.jumpTo(100);
    await tester.settleMotion();
    await turnSearch(tester, open: true);
    final row = find.text('Row 0');
    final before = tester.getRect(row).top;
    scroll.jumpTo(scroll.offset - 10);
    await tester.pump();
    expect(tester.getRect(row).top, moreOrLessEquals(before + 10));
    scroll.jumpTo(0);
    await tester.settleMotion();
    expect(tester.getRect(row).top, 62);
  });

  testWidgets('rows that come to a list at its end during a search show down '
      'to where the page ends', (tester) async {
    final scroll = ScrollController();
    final count = ValueNotifier(40);
    addTearDown(scroll.dispose);
    addTearDown(count.dispose);
    await show(
      tester,
      toolbar: true,
      child: ValueListenableBuilder(
        valueListenable: count,
        builder: (context, count, _) => ListView(
          controller: scroll,
          children: [
            for (var i = 0; i < count; i++)
              SizedBox(height: 50, child: Text('Row $i')),
          ],
        ),
      ),
    );
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.settleMotion();
    await turnSearch(tester, open: true);
    final last = tester.getRect(find.text('Row 39')).top;
    count.value = 60;
    await tester.settleMotion();
    expect(tester.getRect(find.text('Row 39')).top, moreOrLessEquals(last));
    expect(scroll.position.viewportDimension, 874 + 106);
  });

  testWidgets('a list scrolled back over the room a search gave its page ends '
      'where the page does', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await show(tester, toolbar: true, child: rows(controller: scroll));
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.settleMotion();
    double last() => tester.getRect(find.text('Row 39')).top;
    final rest = last();
    await turnSearch(tester, open: true);
    expect(last(), moreOrLessEquals(rest - 54));
    final finger = await tester.startGesture(const Offset(4, 850));
    for (var i = 1; i <= 10; i++) {
      final before = last();
      await finger.moveBy(const Offset(0, 10));
      await tester.pump(const Duration(milliseconds: 16));
      if (i > 2) expect(last(), moreOrLessEquals(before + 10));
      expect(scroll.position.outOfRange, isFalse);
    }
    await finger.up();
    await tester.settleMotion();
    await tester.fling(find.byType(ListView), const Offset(0, -200), 2000);
    await tester.settleMotion();
    expect(last(), moreOrLessEquals(rest));
  });

  testWidgets('a list as tall in every page keeps to its content while a '
      'search is open', (tester) async {
    final scroll = ScrollController();
    final count = ValueNotifier(40);
    addTearDown(scroll.dispose);
    addTearDown(count.dispose);
    await show(
      tester,
      toolbar: true,
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          height: 400,
          child: ValueListenableBuilder(
            valueListenable: count,
            builder: (context, count, _) => ListView(
              controller: scroll,
              children: [
                for (var i = 0; i < count; i++)
                  SizedBox(height: 50, child: Text('Row $i')),
              ],
            ),
          ),
        ),
      ),
    );
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.settleMotion();
    await turnSearch(tester, open: true);
    expect(scroll.offset, scroll.position.maxScrollExtent);
    count.value = 20;
    await tester.settleMotion();
    expect(scroll.offset, scroll.position.maxScrollExtent);
  });

  for (final (physics, name) in [
    (null, "the page's physics"),
    (const BouncingScrollPhysics(), 'bouncing physics'),
    (const ClampingScrollPhysics(), 'clamping physics'),
  ]) {
    for (final keyboard in [0.0, 336.0]) {
      testWidgets('a list on $name is back where it stood once a search '
          'closed${keyboard > 0 ? ' with its keyboard' : ''}', (tester) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        await show(
          tester,
          toolbar: true,
          child: rows(controller: scroll, physics: physics),
        );
        final end = scroll.position.maxScrollExtent;
        for (final short in [0.0, 1.0, 40.0, 200.0]) {
          scroll.jumpTo(end - short);
          await tester.settleMotion();
          await turnSearch(tester, open: true, keyboard: keyboard);
          await turnSearch(tester, open: false, keyboard: keyboard);
          expect(
            scroll.offset,
            moreOrLessEquals(end - short),
            reason: '$short',
          );
        }
      });
    }
  }

  testWidgets('a list that grows from the bottom is back where it stood once '
      'a search closed', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await show(
      tester,
      toolbar: true,
      child: rows(controller: scroll, reverse: true),
    );
    for (final at in [0.0, 300.0, scroll.position.maxScrollExtent]) {
      scroll.jumpTo(at);
      await tester.settleMotion();
      await turnSearch(tester, open: true);
      await turnSearch(tester, open: false);
      expect(scroll.offset, moreOrLessEquals(at));
    }
  });

  testWidgets('a list scrolled while a search is open goes down from there as '
      'it closes', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await show(tester, toolbar: true, child: rows(controller: scroll));
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.settleMotion();
    await turnSearch(tester, open: true);
    await tester.drag(find.byType(ListView), const Offset(0, 90));
    await tester.settleMotion();
    double row() => tester.getRect(find.text('Row 30')).top;
    final at = row();
    await turnSearch(tester, open: false);
    expect(row(), moreOrLessEquals(at + 54));
  });

  for (final another in [true, false]) {
    testWidgets('${another ? 'a list built' : 'a list given a controller'} '
        'while a search is open stands as one that was there', (tester) async {
      final lists = [
        for (var i = 0; i < 2; i++) ScrollController(initialScrollOffset: 500),
      ];
      for (final list in lists) {
        addTearDown(list.dispose);
      }
      final shown = ValueNotifier(0);
      addTearDown(shown.dispose);
      await show(
        tester,
        toolbar: true,
        child: ValueListenableBuilder(
          valueListenable: shown,
          builder: (context, shown, _) => KeyedSubtree(
            key: ValueKey(another ? shown : 0),
            child: rows(controller: lists[shown]),
          ),
        ),
      );
      double row() => tester.getRect(find.text('Row 16')).top;
      final rest = row();
      await turnSearch(tester, open: true, keyboard: 336);
      expect(row(), moreOrLessEquals(rest - 54));
      shown.value = 1;
      await eachFrame(
        tester,
        () async {},
        () => expect(row(), moreOrLessEquals(rest - 54)),
      );
      await eachFrame(
        tester,
        () async => tester.view.viewInsets = FakeViewPadding.zero,
        () => expect(row(), moreOrLessEquals(rest - 54)),
      );
      await turnSearch(tester, open: false);
      expect(row(), moreOrLessEquals(rest));
      expect(lists[1].offset, 500);
    });
  }

  testWidgets('a list that lost its rows to a search does not go back to '
      'where it stood', (tester) async {
    final scroll = ScrollController();
    final count = ValueNotifier(40);
    addTearDown(scroll.dispose);
    addTearDown(count.dispose);
    await show(
      tester,
      toolbar: true,
      child: ValueListenableBuilder(
        valueListenable: count,
        builder: (context, count, _) => ListView(
          controller: scroll,
          children: [
            for (var i = 0; i < count; i++)
              SizedBox(height: 50, child: Text('Row $i')),
          ],
        ),
      ),
    );
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.settleMotion();
    await turnSearch(tester, open: true);
    count.value = 3;
    await tester.settleMotion();
    expect(scroll.offset, 0);
    await turnSearch(tester, open: false);
    count.value = 40;
    await tester.settleMotion();
    expect(scroll.offset, 0);
  });

  testWidgets('what stands in the middle of the page moves there without a '
      'jump as a search opens and closes', (tester) async {
    await show(
      tester,
      toolbar: false,
      child: const Center(child: Text('No notes')),
    );
    final probe = GlassContinuityProbe(tester);
    final rest = tester.getCenter(find.text('No notes')).dy;
    await probe.pump(3);
    await focus(tester);
    await probe.pump(90);
    expect(tester.getCenter(find.text('No notes')).dy, lessThan(rest - 20));
    await cancel(tester);
    await probe.pump(90);
    expect(probe.takeJumps(), isEmpty);
    expect(tester.getCenter(find.text('No notes')).dy, rest);
  });

  group('an open search of a toolbar', () {
    late GlassSearchController search;
    late ValueNotifier<bool> changed;

    setUp(() {
      search = GlassSearchController();
      changed = ValueNotifier(false);
      addTearDown(search.dispose);
      addTearDown(changed.dispose);
    });

    GlassToolbar bar({GlassSearchController? of, Key? key}) => GlassToolbar(
      key: key,
      items: [GlassBarItem.search(controller: of ?? search)],
    );

    // Shows [page], opens the search, changes the page and looks at its list
    // in each frame from there on, the first one on.
    Future<void> change(
      WidgetTester tester, {
      required Widget Function(ScrollController scroll) page,
      required void Function(Rect list) look,
      bool atEnd = false,
    }) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        GlassTestApp(
          home: ListenableBuilder(
            listenable: changed,
            builder: (_, _) => page(scroll),
          ),
        ),
      );
      await tester.settleMotion();
      if (atEnd) scroll.jumpTo(scroll.position.maxScrollExtent);
      final rest = scroll.offset;
      search.openView();
      await tester.settleMotion();
      expect(tester.getRect(find.byType(ListView)).top, lessThan(-40));
      await eachFrame(tester, () async => changed.value = true, () {
        expect(tester.takeException(), isNull);
        look(tester.getRect(find.byType(ListView)));
        expect(
          scroll.offset,
          moreOrLessEquals(math.min(rest, scroll.position.maxScrollExtent)),
        );
      });
    }

    for (final atEnd in [false, true]) {
      final where = atEnd ? 'a list at its end' : 'a list';
      for (final (what, next) in <(String, PreferredSizeWidget? Function())>[
        ('the app takes the toolbar away', () => null),
        (
          "another bar takes the toolbar's place",
          () => const PreferredSize(
            preferredSize: Size.fromHeight(50),
            child: SizedBox(height: 50),
          ),
        ),
        (
          'the toolbar has another search',
          () {
            final other = GlassSearchController();
            addTearDown(other.dispose);
            return bar(of: other);
          },
        ),
      ]) {
        testWidgets('lets the page down with $where in the frame $what', (
          tester,
        ) async {
          final other = next();
          await change(
            tester,
            atEnd: atEnd,
            page: (scroll) => GlassPageScaffold(
              navigationBar: const GlassNavigationBar(largeTitle: Text('Mail')),
              toolbar: changed.value ? other : bar(),
              child: rows(controller: scroll),
            ),
            look: (list) => expect(
              list,
              Offset.zero &
                  tester.view.physicalSize / tester.view.devicePixelRatio,
            ),
          );
        });
      }
    }

    testWidgets('has the page up that takes its toolbar over from another one, '
        'from its first frame on', (tester) async {
      final toolbar = GlobalKey();
      await change(
        tester,
        page: (scroll) => GlassPageScaffold(
          key: ValueKey(changed.value),
          navigationBar: const GlassNavigationBar(largeTitle: Text('Mail')),
          toolbar: bar(key: toolbar),
          child: rows(controller: scroll),
        ),
        look: (list) {
          expect(list.top, lessThan(-40));
          expect(
            list.bottom,
            (tester.view.physicalSize / tester.view.devicePixelRatio).height,
          );
        },
      );
    });
  });
}
