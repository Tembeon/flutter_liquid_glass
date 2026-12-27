// A sheet closed as the next one is shown from the same sheet, or shown over
// it while it stands: the lower sheet draws under both until the first is
// gone, so nothing of it moves, darkens or comes back at once.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Sheet() {
  final controller = GlassSheetController();
  final content = GlobalKey();

  void show(BuildContext context, GlassSheetDetent detent) {
    unawaited(
      showGlassSheet<void>(
        context: context,
        controller: controller,
        detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
        initialDetent: detent,
        builder: (_) => SizedBox.expand(key: content),
      ),
    );
  }

  BuildContext get context => content.currentContext!;

  RenderObject _box() {
    var node = context.findRenderObject()!;
    while (node.runtimeType.toString() != '_RenderSheetBox') {
      node = node.parent!;
    }
    return node;
  }

  Rect drawn() {
    final box = context.findRenderObject()! as RenderBox;
    return MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
  }

  bool get hides => paintsNothing.matches(_box(), <Object?, Object?>{});

  double cover() {
    var cover = 0.0;
    final read = paints
      ..everything((method, arguments) {
        if (method == #drawRect) {
          final color = (arguments[1] as Paint).color;
          if (color.r == 0) cover = color.a;
        }
        return true;
      });
    (read as Matcher).matches(_box(), <Object?, Object?>{});
    return cover;
  }
}

Future<_Sheet> _lower(WidgetTester tester, GlassSheetDetent detent) async {
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    GlassTestApp(navigatorKey: navigator, home: const SizedBox()),
  );
  final lower = _Sheet()..show(navigator.currentContext!, detent);
  await tester.settleMotion();
  return lower;
}

void main() {
  for (final window in [GlassTestWindows.iPhone, GlassTestWindows.iPadPro11]) {
    for (final frames in const [1, 4, 12, 24]) {
      testWidgets('a docked sheet neither jumps nor lights up as the next '
          'sheet is shown $frames frames after the last one is closed, '
          '${window.name}', (tester) async {
        window.apply(tester);
        final lower = await _lower(tester, GlassSheetDetent.large);
        final first = _Sheet()..show(lower.context, GlassSheetDetent.large);
        await tester.settleMotion();
        final pressed = lower.drawn();
        expect(lower.cover(), moreOrLessEquals(0.12, epsilon: 1e-6));

        var last = (pressed, lower.cover());
        Future<void> step(String at) async {
          await tester.pump(glassPumpStep);
          final now = (lower.drawn(), lower.cover());
          expect(
            (now.$1.left - last.$1.left).abs(),
            lessThan(3),
            reason: 'its left edge, $at',
          );
          expect(
            (now.$2 - last.$2).abs(),
            lessThan(0.03),
            reason: 'its cover, $at',
          );
          last = now;
        }

        Navigator.of(first.context).pop();
        for (var frame = 0; frame < frames; frame++) {
          await step('frame $frame of the first one leaving');
        }
        final next = _Sheet()..show(lower.context, GlassSheetDetent.large);
        for (var frame = 0; frame < 90; frame++) {
          await step('frame $frame of the next one');
        }
        await tester.settleMotion();
        expect(first.content.currentContext, isNull);
        expect(next.drawn(), isNotNull);
        expect(lower.drawn(), rectMoreOrLessEquals(pressed, epsilon: 0.01));
        expect(lower.cover(), moreOrLessEquals(0.12, epsilon: 1e-6));

        Navigator.of(next.context).pop();
        await tester.settleMotion();
        expect(lower.drawn().left, 0);
        expect(lower.cover(), 0);
      });
    }
  }

  testWidgets('the middle one of three sheets stands still while the lowest '
      'docks and undocks under it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final lowest = await _lower(tester, GlassSheetDetent.medium);
    final middle = _Sheet()..show(lowest.context, GlassSheetDetent.large);
    await tester.settleMotion();
    _Sheet().show(middle.context, GlassSheetDetent.large);
    await tester.settleMotion();
    final stands = middle.drawn();
    for (final detent in [GlassSheetDetent.large, GlassSheetDetent.medium]) {
      lowest.controller.animateTo(detent);
      for (var frame = 0; frame < 120; frame++) {
        await tester.pump(glassPumpStep);
        expect(
          middle.drawn().topLeft,
          offsetMoreOrLessEquals(stands.topLeft, epsilon: 0.1),
          reason: 'frame $frame on the way to $detent',
        );
      }
      await tester.settleMotion();
    }
  });

  testWidgets('a floating sheet two are shown from hides until both have left '
      'it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final lower = await _lower(tester, GlassSheetDetent.medium);
    final first = _Sheet()..show(lower.context, GlassSheetDetent.medium);
    await tester.settleMotion();
    expect(lower.hides, isTrue);

    final second = _Sheet()..show(lower.context, GlassSheetDetent.medium);
    for (var frame = 0; frame < 90; frame++) {
      await tester.pump(glassPumpStep);
      expect(lower.hides, isTrue, reason: 'frame $frame of the second one');
    }
    Navigator.of(second.context).pop();
    await tester.settleMotion();
    expect(lower.hides, isTrue, reason: 'the first one still stands');

    Navigator.of(first.context).pop();
    await tester.pump(glassPumpStep);
    await tester.pump(glassPumpStep);
    expect(lower.hides, isFalse);
    await tester.settleMotion();
    expect(lower.cover(), 0);
  });
}
