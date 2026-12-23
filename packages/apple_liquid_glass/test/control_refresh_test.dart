import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conformance/harness.dart';
import 'conformance/registry.dart';

/// Where a control stands: what the system and the app set around it.
final class const _Place({
  final GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
  final double textScale = 1,
  final TextDirection direction = TextDirection.ltr,
  final bool enabled = true,
  final Size size = const Size(402, 874),
});

const _home = _Place();

const Map<String, _Place> _places = {
  'dark, elevated': _Place(
    traits: GlassTraitsOverrideData(
      brightness: Brightness.dark,
      interfaceLevel: GlassInterfaceLevel.elevated,
    ),
  ),
  'every accessibility setting': _Place(
    traits: GlassTraitsOverrideData(
      highContrast: true,
      boldText: true,
      onOffSwitchLabels: true,
      reduceMotion: true,
      reduceTransparency: true,
      showBorders: true,
      reduceHighlighting: true,
    ),
  ),
  'large text, right to left': _Place(
    textScale: 2,
    direction: TextDirection.rtl,
  ),
  'disabled': _Place(enabled: false),
  'a regular window': _Place(size: Size(1366, 1024)),
};

/// What fails today: the bars of a glass page moved by the traits around it
/// leave the semantics tree. Remove the lines with the bug.
const _moved = 'semantics.parentDataDirt';
const _known = {
  'GlassPageRoute': _moved,
  'GlassPageRoute.zoom': _moved,
  'GlassSplitView.stacked': _moved,
};

void main() {
  // What a control shows after a change is what it would show built, laid out,
  // painted and read anew, as a hot reload does: a value it caches and does
  // not drop, a repaint it does not ask for and a State it loses all show as a
  // difference.
  for (final entry in registry) {
    if (entry.id.startsWith('reference.')) continue;
    // It turns on its own, and shows another spoke in every frame.
    if (entry.id == 'GlassActivityIndicator') continue;
    testWidgets('${entry.id} follows its place, and a refresh changes '
        'nothing', (tester) async {
      for (final MapEntry(key: name, value: place) in _places.entries) {
        if (!place.enabled && !entry.canDisable) continue;
        final reason = await guarded(
          tester,
          () => _goAndCome(tester, entry, name, place),
        );
        final known = _known[entry.id];
        expect(
          reason,
          known == null ? isNull : anyOf(isNull, contains(known)),
          reason: name,
        );
      }
    });
  }
}

Future<void> _goAndCome(
  WidgetTester tester,
  Entry entry,
  String name,
  _Place place,
) async {
  final probe = Probe();
  Future<void> go(_Place place) async {
    phone.apply(tester);
    tester.view.physicalSize = place.size * tester.view.devicePixelRatio;
    await tester.pumpWidget(
      app(
        entry,
        probe,
        enabled: place.enabled,
        direction: place.direction,
        textScale: place.textScale,
        wrap: (child) => GlassTraitsOverride(data: place.traits, child: child),
      ),
    );
    await tester.pumpMotionFrames(30);
  }

  await go(_home);
  for (final (way, to) in [(name, place), ('back from $name', _home)]) {
    final before = _states(tester);
    await go(to);
    expect(_lost(before, _states(tester)), isEmpty, reason: way);

    final read = _read(tester);
    final drawn = await screenshot(tester);
    tester.binding.buildOwner!.reassemble(tester.binding.rootElement!);
    for (final view in tester.binding.renderViews) {
      view.reassemble();
    }
    await tester.pump();
    expect(_read(tester), read, reason: '$way, semantics');
    expect(
      differs(drawn, await screenshot(tester)),
      isFalse,
      reason: '$way, pixels',
    );
  }
}

Map<Type, List<State>> _states(WidgetTester tester) {
  final states = <Type, List<State>>{};
  for (final element in tester.allElements) {
    if (element case StatefulElement(:final state)) {
      (states[state.runtimeType] ??= []).add(state);
    }
  }
  return states;
}

/// The kinds of State that were built anew: there are as many as before, and
/// not the ones there were.
List<Type> _lost(
  Map<Type, List<State>> before,
  Map<Type, List<State>> after,
) => [
  for (final MapEntry(key: type, value: were) in before.entries)
    if (after[type] case final now?
        when now.length >= were.length &&
            were.any((was) => !now.any((state) => identical(state, was))))
      type,
];

List<String> _read(WidgetTester tester) {
  final lines = <String>[];
  void visit(SemanticsNode node, Matrix4 outer) {
    final at = switch (node.transform) {
      final transform? => outer.multiplied(transform),
      null => outer,
    };
    final Rect(:left, :top, :right, :bottom) = MatrixUtils.transformRect(
      at,
      node.rect,
    );
    final data = node.getSemanticsData();
    lines.add(
      '${[left, top, right, bottom].map((x) => x.toStringAsFixed(1))} '
      '${data.label} ${data.value} ${data.actions}',
    );
    for (final child in node.debugListChildrenInOrder(
      DebugSemanticsDumpOrder.traversalOrder,
    )) {
      visit(child, at);
    }
  }

  final owner = tester.binding.renderViews.first.owner!.semanticsOwner!;
  visit(owner.rootSemanticsNode!, Matrix4.identity());
  return lines;
}
