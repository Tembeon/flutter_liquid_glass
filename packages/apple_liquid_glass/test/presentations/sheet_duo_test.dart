// A sheet on iPhone Duo stands in the window as a card that hangs from its
// bottom edge short of its sides, where UIKit's page sheet does. The frames
// are ours, measured on the iOS 27.2 simulator (fold and sheets passports) and,
// the capsules, the stacks, the medium detent in portrait and the finger's
// paths, on iOS 27.3's.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/bar_items.dart';
import '../support/duo_poses.dart';
import 'support.dart';

const _low = GlassSheetDetent.height(70);
const _medium = GlassSheetDetent.medium;
const _large = GlassSheetDetent.large;

late GlassSheetBackgroundDetails _background;

Widget _keptBackground(
  BuildContext context,
  GlassSheetBackgroundDetails details,
) {
  _background = details;
  return const ColoredBox(color: Color(0xFF30C060));
}

Future<void> _present(
  WidgetTester tester,
  DuoPose pose, {
  List<GlassSheetDetent> detents = const [_low, _medium, _large],
  GlassSheetDetent initial = _medium,
  GlassSheetDetent? undimmed,
  GlassSheetSizing sizing = GlassSheetSizing.page,
  GlassSheetStyle? style,
  WidgetBuilder builder = sheetContent,
  TextDirection direction = TextDirection.ltr,
}) async {
  pose.window.apply(tester);
  await tester.pumpWidget(
    GlassTestApp(
      textDirection: direction,
      builder: (context, page) => GlassEnvironmentOverride(
        barColumn: pose.column,
        occlusions: [?pose.cluster],
        child: page!,
      ),
      home: sheetOpener(
        (context) => showGlassSheet<void>(
          context: context,
          builder: builder,
          detents: detents,
          initialDetent: initial,
          largestUndimmedDetent: undimmed,
          sizing: sizing,
          style: style,
        ),
      ),
    ),
  );
  await tester.tap(find.text('present'));
  await tester.settleMotion();
}

Widget _list(BuildContext context) => ListView(
  key: sheetContentKey,
  children: [
    for (var i = 0; i < 40; i++) SizedBox(height: 50, child: Text('row $i')),
  ],
);

Matcher _at(double left, double top, double width, double height) =>
    rectMoreOrLessEquals(
      Rect.fromLTWH(left, top, width, height),
      epsilon: 0.2,
    );

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('it is the window less 8 at each side, at most 653 wide, in '
        'the middle, ${direction.name}', (tester) async {
      for (final (pose, detent, rest) in [
        (duoCover, _low, _at(28, 586.22, 410, 63.78)),
        (duoCover, _medium, _at(8, 280, 450, 390)),
        (duoCover, _large, _at(8, 8, 450, 670)),
        (duoCoverClassic, _large, _at(8, 82, 450, 596)),
        (duoInner, _low, _at(149, 571, 653, 70)),
        (duoInner, _medium, _at(149, 276, 653, 385)),
        (duoInner, _large, _at(149, 8, 653, 661)),
        (duoInnerPortrait, _low, _at(28, 857.3, 613, 65.7)),
        (duoInnerPortrait, _medium, _at(8, 487.5, 653, 455.5)),
        (duoInnerPortrait, _large, _at(8, 82, 653, 869)),
        (duoInnerHalfOpen, _low, _at(28, 577.1, 419.5, 63.9)),
        (duoInnerHalfOpen, _medium, _at(8, 276, 459.5, 385)),
        (duoInnerHalfOpen, _large, _at(8, 8, 459.5, 661)),
      ]) {
        await _present(tester, pose, initial: detent, direction: direction);
        expect(sheetRect(tester), rest, reason: '${pose.window} at $detent');
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets('a form sheet is the same card there, its content compact '
      "across; a page sheet's is as its window", (tester) async {
    for (final (sizing, width) in [
      (GlassSheetSizing.page, GlassSizeClass.regular),
      (GlassSheetSizing.form, GlassSizeClass.compact),
    ]) {
      await _present(tester, duoInner, initial: _large, sizing: sizing);
      expect(sheetRect(tester), _at(149, 8, 653, 661));
      final content = tester.element(find.byKey(sheetContentKey));
      expect(GlassEnvironment.of(content).horizontalSizeClass, width);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('its content has the width of the card, and at its sides no safe '
      "area but what the window's column takes of the card", (tester) async {
    for (final (pose, width, column) in [
      (duoCover, 450.0, 76.0),
      (duoCoverClassic, 450.0, 0.0),
      (duoInner, 653.0, 0.0),
    ]) {
      await _present(tester, pose, initial: _large);
      final media = MediaQuery.of(tester.element(find.byKey(sheetContentKey)));
      expect(media.size.width, width);
      expect(media.padding, EdgeInsets.only(right: column, bottom: 34));
      expect(media.viewPadding, EdgeInsets.only(right: column, bottom: 34));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('half open, it ends before the crease and its content has all of '
      'its width', (tester) async {
    await _present(tester, duoInnerHalfOpen, initial: _large);
    final content = tester.element(find.byKey(sheetContentKey));
    final media = MediaQuery.of(content);
    expect(media.size.width, 459.5);
    expect(sheetRect(tester).right, 467.5);
    expect(media.padding, const EdgeInsets.only(bottom: 34));
    expect(GlassEnvironment.of(content).isRegularWidth, isTrue);
  });

  testWidgets(
    'the 48 points of glass of a button in its bar stand 16 in from '
    'its sides',
    (tester) async {
      for (final pose in [
        duoCoverClassic,
        duoInner,
        duoInnerPortrait,
        duoInnerHalfOpen,
      ]) {
        for (final direction in TextDirection.values) {
          await _present(
            tester,
            pose,
            direction: direction,
            builder: (context) => GlassPageScaffold(
              key: sheetContentKey,
              navigationBar: GlassNavigationBar(
                title: const Text('Sheet'),
                leading: [barIcon('close')],
                trailing: [barIcon('done')],
              ),
              child: const SizedBox.expand(),
            ),
          );
          final sheet = sheetRect(tester);
          final [left, right] = [
            for (final name in ['close', 'done'])
              tester.getCenter(find.byKey(Key(name))).dx,
          ]..sort();
          final reason = '${pose.window}, ${direction.name}';
          expect(left - 24 - sheet.left, 16, reason: reason);
          expect(sheet.right - right - 24, 16, reason: reason);
          await tester.pumpWidget(const SizedBox());
        }
      }
    },
  );

  testWidgets('its corners are its own: 40, the bottom ones 47 in the corners '
      'of the display, and square once it docks', (tester) async {
    for (final (pose, floating) in [(duoCover, 47.0), (duoInner, 40.0)]) {
      await _present(
        tester,
        pose,
        style: const GlassSheetStyle(backgroundBuilder: _keptBackground),
      );
      LiquidRoundedSuperellipse shape() =>
          _background.frame.value.shape as LiquidRoundedSuperellipse;
      expect(shape().topRadius, 40);
      expect(shape().bottomRadius, floating);
      sheetOf(tester).animateTo(_large);
      await tester.settleMotion();
      expect(shape().topRadius, 40);
      expect(shape().bottomRadius, 0);
      await tester.pumpWidget(const SizedBox());
    }
  });

  for (final list in [false, true]) {
    final inside = list ? 'with a list inside' : 'with nothing to scroll';
    testWidgets("a finger that holds it $inside has it where iOS's stands", (
      tester,
    ) async {
      for (final (from, down, goes) in [
        (_medium, -108.0, -100.2),
        (_medium, -188.0, -181.3),
        (_large, 104.0, 91.5),
        (_large, 224.0, 208.0),
        (_medium, 272.0, 254.9),
      ]) {
        await _present(
          tester,
          duoCover,
          initial: from,
          builder: list ? _list : sheetContent,
        );
        final rest = sheetRect(tester);
        final start = Offset(rest.center.dx, rest.top + 200);
        final finger = await tester.startGesture(start);
        var at = Duration.zero;
        for (var i = 1; i <= 20; i++) {
          await finger.moveTo(
            start.translate(0, down * i / 20),
            timeStamp: at += glassPumpStep,
          );
          await tester.pump(glassPumpStep);
        }
        await tester.pumpFrames(
          tester.widget(find.byType(GlassTestApp)),
          const Duration(milliseconds: 600),
        );
        expect(
          sheetRect(tester).top - rest.top,
          moreOrLessEquals(goes, epsilon: 1),
          reason: '$down from $from',
        );
        await finger.up(timeStamp: at);
        await tester.settleMotion();
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a flick takes it up from its low detent to the medium one '
        '$inside', (tester) async {
      await _present(
        tester,
        duoCover,
        initial: _low,
        builder: list ? _list : sheetContent,
      );
      final start = sheetRect(tester).center;
      final finger = await tester.startGesture(start);
      for (final (at, up) in const [
        (83, 23.0),
        (100, 51.0),
        (117, 80.0),
        (133, 104.0),
        (150, 112.0),
      ]) {
        await finger.moveTo(
          start.translate(0, -up),
          timeStamp: Duration(milliseconds: at),
        );
        await tester.pump(glassPumpStep);
      }
      await finger.up(timeStamp: const Duration(milliseconds: 150));
      await tester.settleMotion();
      expect(sheetOf(tester).detent, _medium);
    });
  }

  testWidgets('it rises straight up, with no way in from the side', (
    tester,
  ) async {
    await _present(tester, duoCover, initial: _low);
    Navigator.of(tester.element(find.byKey(sheetContentKey))).pop();
    await tester.settleMotion();
    await tester.tap(find.text('present'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(glassPumpStep);
      if (find.byKey(sheetContentKey).evaluate().isEmpty) continue;
      expect(sheetRect(tester).left, moreOrLessEquals(28, epsilon: 0.01));
    }
    await tester.settleMotion();
  });

  testWidgets('a finger beside the card does not pick it up, one above it '
      'does', (tester) async {
    await _present(tester, duoInner, undimmed: _large);
    final rest = sheetRect(tester);
    Future<double> pull(double x) async {
      final finger = await tester.startGesture(Offset(x, rest.top - 100));
      for (var y = rest.top - 80; y <= rest.top + 120; y += 20) {
        await finger.moveTo(Offset(x, y));
        await tester.pump(glassPumpStep);
      }
      final top = sheetRect(tester).top;
      await finger.up();
      await tester.settleMotion();
      sheetOf(tester).animateTo(_medium);
      await tester.settleMotion();
      return top;
    }

    expect(await pull(rest.left - 60), moreOrLessEquals(rest.top));
    expect(await pull(rest.center.dx), greaterThan(rest.top + 80));
  });

  testWidgets('the page dims under all of it, beside the card too', (
    tester,
  ) async {
    await _present(tester, duoInner, initial: _large);
    expect(tester.getRect(pageDims), const Rect.fromLTWH(0, 0, 951, 669));
    await tester.tapAt(const Offset(40, 300));
    await tester.settleMotion();
    expect(find.byKey(sheetContentKey), findsNothing);
  });

  testWidgets('one stacked on a docked one leaves a band of it above and '
      'presses it 16 points in at each side', (tester) async {
    for (final (pose, upper, lower) in [
      (duoCover, _at(8, 18, 450, 660), _at(24, 8, 418, 622.4)),
      (duoInner, _at(149, 28, 653, 641), _at(165, 8, 621, 628.6)),
      (duoInnerPortrait, _at(8, 102, 653, 849), _at(24, 82, 621, 826.4)),
      (duoInnerHalfOpen, _at(8, 28, 459.5, 641), _at(24, 8, 427.5, 615)),
    ]) {
      late BuildContext first;
      await _present(
        tester,
        pose,
        initial: _large,
        builder: (context) {
          first = context;
          return const SizedBox.expand(key: Key('first'));
        },
      );
      unawaited(showGlassSheet<void>(context: first, builder: sheetContent));
      await tester.settleMotion();
      expect(sheetRect(tester), upper, reason: '${pose.window}');
      expect(
        tester.getRect(find.byKey(const Key('first'))),
        lower,
        reason: '${pose.window}',
      );
      await tester.pumpWidget(const SizedBox());
    }
  });
}
