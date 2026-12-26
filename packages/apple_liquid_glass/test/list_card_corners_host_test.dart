import 'dart:math' as math;
import 'dart:typed_data';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _window = Size(240, 400);

/// A card of rows on red, its first row below a red box.
class const _Card({
  required final List<String> ids,
  required final GlassListRowAnimation animation,
  final GlassListDrag<String>? drag,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Card> createState() => _CardState();
}

class _CardState() extends State<_Card> {
  late List<String> ids = widget.ids;

  void change(List<String> next) => setState(() => ids = next);

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFFFF0000),
    child: CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 80)),
        GlassSliverListSection(
          ids: ids,
          itemCount: ids.length,
          rowAnimation: widget.animation,
          drag: widget.drag,
          itemBuilder: (context, i) =>
              GlassListRow(key: ValueKey(ids[i]), title: const SizedBox()),
        ),
      ],
    ),
  );
}

/// The first line of pixels the card shows in, and how far in from the left it
/// starts in each from there to its last.
Future<(int, List<int>)> _outline(WidgetTester tester, Finder boundary) async {
  final image = tester
      .renderObject<RenderRepaintBoundary>(boundary)
      .toImageSync();
  late ByteData pixels;
  await tester.runAsync(() async {
    pixels = (await image.toByteData())!;
  });
  image.dispose();
  final width = _window.width.toInt();
  final insets = <int>[];
  var first = 0;
  for (var y = 0; y < _window.height; y++) {
    for (var x = 0; x < width / 2; x++) {
      // Red has no green.
      if (pixels.getUint8((y * width + x) * 4 + 1) < 128) continue;
      if (insets.isEmpty) first = y;
      insets.add(x);
      break;
    }
  }
  return (first, insets);
}

void main() {
  for (final (what, from, to, animation) in [
    ('a row arrives last', 'ab', 'abc', GlassListRowAnimation.automatic),
    ('a row arrives first', 'ab', 'cab', GlassListRowAnimation.automatic),
    ('the last row leaves', 'abc', 'ab', GlassListRowAnimation.automatic),
    ('the first row leaves', 'abc', 'bc', GlassListRowAnimation.automatic),
    ('the last row slides out', 'abc', 'ab', GlassListRowAnimation.top),
  ]) {
    testWidgets('a card is round at its ends and straight between them in each '
        'frame as $what', (tester) async {
      tester.view
        ..physicalSize = _window
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final boundary = GlobalKey();
      final card = GlobalKey<_CardState>();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: GlassTestApp(
            home: _Card(key: card, ids: from.split(''), animation: animation),
          ),
        ),
      );
      await tester.settleMotion();
      final (_, still) = await _outline(tester, find.byKey(boundary));
      final side = still.reduce(math.min);
      // The corner as the card at rest has it, from its edge inwards.
      final corner = still.takeWhile((inset) => inset > side).toList();
      expect(corner.length, greaterThan(8));

      withSpring(
        Spring.smooth,
        () => card.currentState!.change(to.split('')),
      );
      final shown = <(int, int)>{};
      for (var frame = 0; frame < 24; frame++) {
        await tester.pump(glassPumpStep);
        final (first, outline) = await _outline(tester, find.byKey(boundary));
        shown.add((first, outline.length));
        for (final (i, inset) in outline.indexed) {
          final edge = math.min(i, outline.length - 1 - i);
          // The curve runs nearly flat along the edge itself, where a part of
          // a pixel moves it by many.
          if (edge < 2) continue;
          int at(int line) => line < corner.length ? corner[line] : side;
          expect(
            inset,
            // An edge between two pixels shifts the corner by a line.
            inInclusiveRange(at(edge + 1) - 1, at(edge - 1) + 1),
            reason: 'line $i of ${outline.length} in frame $frame',
          );
        }
      }
      expect(shown.length, greaterThan(5), reason: 'it moved');
      await tester.settleMotion();
    });
  }

  for (final drags in [false, true]) {
    testWidgets('a card is round at its end in each frame as rows leave a page '
        'scrolled there until it is shorter than the window'
        '${drags ? ', with one of them in the hand' : ''}', (tester) async {
      tester.view
        ..physicalSize = _window
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final boundary = GlobalKey();
      final card = GlobalKey<_CardState>();
      final ids = 'abcdefghij'.split('');
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: GlassTestApp(
            home: _Card(
              key: card,
              ids: ids,
              animation: GlassListRowAnimation.automatic,
              drag: drags ? GlassListDrag(onDrop: (_) {}) : null,
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      scroll.jumpTo(scroll.maxScrollExtent);
      await tester.settleMotion();
      final (_, still) = await _outline(tester, find.byKey(boundary));
      final side = still.reduce(math.min);
      final corner = still.reversed.takeWhile((inset) => inset > side).toList();
      expect(corner.length, greaterThan(8));

      if (drags) {
        final hand = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('h'))),
          kind: PointerDeviceKind.mouse,
        );
        addTearDown(hand.cancel);
        await hand.moveBy(const Offset(0, -10));
        await tester.pump();
        await hand.moveTo(const Offset(120, 150));
        await tester.settleMotion();
      }
      withSpring(
        Spring.smooth,
        () => card.currentState!.change(ids.sublist(7)),
      );
      for (var frame = 0; frame < 24; frame++) {
        await tester.pump(glassPumpStep);
        final (_, outline) = await _outline(tester, find.byKey(boundary));
        for (var i = 2; i < corner.length; i++) {
          int at(int line) => line < corner.length ? corner[line] : side;
          expect(
            outline[outline.length - 1 - i],
            inInclusiveRange(at(i + 1) - 1, at(i - 1) + 1),
            reason: 'line $i from the end in frame $frame',
          );
        }
      }
      expect(scroll.pixels, lessThan(20));
      await tester.settleMotion();
      expect(scroll.pixels, 0);
    });
  }

  // Slow frames, as a phone at 30 Hz draws them: a row further in than the
  // corner reads the same in each, but for the one it arrives in.
  testWidgets('a card is straight between its ends once rows that left are '
      'back', (tester) async {
    tester.view
      ..physicalSize = _window
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final boundary = GlobalKey();
    final card = GlobalKey<_CardState>();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: GlassTestApp(
          home: _Card(
            key: card,
            ids: 'abcde'.split(''),
            animation: GlassListRowAnimation.automatic,
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final before = await _outline(tester, find.byKey(boundary));
    for (final ids in ['a', 'abcde']) {
      withSpring(Spring.smooth, () => card.currentState!.change(ids.split('')));
      for (var frame = 0; frame < 30; frame++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
    }
    await tester.settleMotion();
    final after = await _outline(tester, find.byKey(boundary));
    expect(after.$1, before.$1);
    expect(after.$2, before.$2);
  });
}
