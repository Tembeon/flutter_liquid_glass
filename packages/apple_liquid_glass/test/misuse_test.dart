import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/misuse.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_misuse.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// What an author who uses the package wrong is told, and what a rare but
/// legal use is not.
void main() {
  // What [body] prints for an author.
  Future<List<String>> printedIn(Future<void> Function() body) async {
    final printed = <String>[];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => printed.add(message ?? '');
    // Back before the test ends: Flutter 3.47 checks debugPrint before it
    // runs the tear-downs.
    try {
      await body();
    } finally {
      debugPrint = print;
    }
    return [
      for (final line in printed)
        if (line.startsWith('apple_liquid_glass: ')) line,
    ];
  }

  Matcher says(List<String> parts) => isA<FlutterError>().having(
    (error) => error.toString(),
    'text',
    stringContainsInOrder(parts),
  );

  Matcher asserts(String part) => isA<AssertionError>().having(
    (error) => '${error.message}',
    'message',
    contains(part),
  );

  Future<BuildContext> pumpPage(WidgetTester tester, [Widget? child]) async {
    late BuildContext found;
    await tester.pumpWidget(
      GlassTestApp(
        home: Builder(
          builder: (context) {
            found = context;
            return Center(child: child);
          },
        ),
      ),
    );
    return found;
  }

  test('a section with an id short says how many it has and got', () {
    expect(
      () => GlassListSection(ids: const [], children: const [SizedBox()]),
      throwsA(asserts('got 0 ids for 1')),
    );
    expect(
      () => GlassSliverListSection(
        ids: const [1],
        itemCount: 2,
        itemBuilder: (context, i) => const SizedBox(),
      ),
      throwsA(asserts('got 1 ids for an itemCount of 2')),
    );
  });

  test('a layout given a motion and a planner says the planner is the '
      "motion's", () {
    const planner = LayoutPlanner.flip();
    final motion = LayoutMotion(clock: ManualMotionClock());
    for (final both in <Object Function()>[
      () => MotionLayout(
        planner: planner,
        motion: motion,
        layoutBuilder: (context, children) => Column(children: children),
        children: const [],
      ),
      () => SliverMotionList(
        ids: const <String>[],
        itemBuilder: (_, _) => const SizedBox(),
        planner: planner,
        motion: motion,
      ),
      () => SliverMotionDragList(
        items: const <String>[],
        itemBuilder: (_, _) => const SizedBox(),
        planner: planner,
        motion: motion,
      ),
    ]) {
      expect(both, throwsA(asserts('give the planner to the motion')));
    }
  });

  group('showing', () {
    final shows = <String, void Function(BuildContext context)>{
      'showGlassSheet': (context) =>
          showGlassSheet<void>(context: context, builder: _empty).ignore(),
      'showGlassAlert': (context) =>
          showGlassAlert(context: context, title: const Text('Hi')).ignore(),
      'showGlassActionSheet': (context) => showGlassActionSheet(
        context: context,
        title: const Text('Hi'),
      ).ignore(),
      'showGlassPopover': (context) => showGlassPopover<void>(
        context: context,
        anchor: const GlassAnchor.rect(Rect.fromLTWH(0, 0, 10, 10)),
        builder: _empty,
      ).ignore(),
      'showGlassFullScreen': (context) => showGlassFullScreen<void>(
        context: context,
        builder: _empty,
      ).ignore(),
    };

    for (final MapEntry(key: name, value: show) in shows.entries) {
      testWidgets('$name names a context that left the tree', (tester) async {
        final context = await pumpPage(tester);
        await tester.pumpWidget(const SizedBox());
        expect(
          () => show(context),
          throwsA(says([name, 'has left the tree', 'context.mounted'])),
        );
      });

      testWidgets('$name from initState says to wait for the frame', (
        tester,
      ) async {
        await pumpPage(tester, _Early(show));
        expect(
          tester.takeException(),
          says([name, 'being built', 'addPostFrameCallback', '_Early']),
        );
      });

      testWidgets('$name above the app says where its navigator is', (
        tester,
      ) async {
        late BuildContext above;
        await tester.pumpWidget(
          Builder(
            builder: (context) {
              above = context;
              return const GlassTestApp(home: SizedBox());
            },
          ),
        );
        expect(
          () => show(above),
          throwsA(says(['$name found no Navigator', 'stands below'])),
        );
      });
    }

    testWidgets('a toast says whether a toaster is missing or out of reach', (
      tester,
    ) async {
      void show(BuildContext context) => showGlassToast(
        context: context,
        toast: const GlassToast(title: Text('Hi')),
      );
      final context = await pumpPage(tester);
      expect(
        () => show(context),
        throwsA(says(['found no GlassToaster', 'Put a GlassToaster above'])),
      );

      late BuildContext above;
      await tester.pumpWidget(
        GlassTestApp(
          builder: (context, page) {
            above = context;
            return GlassToaster(child: page!);
          },
          home: const SizedBox(),
        ),
      );
      expect(
        () => show(above),
        throwsA(says(['found no GlassToaster', 'stands below'])),
      );
    });

    testWidgets('an alert of nothing, a sheet of no height and a sheet that '
        'starts at a height it has not are refused', (tester) async {
      final context = await pumpPage(tester);
      expect(
        () => showGlassAlert(context: context),
        throwsA(asserts('nothing closes')),
      );
      expect(
        () => showGlassActionSheet(context: context),
        throwsA(asserts('nothing closes')),
      );
      expect(
        () => showGlassSheet<void>(
          context: context,
          detents: const [],
          builder: _empty,
        ),
        throwsA(asserts('GlassSheetDetent.medium')),
      );
      expect(
        () => showGlassSheet<void>(
          context: context,
          detents: const [GlassSheetDetent.medium],
          initialDetent: GlassSheetDetent.large,
          builder: _empty,
        ),
        throwsA(asserts('must be one of detents')),
      );
    });
  });

  testWidgets('what looks up the tree and finds nothing says where to stand', (
    tester,
  ) async {
    final context = await pumpPage(tester);
    for (final (look, parts) in <(VoidCallback, List<String>)>[
      (
        () => GlassTabStack.of(context),
        ['GlassTabStack.of', 'no tab', 'before', 'search', 'GlassPageRoute'],
      ),
      (
        () => GlassTabs.of(context),
        ['GlassTabs.of', 'no GlassTabScaffold', 'before'],
      ),
      (() => GlassSheet.of(context), ['GlassSheet.of', 'inside the sheet']),
      (
        () => GlassSearchController.of(context),
        ['GlassSearchController.of', 'GlassSearchScope'],
      ),
      (
        () => GlassSheetController().detent,
        ['GlassSheetController.detent', 'showGlassSheet', 'isAttached'],
      ),
    ]) {
      expect(look, throwsA(says(parts)));
    }
  });

  // The first error of building [widget], which others follow.
  Future<String> firstError(WidgetTester tester, Widget widget) async {
    final errors = <String>[];
    final tell = FlutterError.onError;
    FlutterError.onError = (details) => errors.add('${details.exception}');
    try {
      await tester.pumpWidget(GlassTestApp(home: widget));
      await tester.pumpWidget(const SizedBox());
    } finally {
      FlutterError.onError = tell;
    }
    return errors.first;
  }

  group('a list to select in or to drag from', () {
    testWidgets('names an id its rows have twice', (tester) async {
      final selection = GlassListSelectionController<String>();
      addTearDown(selection.dispose);
      expect(
        await firstError(
          tester,
          GlassListSelection<String>(
            controller: selection,
            ids: const ['fern', 'fern'],
            child: const SizedBox(),
          ),
        ),
        stringContainsInOrder(['Two rows of a GlassListSelection', 'fern']),
      );
    });

    testWidgets('names a menu inside it whose keys it can not answer', (
      tester,
    ) async {
      final selection = GlassListSelectionController<String>();
      addTearDown(selection.dispose);
      Widget list({required KeyShortcut? shortcut}) =>
          GlassListSelection<String>(
            controller: selection,
            ids: const ['fern'],
            child: GlassListContextMenu<String>(
              menuBuilder: (context, ids) => [
                GlassMenuItem(
                  title: 'Water',
                  shortcut: shortcut,
                  onPressed: () {},
                ),
              ],
              child: const GlassListRow(id: 'fern', title: Text('Fern')),
            ),
          );
      await tester.pumpWidget(GlassTestApp(home: list(shortcut: null)));
      expect(tester.takeException(), isNull);
      expect(
        await firstError(
          tester,
          list(shortcut: const KeyShortcut(LogicalKeyboardKey.keyW)),
        ),
        contains('put the GlassListContextMenu around the GlassListSelection'),
      );
    });

    testWidgets('names an id that is not what its drag carries', (
      tester,
    ) async {
      expect(
        await firstError(
          tester,
          CustomScrollView(
            slivers: [
              GlassSliverListSection(
                ids: const [7],
                itemCount: 1,
                itemBuilder: (_, _) => const GlassListRow(title: Text('7')),
                drag: GlassListDrag<String>(onDrop: (_) {}),
              ),
            ],
          ),
        ),
        stringContainsInOrder([
          'GlassListDrag<String>',
          'the id 7 of type int, not String',
          'the type of the ids',
        ]),
      );
    });
  });

  group('ids and values', () {
    testWidgets('two rows, segments or tabs of one id are named', (
      tester,
    ) async {
      const rows = [
        GlassListRow(title: Text('1')),
        GlassListRow(title: Text('2')),
      ];
      GlassTab tab(String id) => GlassTab(
        id: id,
        icon: const SizedBox(),
        label: Text(id),
        builder: _empty,
      );
      for (final (widget, parts) in <(Widget, List<String>)>[
        (
          ListView(
            children: [
              GlassListSection(ids: ['fern', 'fern'].toList(), children: rows),
            ],
          ),
          ['Two rows of a GlassListSection', 'fern'],
        ),
        (
          CustomScrollView(
            slivers: [
              GlassSliverListSection(
                ids: const ['fern', 'fern'],
                itemCount: 2,
                itemBuilder: (_, i) => rows[i],
              ),
            ],
          ),
          ['Two rows of a GlassSliverListSection', 'fern'],
        ),
        (
          GlassSegmentedControl<int>(
            segments: const [
              GlassSegment(value: 3, label: Text('a')),
              GlassSegment(value: 3, label: Text('b')),
            ],
            value: 3,
            onChanged: (_) {},
          ),
          ['Two segments of a GlassSegmentedControl', '3'],
        ),
        (
          GlassTabScaffold(tabs: [tab('home'), tab('home')]),
          ['Two tabs of a GlassTabScaffold', 'home'],
        ),
      ]) {
        // The first error is ours: a viewport throws again over the error's
        // box in place of a sliver.
        final errors = <Object>[];
        final report = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details.exception);
        await pumpPage(tester, widget);
        FlutterError.onError = report;
        expect(errors.first, says(parts));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a picker says which column has no such row', (tester) async {
      for (final (titles, text) in [
        (['a', 'b'], 'Column 1 of a GlassPicker has the value 7'),
        (<String>[], 'Column 1 of a GlassPicker has no rows'),
      ]) {
        await pumpPage(
          tester,
          GlassPicker(
            columns: [
              const GlassPickerColumn(titles: ['x'], value: 0),
              GlassPickerColumn(titles: titles, value: 7),
            ],
          ),
        );
        expect(tester.takeException(), says([text]));
      }
    });

    test('a stepper that cannot step is refused', () {
      expect(
        () => GlassStepper(value: 0, step: 0, onChanged: (_) {}),
        throwsA(asserts('above 0')),
      );
      expect(
        () => GlassStepper(value: 0, min: 2, max: 1, onChanged: (_) {}),
        throwsA(asserts('min')),
      );
    });

    testWidgets('a pop-up button whose value is no option is named once, and '
        'not with no value or no options', (tester) async {
      Widget button(int? value, List<GlassMenuEntry> options) =>
          GlassPopUpButton<int?>(
            value: value,
            menuChildren: options,
            onChanged: (_) {},
          );
      const one = [GlassPopUpItem(value: 1, title: 'One')];
      expect(
        await printedIn(() async {
          await pumpPage(tester, button(null, one));
          await pumpPage(tester, button(9, const []));
          await pumpPage(tester, button(1, one));
        }),
        isEmpty,
      );
      expect(
        await printedIn(() async {
          await pumpPage(tester, button(9, one));
          await pumpPage(tester, button(8, one));
        }),
        [
          stringContainsInOrder(['GlassPopUpButton', '9', 'none', '1']),
        ],
      );
    });
  });

  testWidgets('a segmented control whose value no segment has is named once, '
      'and not with no value or no segments', (tester) async {
    Widget control(int? value, List<int> values) => GlassSegmentedControl<int>(
      value: value,
      segments: [
        for (final value in values)
          GlassSegment(value: value, label: Text('$value')),
      ],
      onChanged: (_) {},
    );
    expect(
      await printedIn(() async {
        await pumpPage(tester, control(null, [1, 2]));
        await pumpPage(tester, control(9, []));
        await pumpPage(tester, control(1, [1, 2]));
      }),
      isEmpty,
    );
    expect(
      await printedIn(() async {
        await pumpPage(tester, control(9, [1, 2]));
        await pumpPage(tester, control(8, [1, 2]));
      }),
      [
        stringContainsInOrder(['GlassSegmentedControl', '9', 'none', '1, 2']),
      ],
    );
  });

  group('a controller', () {
    testWidgets('that no menu has taken says so when it opens one, and not '
        'once its menu has gone', (tester) async {
      final controller = GlassMenuController();
      expect(controller.open, throwsA(asserts('GlassMenuAnchor')));
      controller.close();
      await pumpPage(
        tester,
        GlassMenuAnchor(
          controller: controller,
          menuChildren: const [GlassMenuItem(title: 'Copy')],
          child: const Text('Edit'),
        ),
      );
      await pumpPage(tester);
      controller.open();
    });

    testWidgets('that no refresh control has taken yet says to wait for the '
        'frame', (tester) async {
      final controller = GlassRefreshController();
      addTearDown(controller.dispose);
      expect(controller.beginRefreshing, throwsA(asserts('first frame')));
      controller.endRefreshing();
      await pumpPage(
        tester,
        CustomScrollView(
          slivers: [GlassSliverRefreshControl(controller: controller)],
        ),
      );
      await pumpPage(tester);
      controller.beginRefreshing();
    });
  });

  group('identities', () {
    Widget islands(List<Object> ids) => GlassContainer(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, id) in ids.indexed)
            GlassIsland(
              key: ValueKey(i),
              id: id,
              child: const SizedBox.square(dimension: 40),
            ),
        ],
      ),
    );

    testWidgets('islands of one id that come together are named', (
      tester,
    ) async {
      expect(
        await printedIn(() async {
          await pumpPage(tester, islands(['a', 'a']));
          await tester.pump();
        }),
        [
          stringContainsInOrder(['2 widgets', 'id a', 'GlassIsland']),
        ],
      );
    });

    testWidgets('an identity handed over is not', (tester) async {
      expect(
        await printedIn(() async {
          await pumpPage(tester, islands(['a', 'b']));
          await pumpPage(tester, islands(['a', 'b', 'a']));
          await tester.settleMotion();
        }),
        isEmpty,
      );
    });

    testWidgets('a source no widget holds, or two hold, is named', (
      tester,
    ) async {
      Future<List<String>> openFrom(MotionSource source, Widget page) =>
          printedIn(() async {
            final context = await pumpPage(tester, page);
            showGlassSheet<void>(
              context: context,
              source: source,
              builder: _empty,
            ).ignore();
            await tester.settleMotion();
            Navigator.of(context).pop();
            await tester.settleMotion();
          });
      Widget held(MotionSource source) => GlassZoomSource(
        source: source,
        child: const SizedBox.square(dimension: 40),
      );

      final nowhere = MotionSource(debugLabel: 'nowhere');
      expect(await openFrom(nowhere, const SizedBox()), [
        stringContainsInOrder(['showGlassSheet', 'nowhere', 'GlassZoomSource']),
      ]);
      final twice = MotionSource(debugLabel: 'card');
      expect(
        await openFrom(
          twice,
          Row(children: [held(twice), held(twice)]),
        ),
        [
          stringContainsInOrder(['2 widgets', 'card', 'a MotionSource for']),
        ],
      );
      final once = MotionSource();
      expect(await openFrom(once, held(once)), isEmpty);
    });

    testWidgets('a pushed page with a source no widget holds is named, and '
        'one the navigator starts with is not', (tester) async {
      expect(
        await printedIn(() async {
          final context = await pumpPage(tester);
          Navigator.push(
            context,
            GlassPageRoute<void>(source: MotionSource(), builder: _empty),
          ).ignore();
          await tester.settleMotion();
        }),
        [contains('GlassPageRoute')],
      );
      expect(
        await printedIn(() async {
          await tester.pumpWidget(
            GlassTestApp(
              home: Navigator(
                pages: [GlassPage<void>(source: MotionSource(), child: _none)],
                onDidRemovePage: (_) {},
              ),
            ),
          );
          await tester.settleMotion();
        }),
        isEmpty,
      );
    });
  });

  group('scroll views under bars', () {
    setUp(debugForgetBarMistakes);

    Future<List<String>> openPage(
      WidgetTester tester,
      Widget child, {
      bool scrolls = false,
    }) => printedIn(() async {
      await tester.pumpWidget(GlassTestApp(home: ListPage(child: child)));
      await tester.settleMotion();
      if (!scrolls) return;
      await tester.drag(find.byType(Scrollable), const Offset(0, -60));
      await tester.settleMotion();
    });

    ListView list([EdgeInsets? padding]) => ListView(
      padding: padding,
      children: [
        for (var i = 0; i < 30; i++) SizedBox(height: 50, key: Key('$i')),
      ],
    );

    testWidgets('a padding that lets the content start under the bar is named '
        'with its page', (tester) async {
      expect(
        await openPage(
          tester,
          GlassContentScroll(child: list(const EdgeInsets.all(16))),
        ),
        [
          stringContainsInOrder([
            '16.0',
            'MediaQuery.paddingOf',
            'GlassPageScaffold ← ListPage',
          ]),
        ],
      );
    });

    testWidgets('one padding in another counts with it', (tester) async {
      expect(
        await openPage(
          tester,
          GlassContentScroll(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverPadding(
                    padding: const EdgeInsets.only(top: 20),
                    sliver: SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Container(height: 2000),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        [contains('EdgeInsets.fromLTRB(16.0, 20.0, 16.0, 0.0)')],
      );
    });

    testWidgets('content clear of the bar, or meant to run under it, is not', (
      tester,
    ) async {
      for (final child in [
        list(),
        list(EdgeInsets.zero),
        list(const EdgeInsets.only(bottom: 80)),
        list(const EdgeInsets.fromLTRB(16, 300, 16, 0)),
        Builder(
          builder: (context) => list(
            MediaQuery.paddingOf(context) + const EdgeInsets.all(16),
          ),
        ),
        CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: Container(height: 2000)),
          ],
        ),
        CustomScrollView(
          slivers: [
            SliverSafeArea(
              top: false,
              minimum: const EdgeInsets.symmetric(horizontal: 16),
              sliver: Builder(
                builder: (context) => SliverPadding(
                  padding: EdgeInsets.only(
                    top: MediaQuery.paddingOf(context).top,
                  ),
                  sliver: SliverToBoxAdapter(child: Container(height: 2000)),
                ),
              ),
            ),
          ],
        ),
        CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverMainAxisGroup(
                slivers: [
                  SliverOpacity(
                    opacity: 0.5,
                    sliver: SliverSafeArea(
                      sliver: SliverToBoxAdapter(
                        child: Container(height: 2000),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            RepaintBoundary(
              child: SafeArea(child: Container(height: 2000)),
            ),
          ],
        ),
      ]) {
        expect(
          await openPage(tester, GlassContentScroll(child: child)),
          isEmpty,
          reason: '$child',
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a list below the bar with a padding of its own is not', (
      tester,
    ) async {
      expect(
        await openPage(
          tester,
          GlassContentScroll(
            child: Column(
              children: [
                const SizedBox(height: 300),
                Expanded(child: list(const EdgeInsets.all(16))),
              ],
            ),
          ),
        ),
        isEmpty,
      );
    });
  });

  testWidgets('a refresh control in a list that cannot be pulled is named', (
    tester,
  ) async {
    Future<List<String>> show({
      ScrollPhysics? physics,
      GlassRefreshCallback? onRefresh,
    }) => printedIn(() async {
      await pumpPage(
        tester,
        CustomScrollView(
          key: UniqueKey(),
          physics: physics,
          slivers: [
            GlassSliverRefreshControl(
              onRefresh: onRefresh,
              controller: GlassRefreshController(),
            ),
          ],
        ),
      );
      await tester.pump();
    });

    Future<void> refresh() async {}
    expect(await show(onRefresh: refresh), [
      stringContainsInOrder([
        'cannot be pulled',
        'stops at its start',
        'BouncingScrollPhysics',
      ]),
    ]);
    expect(
      await show(onRefresh: refresh, physics: const BouncingScrollPhysics()),
      [contains('shorter than it is')],
    );
    expect(
      await show(
        onRefresh: refresh,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
      ),
      isEmpty,
    );
    expect(await show(), isEmpty, reason: 'only its controller starts it');
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(await show(onRefresh: refresh), isEmpty);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a row a selection cannot select is named once, with the way '
      'out', (tester) async {
    final selection = GlassListSelectionController<String>();
    addTearDown(selection.dispose);
    Future<List<String>> show(
      List<Widget> rows, {
      List<Object>? ids,
      List<String> selectable = const ['fern', 'fig'],
    }) => printedIn(() async {
      await pumpPage(
        tester,
        GlassListSelection<String>(
          key: UniqueKey(),
          controller: selection,
          ids: selectable,
          child: GlassListSection(ids: ids, children: rows),
        ),
      );
      await tester.pump();
    });

    const rows = [
      GlassListRow(title: Text('Fern')),
      GlassListRow(title: Text('Fig')),
    ];
    expect(await show(rows), [
      stringContainsInOrder([
        'Fern',
        'GlassListSelection<String>',
        'has no id',
        'Give its section the ids',
        'GlassListRow(id: ...)',
      ]),
    ]);
    expect(await show(rows, ids: [1, 2]), [
      contains('has the id 1 of type int, not String'),
    ]);
    expect(await show(rows, ids: ['fern', 'fig']), isEmpty);
    expect(
      await show(rows, ids: ['fern', 'other']),
      isEmpty,
      reason: 'a row that is not to be selected',
    );
    expect(
      await show([
        const GlassListRow(id: 'fern', title: Text('Fern')),
        GlassListRow(title: const Text('New'), onPressed: () {}),
        const GlassListRow(enabled: false, title: Text('Empty')),
      ]),
      isEmpty,
      reason: 'rows with something else to do, or nothing',
    );
    expect(await show(rows, selectable: const []), isEmpty);
  });

  testWidgets('a toaster above the app says where it goes', (tester) async {
    await tester.pumpWidget(
      GlassToaster(
        child: WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, child) => _none,
        ),
      ),
    );
    const line =
        'builder: (context, child) => '
        'GlassScope(child: GlassToaster(child: child!))';
    expect(
      tester.takeException(),
      says(['GlassToaster found no Directionality', line, 'GlassToaster']),
    );
  });

  testWidgets('the check of its reading direction builds no toaster again', (
    tester,
  ) async {
    const toaster = GlassToaster(child: _none);
    Widget app(TextDirection direction) =>
        Directionality(textDirection: direction, child: toaster);
    await tester.pumpWidget(app(TextDirection.ltr));
    final built = <Widget>[];
    debugOnRebuildDirtyWidget = (element, _) => built.add(element.widget);
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    await tester.pumpWidget(app(TextDirection.rtl));
    debugOnRebuildDirtyWidget = null;
    expect(built, isNotEmpty);
    expect(built, isNot(contains(toaster)));
  });

  testWidgets('a scope above an app that has none of its own is named once', (
    tester,
  ) async {
    Widget app({bool scoped = false}) => WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      builder: scoped ? (context, child) => GlassScope(child: child!) : null,
      home: _none,
    );
    Future<List<String>> show(Widget app) => printedIn(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app);
      await tester.pump();
    });
    addTearDown(() => debugTellsScopesInTests = false);
    debugForgetScopes();
    expect(
      await show(GlassScope(child: app())),
      isEmpty,
      reason: 'tests put a scope above an app on purpose',
    );
    debugTellsScopesInTests = true;
    expect(await show(app(scoped: true)), isEmpty);
    expect(await show(GlassScope(child: app(scoped: true))), isEmpty);
    expect(await show(const GlassScope(child: GlassApp(home: _none))), isEmpty);
    expect(await show(const GlassScope(child: _none)), isEmpty);
    expect(
      await printedIn(() async {
        for (var i = 0; i < 2; i++) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(GlassScope(child: app()));
          await tester.pump();
        }
      }),
      [
        stringContainsInOrder([
          'GlassScope stands above the app',
          'builder: (context, child) => GlassScope(child: child!)',
        ]),
      ],
    );
  });

  testWidgets('glass without a scope is named once, with where it is', (
    tester,
  ) async {
    Widget bare() => const Directionality(
      textDirection: TextDirection.ltr,
      child: PlayerCard(),
    );
    addTearDown(() => debugTellsScopesInTests = false);
    debugForgetScopes();
    expect(
      await printedIn(() => tester.pumpWidget(bare())),
      isEmpty,
      reason: 'tests draw glass without a scope on purpose',
    );
    debugTellsScopesInTests = true;
    await tester.pumpWidget(const SizedBox());
    expect(
      await printedIn(() async {
        await tester.pumpWidget(GlassScope(child: bare()));
        await tester.pumpWidget(
          GlassRendererScope(
            renderer: const FlatGlassRenderer(),
            child: bare(),
          ),
        );
      }),
      isEmpty,
    );
    expect(
      await printedIn(() async {
        await tester.pumpWidget(bare());
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(bare());
      }),
      [
        stringContainsInOrder([
          'no GlassScope',
          'builder: (context, child)',
          'GlassSurface ← PlayerCard',
        ]),
      ],
    );
  });
}

const _none = SizedBox.expand();

Widget _empty(BuildContext context) => _none;

class const _Early(final void Function(BuildContext context) show)
    extends StatefulWidget {
  @override
  State<_Early> createState() => _EarlyState();
}

class _EarlyState() extends State<_Early> {
  @override
  void initState() {
    super.initState();
    widget.show(context);
  }

  @override
  Widget build(BuildContext context) => _none;
}

class const ListPage({required final Widget child, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: const GlassNavigationBar(title: Text('List')),
    child: child,
  );
}

class const PlayerCard({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      const GlassSurface(child: SizedBox.square(dimension: 40));
}
