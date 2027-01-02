import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';
import 'support/duo_column.dart';

Widget _page(
  Object title, {
  List<GlassBarEntry> trailing = const [],
  List<GlassBarEntry>? toolbar,
  Widget body = const SizedBox.expand(),
}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: title is Widget ? title : Text('$title'),
    trailing: trailing,
  ),
  toolbar: toolbar == null ? null : GlassToolbar(items: toolbar),
  child: body,
);

GlassPageRoute<void> _route(Widget page) =>
    GlassPageRoute<void>(builder: (_) => page);

/// A split view in the first of [tabs] tabs, or alone with none: a list with an
/// item beside a page with an item and a toolbar.
class _Split({
  // The secondary column, or null for that page with no navigator.
  final Widget? secondary,
  final int tabs = 3,
  // The title and the toolbar of the primary column.
  final Widget title = const Text('List'),
  final List<GlassBarEntry>? primaryToolbar,
}) {
  final controller = GlassSplitViewController();
  final primaryStack = GlobalKey<NavigatorState>();
  final pressed = <String>[];

  GlassBarItem item(String name) =>
      barIcon(name, onPressed: () => pressed.add(name));

  Widget get detail => _page(
    'Detail',
    trailing: [item('edit')],
    toolbar: [item('trash')],
  );

  Widget view({Widget? secondary}) => GlassSplitView(
    controller: controller,
    primary: Navigator(
      key: primaryStack,
      onGenerateRoute: (_) => _route(
        _page(title, trailing: [item('add')], toolbar: primaryToolbar),
      ),
    ),
    secondary: secondary ?? this.secondary ?? detail,
  );

  Widget app({Widget? secondary}) => tabs == 0
      ? view(secondary: secondary)
      : GlassTabScaffold(
          tabs: [
            for (final name in ['One', 'Two', 'Three', 'Four'].take(tabs))
              GlassTab(
                id: name,
                icon: SizedBox.square(key: Key('$name glyph'), dimension: 24),
                label: Text(name),
                builder: (_) => name == 'One'
                    ? view(secondary: secondary)
                    : _page(name, trailing: [item('$name item')]),
              ),
          ],
        );

  Future<void> pumpOn(
    WidgetTester tester,
    DuoPose pose, {
    TextDirection direction = TextDirection.ltr,
    Widget? secondary,
  }) async {
    pose.window.apply(tester);
    await tester.pumpWidget(
      duoApp(app(secondary: secondary), pose, direction: direction),
    );
    await tester.settleMotion();
  }

  Future<void> tap(WidgetTester tester, String name) async {
    pressed.clear();
    await tester.tapAt(tester.getCenter(find.byKey(Key(name))));
    await tester.settleMotion();
    expect(pressed, [name]);
  }
}

/// The circle whose glyph is keyed [name].
Offset _middleOf(WidgetTester tester, String name) =>
    tester.getCenter(find.byKey(Key(name)));

Matcher _groupsAt(List<double> tops) => containsAllInOrder([
  for (final top in tops) Rect.fromLTWH(879, top, 48, 48),
]);

void main() {
  for (final direction in TextDirection.values) {
    final ltr = direction == TextDirection.ltr;
    // Where a button [x] from the primary column's leading side is, 48 wide.
    Rect inPrimary(double x) =>
        Rect.fromLTWH(ltr ? x : 867 - x - 48, 24, 48, 48);
    double leadingOf(WidgetTester tester, String title) {
      final rect = tester.getRect(find.text(title));
      return ltr ? rect.left : rect.right;
    }

    group('on the inner display, ${direction.name},', () {
      testWidgets("the secondary's buttons stand in the column, and the "
          "primary's in a row of its own", (tester) async {
        final split = _Split();
        await split.pumpOn(tester, duoInner, direction: direction);
        final glass = drawnGlassOf(tester);
        expect(glass, _groupsAt([124, 423]));
        expect(glass, contains(const Rect.fromLTWH(879, 483, 48, 162)));
        expect(glass, containsAll([inPrimary(192), inPrimary(252)]));
        expect(_middleOf(tester, 'edit'), const Offset(903, 148));
        expect(_middleOf(tester, 'trash'), const Offset(903, 447));
        // Four letters of the test font have no room in the middle of the row
        // between its left side and the buttons, and have it on the other side.
        if (ltr) {
          expect(leadingOf(tester, 'List'), 20);
        } else {
          expect(tester.getCenter(find.text('List')).dx, 740);
        }
        expect(leadingOf(tester, 'Detail'), ltr ? 340 : 527);
        await split.tap(tester, 'edit');
        await split.tap(tester, 'trash');
        await split.tap(tester, 'add');
      });

      testWidgets("the primary's title stands in the middle of its row while "
          'the buttons leave it 12 points, and else at the leading end', (
        tester,
      ) async {
        final (:widths, :middle, :past, :end) = ltr
            ? (widths: [32.0, 36.0, 40.0], middle: 160, past: 42.0, end: 20)
            : (widths: [32.0, 78.0, 97.0], middle: 740, past: 136.0, end: 847);
        for (final width in [...widths, past]) {
          // The test font's letters are as wide as it is high.
          final split = _Split(
            title: Text('ab', style: TextStyle(fontSize: width / 2)),
          );
          await split.pumpOn(tester, duoInner, direction: direction);
          final title = tester.getRect(find.text('ab'));
          expect(title.width, moreOrLessEquals(width));
          if (width == past) {
            expect(leadingOf(tester, 'ab'), moreOrLessEquals(end.toDouble()));
          } else {
            expect(
              title.center.dx,
              moreOrLessEquals(middle.toDouble()),
              reason: '$width',
            );
          }
        }
      });

      testWidgets("the primary's toolbar stands in circles at the ends of its "
          'column, up to the column of bars', (tester) async {
        final split = _Split(
          primaryToolbar: [
            barIcon('sort'),
            const GlassBarSpacer.flexible(),
            barIcon('compose'),
          ],
        );
        await split.pumpOn(tester, duoInner, direction: direction);
        expect(
          drawnGlassOf(tester),
          containsAll([
            for (final left in ltr ? [20.0, 252.0] : [567.0, 819.0])
              Rect.fromLTWH(left, 597, 48, 48),
          ]),
        );
      });

      testWidgets("a push in the primary has its back button in the primary's "
          'row, and leaves the column as it is', (tester) async {
        final split = _Split();
        await split.pumpOn(tester, duoInner, direction: direction);
        split.primaryStack.currentState!.push(_route(_page('Folder')));
        await tester.settleMotion();
        final glass = drawnGlassOf(tester);
        expect(
          glass,
          contains(ltr ? inPrimary(20) : const Rect.fromLTWH(819, 24, 48, 48)),
        );
        expect(glass, _groupsAt([124, 423]));
        expect(tester.getCenter(find.text('Folder')).dx, ltr ? 160 : 740);
      });

      testWidgets('a push in the secondary has its back button in the column', (
        tester,
      ) async {
        final stack = GlobalKey<NavigatorState>();
        late final _Split split;
        split = _Split(
          secondary: Navigator(
            key: stack,
            onGenerateRoute: (_) =>
                _route(Builder(builder: (_) => split.detail)),
          ),
        );
        await split.pumpOn(tester, duoInner, direction: direction);
        expect(drawnGlassOf(tester), _groupsAt([124, 423]));
        stack.currentState!.push(
          _route(_page('Next', trailing: [split.item('more')])),
        );
        await tester.settleMotion();
        expect(drawnGlassOf(tester), _groupsAt([124, 184]));
        expect(_middleOf(tester, 'more'), const Offset(903, 208));
        await split.tap(tester, 'more');
        await tester.tapAt(const Offset(903, 148));
        await tester.settleMotion();
        expect(find.text('Next'), findsNothing);
        expect(_middleOf(tester, 'edit'), const Offset(903, 148));
      });

      testWidgets('with the primary hidden the sidebar button starts the '
          "secondary's row at every depth, and the back button stays in the "
          'column', (tester) async {
        final stack = GlobalKey<NavigatorState>();
        late final _Split split;
        split = _Split(
          secondary: Navigator(
            key: stack,
            onGenerateRoute: (_) =>
                _route(Builder(builder: (_) => split.detail)),
          ),
        );
        await split.pumpOn(tester, duoInner, direction: direction);
        split.controller.hide(GlassSplitViewColumn.primary);
        await tester.settleMotion();
        final button = Rect.fromLTWH(ltr ? 20 : 819, 24, 48, 48);
        final itsGlass = contains(rectMoreOrLessEquals(button, epsilon: 1e-6));
        expect(drawnGlassOf(tester), itsGlass);
        expect(drawnGlassOf(tester), _groupsAt([124, 423]));
        expect(leadingOf(tester, 'Detail'), ltr ? 80 : 807);
        stack.currentState!.push(
          _route(_page('Next', trailing: [split.item('more')])),
        );
        await tester.settleMotion();
        expect(drawnGlassOf(tester), itsGlass);
        expect(drawnGlassOf(tester), _groupsAt([124, 184]));
        expect(leadingOf(tester, 'Next'), ltr ? 80 : 807);
        await tester.tapAt(button.center);
        await tester.settleMotion();
        expect(
          split.controller.isShowing(GlassSplitViewColumn.primary),
          isTrue,
        );
      });

      testWidgets('half open the columns part at the crease, and the column '
          'stays', (tester) async {
        final split = _Split();
        await split.pumpOn(tester, duoInnerHalfOpen, direction: direction);
        expect(drawnGlassOf(tester), _groupsAt([124, 423]));
        expect(
          drawnGlassOf(tester),
          containsAll([
            Rect.fromLTWH(ltr ? 327.5 : 575.5, 24, 48, 48),
            Rect.fromLTWH(ltr ? 387.5 : 515.5, 24, 48, 48),
          ]),
        );
        expect(leadingOf(tester, 'Detail'), ltr ? 515.5 : 435.5);
        // On what the hinge's band leaves of the column, which ends 20 points
        // before the crease.
        expect(
          tester.getCenter(find.text('List')).dx,
          ltr ? 455.5 / 2 : 495.5 + (455.5 - 18) / 2,
        );
      });

      testWidgets('folding and unfolding hand the same page the column', (
        tester,
      ) async {
        final split = _Split();
        split.controller.show(GlassSplitViewColumn.secondary);
        await split.pumpOn(tester, duoInner, direction: direction);
        await split.pumpOn(tester, duoCover, direction: direction);
        expect(
          drawnGlassOf(tester),
          containsAllInOrder([
            for (final top in [174.0, 234.0, 432.0])
              Rect.fromLTWH(394, top, 48, 48),
          ]),
          reason: 'the back button to the list, the item and the toolbar',
        );
        await split.tap(tester, 'edit');
        await split.pumpOn(tester, duoInner, direction: direction);
        expect(drawnGlassOf(tester), _groupsAt([124, 423]));
        await split.tap(tester, 'edit');
        await split.tap(tester, 'add');
        await tester.expectFramesRest();
      });
    });
  }

  testWidgets('a split view with no tabs has its toolbar at the foot of the '
      'column', (tester) async {
    final split = _Split(tabs: 0);
    await split.pumpOn(tester, duoInner);
    expect(drawnGlassOf(tester), _groupsAt([124, 597]));
    await split.tap(tester, 'trash');
  });

  testWidgets('the column has the buttons of the page that shows, whatever '
      "takes the secondary's place", (tester) async {
    final split = _Split();
    await split.pumpOn(tester, duoInner);
    await split.pumpOn(
      tester,
      duoInner,
      secondary: _page('Other', trailing: [split.item('share')]),
    );
    expect(drawnGlassOf(tester), isNot(_groupsAt([124, 423])));
    expect(_middleOf(tester, 'share'), const Offset(903, 148));
    expect(find.byKey(const Key('trash')), findsNothing);
    await split.tap(tester, 'share');

    await split.pumpOn(
      tester,
      duoInner,
      secondary: Navigator(
        onGenerateRoute: (_) =>
            _route(_page('Stack', toolbar: [split.item('flag')])),
      ),
    );
    expect(find.byKey(const Key('share')), findsNothing);
    expect(_middleOf(tester, 'flag'), const Offset(903, 447));
    await split.tap(tester, 'flag');

    await split.pumpOn(tester, duoInner, secondary: const Text('Empty'));
    expect(find.byKey(const Key('flag')), findsNothing);
    expect(drawnGlassOf(tester), isNot(contains(_groupsAt([423]))));
    await tester.expectFramesRest();
  });

  testWidgets('the column has its buttons in the frame that lays the columns '
      'out, however they come to it', (tester) async {
    final split = _Split();
    for (final (secondary, bottom) in [
      (split.detail, 423.0),
      (
        Navigator(onGenerateRoute: (_) => _route(split.detail)),
        423.0,
      ),
      (
        Builder(
          builder: (_) => LayoutBuilder(builder: (_, _) => split.detail),
        ),
        423.0,
      ),
    ]) {
      duoInner.window.apply(tester);
      await tester.pumpWidget(
        duoApp(split.app(secondary: secondary), duoInner),
      );
      expect(drawnGlassOf(tester), _groupsAt([124, bottom]));
      await tester.settleMotion();
      expect(drawnGlassOf(tester), _groupsAt([124, bottom]));
      await tester.pumpWidget(const SizedBox());
    }
    await split.pumpOn(tester, duoCover);
    duoInner.window.apply(tester);
    await tester.pumpWidget(duoApp(split.app(), duoInner));
    expect(drawnGlassOf(tester), _groupsAt([124, 423]));
  });

  testWidgets('a page of another kind over the secondary takes the column with '
      'it', (tester) async {
    final stack = GlobalKey<NavigatorState>();
    final more = ValueNotifier(false);
    addTearDown(more.dispose);
    late final _Split split;
    split = _Split(
      secondary: Navigator(
        key: stack,
        onGenerateRoute: (_) => _route(
          ValueListenableBuilder(
            valueListenable: more,
            builder: (_, more, _) => _page(
              'Detail',
              trailing: [split.item('edit'), if (more) split.item('share')],
              toolbar: [split.item('trash')],
            ),
          ),
        ),
      ),
    );
    await split.pumpOn(tester, duoInner);
    List<Rect> groups() => [
      for (final rect in drawnGlassOf(tester))
        if (rect.left == 879 && rect.top < 483) rect,
    ];

    stack.currentState!.push(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF123456)),
      ),
    );
    await tester.settleMotion();
    expect(groups(), isEmpty);
    split.pressed.clear();
    await tester.tapAt(const Offset(903, 148));
    more.value = true;
    await tester.settleMotion();
    expect(groups(), isEmpty);
    expect(split.pressed, isEmpty);

    stack.currentState!.pop();
    await tester.settleMotion();
    expect(groups(), const [
      Rect.fromLTWH(879, 124, 48, 100),
      Rect.fromLTWH(879, 423, 48, 48),
    ]);
    await split.tap(tester, 'edit');
    await split.tap(tester, 'share');
  });

  testWidgets('a tab put away takes its split view with it, column and all', (
    tester,
  ) async {
    final split = _Split();
    await split.pumpOn(tester, duoInner);
    await tester.tapAt(_middleOf(tester, 'Two glyph'));
    await tester.settleMotion();
    expect(drawnGlassOf(tester), isNot(_groupsAt([124, 423])));
    expect(_middleOf(tester, 'Two item'), const Offset(903, 148));
    await split.tap(tester, 'Two item');
    await tester.tapAt(_middleOf(tester, 'One glyph'));
    await tester.settleMotion();
    expect(drawnGlassOf(tester), _groupsAt([124, 423]));
    await split.tap(tester, 'edit');
  });

  testWidgets('a screen reader reads the primary, the secondary and then the '
      'column', (tester) async {
    final semantics = tester.ensureSemantics();
    final split = _Split();
    await split.pumpOn(tester, duoInner);
    final read = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.label.isNotEmpty) node.label.split('\n').first,
    ];
    expect(
      read.where(
        const {'List', 'add', 'Detail', 'edit', 'trash', 'One'}.contains,
      ),
      ['List', 'add', 'Detail', 'edit', 'trash', 'One'],
    );
    semantics.dispose();
  });

  testWidgets('an app that turns the column off has its bars in their rows', (
    tester,
  ) async {
    final split = _Split(tabs: 0);
    await split.pumpOn(tester, duoInnerClassic);
    expect(_middleOf(tester, 'edit').dy, 48);
    await split.pumpOn(tester, duoInner);
    expect(drawnGlassOf(tester), _groupsAt([124, 597]));
    await split.pumpOn(tester, duoInnerClassic);
    expect(_middleOf(tester, 'edit').dy, 48);
    await split.tap(tester, 'edit');
    await split.tap(tester, 'trash');
  });
}
