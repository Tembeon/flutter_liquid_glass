import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart' show GlassKeyboardReading;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _desktop = GlassTestWindow(
  'Desktop window 1280 x 800',
  size: Size(1280, 800),
  devicePixelRatio: 2,
);

const _iPad = GlassTestWindows.iPadPro11;

/// The card an iPad Pro 11 inch in portrait shows, [height] tall.
Rect _cardOf(double height, {double width = 580}) => Rect.fromCenter(
  center: _iPad.size.center(Offset.zero),
  width: width,
  height: height,
);

Matcher _isRect(Rect rect) => rectMoreOrLessEquals(rect, epsilon: 0.01);

/// Where the frame of the sheet is drawn, which its content may not fill.
Rect _sheet(WidgetTester tester) => tester.getRect(
  find
      .ancestor(
        of: find.byKey(sheetContentKey),
        matching: find.byType(OverflowBox),
      )
      .first,
);

Future<void> _present(
  WidgetTester tester,
  WidgetBuilder builder, {
  List<GlassSheetDetent> detents = const [GlassSheetDetent.fitted],
  GlassSheetPlacement placement = GlassSheetPlacement.automatic,
  GlassSheetController? controller,
  GlassSheetStyle? style,
  GlassTestKeyboard? keyboard,
  bool settle = true,
}) => presentSheet(
  tester,
  (context) => showGlassSheet<void>(
    context: context,
    sizing: GlassSheetSizing.form,
    placement: placement,
    detents: detents,
    controller: controller,
    style: style,
    builder: builder,
  ),
  keyboardReader: keyboard,
  settle: settle,
);

Widget _tall(double height) => SizedBox(key: sheetContentKey, height: height);

void main() {
  for (final window in [_iPad, _desktop]) {
    testWidgets('a form sheet that fits its content is a card as tall as the '
        'content in the middle of the window, from its first frame on '
        '(${window.name})', (tester) async {
      window.apply(tester);
      await _present(tester, (_) => _tall(219), settle: false);
      for (var i = 0; i < 40; i++) {
        await tester.pump(formSheetFrame);
        expect(_sheet(tester).size, const Size(580, 219), reason: 'frame $i');
      }
      await tester.settleMotion();
      expect(
        _sheet(tester),
        _isRect(
          Rect.fromCenter(
            center: window.size.center(Offset.zero),
            width: 580,
            height: 219,
          ),
        ),
      );
    });
  }

  testWidgets('a card grows and shrinks with its content about the middle of '
      "the window, on the sheet's spring", (tester) async {
    _iPad.apply(tester);
    final height = ValueNotifier<double>(219);
    addTearDown(height.dispose);
    await _present(
      tester,
      (_) => ValueListenableBuilder(
        valueListenable: height,
        builder: (context, height, _) => _tall(height),
      ),
    );
    for (final to in [500.0, 120.0]) {
      final from = _sheet(tester).height;
      height.value = to;
      var last = from;
      for (var i = 0; i < 60; i++) {
        await tester.pump(formSheetFrame);
        final card = _sheet(tester);
        expect(card.center.dy, closeTo(605, 0.01), reason: 'to $to, frame $i');
        expect(
          (card.height - last).abs(),
          lessThan((to - from).abs() / 4),
          reason: 'to $to, frame $i',
        );
        last = card.height;
      }
      await tester.settleMotion();
      expect(_sheet(tester), _isRect(_cardOf(to)));
    }
  });

  testWidgets('a card that fits its content takes the width of its formSize '
      "alone, and as much height as the window's safe area leaves it", (
    tester,
  ) async {
    _iPad.apply(tester);
    late Size room;
    await _present(tester, (context) {
      room = MediaQuery.sizeOf(context);
      return ListView(
        key: sheetContentKey,
        children: const [SizedBox(height: 40)],
      );
    }, style: const GlassSheetStyle(formSize: Size(420, 300)));
    final most = _iPad.size.height - 2 * _iPad.padding.top;
    expect(_sheet(tester), _isRect(_cardOf(most, width: 420)));
    expect(room, Size(420, most));
  });

  testWidgets('a form sheet given a placement, or another detent beside the '
      'fitted one, is a column on the bottom of the window', (tester) async {
    _iPad.apply(tester);
    for (final (placement, detents) in [
      (GlassSheetPlacement.center, const [GlassSheetDetent.fitted]),
      (GlassSheetPlacement.trailing, const [GlassSheetDetent.fitted]),
      (
        GlassSheetPlacement.automatic,
        const [GlassSheetDetent.fitted, GlassSheetDetent.large],
      ),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await _present(
        tester,
        (_) => _tall(219),
        placement: placement,
        detents: detents,
      );
      final column = _sheet(tester);
      expect(column.size, const Size(580, 219), reason: '$placement $detents');
      expect(
        column.bottom,
        _iPad.size.height - _iPad.padding.bottom,
        reason: '$placement $detents',
      );
    }
  });

  testWidgets('a card given detents to rest at becomes a column, and a card '
      'again as tall as its content', (tester) async {
    _iPad.apply(tester);
    final controller = GlassSheetController();
    addTearDown(controller.dispose);
    await _present(tester, (_) => _tall(219), controller: controller);
    controller.setDetents(const [
      GlassSheetDetent.fitted,
      GlassSheetDetent.large,
    ]);
    await tester.settleMotion();
    expect(
      _sheet(tester).bottom,
      closeTo(_iPad.size.height - _iPad.padding.bottom, 0.01),
    );
    controller.setDetents(const [GlassSheetDetent.fitted]);
    await tester.settleMotion();
    expect(_sheet(tester), _isRect(_cardOf(219)));
  });

  group('over the keyboard', () {
    const height = 400.0;
    const window = _desktop;

    Widget content(double Function(double inset) heightOf) => Builder(
      builder: (context) =>
          _tall(heightOf(MediaQuery.viewInsetsOf(context).bottom)),
    );

    for (final announced in [false, true]) {
      for (final (name, heightOf) in <(String, double Function(double))>[
        ('stays as it is', (inset) => 600),
        ('folds a panel', (inset) => 300 + math.max(0, 300 - inset)),
        ('pads for it', (inset) => 600 + inset),
      ]) {
        testWidgets('a card too tall to clear it keeps its height, whatever '
            'its content does about it, and comes to rest: the content $name '
            '(${announced ? 'announced' : 'only its insets'})', (tester) async {
          window.apply(tester);
          final keyboard = GlassTestKeyboard();
          await _present(
            tester,
            (_) => content(heightOf),
            keyboard: announced ? keyboard : null,
          );
          final rest = _sheet(tester);
          expect(rest.height, 600);
          if (announced) {
            await tester.raiseGlassKeyboard(keyboard, height: height);
          } else {
            tester.setGlassKeyboardInset(height);
            await tester.settleMotion();
          }
          final raised = _sheet(tester);
          expect(raised.top, closeTo(0, 0.01));
          expect(raised.height, closeTo(600, 0.01));
          expect(tester.getRect(find.byKey(sheetContentKey)).top, raised.top);
          if (announced) {
            await tester.lowerGlassKeyboard(keyboard);
          } else {
            tester.setGlassKeyboardInset(0);
            await tester.settleMotion();
          }
          expect(_sheet(tester), _isRect(rest));
        });
      }
    }

    testWidgets('a card takes the height its content came to meanwhile once '
        'the keyboard is gone', (tester) async {
      window.apply(tester);
      final rows = ValueNotifier<double>(600);
      addTearDown(rows.dispose);
      await _present(
        tester,
        (_) => ValueListenableBuilder(
          valueListenable: rows,
          builder: (context, height, _) => _tall(height),
        ),
      );
      tester.setGlassKeyboardInset(height);
      await tester.settleMotion();
      rows.value = 640;
      await tester.settleMotion();
      expect(_sheet(tester).height, closeTo(600, 0.01));
      tester.setGlassKeyboardInset(0);
      await tester.settleMotion();
      expect(_sheet(tester).height, closeTo(640, 0.01));
      expect(_sheet(tester).center.dy, closeTo(400, 0.01));
    });

    testWidgets('a card whose content grows as the keyboard comes up keeps its '
        "middle on the keyboard's way", (tester) async {
      _iPad.apply(tester);
      Future<List<double>> middles({required double grownTo}) async {
        final content = ValueNotifier<double>(219);
        addTearDown(content.dispose);
        final keyboard = GlassTestKeyboard();
        await tester.pumpWidget(const SizedBox());
        await _present(
          tester,
          (_) => ValueListenableBuilder(
            valueListenable: content,
            builder: (context, height, _) => _tall(height),
          ),
          keyboard: keyboard,
        );
        keyboard
          ..move([const GlassKeyboardReading(height: height)])
          ..announce(
            const GlassKeyboard(
              phase: GlassKeyboardPhase.showing,
              restHeight: height,
              duration: Duration(milliseconds: 250),
            ),
          );
        // The clock's frame grid takes a few steady frames to be the same in
        // both runs.
        for (var i = 0; i < 5; i++) {
          await tester.pump(formSheetFrame);
        }
        expect(_sheet(tester).center.dy, inExclusiveRange(405, 605));
        content.value = grownTo;
        final middles = <double>[];
        for (var i = 0; i < 60; i++) {
          await tester.pump(formSheetFrame);
          middles.add(_sheet(tester).center.dy);
        }
        await tester.settleMotion();
        expect(_sheet(tester).height, closeTo(grownTo, 0.01));
        return middles;
      }

      final still = await middles(grownTo: 219);
      final grown = await middles(grownTo: 400);
      for (final (i, middle) in grown.indexed) {
        expect(middle, closeTo(still[i], 0.1), reason: 'frame $i');
      }
    });

    testWidgets('a card that clears it rises with its height, its middle at '
        "half the keyboard's top", (tester) async {
      _iPad.apply(tester);
      await _present(tester, (_) => _tall(219));
      tester.setGlassKeyboardInset(height);
      await tester.settleMotion();
      expect(
        _sheet(tester),
        _isRect(_cardOf(219).shift(const Offset(0, -height / 2))),
      );
    });
  });
}
