// A menu that shows as the window takes another size: nothing flies across the
// screen, the menu stands beside its source in the new window at once and
// closes there, as one that opened in that window.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _entries = [
  for (var i = 0; i < 4; i++) GlassMenuItem(title: 'Row $i', onPressed: () {}),
];

Widget _held(double width) => GlassContextMenu(
  menuChildren: _entries,
  child: SizedBox(
    key: const Key('source'),
    width: width,
    height: 90,
    child: const ColoredBox(color: Color(0xFF2060C0)),
  ),
);

final Map<String, ({Widget page, bool holds})> _scenes = {
  'a button in the page': (
    holds: false,
    page: GlassPageScaffold(
      child: Align(
        alignment: const Alignment(0.8, -0.4),
        child: GlassMenuAnchor(
          menuChildren: _entries,
          builder: (_, controller, _) => GlassButton(
            key: const Key('source'),
            onPressed: controller.open,
            child: const Text('Menu'),
          ),
        ),
      ),
    ),
  ),
  'a button of the bar': (
    holds: false,
    page: GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        trailing: [
          GlassBarItem(
            icon: const SizedBox.square(key: Key('source'), dimension: 22),
            semanticLabel: 'Menu',
            menuChildren: _entries,
          ),
          GlassBarItem(
            icon: const SizedBox.square(dimension: 22),
            semanticLabel: 'Other',
            onPressed: () {},
          ),
        ],
      ),
      child: const SizedBox.expand(),
    ),
  ),
  'a held view': (
    holds: true,
    page: GlassPageScaffold(
      child: Align(alignment: const Alignment(0.7, 0.5), child: _held(140)),
    ),
  ),
  'a held view as wide as the page': (
    holds: true,
    page: GlassPageScaffold(
      child: Align(
        alignment: const Alignment(0, -0.3),
        child: _held(double.infinity),
      ),
    ),
  ),
};

/// What [window] is but for a point of its height: it has the menu stand where
/// it does in [window].
GlassTestWindow _almost(GlassTestWindow window) => GlassTestWindow(
  'almost ${window.name}',
  size: window.size + const Offset(0, 1),
  padding: window.padding,
);

final _number = RegExp(r'-?\d+\.\d+');

/// The lines of [drawn] that [other] has no like of, to a point and a hundredth
/// of an opacity.
List<String> _unlike(List<String> drawn, List<String> other) {
  List<double> numbers(String line) => [
    for (final match in _number.allMatches(line)) double.parse(match[0]!),
  ];
  bool alike(String a, String b) {
    if (a.replaceAll(_number, '#') != b.replaceAll(_number, '#')) return false;
    final to = numbers(b);
    return numbers(
      a,
    ).indexed.every((each) => (each.$2 - to[each.$1]).abs() <= 1);
  }

  return [
    for (final line in drawn)
      if (!other.any((each) => alike(line, each))) line,
  ];
}

void main() {
  /// What is drawn in each frame from the step of the window on, which comes
  /// [frames] after the menu was asked for, or that long after it began to
  /// close.
  Future<List<List<String>>> drawnAfter(
    WidgetTester tester, {
    required ({Widget page, bool holds}) scene,
    required GlassTestWindow from,
    required GlassTestWindow to,
    required int frames,
    required bool closing,
    required bool reduced,
  }) async {
    from.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: MotionTraitsOverride(
          reduceMotion: reduced,
          prefersCrossFade: reduced,
          child: scene.page,
        ),
      ),
    );
    await tester.settleMotion();
    final source = find.byKey(const Key('source'));
    if (scene.holds) {
      await tester.longPress(source);
    } else {
      await tester.tap(source);
    }
    if (closing) {
      await tester.settleMotion();
      await tester.tapAt(const Offset(4, 300));
    }
    await tester.pumpMotionFrames(frames);
    to.apply(tester);
    final probe = GlassContinuityProbe(tester);
    final drawn = <List<String>>[];
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(glassPumpStep);
      probe.sample();
      drawn.add([...probe.drawn]);
    }
    await tester.pumpWidget(const SizedBox());
    return drawn;
  }

  for (final MapEntry(key: name, value: scene) in _scenes.entries) {
    for (final (from, to) in const [
      (GlassTestWindows.iPhone, GlassTestWindows.iPhoneLandscape),
      (GlassTestWindows.iPhoneLandscape, GlassTestWindows.iPhone),
    ]) {
      for (final reduced in [false, true]) {
        testWidgets(
          'the menu of $name stands and closes in a window that turned from '
          '${from.name} as in one it opened in'
          '${reduced ? ', under Reduce Motion' : ''}',
          (tester) async {
            for (final (frames, closing) in const [
              (8, false),
              (14, false),
              (60, false),
              (4, true),
              (10, true),
            ]) {
              final [turned, opened] = [
                for (final window in [from, _almost(to)])
                  await drawnAfter(
                    tester,
                    scene: scene,
                    from: window,
                    to: to,
                    frames: frames,
                    closing: closing,
                    reduced: reduced,
                  ),
              ];
              for (final (frame, drawn) in turned.indexed) {
                expect(
                  [
                    for (final line in _unlike(opened[frame], drawn))
                      'missing: $line',
                    for (final line in _unlike(drawn, opened[frame]))
                      'other: $line',
                  ],
                  isEmpty,
                  reason:
                      'turned $frames frames after the '
                      '${closing ? 'close' : 'tap'}, frame $frame',
                );
              }
            }
          },
          variant: TargetPlatformVariant.only(TargetPlatform.iOS),
        );
      }
    }
  }

  for (final holds in [false, true]) {
    for (final closing in [false, true]) {
      testWidgets(
        'the ${closing ? 'closing' : 'open'} menu of a '
        '${holds ? 'held view' : 'button'} that the new window has no place '
        'for ends',
        (tester) async {
          GlassTestWindows.iPhone.apply(tester);
          final source = holds
              ? _held(140)
              : GlassMenuAnchor(
                  menuChildren: _entries,
                  builder: (_, controller, _) => GlassButton(
                    key: const Key('source'),
                    onPressed: controller.open,
                    child: const Text('Menu'),
                  ),
                );
          await tester.pumpWidget(
            GlassTestApp(
              home: LayoutBuilder(
                builder: (_, room) => room.maxWidth > 600
                    ? const SizedBox.expand()
                    : Center(child: source),
              ),
            ),
          );
          await tester.settleMotion();
          final at = find.byKey(const Key('source'));
          holds ? await tester.longPress(at) : await tester.tap(at);
          await tester.settleMotion();
          expect(find.text('Row 0'), findsOneWidget);
          if (closing) {
            await tester.tapAt(const Offset(4, 300));
            await tester.pumpMotionFrames(4);
          }
          GlassTestWindows.iPhoneLandscape.apply(tester);
          await tester.settleMotion();
          expect(find.text('Row 0'), findsNothing);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );
    }
  }
}
