import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conformance/harness.dart' show globalRect;

// A page body whose count a tap on it raises, so a test sees whether its
// state survived.
class const _Counter({required final String name}) extends StatefulWidget {
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState() extends State<_Counter> {
  var _count = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => _count++),
    child: Text('${widget.name} count $_count'),
  );
}

Widget _body(String name) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(title: Text('$name title')),
  child: Center(child: _Counter(name: name)),
);

GlassPage<Object?> _pageOf(String name, {bool keyed = true}) =>
    GlassPage<Object?>(key: keyed ? ValueKey(name) : null, child: _body(name));

// A split whose secondary pages and mode a test changes: [pages] names the
// pages, [mode] the mode, and a popped page leaves the list.
final class _Pages(
  var List<String> pages,
  var GlassSplitViewMode mode, {
  var bool keyed = true,
}) {
  final removed = <String>[];
  final controller = GlassSplitViewController();
  late StateSetter _set;

  void update(VoidCallback change) => _set(change);

  Widget build() => StatefulBuilder(
    builder: (context, setState) {
      _set = setState;
      return GlassSplitView(
        controller: controller,
        mode: mode,
        primary: _body('P'),
        secondary: const Center(child: Text('Placeholder')),
        secondaryPages: [
          for (final name in pages) _pageOf(name, keyed: keyed),
        ],
        onDidRemoveSecondaryPage: (page) {
          final name = pages[_indexOf(page)];
          removed.add(name);
          setState(() => pages = [...pages]..remove(name));
        },
      );
    },
  );

  int _indexOf(Page<Object?> page) => switch (page.key) {
    ValueKey<String>(:final value) => pages.indexOf(value),
    _ => pages.length - 1,
  };
}

void main() {
  for (final key in [null, const ValueKey('day')]) {
    testWidgets('a page ${key == null ? '' : 'of the same key '}that takes '
        "another's place in the frame it is popped in has its own state", (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      GlassPage<void> page(String text) => GlassPage<void>(
        key: key,
        child: GlassPageScaffold(child: Center(child: Text(text))),
      );
      final pages = ValueNotifier([page('one')]);
      addTearDown(pages.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: ValueListenableBuilder(
            valueListenable: pages,
            builder: (context, shown, _) => GlassSplitView(
              primary: const GlassPageScaffold(child: Text('list')),
              secondary: const Text('none'),
              secondaryPages: shown,
              onDidRemoveSecondaryPage: (gone) => pages.value = [
                for (final page in pages.value)
                  if (!identical(page, gone)) page,
              ],
            ),
          ),
        ),
      );
      await tester.settleMotion();
      Navigator.of(tester.element(find.text('one'))).pop();
      expect(pages.value, isEmpty);
      pages.value = [page('two')];
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.settleMotion();
      expect(find.text('two'), findsOneWidget);
      expect(find.text('one', skipOffstage: false), findsNothing);
    });
  }

  testWidgets('stacked, the view is one stack of the primary column and '
      'the secondary pages on it, each popped by Back, which the view '
      'tells; the first page has one back button, to the primary', (
    tester,
  ) async {
    final split = _Pages(['A', 'B'], GlassSplitViewMode.stacked);
    await tester.pumpWidget(GlassTestApp(home: split.build()));
    await tester.settleMotion();
    expect(find.text('B count 0'), findsOneWidget);
    expect(find.text('A count 0'), findsNothing);
    expect(find.text('Placeholder'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.settleMotion();
    expect(split.removed, ['B']);
    expect(find.text('A count 0'), findsOneWidget);
    expect(find.backButton(), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.settleMotion();
    expect(split.removed, ['B', 'A']);
    expect(find.text('P count 0'), findsOneWidget);
    expect(find.text('Placeholder'), findsNothing);
  });

  testWidgets('side by side, the primary column stands beside the top '
      'secondary page, and the secondary widget shows while there are no '
      'pages', (tester) async {
    final split = _Pages(['A', 'B'], GlassSplitViewMode.beside);
    tester.view.physicalSize = const Size(1180, 820) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GlassTestApp(home: split.build()));
    await tester.settleMotion();
    expect(find.text('P count 0'), findsOneWidget);
    expect(find.text('B count 0'), findsOneWidget);
    expect(
      tester.getCenter(find.text('B count 0')).dx,
      greaterThan(tester.getCenter(find.text('P count 0')).dx),
    );
    expect(find.text('Placeholder'), findsNothing);

    split.update(() => split.pages = []);
    await tester.settleMotion();
    expect(find.text('Placeholder'), findsOneWidget);
    expect(find.text('P count 0'), findsOneWidget);
  });

  for (final keyed in [true, false]) {
    testWidgets('the primary column and each secondary page keep their '
        'state from beside to stacked and back, '
        '${keyed ? 'keyed pages' : 'fresh keyless pages each build'}', (
      tester,
    ) async {
      final split = _Pages(
        ['A', 'B'],
        GlassSplitViewMode.beside,
        keyed: keyed,
      );
      tester.view.physicalSize = const Size(1180, 820) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(GlassTestApp(home: split.build()));
      await tester.settleMotion();
      await tester.tap(find.text('P count 0'));
      await tester.tap(find.text('B count 0'));
      await tester.pump();

      split.update(() => split.mode = GlassSplitViewMode.stacked);
      await tester.settleMotion();
      expect(find.text('B count 1'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.settleMotion();
      expect(find.text('A count 0'), findsOneWidget);
      await tester.tap(find.text('A count 0'));
      await tester.pump();

      split.update(() => split.mode = GlassSplitViewMode.beside);
      await tester.settleMotion();
      expect(find.text('P count 1'), findsOneWidget);
      expect(find.text('A count 1'), findsOneWidget);

      split.update(() => split.mode = GlassSplitViewMode.stacked);
      await tester.settleMotion();
      expect(find.text('A count 1'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.settleMotion();
      expect(find.text('P count 1'), findsOneWidget);
    });
  }

  for (final from in [
    GlassSplitViewMode.beside,
    GlassSplitViewMode.stacked,
  ]) {
    final to = from == GlassSplitViewMode.beside
        ? GlassSplitViewMode.stacked
        : GlassSplitViewMode.beside;
    testWidgets('a page another was pushed over goes from ${from.name} to '
        '${to.name} under it, and a screen reader finds it where it stands '
        'once Back uncovers it', (tester) async {
      final split = _Pages(['A'], from);
      tester.view.physicalSize = const Size(1180, 820) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(GlassTestApp(home: split.build()));
      await tester.settleMotion();
      split.update(() => split.pages = ['A', 'B']);
      await tester.settleMotion();

      split.update(() => split.mode = to);
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.settleMotion();
      expect(find.semantics.byLabel('B count 0'), findsOne);

      await tester.binding.handlePopRoute();
      await tester.settleMotion();
      final page = find.text('A count 0');
      expect(find.semantics.byLabel('A count 0'), findsOne);
      expect(
        globalRect(tester, tester.getSemantics(page)),
        rectMoreOrLessEquals(tester.getRect(page)),
      );
    });
  }

  for (final mode in [GlassSplitViewMode.stacked, GlassSplitViewMode.beside]) {
    for (final (what, stand, change) in [
      ('goes out', ['A', 'B', 'C'], ['A', 'B']),
      ('comes in', ['A', 'B'], ['A', 'B', 'C']),
    ]) {
      testWidgets('$mode: a page taken off while the one over it $what '
          'goes out too', (tester) async {
        final split = _Pages(stand, mode);
        tester.view.physicalSize = const Size(1180, 820) * 2;
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(GlassTestApp(home: split.build()));
        await tester.settleMotion();
        final page = find.text('B count 0');
        final probe = GlassContinuityProbe(tester);
        await probe.pump(2);
        split.update(() => split.pages = change);
        await probe.pump(12);
        split.update(() => split.pages = ['A']);
        var last = 0.0;
        for (var frame = 0; frame < 90 && page.evaluate().isNotEmpty; frame++) {
          last = tester.getCenter(page).dx;
          await probe.pump(1);
        }
        expect(page, findsNothing);
        expect(last, greaterThan(1180));
        expect(find.text('A count 0'), findsOneWidget);
        expect(probe.takeJumps(), isEmpty);
      });
    }
  }

  for (final mode in [GlassSplitViewMode.stacked, GlassSplitViewMode.beside]) {
    testWidgets('$mode: a page given in the frame Back pops the one in its '
        'place is a page of its own beside the one that leaves', (
      tester,
    ) async {
      final split = _Pages(['A', 'B'], mode, keyed: false);
      await tester.pumpWidget(GlassTestApp(home: split.build()));
      await tester.settleMotion();
      await tester.tap(find.text('B count 0'));
      await tester.pump();
      expect(find.text('B count 1'), findsOneWidget);

      await tester.tap(find.backButton().last);
      expect(split.removed, ['B']);
      split.update(() => split.pages = ['A', 'C']);
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.settleMotion();
      expect(find.text('C count 0'), findsOneWidget);
      expect(find.textContaining('B count'), findsNothing);
    });
  }

  testWidgets('stacked, the leading inset is the leading safe area of every '
      'page of the stack, as a list stacked beside a tab sidebar takes it', (
    tester,
  ) async {
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassSplitView(
          mode: GlassSplitViewMode.stacked,
          leadingInset: 200,
          primary: _body('P'),
          secondary: const SizedBox.shrink(),
          secondaryPages: [_pageOf('A')],
          onDidRemoveSecondaryPage: (_) {},
        ),
      ),
    );
    await tester.settleMotion();
    expect(
      MediaQuery.paddingOf(tester.element(find.text('A count 0'))).left,
      200,
    );
  });

  testWidgets('stacked, the controller shows the secondary column while it '
      'has pages and tells its listeners after the frame; hiding the '
      'secondary pops to the primary, telling each page top first, and '
      'showing it with no pages does nothing', (tester) async {
    final split = _Pages([], GlassSplitViewMode.stacked);
    final controller = split.controller;
    var heard = 0;
    controller.addListener(() => heard++);
    await tester.pumpWidget(GlassTestApp(home: split.build()));
    await tester.settleMotion();
    expect(controller.isShowing(GlassSplitViewColumn.primary), isTrue);
    expect(controller.isShowing(GlassSplitViewColumn.secondary), isFalse);
    heard = 0;

    controller.show(GlassSplitViewColumn.secondary);
    await tester.settleMotion();
    expect(controller.isShowing(GlassSplitViewColumn.secondary), isFalse);
    expect(heard, 0);

    split.update(() => split.pages = ['A', 'B']);
    await tester.settleMotion();
    expect(controller.isShowing(GlassSplitViewColumn.secondary), isTrue);
    expect(controller.isShowing(GlassSplitViewColumn.primary), isFalse);
    expect(heard, 1);

    controller.hide(GlassSplitViewColumn.secondary);
    await tester.settleMotion();
    expect(split.removed, ['B', 'A']);
    expect(find.text('P count 0'), findsOneWidget);
    expect(controller.isShowing(GlassSplitViewColumn.primary), isTrue);
    expect(heard, 2);
  });

  group('the focus of a list beside its details', () {
    Future<void> pump(WidgetTester tester, {Widget? field}) async {
      tester.view.physicalSize = const Size(1000, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        GlassTestApp(home: _Letters(field: field ?? const SizedBox())),
      );
      await tester.settleMotion();
    }

    bool opened(String letter) =>
        find.text('Text of $letter').hitTestable().evaluate().isNotEmpty;

    testWidgets('stays in the list as a letter opens, and the arrows go on', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('Ada'));
      await tester.settleMotion();
      expect(opened('Ada'), isTrue);
      for (final next in ['Bo', 'Cleo']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.settleMotion();
        expect(opened(next), isTrue, reason: next);
      }
    });

    testWidgets('goes to a field of the detail that asks for it', (
      tester,
    ) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await pump(
        tester,
        field: GlassTextField(autofocus: true, focusNode: focus),
      );
      await tester.tap(find.text('Ada'));
      await tester.settleMotion();
      expect(focus.hasFocus, isTrue);
    });

    testWidgets('goes along with a page opened out of the detail', (
      tester,
    ) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      BuildContext? inner;
      await pump(
        tester,
        field: Focus(
          focusNode: focus,
          child: Builder(
            builder: (context) {
              inner = context;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.tap(find.text('Ada'));
      await tester.settleMotion();
      focus.requestFocus();
      await tester.pump();
      final photo = GlobalKey();
      Navigator.of(inner!)
          .push(
            GlassPageRoute<void>(builder: (_) => SizedBox(key: photo)),
          )
          .ignore();
      await tester.settleMotion();
      expect(FocusScope.of(photo.currentContext!).hasFocus, isTrue);
    });

    testWidgets('goes to the letter where the columns are one stack', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const GlassTestApp(home: _Letters(field: SizedBox())),
      );
      await tester.settleMotion();
      await tester.tap(find.text('Ada'));
      await tester.settleMotion();
      expect(
        FocusScope.of(tester.element(find.text('Text of Ada'))).hasFocus,
        isTrue,
      );
    });
  });
}

class const _Letters({required final Widget field}) extends StatefulWidget {
  @override
  State<_Letters> createState() => _LettersState();
}

class _LettersState() extends State<_Letters> {
  final _chosen = GlassListSelectionController<String>();

  @override
  void initState() {
    super.initState();
    _chosen.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _chosen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassSplitView(
    primary: GlassPageScaffold(
      child: GlassListSelection<String>(
        controller: _chosen,
        ids: const ['Ada', 'Bo', 'Cleo'],
        child: ListView(
          children: [
            GlassListSection(
              ids: const ['Ada', 'Bo', 'Cleo'],
              children: const [
                GlassListRow(title: Text('Ada')),
                GlassListRow(title: Text('Bo')),
                GlassListRow(title: Text('Cleo')),
              ],
            ),
          ],
        ),
      ),
    ),
    secondary: const SizedBox(),
    secondaryPages: [
      for (final letter in _chosen.value)
        GlassPage<void>(
          key: ValueKey(letter),
          child: Column(children: [Text('Text of $letter'), widget.field]),
        ),
    ],
    onDidRemoveSecondaryPage: (_) => _chosen.clear(),
  );
}
