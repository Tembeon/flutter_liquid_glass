import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the conformance registry has no entry for, since it is no control by
/// itself: things that are dragged, lists to select in, what opens beside the
/// text or under a finger.
final class const AccessibilityScene(
  /// Builds the page.
  final Widget Function() page, {

  /// Brings the page to where it is looked at, such as a thing in the hand.
  final Future<void> Function(WidgetTester tester)? enter,

  /// Ends what [enter] began.
  final Future<void> Function(WidgetTester tester)? leave,
});

const _plants = ['Fern', 'Snake plant', 'Peace lily'];

const _rename = KeyShortcut(LogicalKeyboardKey.keyR, command: true);

Widget _tile(String name) => ConstrainedBox(
  constraints: const BoxConstraints(minHeight: 48, minWidth: 88),
  child: Center(widthFactor: 1, heightFactor: 1, child: Text(name)),
);

GlassSliverListSection _section(List<String> ids, {GlassListDrag? drag}) =>
    GlassSliverListSection(
      ids: ids,
      itemCount: ids.length,
      itemBuilder: (context, i) => GlassListRow(
        title: Text(ids[i]),
        subtitle: const Text('In the kitchen'),
        onPressed: () {},
      ),
      drag: drag,
    );

Widget _lists() => CustomScrollView(
  slivers: [
    for (final (name, ids) in [
      ('Water today', _plants),
      ('Done', const <String>['Cactus']),
    ])
      _section(
        ids,
        drag: GlassListDrag<String>(semanticLabel: name, onDrop: (_) {}),
      ),
  ],
);

Widget _grid() => SingleChildScrollView(
  child: Column(
    children: [
      MotionDragLayout<String>(
        items: _plants,
        semanticLabel: 'Tray',
        itemBuilder: (context, name) => _tile(name),
        layoutBuilder: (context, children) =>
            Wrap(spacing: 8, runSpacing: 8, children: children),
        onDrop: (_) {},
      ),
      MotionDropTarget<String>(
        semanticLabel: 'Compost',
        onDrop: (_) {},
        child: _tile('Compost'),
      ),
    ],
  ),
);

TestGesture? _finger;

Future<void> _lift(WidgetTester tester) async {
  final finger = _finger = await tester.startGesture(
    tester.getCenter(find.text(_plants.first)),
  );
  await tester.pumpMotionFrames(80);
  await finger.moveBy(const Offset(12, 40));
  await tester.settleMotion();
}

Future<void> _let(WidgetTester tester) async {
  await _finger?.up();
  _finger = null;
  await tester.settleMotion();
}

class const _Selected() extends StatefulWidget {
  @override
  State<_Selected> createState() => _SelectedState();
}

class _SelectedState() extends State<_Selected> {
  final _selection = GlassListSelectionController<String>({_plants[1]});

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassListContextMenu<String>(
    menuBuilder: (context, ids) => [
      GlassMenuItem(title: 'Rename', shortcut: _rename, onPressed: () {}),
    ],
    child: GlassListSelection<String>(
      controller: _selection,
      ids: _plants,
      autofocus: true,
      labelOf: (id) => id,
      onPrimaryAction: (_) {},
      child: CustomScrollView(slivers: [_section(_plants)]),
    ),
  );
}

/// The scenes, by name.
final Map<String, AccessibilityScene> accessibilityScenes = {
  'lists to drag between': const AccessibilityScene(_lists),
  'a list row in the hand': const AccessibilityScene(
    _lists,
    enter: _lift,
    leave: _let,
  ),
  'a grid to drag in': const AccessibilityScene(_grid),
  'a tile in the hand': const AccessibilityScene(
    _grid,
    enter: _lift,
    leave: _let,
  ),
  'a list to select in': AccessibilityScene(
    _Selected.new,
    enter: (tester) async {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.settleMotion();
    },
  ),
  'a keyboard bar with its panel': AccessibilityScene(
    () => GlassPageScaffold(
      resizeToAvoidBottomInset: false,
      navigationBar: const GlassNavigationBar(title: Text('Note')),
      child: GlassKeyboardBar(
        onPanelDismissed: () {},
        panel: SingleChildScrollView(
          child: Column(
            children: [
              for (final style in ['Title', 'Body'])
                GlassButton(onPressed: () {}, child: Text(style)),
            ],
          ),
        ),
        bar: GlassButton(onPressed: () {}, child: const Text('Styles')),
        child: ListView(children: const [GlassTextField(autofocus: true)]),
      ),
    ),
  ),
  'a menu whose items have keys': AccessibilityScene(
    () => Center(
      child: GlassMenuAnchor(
        menuChildren: [
          GlassMenuItem(
            title: 'Rename',
            subtitle: 'Everywhere',
            shortcut: _rename,
            onPressed: () {},
          ),
          const GlassMenuItem(title: 'Move', shortcut: _rename),
        ],
        builder: (context, controller, _) => GlassButton(
          onPressed: controller.open,
          child: const Text('Edit'),
        ),
      ),
    ),
    enter: (tester) async {
      await tester.tap(find.text('Edit'));
      await tester.settleMotion();
    },
  ),
  'a bar button under its tooltip': AccessibilityScene(
    () => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('Plants'),
        trailing: [
          GlassBarItem(
            tooltip: 'Rename the plant everywhere it is named',
            shortcut: _rename,
            onPressed: () {},
            icon: const SizedBox(key: ValueKey('glyph'), width: 20, height: 20),
          ),
        ],
      ),
      child: const SizedBox.expand(),
    ),
    enter: (tester) async {
      final mouse = _finger = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(
        tester.getCenter(find.byKey(const ValueKey('glyph'))),
      );
      await tester.pump();
      await tester.pumpMotionFrames(80);
      expect(find.textContaining('everywhere it is'), findsOneWidget);
    },
    leave: (tester) async {
      await _finger?.removePointer();
      _finger = null;
    },
  ),
  'a loupe over a chart': AccessibilityScene(
    () => Center(
      child: GlassLoupe(
        at: const AlwaysStoppedAnimation(Offset(40, 40)),
        open: const AlwaysStoppedAnimation(1),
        child: Semantics(
          label: 'Rain, 12 mm on Monday',
          child: const SizedBox(width: 280, height: 160),
        ),
      ),
    ),
  ),
  'a page pulled half open': AccessibilityScene(
    () {
      final source = MotionSource(debugLabel: 'mini');
      return Align(
        alignment: Alignment.bottomCenter,
        child: GlassZoomSource(
          source: source,
          pullToOpen: AxisDirection.up,
          openRoute: () => GlassPageRoute<void>(
            source: source,
            builder: (_) => const GlassPageScaffold(
              navigationBar: GlassNavigationBar(title: Text('Ranunculus')),
              child: Center(child: Text('Playing')),
            ),
          ),
          child: _tile(_plants.first),
        ),
      );
    },
    enter: (tester) async {
      final finger = _finger = await tester.startGesture(
        tester.getCenter(find.text(_plants.first)),
      );
      for (var i = 0; i < 12; i++) {
        await finger.moveBy(const Offset(0, -20));
        await tester.pump(glassPumpStep);
      }
      await tester.settleMotion();
      expect(find.text('Playing'), findsOneWidget);
    },
    leave: _let,
  ),
};
