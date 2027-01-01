import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _keyboard = 336.0;
const _foot = Key('foot');

/// How far a fitted sheet that gives the keyboard room moves its top: the
/// keyboard covers nothing of it in the first 8 points, the sheet's gap to the
/// bottom, and more than its own height of it after, as the sheet is drawn at
/// 386 / 402.
const _play = 10.0;

/// Content that gives up to [folds] points of its height to the keyboard, as an
/// emoji panel does, over [rows] points that stay.
Widget _folding({double folds = _keyboard, double rows = 264}) => Builder(
  builder: (context) => Column(
    key: sheetContentKey,
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        height: math.max(0, folds - MediaQuery.viewInsetsOf(context).bottom),
      ),
      SizedBox(height: rows),
      const SizedBox(key: _foot, height: 1, width: double.infinity),
    ],
  ),
);

/// A list [tall] points long over a foot that stays in view, in the room the
/// keyboard leaves of the sheet's, as the page of the sheet says to lay it out.
Widget _listOverFoot(double tall) => LayoutBuilder(
  builder: (context, room) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: room.maxHeight - MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      key: sheetContentKey,
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [SizedBox(height: tall)],
          ),
        ),
        const SizedBox(key: _foot, height: 50, width: double.infinity),
      ],
    ),
  ),
);

Future<void> _present(
  WidgetTester tester,
  Widget content, {
  GlassTestKeyboard? keyboard,
  List<GlassSheetDetent> detents = const [GlassSheetDetent.fitted],
}) => presentSheet(
  tester,
  (context) => showGlassSheet<void>(
    context: context,
    detents: detents,
    builder: (_) => content,
  ),
  keyboardReader: keyboard,
);

double _insetOf(WidgetTester tester) =>
    tester.view.viewInsets.bottom / tester.view.devicePixelRatio;

typedef _Drawn = ({double top, double clear});

/// Where each frame drew the sheet's top, and how far over the view's bottom
/// inset the foot of its content, while [moves] ran.
Future<List<_Drawn>> _frames(
  WidgetTester tester,
  Future<void> Function() moves,
) async {
  final drawn = <_Drawn>[];
  var reads = true;
  void read(Duration _) {
    if (!reads) return;
    drawn.add((
      top: sheetRect(tester).top,
      clear:
          GlassTestWindows.iPhone.size.height -
          _insetOf(tester) -
          tester.getRect(find.byKey(_foot)).bottom,
    ));
    tester.binding.addPostFrameCallback(read);
  }

  tester.binding.addPostFrameCallback(read);
  await moves();
  reads = false;
  return drawn;
}

/// Moves the keyboard to [height] with no notice of it, as Android does: the
/// view's inset alone, frame by frame.
Future<void> _moveInset(WidgetTester tester, double height) async {
  final from = _insetOf(tester);
  for (var i = 1; i <= 20; i++) {
    final share = Curves.easeOutCubic.transform(i / 20);
    tester.setGlassKeyboardInset(from + (height - from) * share);
    await tester.pump(glassPumpStep);
  }
  await tester.settleMotion();
}

void main() {
  for (final announced in [false, true]) {
    final how = announced ? 'announced' : 'only its insets';

    testWidgets('a fitted sheet whose content gives the keyboard room stands '
        'still as the keyboard comes and goes, and keeps the foot of its '
        'content over it ($how)', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final keyboard = GlassTestKeyboard();
      await _present(
        tester,
        _folding(),
        keyboard: announced ? keyboard : null,
      );
      final rest = sheetRect(tester).top;
      for (final height in [_keyboard, 0.0]) {
        final drawn = await _frames(
          tester,
          () => switch ((announced, height)) {
            (false, _) => _moveInset(tester, height),
            (true, 0) => tester.lowerGlassKeyboard(keyboard),
            (true, _) => tester.raiseGlassKeyboard(keyboard, height: height),
          },
        );
        expect(
          drawn.map((frame) => frame.top),
          everyElement(closeTo(rest, _play)),
          reason: 'to $height',
        );
        expect(
          drawn.map((frame) => frame.clear),
          everyElement(greaterThan(0)),
          reason: 'to $height',
        );
        expect(sheetRect(tester).top, closeTo(rest, 0.5));
      }
    });
  }

  for (final (name, tall) in [
    ('short', 200.0),
    ('tall', 560.0),
    ('longer than the screen', 3000.0),
  ]) {
    testWidgets('the foot of a fitted sheet under a list, $name, stands over '
        'the keyboard with no more than its margin between them', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await _present(tester, _listOverFoot(tall));
      final rest = sheetRect(tester).top;
      for (final height in [_keyboard, 0.0]) {
        final drawn = await _frames(tester, () => _moveInset(tester, height));
        expect(
          drawn.map((frame) => frame.clear),
          everyElement(inInclusiveRange(20, 45)),
          reason: 'to $height',
        );
      }
      expect(sheetRect(tester).top, closeTo(rest, 0.5));
    });
  }

  testWidgets('a finger that drags the keyboard down and back leaves a fitted '
      'sheet that gives it room where it stands', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final keyboard = GlassTestKeyboard();
    await _present(
      tester,
      GlassKeyboardDismissRegion(child: _folding()),
      keyboard: keyboard,
    );
    await tester.raiseGlassKeyboard(keyboard, height: _keyboard);
    final rest = sheetRect(tester).top;
    final heights = [
      for (var i = 1; i <= 12; i++) _keyboard - 18 * i,
      for (var i = 11; i >= 0; i--) _keyboard - 18 * i,
    ];
    final drawn = await _frames(
      tester,
      () => tester.dragGlassKeyboard(keyboard, heights),
    );
    expect(
      drawn.map((frame) => frame.top),
      everyElement(closeTo(rest, _play)),
    );
  });

  testWidgets('a fitted sheet of content that pads for the home indicator '
      'never sinks past its rest as the keyboard goes', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await _present(
      tester,
      const SafeArea(
        top: false,
        child: Column(
          key: sheetContentKey,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: 300),
            SizedBox(key: _foot, height: 1, width: double.infinity),
          ],
        ),
      ),
    );
    final rest = sheetRect(tester).top;
    await _moveInset(tester, _keyboard);
    final down = await _frames(tester, () => _moveInset(tester, 0));
    expect(
      down.map((frame) => frame.top),
      everyElement(lessThan(rest + 1)),
    );
    expect(sheetRect(tester).top, closeTo(rest, 0.5));
  });

  testWidgets('a sheet whose content gives exactly what the keyboard takes is '
      'drawn at the same height in every frame', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final panel = ValueNotifier(_keyboard);
    addTearDown(panel.dispose);
    await _present(
      tester,
      ValueListenableBuilder(
        valueListenable: panel,
        builder: (context, height, _) =>
            SizedBox(key: sheetContentKey, height: 264 + height),
      ),
    );
    final box = find.ancestor(
      of: find.byKey(sheetContentKey),
      matching: find.byType(OverflowBox),
    );
    final heights = <double>[];
    for (final inset in [60.0, 200.0, 300.0, _keyboard, 180.0, 40.0, 0.0]) {
      tester.setGlassKeyboardInset(inset);
      panel.value = _keyboard - inset;
      await tester.pump(glassPumpStep);
      heights.add(tester.getSize(box.first).height);
    }
    expect(heights, everyElement(closeTo(264 + _keyboard + 34, 0.01)));
  });

  testWidgets('content that drops more than the keyboard takes in its first '
      'frame goes there on the spring', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await _present(
      tester,
      Builder(
        builder: (context) => Column(
          key: sheetContentKey,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (MediaQuery.viewInsetsOf(context).bottom == 0)
              const SizedBox(height: 300),
            const SizedBox(height: 200),
            const SizedBox(key: _foot, height: 1, width: double.infinity),
          ],
        ),
      ),
    );
    var last = sheetRect(tester).top;
    final up = await _frames(tester, () => _moveInset(tester, _keyboard));
    for (final (i, frame) in up.indexed) {
      expect((frame.top - last).abs(), lessThan(60), reason: 'frame $i');
      last = frame.top;
    }
  });

  for (final rows in [40.0, 80.0, 94.0, 99.0]) {
    testWidgets('a sheet as low as a capsule, $rows points of content, goes up '
        'and down with a keyboard that comes frame by frame', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await _present(
        tester,
        SizedBox(key: sheetContentKey, height: rows, width: double.infinity),
      );
      for (final height in [_keyboard, 0.0]) {
        final from = _insetOf(tester);
        var (top, inset) = (sheetRect(tester).top, from);
        for (var i = 1; i <= 60; i++) {
          final share = Curves.easeOutCubic.transform(i / 60);
          tester.setGlassKeyboardInset(from + (height - from) * share);
          await tester.pump(glassPumpStep);
          final now = sheetRect(tester).top;
          // Twice the keyboard's way at most: the bottom safe area comes in
          // under the sheet with it. The rest is the spring its look is on.
          expect(
            (now - top).abs(),
            lessThan(2 * (_insetOf(tester) - inset).abs() + 4),
            reason: 'to $height, frame $i',
          );
          (top, inset) = (now, _insetOf(tester));
        }
        await tester.settleMotion();
      }
    });
  }
}
