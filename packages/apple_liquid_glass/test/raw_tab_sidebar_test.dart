import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _tabs = ['Today', 'Garden', 'Journal'];
const _plants = ['Ferns', 'Mosses', 'Palms'];

// A row of an app's own, with no glass and no style of the package.
class const _Row(final String name, final Set<WidgetState> states)
    extends StatefulWidget {
  @override
  State<_Row> createState() => _RowState();
}

class _RowState() extends State<_Row> {
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 40,
    width: double.infinity,
    child: Text(widget.name),
  );
}

class const _Top({super.key}) extends StatefulWidget {
  @override
  State<_Top> createState() => _TopState();
}

class _TopState() extends State<_Top> {
  double height = 50;

  void grow() => setState(() => height = 90);

  @override
  Widget build(BuildContext context) => SizedBox(height: height);
}

Widget _listed(
  BuildContext context,
  GlassTabSidebarDetails<String> details,
  List<Widget> rows,
) => details.rows(child: ListView(children: rows));

class const _Sidebar({
  final double width = 280,
  final double height = 600,
  final TextDirection direction = TextDirection.ltr,
  final Widget Function(
        BuildContext context,
        GlassTabSidebarDetails<String> details,
        List<Widget> rows,
      )
      layout =
      _listed,
  final bool opens = true,
  final List<String> off = const [],
  final List<GlassMenuEntry> menu = const [],
}) extends StatefulWidget {
  @override
  State<_Sidebar> createState() => _SidebarState();
}

class _SidebarState() extends State<_Sidebar> {
  final chosen = <String>[];
  String shown = 'Today';
  bool plants = true;
  int added = 0;
  int builds = 0;
  GlassTabSidebarDetails<String>? details;

  void close() => setState(() => plants = false);

  GlassTabSidebarEntry<String> _tab(String name) => .tab(
    id: name,
    semanticLabel: name,
    isSelected: name == shown,
    onPressed: widget.off.contains(name)
        ? null
        : () => setState(() {
            chosen.add(name);
            shown = name;
          }),
  );

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: widget.width,
      height: widget.height,
      child: Directionality(
        textDirection: widget.direction,
        child: RawGlassTabSidebar<String>(
          railWidth: 80,
          minWidth: 240,
          entries: [
            for (final name in _tabs) _tab(name),
            .header(
              id: 'Plants',
              semanticLabel: 'Plants',
              expanded: plants,
              onExpandedChanged: widget.opens
                  ? (open) => setState(() => plants = open)
                  : null,
            ),
            if (plants)
              for (final name in _plants) _tab(name),
            .action(
              id: 'New',
              semanticLabel: 'New',
              onPressed: () => setState(() => added++),
            ),
          ],
          builder: (context, details) {
            builds++;
            this.details = details;
            Widget row(String name) => details.row(
              name,
              child: widget.menu.isEmpty
                  ? _Row(name, const {})
                  : GlassContextMenu(
                      menuChildren: widget.menu,
                      child: _Row(name, const {}),
                    ),
            );
            return widget.layout(context, details, [
              for (final name in _tabs) row(name),
              row('Plants'),
              if (plants)
                for (final name in _plants) row(name),
              row('New'),
            ]);
          },
        ),
      ),
    ),
  );
}

Future<_SidebarState> _pump(WidgetTester tester, _Sidebar sidebar) async {
  await tester.pumpWidget(GlassTestApp(home: sidebar));
  await tester.pump();
  return tester.state(find.byType(_Sidebar));
}

Future<void> _tap(WidgetTester tester, String name) async {
  await tester.tapAt(tester.getCenter(find.text(name)));
  await tester.pump();
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

Set<WidgetState> _states(_SidebarState sidebar, String name) =>
    sidebar.details!.states(name).value;

SemanticsNode _semantics(String label) =>
    find.semantics.byLabel(label).evaluate().single;

// Where a screen reader finds the row, from the top of the window.
double _readAt(WidgetTester tester, String label) {
  final node = _semantics(label);
  var top = node.rect.topLeft;
  for (SemanticsNode? at = node; at != null; at = at.parent) {
    if (at.transform case final own?) {
      top = MatrixUtils.transformPoint(own, top);
    }
  }
  return top.dy / tester.view.devicePixelRatio;
}

void main() {
  testWidgets('a tap chooses a tab, runs an action, and opens and closes a '
      'group', (tester) async {
    final sidebar = await _pump(tester, const _Sidebar());

    await _tap(tester, 'Garden');
    expect(sidebar.shown, 'Garden');
    await _tap(tester, 'Garden');
    expect(sidebar.chosen, ['Garden', 'Garden'], reason: 'again too');
    await _tap(tester, 'New');
    expect(sidebar.added, 1);
    expect(sidebar.shown, 'Garden', reason: 'an action is no tab');
    await _tap(tester, 'Plants');
    expect(find.text('Ferns'), findsNothing);
    await _tap(tester, 'Plants');
    expect(find.text('Ferns'), findsOneWidget);
  });

  testWidgets('a row without a callback is disabled', (tester) async {
    final sidebar = await _pump(
      tester,
      const _Sidebar(off: ['Garden'], opens: false),
    );
    expect(_states(sidebar, 'Garden'), {WidgetState.disabled});
    expect(_states(sidebar, 'Plants'), {WidgetState.disabled});
    await _tap(tester, 'Garden');
    await _tap(tester, 'Plants');
    expect(sidebar.chosen, isEmpty);
    expect(find.text('Ferns'), findsOneWidget);
  });

  for (final (direction, opens, closes) in [
    (
      TextDirection.ltr,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowLeft,
    ),
    (
      TextDirection.rtl,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
    ),
  ]) {
    testWidgets('the arrow keys choose the tabs they come to, and leave a '
        'header and an action alone, ${direction.name}', (tester) async {
      final sidebar = await _pump(
        tester,
        _Sidebar(off: const ['Garden'], direction: direction),
      );
      await _press(tester, LogicalKeyboardKey.tab);
      expect(_states(sidebar, 'Today'), contains(WidgetState.focused));
      await _press(tester, LogicalKeyboardKey.arrowDown);
      expect(sidebar.chosen, ['Journal'], reason: 'past the disabled one');

      await _press(tester, LogicalKeyboardKey.arrowDown);
      expect(_states(sidebar, 'Plants'), contains(WidgetState.focused));
      expect(sidebar.plants, isTrue);
      await _press(tester, opens);
      expect(sidebar.plants, isTrue, reason: 'open already');
      await _press(tester, closes);
      expect(sidebar.plants, isFalse);
      await _press(tester, opens);
      expect(sidebar.plants, isTrue);
      await _press(tester, LogicalKeyboardKey.space);
      expect(sidebar.plants, isFalse);

      await _press(tester, LogicalKeyboardKey.end);
      expect(_states(sidebar, 'New'), contains(WidgetState.focused));
      expect(sidebar.added, 0);
      await _press(tester, LogicalKeyboardKey.enter);
      expect(sidebar.added, 1);
      await _press(tester, LogicalKeyboardKey.home);
      expect(sidebar.chosen, ['Journal', 'Today']);
    });
  }

  testWidgets('the focus of a tab its group hides goes to the header', (
    tester,
  ) async {
    final sidebar = await _pump(tester, const _Sidebar());
    await _press(tester, LogicalKeyboardKey.tab);
    for (var i = 0; i < 4; i++) {
      await _press(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(sidebar.shown, 'Ferns');
    sidebar.close();
    await tester.pump();
    await tester.pump();
    expect(_states(sidebar, 'Plants'), contains(WidgetState.focused));
  });

  testWidgets(
    'it stands open from its least width up, and closed on the rail',
    (
      tester,
    ) async {
      for (final (width, open) in [
        (60.0, 0.0),
        (80.0, 0.0),
        (160.0, 0.5),
        (240.0, 1.0),
        (400.0, 1.0),
      ]) {
        final sidebar = await _pump(tester, _Sidebar(width: width));
        expect(sidebar.details!.open, open, reason: '$width wide');
        expect(sidebar.details!.constraints.maxWidth, width);
      }
    },
  );

  testWidgets('a screen reader reads a tab as one of a choice, a header as one '
      'that expands, and an action as a button', (tester) async {
    final semantics = tester.ensureSemantics();
    final sidebar = await _pump(tester, const _Sidebar());

    expect(
      _semantics('Today'),
      isSemantics(
        label: 'Today',
        isButton: true,
        isSelected: true,
        isInMutuallyExclusiveGroup: true,
        hasTapAction: true,
      ),
    );
    expect(
      _semantics('Plants'),
      isSemantics(
        label: 'Plants',
        isButton: true,
        isHeader: true,
        isExpanded: true,
        hasTapAction: true,
      ),
    );
    final action = _semantics('New');
    expect(action, isSemantics(isButton: true, hasTapAction: true));
    expect(
      action.getSemanticsData().flagsCollection.isInMutuallyExclusiveGroup,
      isFalse,
    );
    tester.semantics.tap(find.semantics.byLabel('Journal'));
    await tester.pump();
    expect(sidebar.shown, 'Journal');
    semantics.dispose();
  });

  testWidgets('a screen reader finds a control of its own in a row', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    for (final alone in [true, false]) {
      await tester.pumpWidget(
        GlassTestApp(
          home: RawGlassTabSidebar<String>(
            railWidth: 80,
            minWidth: 240,
            entries: [
              .tab(id: 'Today', semanticLabel: 'Today', onPressed: () {}),
            ],
            builder: (context, details) => details.rows(
              child: details.row(
                'Today',
                excludeChildSemantics: alone,
                child: GlassButton(
                  semanticLabel: 'Share',
                  onPressed: () {},
                  child: const SizedBox.square(dimension: 20),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.semantics.byLabel('Today').evaluate(), hasLength(1));
      expect(
        find.semantics.byLabel('Share').evaluate(),
        hasLength(alone ? 0 : 1),
      );
    }
    semantics.dispose();
  });

  testWidgets("a menu around a row is the row's for the keys and a screen "
      'reader', (tester) async {
    final semantics = tester.ensureSemantics();
    final renamed = <int>[];
    await _pump(
      tester,
      _Sidebar(
        menu: [
          GlassMenuItem(
            onPressed: () => renamed.add(0),
            title: 'Rename',
          ),
        ],
      ),
    );
    await tester.pump();
    expect(
      _semantics('Garden').getSemanticsData().customSemanticsActionIds,
      hasLength(1),
    );
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.contextMenu);
    await tester.settleMotion();
    expect(find.text('Rename'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a row under the part of the sidebar that stays takes no touch '
      'there, and one the keys come to scrolls out from under it', (
    tester,
  ) async {
    final sidebar = await _pump(
      tester,
      _Sidebar(
        height: 170,
        layout: (context, details, rows) => details.rows(
          child: Column(
            children: [
              const SizedBox(height: 50),
              Expanded(child: ListView(children: rows)),
            ],
          ),
        ),
      ),
    );
    await tester.drag(find.text('Garden'), const Offset(0, -90));
    await tester.pump(const Duration(seconds: 1));
    final top = tester.getRect(find.text('Garden')).center;
    expect(top.dy, lessThan(50));
    await tester.tapAt(top);
    await tester.pump();
    expect(sidebar.chosen, isEmpty);

    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(sidebar.shown, 'Garden');
    await tester.pump();
    expect(tester.getTopLeft(find.text('Garden')).dy, greaterThanOrEqualTo(50));
  });

  testWidgets('the rows take their input where they come to stand when nothing '
      'of theirs is built', (tester) async {
    final semantics = tester.ensureSemantics();
    final top = GlobalKey<_TopState>();
    final sidebar = await _pump(
      tester,
      _Sidebar(
        layout: (context, details, rows) => details.rows(
          child: Column(
            children: [
              _Top(key: top),
              ...rows,
              const Spacer(),
            ],
          ),
        ),
      ),
    );
    final builds = sidebar.builds;
    expect(_readAt(tester, 'Garden'), 90);

    top.currentState!.grow();
    await tester.pump();
    await tester.pump();
    expect(tester.getTopLeft(find.text('Garden')).dy, 130);
    expect(_readAt(tester, 'Garden'), 130);
    expect(sidebar.builds, builds);
    semantics.dispose();
  });

  testWidgets('a row that slides takes a tap where it will stand', (
    tester,
  ) async {
    final sidebar = await _pump(
      tester,
      _Sidebar(
        layout: (context, details, rows) => details.rows(
          child: Align(
            alignment: Alignment.topLeft,
            child: MotionLayout(
              layoutBuilder: (context, children) =>
                  Column(mainAxisSize: MainAxisSize.min, children: children),
              children: rows,
            ),
          ),
        ),
      ),
    );
    final stood = tester.getCenter(find.text('New'));
    withSpring(Spring.smooth, sidebar.close);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(
      tester.getCenter(find.text('New')).dy,
      greaterThan(stood.dy - 60),
      reason: 'on its way',
    );
    await tester.tapAt(stood - const Offset(0, 120));
    await tester.pump();
    expect(sidebar.added, 1);
    await tester.settleMotion();
  });

  testWidgets('a row keeps its state as the builder stands it elsewhere', (
    tester,
  ) async {
    Widget columned(
      BuildContext context,
      GlassTabSidebarDetails<String> details,
      List<Widget> rows,
    ) => details.rows(child: Column(children: rows));

    await _pump(tester, const _Sidebar());
    State row() => tester.state(
      find.ancestor(of: find.text('Garden'), matching: find.byType(_Row)),
    );
    final before = row();
    await _pump(tester, _Sidebar(layout: columned));
    expect(row(), same(before));
  });

  testWidgets('the scroll of its rows stays in it', (tester) async {
    final heard = <Notification>[];
    await tester.pumpWidget(
      GlassTestApp(
        home: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            heard.add(notification);
            return false;
          },
          child: const _Sidebar(height: 120),
        ),
      ),
    );
    await tester.drag(find.text('Garden'), const Offset(0, -90));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getTopLeft(find.text('Garden')).dy, lessThan(0));
    expect(heard, isEmpty);
  });
}
