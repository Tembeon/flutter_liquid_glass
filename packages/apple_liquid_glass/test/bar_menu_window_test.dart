// A menu of a button that a new size of the window takes out of its bar: the
// menu closes into the capsule that stays, which has the button no longer, and
// comes from nowhere outside the window.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _marked = Color(0xFFFF0000);

// The frames a menu takes to close into its capsule.
const _closes = 26;

GlassBarItem _item(int i) => GlassBarItem(
  icon: SizedBox.square(
    key: Key('i$i'),
    dimension: 22,
    child: i == 7 ? const ColoredBox(color: _marked) : null,
  ),
  semanticLabel: 'Item $i',
  menuChildren: [GlassMenuItem(title: 'Row of $i', onPressed: () {})],
);

/// Where the glass of the bar and its menu is drawn, by [probe]'s last sample.
List<Rect> _glass(GlassContinuityProbe probe) {
  final place = RegExp(r'\): ([\d.-]+), ([\d.-]+), ([\d.]+) x ([\d.]+) ');
  return [
    for (final line in probe.drawn)
      if (line.startsWith('fill (RenderFlatGlass'))
        if (place.firstMatch(line) case final match?)
          Rect.fromLTWH(
            double.parse(match[1]!),
            double.parse(match[2]!),
            double.parse(match[3]!),
            double.parse(match[4]!),
          ),
  ];
}

/// How much of what [goes] of the bar is drawn, by [probe]'s last sample.
double _shown(GlassContinuityProbe probe, String goes) => [
  for (final line in probe.drawn)
    if (line.contains(goes))
      double.parse(RegExp(r'opacity ([\d.]+)').firstMatch(line)!.group(1)!),
].fold(0, (sum, opacity) => sum + opacity);

void main() {
  final cases = {
    'the overflow button of a phone that turns on its side': (
      from: GlassTestWindows.iPhone,
      to: GlassTestWindows.iPhoneLandscape,
      opens: () => find.bySemanticsLabel('More'),
      goes: '_MoreGlyph',
    ),
    'an item that goes into the overflow menu of a phone that stands up': (
      from: GlassTestWindows.iPhoneLandscape,
      to: GlassTestWindows.iPhone,
      opens: () => find.byKey(const Key('i7')),
      goes: 'color 1.00 0.00 0.00',
    ),
  };

  for (final MapEntry(key: name, value: turn) in cases.entries) {
    for (final reduced in [false, true]) {
      testWidgets(
        'the menu of $name draws it no longer, and closes into '
        'its capsule'
        '${reduced ? ', under Reduce Motion' : ''}',
        (tester) async {
          turn.from.apply(tester);
          await tester.pumpWidget(
            GlassTestApp(
              home: MotionTraitsOverride(
                reduceMotion: reduced,
                prefersCrossFade: reduced,
                child: GlassPageScaffold(
                  navigationBar: GlassNavigationBar(
                    title: const Text('Page'),
                    trailing: [for (var i = 0; i < 8; i++) _item(i)],
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          );
          for (final frames in [0, 4, 8, 12, 16, 24, 60]) {
            turn.from.apply(tester);
            await tester.settleMotion();
            final probe = GlassContinuityProbe(tester)..sample();
            expect(_shown(probe, turn.goes), greaterThan(0));
            await tester.tap(turn.opens());
            await tester.pumpMotionFrames(frames);
            turn.to.apply(tester);
            final glass = <List<Rect>>[];
            for (var frame = 0; frame < 90; frame++) {
              await tester.pump(glassPumpStep);
              probe.sample();
              expect(
                _shown(probe, turn.goes),
                0,
                reason: 'turned after $frames frames, frame $frame',
              );
              glass.add(_glass(probe));
            }
            // Its shadow reaches past it.
            final window = (Offset.zero & turn.to.size).inflate(2);
            for (final (frame, rects) in glass.indexed) {
              for (final rect in rects) {
                expect(
                  window.expandToInclude(rect),
                  window,
                  reason: 'turned after $frames frames, frame $frame',
                );
              }
            }
            // Its glass fades where it stands.
            if (reduced) continue;
            final capsule = glass.last
                .reduce((all, each) => all.expandToInclude(each))
                .inflate(16);
            for (final (frame, rects) in glass.indexed.skip(_closes)) {
              for (final rect in rects) {
                expect(
                  capsule.expandToInclude(rect),
                  capsule,
                  reason: 'turned after $frames frames, frame $frame',
                );
              }
            }
          }
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );
    }
  }
}
