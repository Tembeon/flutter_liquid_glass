// A sheet on iPhone Duo stands in the window as a card that hangs from its
// bottom edge short of its sides, where UIKit's page sheet does. The frames
// are ours, measured on the iOS 27.2 simulator (fold and sheets passports).
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _low = GlassSheetDetent.height(70);
const _medium = GlassSheetDetent.medium;
const _large = GlassSheetDetent.large;

const _column = GlassBarColumn(
  side: GlassBarColumnSide.right,
  reservedWidth: 84,
);

/// A window of the Duo as its scope reports it.
typedef _Pose = ({
  GlassTestWindow window,
  GlassBarColumn column,
  List<Rect> occlusions,
});

const _Pose _cover = (
  window: GlassTestWindows.duoCover,
  column: _column,
  occlusions: [Rect.fromLTWH(382, 0, 84, 174)],
);
const _Pose _coverClassic = (
  window: GlassTestWindows.duoCoverClassic,
  column: GlassBarColumn.none,
  occlusions: [Rect.fromLTWH(266, 0, 200, 82)],
);
const _Pose _inner = (
  window: GlassTestWindows.duoInner,
  column: _column,
  occlusions: [Rect.fromLTWH(867, 0, 84, 124)],
);
const _Pose _innerPortrait = (
  window: GlassTestWindows.duoInnerPortrait,
  column: GlassBarColumn.none,
  occlusions: [Rect.fromLTWH(525, 0, 144, 82)],
);
const _Pose _halfOpen = (
  window: GlassTestWindows.duoInnerHalfOpen,
  column: _column,
  occlusions: [Rect.fromLTWH(867, 0, 84, 124)],
);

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
  _Pose pose, {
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
        occlusions: pose.occlusions,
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
        (_cover, _low, _at(28, 586.22, 410, 63.78)),
        (_cover, _medium, _at(8, 280, 450, 390)),
        (_cover, _large, _at(8, 8, 450, 670)),
        (_coverClassic, _large, _at(8, 82, 450, 596)),
        (_inner, _medium, _at(149, 276, 653, 385)),
        (_inner, _large, _at(149, 8, 653, 661)),
        (_innerPortrait, _large, _at(8, 82, 653, 869)),
        (_halfOpen, _large, _at(8, 8, 459.5, 661)),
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
      await _present(tester, _inner, initial: _large, sizing: sizing);
      expect(sheetRect(tester), _at(149, 8, 653, 661));
      final content = tester.element(find.byKey(sheetContentKey));
      expect(GlassEnvironment.of(content).horizontalSizeClass, width);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('its content has the width of the card and no safe area at its '
      "sides, where the window's column takes one", (tester) async {
    for (final (pose, width) in [(_cover, 450.0), (_inner, 653.0)]) {
      await _present(tester, pose, initial: _large);
      final media = MediaQuery.of(tester.element(find.byKey(sheetContentKey)));
      expect(media.size.width, width);
      expect(media.padding, const EdgeInsets.only(bottom: 34));
      expect(media.viewPadding, const EdgeInsets.only(bottom: 34));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('half open, its content keeps out of the band at the crease', (
    tester,
  ) async {
    await _present(tester, _halfOpen, initial: _large);
    final content = tester.element(find.byKey(sheetContentKey));
    final media = MediaQuery.of(content);
    expect(media.size.width, 459.5);
    expect(sheetRect(tester).right - media.padding.right, 455.5);
    expect(media.padding.left, 0);
    expect(GlassEnvironment.of(content).isRegularWidth, isTrue);
  });

  testWidgets('its corners are its own: 40, the bottom ones 47 in the corners '
      'of the display, and square once it docks', (tester) async {
    for (final (pose, floating) in [(_cover, 47.0), (_inner, 40.0)]) {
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

  testWidgets('it rises straight up, with no way in from the side', (
    tester,
  ) async {
    await _present(tester, _cover, initial: _low);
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
    await _present(tester, _inner, undimmed: _large);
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
    await _present(tester, _inner, initial: _large);
    expect(tester.getRect(pageDims), const Rect.fromLTWH(0, 0, 951, 669));
    await tester.tapAt(const Offset(40, 300));
    await tester.settleMotion();
    expect(find.byKey(sheetContentKey), findsNothing);
  });

  testWidgets('one stacked on a docked one leaves a band of it above', (
    tester,
  ) async {
    late BuildContext first;
    await _present(
      tester,
      _inner,
      initial: _large,
      builder: (context) {
        first = context;
        return const SizedBox.expand(key: Key('first'));
      },
    );
    unawaited(showGlassSheet<void>(context: first, builder: sheetContent));
    await tester.settleMotion();
    final below = tester.getRect(find.byKey(const Key('first')));
    final above = sheetRect(tester);
    expect(above.top, greaterThan(below.top + 8));
    expect(above.left, 149);
    expect(above.width, 653);
    expect(below.center.dx, moreOrLessEquals(above.center.dx));
  });
}
