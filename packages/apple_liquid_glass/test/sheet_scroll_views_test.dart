import 'dart:async';
import 'dart:ui' show GestureSettings;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart'
    show DeviceGestureSettings, PointerScrollEvent;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'presentations/support.dart';

const _detents = [GlassSheetDetent.medium, GlassSheetDetent.large];

typedef _Content = Widget Function(
  BuildContext context,
  ScrollController scroll,
);

/// Whichever scroll view of a sheet a finger drags, the sheet goes along with
/// it: the drag expands the sheet, or takes it down from the content's top, and
/// scrolls the content in between.
void main() {
  Future<ScrollController> present(
    WidgetTester tester,
    _Content content, {
    List<GlassSheetDetent> detents = _detents,
    bool scrollingExpandsSheet = true,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await presentSheet(
      tester,
      (context) => showGlassSheet<void>(
        context: context,
        detents: detents,
        scrollingExpandsSheet: scrollingExpandsSheet,
        builder: (context) => SizedBox.expand(
          key: sheetContentKey,
          child: content(context, scroll),
        ),
      ),
    );
    return scroll;
  }

  ScrollPosition? found(WidgetTester tester) => tester
      .stateList<ScrollableState>(
        find.descendant(
          of: find.byKey(sheetContentKey),
          matching: find.bySubtype<Scrollable>(),
        ),
      )
      .where((scroll) => scroll.position.axis == Axis.vertical)
      .firstOrNull
      ?.position;

  ScrollPosition scrolled(WidgetTester tester) => found(tester)!;

  /// Moves a finger by [steps], a frame each, and says at each where the sheet
  /// and its content are, at 0 where nothing scrolls.
  Future<List<(double, double)>> drag(
    WidgetTester tester,
    List<double> steps, {
    Duration rests = Duration.zero,
  }) async {
    final path = <(double, double)>[];
    final finger = await tester.startGesture(const Offset(200, 700));
    var at = Duration.zero;
    void see() => path.add((sheetRect(tester).top, found(tester)?.pixels ?? 0));
    for (final step in steps) {
      await finger.moveBy(Offset(0, step), timeStamp: at += glassPumpStep);
      await tester.pump(glassPumpStep);
      see();
    }
    await tester.pump(rests);
    await finger.up(timeStamp: at += rests + glassPumpStep);
    for (var i = 0; i < 90; i++) {
      await tester.pump(glassPumpStep);
      if (find.byKey(sheetContentKey).evaluate().isEmpty) break;
      see();
    }
    await tester.settleMotion();
    return path;
  }

  final rows = [
    for (var i = 0; i < 60; i++) SizedBox(height: 44, child: Text('Row $i')),
  ];

  Widget own(BuildContext context, ScrollController scroll) => ListView(
    controller: scroll,
    physics: const ClampingScrollPhysics(),
    children: rows,
  );

  final contents = <String, _Content>{
    'a list with a controller of its own': own,
    'a list with a controller and bouncing physics of its own':
        (context, scroll) => ListView(
          controller: scroll,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          children: rows,
        ),
    'a SingleChildScrollView with a controller of its own': (context, scroll) =>
        SingleChildScrollView(
          controller: scroll,
          child: Column(children: rows),
        ),
    'a list of a navigator in the sheet': (context, scroll) => Navigator(
      onGenerateInitialRoutes: (_, _) => [
        GlassPageRoute<void>(builder: (_) => ListView(children: rows)),
      ],
    ),
    'pages one below the other': (context, _) => PageView(
      scrollDirection: Axis.vertical,
      children: const [Text('one'), Text('two')],
    ),
    'a nested scroll view': (context, _) => NestedScrollView(
      headerSliverBuilder: (_, _) => const [
        SliverToBoxAdapter(child: SizedBox(height: 60)),
      ],
      body: ListView(children: rows),
    ),
    'an editor with more text than it shows': (context, _) => EditableText(
      controller: TextEditingController(
        text: [for (var i = 0; i < 80; i++) 'Line $i'].join('\n'),
      ),
      focusNode: FocusNode(),
      style: const TextStyle(fontSize: 16),
      cursorColor: const Color(0xFF000000),
      backgroundCursorColor: const Color(0xFF000000),
      maxLines: null,
      expands: true,
    ),
  };
  for (final MapEntry(key: name, value: content) in contents.entries) {
    testWidgets('$name expands the sheet and takes it down from the top', (
      tester,
    ) async {
      await present(tester, content);
      final medium = sheetRect(tester).top;

      var path = await drag(tester, List.filled(15, -20));
      expect(path[14].$1, lessThan(medium - 250), reason: 'under the finger');
      expect(path[14].$2, 0, reason: 'the content waits');
      expect(sheetOf(tester).detent, GlassSheetDetent.large);
      expect(scrolled(tester).pixels, 0);

      final large = sheetRect(tester).top;
      path = await drag(tester, List.filled(15, 20));
      expect(path[14].$1, greaterThan(large + 250), reason: 'under the finger');
      expect(path[14].$2, 0);
      expect(sheetOf(tester).detent, GlassSheetDetent.medium);
    });
  }

  for (final MapEntry(key: name, value: content) in contents.entries) {
    testWidgets('$name leaves the sheet to a finger as a sheet with nothing to '
        'scroll has it: how far it goes, and where a flick lands', (
      tester,
    ) async {
      Future<(double, double)> flicked(_Content content) async {
        await tester.pumpWidget(const SizedBox());
        await present(
          tester,
          content,
          detents: const [
            GlassSheetDetent.height(200),
            GlassSheetDetent.medium,
            GlassSheetDetent.large,
          ],
        );
        final finger = await tester.startGesture(const Offset(200, 750));
        var at = Duration.zero;
        for (final step in const [-7.0, -7.0, -7.0, -20.0, -24.0, -4.0]) {
          await finger.moveBy(Offset(0, step), timeStamp: at += glassPumpStep);
          await tester.pump(glassPumpStep);
        }
        final held = sheetRect(tester).top;
        await finger.up(timeStamp: at);
        await tester.settleMotion();
        return (held, sheetRect(tester).top);
      }

      final (alone, lands) = await flicked((_, _) => const SizedBox.expand());
      final (held, landed) = await flicked(content);
      expect(held, moreOrLessEquals(alone, epsilon: 1.5));
      expect(landed, lands);
      expect(sheetOf(tester).detent, GlassSheetDetent.medium);
    });
  }

  for (final (name, slop, steps) in const [
    ('up past the largest detent', null, -20.0),
    ('up past the largest detent, on Android', 8.0, -20.0),
    ('down', null, 12.0),
    ('down, on Android', 8.0, 12.0),
  ]) {
    testWidgets('a finger $name moves a sheet by its list frame by frame as it '
        'moves one with nothing to scroll, until the list scrolls', (
      tester,
    ) async {
      if (slop != null) {
        tester.view.gestureSettings = GestureSettings(
          physicalTouchSlop: slop * 3,
        );
        addTearDown(tester.view.resetGestureSettings);
      }
      Future<List<(double, double)>> path(_Content content) async {
        await tester.pumpWidget(const SizedBox());
        await present(tester, content);
        if (slop != null) {
          expect(
            MediaQuery.gestureSettingsOf(
              tester.element(find.byKey(sheetContentKey)),
            ),
            DeviceGestureSettings(touchSlop: slop),
          );
        }
        return drag(tester, List.filled(30, steps));
      }

      final alone = await path((_, _) => const SizedBox.expand());
      final its = await path(own);
      // The list takes the finger past its own slop, a move after the sheet.
      for (var i = 1; i < 30 && its[i].$2 == 0; i++) {
        expect(
          its[i].$1,
          moreOrLessEquals(alone[i].$1, epsilon: 1.5),
          reason: 'the sheet in frame $i',
        );
      }
      if (steps < 0) {
        final scrolls = its.indexWhere((frame) => frame.$2 > 0);
        expect(alone[scrolls].$1, lessThan(60), reason: 'the largest detent');
        final step = its[29].$2 - its[28].$2;
        expect(step, moreOrLessEquals(-steps, epsilon: 1));
        for (var i = scrolls + 1; i < 30; i++) {
          expect(
            its[i].$2 - its[i - 1].$2,
            moreOrLessEquals(step, epsilon: 0.01),
            reason: 'the content in frame $i',
          );
        }
      } else {
        expect(its[29].$1, greaterThan(its[0].$1 + 100));
      }
    });
  }

  testWidgets('a sheet that has grown under a finger on its list goes as far '
      'as the finger does', (tester) async {
    Future<List<double>> path(_Content content) async {
      await tester.pumpWidget(const SizedBox());
      await present(tester, content);
      final rest = sheetRect(tester);
      final finger = await tester.startGesture(const Offset(200, 700));
      await tester.pumpMotionFrames(30);
      expect(sheetRect(tester).width, greaterThan(rest.width));
      var at = const Duration(milliseconds: 500);
      final tops = <double>[];
      for (var i = 0; i < 20; i++) {
        await finger.moveBy(
          const Offset(0, -10),
          timeStamp: at += glassPumpStep,
        );
        await tester.pump(glassPumpStep);
        tops.add(sheetRect(tester).top);
      }
      await finger.up(timeStamp: at += glassPumpStep);
      await tester.settleMotion();
      return tops;
    }

    final alone = await path((_, _) => const SizedBox.expand());
    final its = await path(
      (context, _) => ListView(
        controller: GlassSheet.scrollControllerOf(context),
        children: rows,
      ),
    );
    expect(alone.first - alone.last, greaterThan(150));
    for (final (i, top) in its.indexed.skip(2)) {
      expect(
        top,
        moreOrLessEquals(alone[i], epsilon: 0.1),
        reason: 'the sheet in frame $i',
      );
    }
  });

  testWidgets('a finger down on a list further along scrolls it to its top, '
      'and then takes the sheet', (tester) async {
    final scroll = await present(tester, own);
    sheetOf(tester).animateTo(GlassSheetDetent.large);
    await tester.settleMotion();
    final large = sheetRect(tester).top;
    scroll.jumpTo(150);
    await tester.pump();
    final path = await drag(tester, List.filled(20, 20));
    final pulls = path.indexWhere((frame) => frame.$2 == 0);
    expect(pulls, inInclusiveRange(6, 9));
    for (var i = 0; i < pulls; i++) {
      expect(path[i].$1, moreOrLessEquals(large, epsilon: 20));
    }
    expect(path[19].$1, greaterThan(large + 150));
  });

  for (final sheets in [true, false]) {
    testWidgets('a list with ${sheets ? "the sheet's controller" : 'one of its '
                  'own'} goes with the finger in every move, over the largest '
        'detent and back, and shows no gap at its top', (tester) async {
      GlassTestWindows.iPadFull.apply(tester);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await presentSheet(
        tester,
        traits: const GlassTraitsOverrideData(reduceMotion: true),
        (context) => showGlassSheet<void>(
          context: context,
          detents: _detents,
          builder: (context) => SizedBox.expand(
            key: sheetContentKey,
            child: ListView(
              controller: sheets
                  ? GlassSheet.scrollControllerOf(context)
                  : scroll,
              physics: const BouncingScrollPhysics(),
              children: rows,
            ),
          ),
        ),
      );
      double row() => sheetRect(tester).top - scrolled(tester).pixels;
      final rest = sheetRect(tester);
      final finger = await tester.startGesture(
        rest.topCenter + Offset(0, rest.height * 3 / 4),
      );
      var at = Duration.zero;
      Future<void> move(double by) async {
        await finger.moveBy(Offset(0, by), timeStamp: at += glassPumpStep);
        await tester.pump(glassPumpStep);
      }

      await move(-20);
      await move(-20);
      var was = row();
      for (final step in [
        ...List<double>.filled(16, -37),
        ...List<double>.filled(18, 41),
      ]) {
        await move(step);
        expect(row() - was, moreOrLessEquals(step, epsilon: 0.01));
        expect(scrolled(tester).pixels, greaterThanOrEqualTo(0));
        was = row();
      }
      expect(sheetRect(tester).top, greaterThan(rest.top));
      await finger.up(timeStamp: at += glassPumpStep);
      await tester.settleMotion();
    });
  }

  testWidgets('a pull down past the last detent dismisses the sheet', (
    tester,
  ) async {
    await present(tester, own);
    await drag(tester, List.filled(16, 20));
    expect(find.byKey(sheetContentKey), findsNothing);
  });

  testWidgets('a list on a Mac hands its drags on with no controller', (
    tester,
  ) async {
    await present(tester, (context, _) => ListView(children: rows));
    await drag(tester, List.filled(15, -20));
    expect(sheetOf(tester).detent, GlassSheetDetent.large);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('a sheet that scrolling does not expand leaves the drag up to '
      'the list, and comes down from its top', (tester) async {
    final scroll = await present(tester, own, scrollingExpandsSheet: false);
    final rest = sheetRect(tester).top;
    await drag(
      tester,
      List.filled(10, -20),
      rests: const Duration(milliseconds: 300),
    );
    expect(sheetOf(tester).detent, GlassSheetDetent.medium);
    expect(sheetRect(tester).top, moreOrLessEquals(rest, epsilon: 0.1));
    expect(scroll.offset, greaterThan(150));

    scroll.jumpTo(0);
    await tester.pump();
    final path = await drag(tester, List.filled(5, 20));
    expect(path[4].$1, greaterThan(rest + 60));
  });

  for (final hands in [false, true]) {
    testWidgets('a list that a pull refreshes refreshes in a sheet, which its '
        'bar moves${hands ? ', by the controller of the sheet too' : ''}', (
      tester,
    ) async {
      var refreshes = 0;
      await present(
        tester,
        (context, scroll) => CustomScrollView(
          controller: hands ? GlassSheet.scrollControllerOf(context) : scroll,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            GlassSliverRefreshControl(onRefresh: () async => refreshes++),
            SliverList.list(children: rows),
          ],
        ),
      );
      final rest = sheetRect(tester).top;
      await drag(
        tester,
        List.filled(20, 20),
        rests: const Duration(milliseconds: 300),
      );
      expect(refreshes, 1);
      expect(sheetRect(tester).top, moreOrLessEquals(rest, epsilon: 0.1));
      await drag(
        tester,
        List.filled(10, -20),
        rests: const Duration(milliseconds: 300),
      );
      expect(sheetOf(tester).detent, GlassSheetDetent.medium);
      expect(scrolled(tester).pixels, greaterThan(100));
    });
  }

  final bars =
      <(String, Widget Function(ScrollController scroll, Widget list))>[
        (
          'a scroll indicator',
          (scroll, list) =>
              GlassScrollIndicator(controller: scroll, child: list),
        ),
        (
          "Flutter's scroll bar",
          (scroll, list) => RawScrollbar(
            controller: scroll,
            thickness: 20,
            thumbVisibility: true,
            child: list,
          ),
        ),
      ];
  for (final hands in [false, true]) {
    for (final (what, bar) in bars) {
      testWidgets("$what of a list with ${hands ? "the sheet's" : 'its own'} "
          'controller scrolls it under the finger and leaves the sheet', (
        tester,
      ) async {
        late ScrollController scroll;
        await present(tester, (context, own) {
          scroll = hands ? GlassSheet.scrollControllerOf(context) : own;
          return bar(
            scroll,
            ListView(
              controller: scroll,
              padding: EdgeInsets.zero,
              children: rows,
            ),
          );
        });
        final sheet = sheetRect(tester);
        // A wheel under the pointer scrolls the list and shows its indicator.
        await tester.sendEventToBinding(
          PointerScrollEvent(
            position: sheet.topCenter + const Offset(0, 200),
            scrollDelta: const Offset(0, 300),
          ),
        );
        // It takes a finger once it shows whole.
        for (var i = 0; i < 40; i++) {
          await tester.pump(glassPumpStep);
        }
        final from = scroll.offset;
        final finger = await tester.startGesture(
          sheet.topRight + const Offset(-6, 90),
        );
        await tester.pump(glassPumpStep);
        await tester.pump(const Duration(milliseconds: 200));
        for (var i = 0; i < 10; i++) {
          await finger.moveBy(const Offset(0, 5));
          await tester.pump(glassPumpStep);
        }
        expect(scroll.offset, greaterThan(from + 100));
        expect(
          sheetRect(tester).top,
          moreOrLessEquals(sheet.top, epsilon: 4),
        );
        await finger.up();
        await tester.settleMotion();
      });
    }
  }

  testWidgets('a wheel turns under the finger and leaves the sheet', (
    tester,
  ) async {
    var picked = 0;
    await present(
      tester,
      (context, _) => Center(
        child: GlassPicker(
          columns: [
            GlassPickerColumn(
              titles: [for (var i = 0; i < 20; i++) '$i'],
              value: 0,
              onChanged: (value) => picked = value,
            ),
          ],
        ),
      ),
    );
    final rest = sheetRect(tester).top;
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(GlassPicker)),
    );
    for (var i = 0; i < 8; i++) {
      await finger.moveBy(const Offset(0, -20));
      await tester.pump(glassPumpStep);
    }
    await finger.up();
    await tester.settleMotion();
    expect(picked, greaterThan(2));
    expect(sheetOf(tester).detent, GlassSheetDetent.medium);
    expect(sheetRect(tester).top, moreOrLessEquals(rest, epsilon: 0.1));
  });

  testWidgets("a zoomed page in a sheet's navigator goes back under a swipe "
      'down from the top of its list, and the sheet stays', (tester) async {
    final source = MotionSource();
    await present(
      tester,
      (context, _) => Navigator(
        onGenerateInitialRoutes: (_, _) => [
          GlassPageRoute<void>(
            builder: (_) => Center(
              child: GlassZoomSource(
                source: source,
                child: const SizedBox.square(dimension: 100),
              ),
            ),
          ),
        ],
      ),
    );
    final top = sheetRect(tester).top;
    unawaited(
      tester
          .state<NavigatorState>(
            find.descendant(
              of: find.byKey(sheetContentKey),
              matching: find.byType(Navigator),
            ),
          )
          .push(
            GlassPageRoute<void>(
              source: source,
              builder: (_) => ListView(children: rows),
            ),
          ),
    );
    await tester.settleMotion();
    expect(find.text('Row 0'), findsOneWidget);

    final finger = await tester.startGesture(const Offset(200, 600));
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(0, 20));
      await tester.pump(glassPumpStep);
      // It swells under the finger, and goes nowhere.
      expect(sheetRect(tester).top, moreOrLessEquals(top, epsilon: 4));
    }
    await finger.up();
    await tester.settleMotion();
    expect(find.text('Row 0'), findsNothing);
    expect(sheetRect(tester).top, moreOrLessEquals(top, epsilon: 0.1));
  });

  testWidgets("a list keeps its drags in a form sheet's card", (tester) async {
    late ScrollController scroll;
    GlassTestWindows.iPadPro11.apply(tester);
    scroll = ScrollController();
    addTearDown(scroll.dispose);
    await presentSheet(
      tester,
      (context) => showGlassSheet<void>(
        context: context,
        sizing: GlassSheetSizing.form,
        builder: (context) =>
            SizedBox.expand(key: sheetContentKey, child: own(context, scroll)),
      ),
    );
    final rest = sheetRect(tester);
    scroll.jumpTo(100);
    await tester.pump();
    final finger = await tester.startGesture(rest.center);
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(0, 20));
      await tester.pump(glassPumpStep);
    }
    expect(scroll.offset, 0);
    expect(sheetRect(tester), rest);
    await finger.up();
    await tester.settleMotion();
    expect(sheetRect(tester), rest);
  });
}
