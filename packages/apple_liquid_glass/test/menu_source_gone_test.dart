import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conformance/harness.dart' show hotReload;
import 'support/scroll_cache.dart';

/// What a page puts around its rows, which the root overlay knows nothing of:
/// reading it from there throws, as a provider's lookup does.
class const _PageScope({required super.child}) extends InheritedWidget {
  static String nameOf(BuildContext context, String name) {
    final scope = context.dependOnInheritedWidgetOfExactType<_PageScope>();
    if (scope == null) throw StateError('No _PageScope above $name.');
    return name;
  }

  @override
  bool updateShouldNotify(_PageScope oldWidget) => true;
}

typedef _Row = Widget Function(
  List<GlassMenuEntry> entries,
  Widget child,
  VoidCallback onClose,
);

final _names = ValueNotifier<List<String>>(const []);

Widget _page({
  required _Row row,
  bool inList = false,
  List<GlassMenuEntry> Function(String name)? entries,
  Widget Function(String name)? child,
  List<String>? log,
}) => GlassTestApp(
  home: _PageScope(
    child: ValueListenableBuilder(
      valueListenable: _names,
      builder: (context, names, _) {
        final rows = [
          for (final name in names)
            KeyedSubtree(
              key: ValueKey(name),
              child: row(
                entries?.call(name) ??
                    [
                      GlassMenuItem(title: 'Copy', onPressed: () {}),
                      GlassMenuItem(
                        title: 'Delete',
                        onPressed: () => _delete(name),
                      ),
                    ],
                child?.call(name) ??
                    Builder(
                      builder: (context) =>
                          Text(_PageScope.nameOf(context, name)),
                    ),
                () => log?.add('closed $name'),
              ),
            ),
        ];
        return inList
            ? ListView(
                children: [
                  GlassListSection(
                    children: [
                      for (final row in rows) GlassListRow(title: row),
                    ],
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ...rows,
                  GlassButton(
                    onPressed: () => log?.add('pressed'),
                    child: const Text('Below'),
                  ),
                ],
              );
      },
    ),
  ),
);

void _delete(String name) => _names.value = [
  for (final other in _names.value)
    if (other != name) other,
];

Widget _contextMenu(
  List<GlassMenuEntry> entries,
  Widget child,
  VoidCallback onClose,
) => GlassContextMenu(
  menuChildren: entries,
  onClose: onClose,
  child: SizedBox(width: 200, height: 50, child: child),
);

Widget _button(
  List<GlassMenuEntry> entries,
  Widget child,
  VoidCallback onClose,
) => GlassMenuAnchor(
  menuChildren: entries,
  onClose: onClose,
  builder: (context, controller, _) =>
      GlassButton(onPressed: controller.open, child: child),
);

/// How much shows of what [finder] finds: the fades above it multiplied.
double _shownOf(WidgetTester tester, Finder finder) => tester
    .widgetList<MotionTransition>(
      find.ancestor(of: finder, matching: find.byType(MotionTransition)),
    )
    .fold(1, (shown, fade) => shown * (fade.opacity?.value ?? 1));

/// Pumps frames until [finder] finds nothing, holding that it stands still and
/// fades with no leap; answers how many frames it took.
Future<int> _fadesInPlace(WidgetTester tester, Finder finder) async {
  final stood = tester.getRect(finder);
  var shown = 1.0;
  var frames = 0;
  while (finder.evaluate().isNotEmpty) {
    expect(tester.takeException(), isNull);
    expect(tester.getRect(finder), stood, reason: 'frame $frames');
    final now = _shownOf(tester, finder);
    expect(now, inInclusiveRange(shown - 0.2, shown), reason: '$frames');
    shown = now;
    frames++;
    expect(frames, lessThan(60));
    await tester.pumpMotionFrames(1);
  }
  expect(shown, lessThan(0.02));
  return frames;
}

void main() {
  setUp(() => _names.value = ['Fern', 'Fig', 'Jade']);

  for (final (name, row, open) in <(String, _Row, String)>[
    ('a context menu', _contextMenu, 'hold'),
    ("a button's menu", _button, 'tap'),
  ]) {
    Future<void> show(WidgetTester tester) async {
      await (open == 'hold'
          ? tester.longPress(find.text('Fig'))
          : tester.tap(find.text('Fig')));
      await tester.settleMotion();
      expect(find.text('Delete'), findsOneWidget);
    }

    for (final inList in [false, true]) {
      testWidgets(
        '$name whose row deletes its source ${inList ? 'in a list' : ''} '
        'fades out where it stood',
        (tester) async {
          GlassTestWindows.iPhone.apply(tester);
          final log = <String>[];
          await tester.pumpWidget(_page(row: row, inList: inList, log: log));
          await show(tester);
          await tester.tap(find.text('Delete'));
          for (var i = 0; _names.value.length == 3 && i < 30; i++) {
            await tester.pumpMotionFrames(1);
          }
          expect(_names.value, ['Fern', 'Jade']);
          await tester.pumpMotionFrames(1);
          expect(
            await _fadesInPlace(tester, find.text('Copy')),
            greaterThan(8),
          );
          expect(log, ['closed Fig']);
          expect(find.text('Fig'), findsNothing);
        },
      );
    }

    testWidgets('$name whose source goes while it is open, or part way through '
        'its close, stops there and fades', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      for (final closing in [0, 4, 8]) {
        _names.value = ['Fern', 'Fig', 'Jade'];
        await tester.pumpWidget(_page(row: row));
        await show(tester);
        if (closing > 0) {
          await tester.tapAt(const Offset(200, 20));
          await tester.pumpMotionFrames(closing);
        }
        _delete('Fig');
        await tester.pumpMotionFrames(1);
        await _fadesInPlace(tester, find.text('Copy'));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('$name that fades without its source takes no touch and is '
        'not read', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final semantics = tester.ensureSemantics();
      final log = <String>[];
      await tester.pumpWidget(_page(row: row, log: log));
      await show(tester);
      _delete('Fig');
      await tester.pumpMotionFrames(2);
      expect(find.text('Copy'), findsOneWidget);
      expect(find.semantics.byLabel('Copy'), findsNothing);
      await tester.tap(find.text('Below'));
      expect(log, contains('pressed'));
      await tester.settleMotion();
      expect(find.text('Copy'), findsNothing);
      semantics.dispose();
    });

    // What fades keeps a build scope that no one builds, where the first reload
    // marks it and the second would mark it again.
    testWidgets('$name that fades without its source fades on through hot '
        'reloads', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_page(row: row));
      await show(tester);
      _delete('Fig');
      await tester.pumpMotionFrames(2);
      for (var i = 0; i < 3; i++) {
        expect(find.text('Copy'), findsOneWidget);
        await hotReload(tester);
        await tester.pumpMotionFrames(1);
      }
      await tester.settleMotion();
      expect(find.text('Copy'), findsNothing);
    });

    testWidgets('$name whose source goes gives the focus back', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_page(row: row));
      final before = FocusManager.instance.primaryFocus;
      await show(tester);
      expect(FocusManager.instance.primaryFocus, isNot(before));
      _delete('Fig');
      await tester.pumpMotionFrames(2);
      expect(FocusManager.instance.primaryFocus, before);
      await tester.settleMotion();
      expect(FocusManager.instance.primaryFocus, before);
    });

    testWidgets('$name whose source goes in an app with no pages leaves the '
        'keys to what asks for the focus next', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final keys = <LogicalKeyboardKey>[];
      final next = ValueNotifier(false);
      addTearDown(next.dispose);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => GlassScope(
            child: Overlay.wrap(
              child: ListenableBuilder(
                listenable: Listenable.merge([_names, next]),
                builder: (context, _) => Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_names.value.contains('Fig'))
                      row(
                        [
                          GlassMenuItem(
                            title: 'Delete',
                            onPressed: () => _delete('Fig'),
                          ),
                        ],
                        const Text('Fig'),
                        () {},
                      ),
                    if (next.value)
                      Focus(
                        autofocus: true,
                        onKeyEvent: (_, event) {
                          if (event is KeyDownEvent) keys.add(event.logicalKey);
                          return KeyEventResult.handled;
                        },
                        child: const Text('Next'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await show(tester);
      _delete('Fig');
      await tester.settleMotion();
      expect(find.text('Delete'), findsNothing);
      next.value = true;
      await tester.pumpMotionFrames(1);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      expect(keys, [LogicalKeyboardKey.keyA]);
    });

    testWidgets('a finger down on $name as its source goes chooses nothing', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final log = <String>[];
      await tester.pumpWidget(
        _page(
          row: row,
          log: log,
          entries: (name) => [
            GlassMenuItem(title: 'Copy', onPressed: () => log.add('copied')),
            GlassMenuItem(title: 'Delete', onPressed: () => log.add('deleted')),
          ],
        ),
      );
      await show(tester);
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Copy')),
      );
      await tester.pumpMotionFrames(4);
      _delete('Fig');
      await tester.pumpMotionFrames(2);
      await finger.moveTo(tester.getCenter(find.text('Delete')));
      await tester.pumpMotionFrames(1);
      await finger.up();
      await tester.settleMotion();
      expect(log, ['closed Fig']);
      expect(find.text('Copy'), findsNothing);
    });

    testWidgets('$name goes with the app that goes as it fades', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_page(row: row));
      await show(tester);
      _delete('Fig');
      await tester.pumpMotionFrames(3);
      expect(find.text('Copy'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
      await tester.pumpMotionFrames(40);
      expect(tester.takeException(), isNull);

      _names.value = ['Fig'];
      await tester.pumpWidget(_page(row: row));
      await show(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpMotionFrames(40);
      expect(tester.takeException(), isNull);
      expect(find.text('Copy'), findsNothing);
    });

    testWidgets('an open submenu of $name fades with it', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _page(
          row: row,
          entries: (name) => [
            GlassMenuItem(title: 'Delete', onPressed: () {}),
            GlassSubmenu(
              title: 'More',
              children: [
                GlassMenuItem(title: 'Remove', onPressed: () => _delete(name)),
              ],
            ),
          ],
        ),
      );
      await show(tester);
      await tester.tap(find.text('More'));
      await tester.settleMotion();
      await tester.tap(find.text('Remove'));
      for (var i = 0; _names.value.length == 3 && i < 30; i++) {
        await tester.pumpMotionFrames(1);
      }
      await tester.pumpMotionFrames(1);
      await _fadesInPlace(tester, find.text('Remove'));
    });
  }

  // A control tells what stands around it that it took its actions or its
  // tooltip, and what shows of it here outlives what it told.
  for (final (name, around, control) in <(String, _Row, Widget)>[
    (
      'swipe actions',
      (entries, child, onClose) => GlassSwipeActions(
        trailing: [GlassSwipeAction(title: 'Pin', onPressed: () {})],
        child: _contextMenu(entries, child, onClose),
      ),
      GlassListRow(title: const Text('Row'), onPressed: () {}),
    ),
    (
      'a tooltip',
      (entries, child, onClose) => GlassTooltip(
        message: 'Opens',
        child: _contextMenu(entries, child, onClose),
      ),
      GlassButton(onPressed: () {}, child: const Text('Row')),
    ),
  ]) {
    testWidgets('a context menu in $name whose row deletes it fades and goes '
        'without an error', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final semantics = tester.ensureSemantics();
      _names.value = ['Fig'];
      await tester.pumpWidget(_page(row: around, child: (_) => control));
      await tester.openGlassContextMenu(find.text('Row'));
      await tester.tap(find.text('Delete'));
      for (var i = 0; _names.value.isNotEmpty && i < 30; i++) {
        await tester.pumpMotionFrames(1);
      }
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
      expect(find.text('Row'), findsNothing);
      semantics.dispose();
    });
  }

  testWidgets("a context menu's own preview fades with it", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _page(
        row: (entries, child, onClose) => GlassContextMenu(
          menuChildren: entries,
          previewBuilder: (context) => SizedBox(
            width: 250,
            height: 200,
            child: Text(_PageScope.nameOf(context, 'Preview')),
          ),
          child: SizedBox(width: 200, height: 50, child: child),
        ),
      ),
    );
    await tester.longPress(find.text('Fig'));
    await tester.settleMotion();
    _delete('Fig');
    await tester.pumpMotionFrames(1);
    await _fadesInPlace(tester, find.text('Preview'));
  });

  testWidgets('a menu that would have to build again to stay goes with its '
      'source', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _page(
        row: _contextMenu,
        child: (name) => LayoutBuilder(
          builder: (context, _) => Builder(
            builder: (context) => Text(_PageScope.nameOf(context, name)),
          ),
        ),
      ),
    );
    await tester.longPress(find.text('Fig'));
    await tester.settleMotion();
    _delete('Fig');
    await tester.pumpMotionFrames(1);
    expect(tester.takeException(), isNull);
    expect(find.text('Copy'), findsNothing);
  });

  testWidgets('a menu whose row other rows push out of the list fades, and '
      'the list is read on', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final menu = GlassMenuController();
    var rows = [0, 1, 2];
    late StateSetter set;
    await tester.pumpWidget(
      GlassTestApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return CustomScrollView(
              slivers: [
                GlassSliverListSection(
                  ids: rows,
                  itemCount: rows.length,
                  itemBuilder: (context, i) => KeyedSubtree(
                    key: ValueKey(rows[i]),
                    child: rows[i] == 2
                        ? GlassContextMenu(
                            controller: menu,
                            menuChildren: [
                              GlassMenuItem(title: 'Copy', onPressed: () {}),
                            ],
                            child: const GlassListRow(title: Text('Fig')),
                          )
                        : GlassListRow(title: Text('Row ${rows[i]}')),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
    menu.open();
    await tester.settleMotion();
    for (final first in [10, 40]) {
      withSpring(
        Spring.smooth,
        () => set(
          () => rows = [
            0,
            for (var i = 0; i < 30; i++) first + i,
            ...rows.skip(1),
          ],
        ),
      );
      await tester.pumpMotionFrames(2);
      expect(tester.takeException(), isNull);
      // The row is still on its way out.
      expect(find.text('Copy'), findsOneWidget);
    }
    for (var frames = 0; menu.isOpen; frames++) {
      expect(frames, lessThan(20));
      await tester.pumpMotionFrames(1);
    }
    await tester.pumpMotionFrames(1);
    expect(find.text('Copy'), findsOneWidget);
    expect(find.semantics.byLabel('Copy'), findsNothing);
    expect(find.semantics.byLabel('Row 0'), findsOne);
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    expect(find.text('Copy'), findsNothing);
  });

  testWidgets('a menu whose source moves and goes in one frame fades once', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final menu = GlassMenuController();
    final source = GlobalKey();
    // The list put in place of the first takes the source by its key and lets
    // go of it at once, as it stands far above where the list is scrolled to.
    Widget list(int id, double offset) => GlassTestApp(
      home: ListView(
        key: ValueKey(id),
        controller: ScrollController(initialScrollOffset: offset),
        children: [
          GlassContextMenu(
            key: source,
            controller: menu,
            menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
            child: const SizedBox(height: 50, child: Text('Fig')),
          ),
          for (var i = 0; i < 80; i++) const SizedBox(height: 100),
        ],
      ),
    );
    await tester.pumpWidget(list(0, 0));
    menu.open();
    await tester.settleMotion();
    await tester.pumpWidget(list(1, 5000));
    expect(tester.takeException(), isNull);
    expect(source.currentContext, isNull);
    await _fadesInPlace(tester, find.text('Copy'));
  });

  testWidgets('a menu that fades holds nothing of the swipe actions and the '
      'tooltip that went with its source', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final menu = GlassMenuController();
    var there = true;
    late StateSetter set;
    await tester.pumpWidget(
      GlassTestApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            if (!there) return const SizedBox();
            return Center(
              child: GlassSwipeActions(
                trailing: [GlassSwipeAction(title: 'Flag', onPressed: () {})],
                child: GlassTooltip(
                  message: 'About',
                  child: GlassContextMenu(
                    controller: menu,
                    menuChildren: [
                      GlassMenuItem(title: 'Copy', onPressed: () {}),
                    ],
                    previewBuilder: (_) => SizedBox(
                      width: 200,
                      height: 100,
                      child: GlassButton(
                        onPressed: () {},
                        child: const Text('In it'),
                      ),
                    ),
                    child: const SizedBox(width: 200, height: 50),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    menu.open();
    await tester.settleMotion();
    expect(find.text('In it'), findsOneWidget);
    set(() => there = false);
    await tester.pumpMotionFrames(1);
    await _fadesInPlace(tester, find.text('In it'));
    expect(tester.takeException(), isNull);
  });

  // A window that crosses layouts moves the list by its key, and the list laid
  // out there lets the row go, in one frame: twice let go, the menu had built
  // again in between.
  testWidgets('a menu whose row goes from a list moved in the same frame fades '
      'on through hot reloads', (tester) async {
    final menu = GlassMenuController();
    final list = GlobalKey();
    Widget page({required bool low}) {
      final rows = ListView(
        key: list,
        scrollCacheExtent: scrollCache(0),
        children: [
          for (var i = 0; i < 5; i++)
            GlassContextMenu(
              controller: i == 4 ? menu : null,
              menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
              child: SizedBox(height: 100, child: Text('Row $i')),
            ),
        ],
      );
      return GlassTestApp(
        home: low
            ? Align(child: SizedBox(height: 100, child: rows))
            : Center(child: rows),
      );
    }

    await tester.pumpWidget(page(low: false));
    menu.open();
    await tester.settleMotion();
    await tester.pumpWidget(page(low: true));
    expect(find.text('Copy'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.pumpMotionFrames(1);
      await hotReload(tester);
    }
    await tester.settleMotion();
    expect(find.text('Copy'), findsNothing);
  });

  testWidgets('a menu opened in a tab that is not shown does not come up over '
      'the one that is as its row goes', (tester) async {
    final menu = GlassMenuController();
    final tabs = GlassTabController(initialTab: 'a');
    addTearDown(tabs.dispose);
    final there = ValueNotifier(true);
    addTearDown(there.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          controller: tabs,
          tabs: [
            for (final id in ['a', 'b'])
              GlassTab(
                id: id,
                icon: const SizedBox.square(dimension: 24),
                label: Text('Tab $id'),
                builder: (_) => id == 'b'
                    ? const SizedBox.expand()
                    : Center(
                        child: ValueListenableBuilder(
                          valueListenable: there,
                          builder: (_, there, _) => there
                              ? GlassContextMenu(
                                  controller: menu,
                                  menuChildren: [
                                    GlassMenuItem(
                                      title: 'Copy',
                                      onPressed: () {},
                                    ),
                                  ],
                                  child: const Text('Row'),
                                )
                              : const SizedBox(),
                        ),
                      ),
              ),
          ],
        ),
      ),
    );
    menu.open();
    await tester.pumpMotionFrames(10);
    tabs.selectedTab = 'b';
    await tester.pumpMotionFrames(1);
    expect(find.text('Copy'), findsNothing);
    menu.open();
    there.value = false;
    for (var i = 0; i < 5; i++) {
      await tester.pumpMotionFrames(1);
      expect(find.text('Copy'), findsNothing, reason: 'frame $i');
      expect(find.text('Row'), findsNothing, reason: 'frame $i');
    }
    await tester.settleMotion();
  });
}
