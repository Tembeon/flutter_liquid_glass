// A sheet and one stacked on it while the window resizes and turns, the
// keyboard comes and goes, and the app sets other detents and picks among
// them, each cutting into the one before. Whatever led there, at rest each
// sheet stands as one opened in that state: its frame, the detents' heights,
// its corners, its dimming, and the media its content reads.
//
// A form sheet is a card in some windows and no part of a stack there: whether
// one sheet stacks on another follows the window too.
//
// A failure names its seed and lists the changes. To run more of them:
// --dart-define=SHEET_SEEDS=200, from another seed with FROM.
import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/walk_from.dart';
import 'support.dart' show pageDimOpacities;

const _seeds = int.fromEnvironment('SHEET_SEEDS', defaultValue: 16);
const _steps = 24;

const _windows = [
  GlassTestWindows.iPhone,
  GlassTestWindows.iPhoneLandscape,
  GlassTestWindows.duoInner,
  GlassTestWindows.duoInnerHalfOpen,
  GlassTestWindows.iPadFull,
  GlassTestWindows.iPadWindowSmallest,
  GlassTestWindows.iPadWindowShortRegular,
];

const _detents = [
  [GlassSheetDetent.medium, GlassSheetDetent.large],
  [GlassSheetDetent.medium],
  [GlassSheetDetent.large],
  [GlassSheetDetent.height(120), GlassSheetDetent.medium],
  [GlassSheetDetent.height(200), GlassSheetDetent.fraction(0.7)],
  [GlassSheetDetent.fitted, GlassSheetDetent.large],
  [GlassSheetDetent.fitted],
];

/// One sheet of the walk, as the app last asked it to be.
final class _Sheet(
  final String name, {
  required var List<GlassSheetDetent> detents,
  required final GlassSheetSizing sizing,
  required final GlassSheetPlacement placement,
}) {
  late GlassSheetDetent wanted = detents.first;
  GlassSheetDetent? undimmed;
  GlassSheetController controller = GlassSheetController();
  Key content = UniqueKey();

  void open(BuildContext context) {
    controller = GlassSheetController();
    content = UniqueKey();
    unawaited(
      showGlassSheet<void>(
        context: context,
        controller: controller,
        detents: detents,
        initialDetent: wanted,
        largestUndimmedDetent: undimmed,
        sizing: sizing,
        placement: placement,
        builder: (_) => SizedBox(
          key: content,
          height: 260,
          child: Align(alignment: Alignment.topLeft, child: Text(name)),
        ),
      ),
    );
  }

  List<String> stands(WidgetTester tester) {
    final element = tester.element(find.byKey(content, skipOffstage: false));
    final media = MediaQuery.of(element);
    final motion = element
        .findAncestorWidgetOfExactType<RawGlassSheet>()!
        .motion;
    String n(double value) => (value + 0.0).toStringAsFixed(1);
    final at = tester.getRect(find.byKey(content, skipOffstage: false));
    final Rect(:left, :top, :right, :bottom) = controller.rect.value!;
    final corners = motion.borderRadius;
    return [
      '$name: ${controller.detent}',
      'drawn at ${[left, top, right, bottom].map(n)}',
      'at ${[at.left, at.top, at.right, at.bottom].map(n)}',
      'heights ${motion.heights.map(n)}, ${n(motion.height)} high',
      'dock ${n(motion.dock)}, fill ${n(motion.fill)}',
      'dimming ${n(motion.dimming)}',
      'corners ${[corners.topLeft, corners.topRight].map((of) => n(of.x))}, '
          '${[corners.bottomLeft, corners.bottomRight].map((of) => n(of.x))}',
      'media ${media.size}, ${media.padding}, ${media.viewPadding}',
      'keyboard ${n(media.viewInsets.bottom)}',
      '${GlassEnvironment.of(element).horizontalSizeClass}',
      '${GlassEnvironment.of(element).verticalSizeClass}',
    ];
  }
}

void main() {
  for (var seed = walkFrom; seed < walkFrom + _seeds; seed++) {
    testWidgets('random walk $seed of sheets in their window rests as sheets '
        'opened there', (tester) async {
      final random = math.Random(seed);
      T one<T>(List<T> of) => of[random.nextInt(of.length)];
      var navigator = GlobalKey<NavigatorState>();
      final log = <String>[];

      final stacked = random.nextBool();
      final sheets = [
        for (final name in ['first', if (stacked) 'second'])
          _Sheet(
            name,
            detents: one(_detents),
            sizing: one(GlassSheetSizing.values),
            placement: one(GlassSheetPlacement.values),
          ),
      ];
      var keyboard = 0.0;
      // Whether the app moved a sheet since the keyboard last rose, which
      // raises a sheet to its largest detent as it opens or as it comes.
      var movedOver = false;
      // Whether a frame has shown the window without a keyboard since it last
      // had one: one that comes back sooner never went, for a sheet.
      var sawNone = true;
      var window = one(_windows);
      void apply() {
        window.apply(tester);
        tester.setGlassKeyboardInset(keyboard);
      }

      Future<void> open() async {
        navigator = GlobalKey();
        await tester.pumpWidget(
          GlassTestApp(
            key: UniqueKey(),
            navigatorKey: navigator,
            home: const SizedBox.expand(),
          ),
        );
        var context = navigator.currentContext!;
        for (final sheet in sheets) {
          sheet.open(context);
          await tester.settleMotion();
          context = tester.element(
            find.byKey(sheet.content, skipOffstage: false),
          );
        }
      }

      List<String> stand() => [
        for (final sheet in sheets) ...sheet.stands(tester),
        'page dims ${pageDimOpacities(tester).where((dim) => dim > 0)}',
      ];

      apply();
      log.add(window.name);
      for (final sheet in sheets) {
        log.add(
          '${sheet.name} of ${sheet.detents}, ${sheet.sizing.name}, '
          '${sheet.placement.name}',
        );
      }
      await open();
      for (var step = 0; step < _steps; step++) {
        final sheet = one(sheets);
        switch (random.nextInt(9)) {
          case < 3:
            window = one(_windows);
            apply();
            log.add(window.name);
          case < 5:
            keyboard = keyboard > 0 ? 0 : one([216.0, 336.0]);
            if (sawNone) movedOver = false;
            apply();
            log.add('a keyboard of $keyboard');
          case < 7:
            final detents = one(_detents);
            movedOver = true;
            sheet.controller.setDetents(detents);
            sheet.detents = detents;
            if (!detents.contains(sheet.wanted)) {
              sheet.wanted = sheet.controller.detent;
            }
            log.add('${sheet.name} of $detents');
          case _:
            final to = one(sheet.detents);
            movedOver = true;
            sheet.controller.animateTo(to);
            if (sheet.controller.detent == to) sheet.wanted = to;
            log.add('${sheet.name} to $to');
        }
        final frames = one(const [0, 1, 2, 5, 14, 40]);
        for (var i = 0; i < frames; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        if (frames > 0) sawNone = keyboard == 0;
        log.add('  $frames frames');
        expect(tester.takeException(), isNull, reason: log.join('\n'));
        if (random.nextInt(4) != 0) continue;
        if (movedOver && keyboard > 0) {
          keyboard = 0;
          apply();
          log.add('no keyboard');
        }
        await tester.settleMotion();
        sawNone = keyboard == 0;
        log.add('  rest');
        final walked = stand();
        await open();
        expect(walked, stand(), reason: 'seed $seed\n${log.join('\n')}');
      }
    });
  }
}
