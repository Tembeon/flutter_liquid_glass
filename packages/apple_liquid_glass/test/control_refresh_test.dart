import 'dart:io';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conformance/harness.dart';
import 'conformance/registry.dart';
import 'support/api_listing.dart';
import 'support/changed_controls.dart';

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
        expect(reason, isNull, reason: name);
      }
    });
  }

  // An app's developer changes one value in the code and reloads.
  for (final MapEntry(key: name, value: control) in changedControls.entries) {
    testWidgets('$name: a parameter changed on screen is as built there at '
        'once', (tester) async {
      phone.apply(tester);
      final semantics = tester.ensureSemantics();
      final wrong = <String>[];
      for (final MapEntry(key: parameter, value: changed)
          in control.changed.entries) {
        final differences = await unlikeNew(
          tester,
          control.first,
          changed,
          mustShow: true,
          reach: switch (control.reach) {
            final reach? => () => reach(tester),
            null => null,
          },
        );
        wrong.addAll([
          for (final difference in differences) '$parameter, $difference',
        ]);
      }
      expect(wrong, isEmpty);
      semantics.dispose();
    });
  }

  // A hot reload changes what a function does, and not the function.
  for (final MapEntry(key: name, value: (child, reach))
      in editedBuilders.entries) {
    testWidgets('$name: new code in it shows after a hot reload', (
      tester,
    ) async {
      phone.apply(tester);
      final semantics = tester.ensureSemantics();
      expect(
        await editedUnlikeNew(
          tester,
          child,
          editBuilders,
          reach: reach == null ? null : () => reach(tester),
        ),
        isEmpty,
      );
      semantics.dispose();
    });
  }

  for (final MapEntry(key: name, value: (child, reach))
      in editedBuilders.entries) {
    if (closedByMistake.containsKey(name)) continue;
    testWidgets('$name: a mistake in it goes with the save that mends it', (
      tester,
    ) async {
      phone.apply(tester);
      final semantics = tester.ensureSemantics();
      expect(
        await mendedUnlikeNew(
          tester,
          child,
          breakBuilders,
          reach: reach == null ? null : () => reach(tester),
        ),
        isEmpty,
      );
      semantics.dispose();
    });
  }

  test('every parameter of these controls is changed, or shows nothing', () {
    for (final declaration in readApiListing(
      File('test/api/public_api.txt').readAsStringSync(),
    )) {
      final control = changedControls[declaration.name];
      if (control == null || declaration.byReference) continue;
      // A raw core draws what its builder makes.
      if (declaration.name!.startsWith('Raw')) continue;
      final constructor = declaration.members.firstWhere(
        (member) => member.first.trim().startsWith(
          'const ${declaration.name}(',
        ),
      );
      final parameters = {
        for (final line in constructor.skip(1))
          ?RegExp(r'(\w+)(?: = \.\.\.)?,$').firstMatch(line)?.group(1),
      }..remove('key');
      expect(
        {
          for (final name in control.changed.keys) name.split('.').first,
          ...control.unseen,
        },
        containsAll(parameters),
        reason: declaration.name,
      );
    }
  });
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

    final read = readSemantics(tester);
    final drawn = await screenshot(tester);
    await hotReload(tester);
    expect(readSemantics(tester), read, reason: '$way, semantics');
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
