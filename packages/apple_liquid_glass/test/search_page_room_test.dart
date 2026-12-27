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

  testWidgets('a list at its end keeps its last row where it stands as a '
      "toolbar's search opens and closes", (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await show(tester, toolbar: true, child: rows(controller: scroll));
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.settleMotion();
    double last() => tester.getRect(find.text('Row 39')).top;
    final rest = last();
    void stays() => expect(last(), moreOrLessEquals(rest, epsilon: 0.01));
    await turnSearch(tester, open: true, look: stays);
    await turnSearch(tester, open: false, look: stays);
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
          expect(scroll.position.outOfRange, isFalse);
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

  testWidgets('a list scrolled while a search is open stays there as it '
      'closes', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await show(tester, toolbar: true, child: rows(controller: scroll));
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.settleMotion();
    await turnSearch(tester, open: true);
    await tester.drag(find.byType(ListView), const Offset(0, 90));
    await tester.settleMotion();
    final at = scroll.offset;
    await turnSearch(tester, open: false);
    expect(scroll.offset, at);
  });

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
