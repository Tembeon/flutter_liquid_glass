// A page's bars whose window, items, search and keyboard change at random,
// each change cutting into the one before it. Whatever led there, at rest the
// bars stand as those of a page built in that state: every item where it is
// laid out, its glass around it.
//
// A failure names its seed and lists the changes. To run more of them:
// --dart-define=BAR_SEEDS=200, from another seed with BAR_FROM.
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conformance/harness.dart' show globalRect, semanticsNodes;

const _seeds = int.fromEnvironment('BAR_SEEDS', defaultValue: 12);
const _from = int.fromEnvironment('BAR_FROM');

// The walks that found a capsule drawn in halves and an island asked for its
// body as it left.
const _found = [59, 157];
const _steps = 20;

const _names = ['share', 'edit', 'more', 'add', 'trash', 'flag'];

/// Everything the bars of the page are laid out from.
final class _State(final math.Random random) {
  Size size = const Size(402, 874);
  double keyboard = 0;
  bool rtl = false;
  bool open = false;
  bool titled = true;
  double text = 1;
  List<String> leading = const ['share'];
  List<String> trailing = const ['edit', 'Done'];
  // The toolbar's items, null among them for a flexible space. An item takes
  // the glass of its key wherever it is, so no two on the screen share one.
  List<String?> tools = const ['add 2', 'search', 'flag 3'];

  List<String> _some(int most) => [
    for (final name in ([..._names]..shuffle(random)).take(
      random.nextInt(most + 1),
    ))
      random.nextInt(4) == 0 ? name.toUpperCase() : name,
  ];

  String change() {
    switch (random.nextInt(12)) {
      case < 3:
        size = Size(320.0 + random.nextInt(480), 500.0 + random.nextInt(400));
        return 'a window of $size';
      case 3:
        size = size.flipped;
        return 'turned to $size';
      case < 6:
        keyboard = random.nextBool() ? 0 : 200.0 + random.nextInt(140);
        return 'a keyboard of $keyboard';
      case < 8:
        open = !open;
        return open ? 'the search opens' : 'the search closes';
      case 8:
        rtl = !rtl;
        return 'right to left: $rtl';
      case 9:
        text = random.nextBool() ? 1 : 1.3;
        return 'text at $text';
      case 10:
        titled = !titled;
        leading = _some(2);
        trailing = _some(3);
        return 'a navigation bar of $leading, $trailing, titled $titled';
      case _:
        tools = [
          for (final name in _some(3)) '$name 2',
          if (random.nextBool()) null,
          'search',
          if (random.nextBool()) null,
          for (final name in _some(2)) '$name 3',
        ];
        return 'a toolbar of $tools';
    }
  }
}

GlassBarItem _item(String name) => name == name.toUpperCase()
    ? GlassBarItem(key: ValueKey(name), label: Text(name), onPressed: () {})
    : GlassBarItem(
        key: ValueKey(name),
        icon: const SizedBox.square(dimension: 22),
        semanticLabel: name,
        onPressed: () {},
      );

Widget _app(_State state, GlassSearchController controller) => GlassTestApp(
  home: Directionality(
    textDirection: state.rtl ? TextDirection.rtl : TextDirection.ltr,
    child: GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: state.titled ? const Text('Title') : null,
        leading: [for (final name in state.leading) _item(name)],
        trailing: [for (final name in state.trailing) _item(name)],
      ),
      toolbar: GlassToolbar(
        items: [
          for (final name in state.tools)
            switch (name) {
              null => const GlassBarSpacer.flexible(),
              'search' => GlassBarItem.search(controller: controller),
              final name => _item(name),
            },
        ],
      ),
      child: const SizedBox.expand(),
    ),
  ),
);

String _at(Rect rect) => [
  rect.left,
  rect.top,
  rect.right,
  rect.bottom,
].map((side) => (side + 0.0).toStringAsFixed(1)).join(' ');

// Every glass body that shows and every item, where they stand.
List<String> _screen(WidgetTester tester) {
  final glass = [
    for (final container in tester.probeGlassContainers())
      for (final body in container.bodies)
        if (body.isShown && !body.rect.isEmpty) body,
  ];
  return [
    for (final body in glass)
      'glass ${body.opacity.toStringAsFixed(2)}, ${_at(body.scaledRect)}',
    for (final node in semanticsNodes(tester))
      if (node.label.isNotEmpty && !node.isInvisible)
        '${node.label}, ${_at(globalRect(tester, node))}',
  ]..sort();
}

void main() {
  for (final seed in {
    for (var i = 0; i < _seeds; i++) _from + i,
    ..._found,
  }) {
    testWidgets('random walk $seed of a page\'s bars rests as bars built '
        'there', (tester) async {
      final state = _State(math.Random(seed));
      final controller = GlassSearchController();
      addTearDown(controller.dispose);
      Future<void> show() async {
        GlassTestWindow(
          'window',
          size: state.size,
          padding: const EdgeInsets.only(top: 62, bottom: 34),
          devicePixelRatio: 3,
        ).apply(tester);
        tester.setGlassKeyboardInset(state.keyboard);
        tester.platformDispatcher.textScaleFactorTestValue = state.text;
        if (state.open != controller.isOpen) {
          state.open ? controller.openView() : controller.closeView();
        }
        await tester.pumpWidget(_app(state, controller));
      }

      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await show();
      await tester.settleMotion();
      final log = <String>[];
      for (var step = 0; step < _steps; step++) {
        for (var n = state.random.nextInt(3); n >= 0; n--) {
          log.add(state.change());
        }
        await show();
        final frames = const [0, 1, 2, 5, 14, 40, 200][state.random.nextInt(7)];
        for (var i = 0; i < frames; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        log.add('  $frames frames');
        if (state.random.nextInt(5) != 0) continue;
        await tester.settleMotion();
        log.add('  rest');
        final walked = _screen(tester);
        // The same state from nothing, in a page of its own.
        await tester.pumpWidget(const SizedBox());
        controller.closeView();
        await show();
        await tester.settleMotion();
        expect(
          walked,
          _screen(tester),
          reason: 'seed $seed\n${log.join('\n')}',
        );
        expect(tester.takeException(), isNull);
        log.clear();
      }
    });
  }
}
