import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _names = ['One', 'Two', 'Three'];
const _selected = Color(0xFF0088FF);

// A control of three parts with a menu around each, between two buttons.
class const _Host(
  final Widget Function(
    int selected,
    ValueChanged<int> onSelected,
    Widget Function(int index, Widget shown) menu,
  )
  control,
) extends StatefulWidget {
  @override
  State<_Host> createState() => _HostState();
}

class _HostState() extends State<_Host> {
  int selected = 1;
  final chosen = <String>[];
  Set<int> _bare = {};
  void strip(Set<int> bare) => setState(() => _bare = bare);

  @override
  Widget build(BuildContext context) => Column(
    children: [
      GlassButton(onPressed: () {}, child: const Text('Before')),
      widget.control(
        selected,
        (index) => setState(() => selected = index),
        (index, shown) => GlassContextMenu(
          enabled: !_bare.contains(index),
          menuChildren: [
            GlassMenuItem(
              title: 'Mute ${_names[index]}',
              onPressed: () => chosen.add(_names[index]),
            ),
          ],
          child: shown,
        ),
      ),
      GlassButton(onPressed: () {}, child: const Text('After')),
    ],
  );
}

// A bar minimized into the circle [_circle].
class _Minimized(final Rect _circle) implements GlassSelectorCollapse {
  @override
  final MotionSelection<double> morph = MotionSelection(() => 1);

  @override
  MotionSelection<double>? get press => null;

  @override
  Rect circleIn(Size size) => _circle;

  @override
  bool get takesFinger => true;

  @override
  Listenable get takesFingerChanges => const AlwaysStoppedAnimation(0);

  @override
  void pressDown(double t, double x) {}

  @override
  bool pressMove(double t, double x) => false;

  @override
  void pressUp(double t) {}

  @override
  void pressCancel(double t) {}

  @override
  void activate() {}
}

Widget _selector(
  SelectorLayout layout, {
  GlassSelectorCollapse? collapse,
}) => _Host(
  (selected, onSelected, menu) => SizedBox(
    width: 330,
    child: RawGlassSelector(
      layout: layout,
      collapse: collapse,
      itemCount: 3,
      selectedIndex: selected,
      onChanged: onSelected,
      itemLabels: _names,
      itemBuilder: (context, item) => menu(
        item.index,
        SizedBox.expand(
          child: Center(
            child: Text(
              _names[item.index],
              style: item.states.contains(WidgetState.selected)
                  ? const TextStyle(color: _selected)
                  : null,
            ),
          ),
        ),
      ),
      builder: (context, details) => details.items(),
    ),
  ),
);

final _sidebar = _Host(
  (selected, onSelected, menu) => SizedBox(
    width: 330,
    height: 300,
    child: GlassTabSidebar(
      destinations: [
        for (final name in _names)
          GlassTabDestination(
            icon: const SizedBox.square(dimension: 24),
            label: Text(name),
          ),
      ],
      selectedIndex: selected,
      onDestinationSelected: onSelected,
      rowBuilder: (context, details) =>
          menu(details.index!, GlassTabSidebarRow(details: details)),
    ),
  ),
);

Future<_HostState> _pump(WidgetTester tester, Widget control) async {
  tester.view
    ..physicalSize = const Size(800, 900)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(GlassTestApp(home: control));
  await tester.settleMotion();
  return tester.state(find.byType(_Host));
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.settleMotion();
}

SemanticsNode _node(String name) =>
    find.semantics.byLabel(name).evaluate().first;

List<String?> _actionsOf(String name) => [
  for (final id
      in _node(name).getSemanticsData().customSemanticsActionIds ??
          const <int>[])
    CustomSemanticsAction.getAction(id)?.label,
];

void main() {
  const right = LogicalKeyboardKey.arrowRight;
  const down = LogicalKeyboardKey.arrowDown;
  for (final (what, control, next) in [
    ('a tab bar', _selector(const TabBarSelectorLayout()), right),
    (
      'a segmented control',
      _selector(const SegmentedSelectorLayout()),
      right,
    ),
    ('a sidebar with rows of an app', _sidebar, down),
  ]) {
    group('the menus around the parts of $what', () {
      testWidgets('are no Tab stops of their own', (tester) async {
        await _pump(tester, control);
        final stops = <String>[];
        for (var i = 0; i < 4; i++) {
          await _key(tester, LogicalKeyboardKey.tab);
          final box = primaryFocus!.rect;
          stops.add(
            ['Before', ..._names, 'After'].firstWhere(
              (name) => box.contains(tester.getCenter(find.text(name).first)),
            ),
          );
        }
        expect(stops, ['Before', 'Two', 'After', 'Before']);
      });

      testWidgets('open by the context menu key on the focused one', (
        tester,
      ) async {
        final host = await _pump(tester, control);
        await _key(tester, LogicalKeyboardKey.tab);
        await _key(tester, LogicalKeyboardKey.tab);
        final stop = primaryFocus;
        await _key(tester, LogicalKeyboardKey.contextMenu);
        expect(find.text('Mute Two'), findsOneWidget);
        await tester.tap(find.text('Mute Two'));
        await tester.settleMotion();
        expect(host.chosen, ['Two']);
        expect(primaryFocus, stop);

        await _key(tester, next);
        expect(host.selected, 2);
        await _key(tester, LogicalKeyboardKey.contextMenu);
        expect(find.text('Mute Three'), findsOneWidget);
      });

      testWidgets('are actions of the part for a screen reader', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final host = await _pump(tester, control);
        for (final name in _names) {
          expect(_actionsOf(name), ['Mute $name']);
        }
        tester.semantics.customAction(
          find.semantics.byLabel('Three'),
          const CustomSemanticsAction(label: 'Mute Three'),
        );
        await tester.settleMotion();
        expect(host.chosen, ['Three']);
        expect(host.selected, 1);

        tester.semantics.longPress(find.semantics.byLabel('Three'));
        await tester.settleMotion();
        expect(find.text('Mute Three'), findsOneWidget);
        await tester.tap(find.text('Mute Three'));
        await tester.settleMotion();

        host.strip({2});
        await tester.pump();
        await tester.pump();
        expect(_actionsOf('Three'), isEmpty);
        expect(
          _node('Three')
              .getSemanticsData()
              .hasAction(SemanticsAction.longPress),
          isFalse,
        );
        expect(_actionsOf('Two'), ['Mute Two']);
        semantics.dispose();
      });

      testWidgets('open under a finger that holds, and leave a tap alone', (
        tester,
      ) async {
        final host = await _pump(tester, control);
        final three = find.text('Three').first;
        await tester.longPress(three);
        await tester.settleMotion();
        expect(find.text('Mute Three'), findsOneWidget);
        await tester.tap(find.text('Mute Three'));
        await tester.settleMotion();
        expect(host.chosen, ['Three']);

        await tester.tap(find.text('One').first);
        await tester.settleMotion();
        expect(host.selected, 0);
        expect(find.text('Mute One'), findsNothing);
      });

      testWidgets('build again only as an action comes or goes', (
        tester,
      ) async {
        await _pump(tester, control);
        expect(tester.binding.hasScheduledFrame, isFalse);
      });
    });
  }

  for (final (what, layout) in const [
    ('a tab', TabBarSelectorLayout()),
    ('a segment', SegmentedSelectorLayout()),
  ]) {
    testWidgets('$what held in its lens grows and goes as it is seen', (
      tester,
    ) async {
      await _pump(tester, _selector(layout));
      final two = find.text('Two', skipOffstage: false);
      expect(two, findsNWidgets(2));
      List<double> widths() => [
        for (final text in two.evaluate())
          MatrixUtils.transformRect(
            (text.renderObject! as RenderBox).getTransformTo(null),
            Offset.zero & text.size!,
          ).width,
      ];
      final atRest = widths().first;

      final finger = await tester.startGesture(tester.getCenter(two.first));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 50));
      for (final width in widths()) {
        expect(width, greaterThan(atRest));
      }

      await tester.pump(const Duration(seconds: 1));
      await finger.up();
      await tester.settleMotion();
      expect(find.text('Mute Two'), findsOneWidget);
      final shown = [
        for (final text in two.evaluate())
          if (_isPainted(text.renderObject!)) text.widget as Text,
      ];
      expect(shown.single.style?.color, _selected);
    });
  }

  testWidgets('the circle of a minimized bar opens the menu of the tab it '
      'shows', (tester) async {
    const circle = Rect.fromLTWH(0, 7, 48, 48);
    await _pump(
      tester,
      _selector(
        const TabBarSelectorLayout(spans: true),
        collapse: _Minimized(circle),
      ),
    );
    final bar = tester.getTopLeft(find.byType(RawGlassSelector));
    await tester.longPressAt(bar + circle.center);
    await tester.settleMotion();
    expect(find.text('Mute Two'), findsOneWidget);
    expect(find.text('Mute One'), findsNothing);
  });

  testWidgets('a menu a second build holds too leaves its controller to the '
      'first', (tester) async {
    final controller = GlassMenuController();
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassContextMenu(
          menuChildren: [GlassMenuItem(title: 'Mute', onPressed: () {})],
          child: Row(
            children: [
              const Text('Ann'),
              GlassMenuAnchor(
                controller: controller,
                menuChildren: [GlassMenuItem(title: 'Call', onPressed: () {})],
                child: const Text('More'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.longPress(find.text('Ann'));
    await tester.settleMotion();
    await tester.tap(find.text('Mute'));
    await tester.settleMotion();

    controller.open();
    await tester.settleMotion();
    expect(find.text('Call'), findsOneWidget);
  });
}

bool _isPainted(RenderObject object) {
  for (RenderObject? at = object; at != null; at = at.parent) {
    if (at.parent case final RenderBox box when at is RenderBox) {
      if (!box.paintsChild(at)) return false;
    }
  }
  return true;
}
