import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/raw/selection_handles.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';
import 'support/selection_handles.dart';

const _touch = TargetPlatformVariant({.iOS, .android});
const _screen = Key('screen');

final _text = find.byType(EditableText, skipOffstage: false);

/// The rows of [screen], a pixel to a point, in which a handle shows.
Set<int> _rowsWithHandles(RgbaPixels screen) => {
  for (var y = 0; y < screen.height; y++)
    for (var x = 0; x < screen.width; x++)
      if (screen.rgbaAt(x, y) case (:final r, :final g, :final b, a: _)
          when b > 200 && r < 60 && g < 150)
        y,
};

/// Where the handles draw their dots on the screen, the start's first.
List<Offset> _dotsOf(WidgetTester tester) {
  final field = tester.renderObject<RenderBox>(
    find.byType(HandlesWithText, skipOffstage: false),
  );
  final dots = <Offset>[];
  expect(
    field,
    paints..everything((method, arguments) {
      if (method == #drawCircle) {
        dots.add(field.localToGlobal(arguments[0] as Offset));
      }
      return true;
    }),
  );
  return dots;
}

/// How much bluer than red [screen] is at [at]: 205 in a handle that shows
/// whole, 0 in the page and its text.
int _blueness(RgbaPixels screen, Offset at) {
  final (:r, :b, g: _, a: _) = screen.rgbaAt(at.dx.round(), at.dy.round());
  return b - r;
}

final class const _WithBar() extends ScrollBehavior {
  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => RawScrollbar(controller: details.controller, child: child);
}

void main() {
  late TextEditingController text;
  late ScrollController scroll;

  setUp(() {
    text = TextEditingController(text: 'Hello wide world');
    scroll = ScrollController(initialScrollOffset: 550);
  });
  tearDown(() {
    text.dispose();
    scroll.dispose();
  });

  Widget list({EdgeInsets? padding}) => ListView(
    controller: scroll,
    padding: padding,
    children: [
      const SizedBox(height: 700),
      GlassTextField(controller: text),
      const SizedBox(height: 2000),
    ],
  );

  Future<void> show(
    WidgetTester tester,
    Widget home, {
    TextDirection textDirection = TextDirection.ltr,
  }) async {
    await tester.pumpWidget(
      RepaintBoundary(
        key: _screen,
        child: GlassTestApp(textDirection: textDirection, home: home),
      ),
    );
    final word = tester.getRect(_text);
    final at = textDirection == TextDirection.ltr
        ? word.centerLeft + const Offset(100, 0)
        : word.centerRight - const Offset(100, 0);
    for (var i = 0; i < 2; i++) {
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(selectionHandles, findsNWidgets(2));
  }

  // The rows from the start handle's dot to the end's, once the field was
  // scrolled for its text to stand [by] under the edge at [y].
  Future<(Set<int> shown, double top, double bottom)> scrolledTo(
    WidgetTester tester,
    double y,
  ) async {
    final line = tester.getRect(_text);
    scroll.jumpTo(scroll.offset + line.center.dy - y);
    await tester.pump();
    final now = tester.getRect(_text);
    expect(now.center.dy, closeTo(y, 0.01));
    final screen = await boundaryPixels(tester, find.byKey(_screen));
    return (_rowsWithHandles(screen), now.top - 13.5, now.bottom + 13.5);
  }

  for (final direction in TextDirection.values) {
    testWidgets('handles go under the bars of a page with their text, and '
        'fade there as it does, $direction', (tester) async {
      late EdgeInsets bars;
      await show(
        tester,
        GlassPageScaffold(
          navigationBar: const GlassNavigationBar(title: Text('Form')),
          toolbar: GlassToolbar(
            items: [
              const GlassBarSpacer(),
              GlassBarItem(label: const Text('Done'), onPressed: () {}),
            ],
          ),
          child: Builder(
            builder: (context) {
              bars = MediaQuery.paddingOf(context);
              return list(padding: EdgeInsets.zero);
            },
          ),
        ),
        textDirection: direction,
      );
      final height = tester.view.physicalSize.height / 3;
      final (top, bottom) = (bars.top, height - bars.bottom);
      expect(top, greaterThan(40));
      expect(bars.bottom, greaterThan(40));

      final done = tester.getRect(find.text('Done'));
      for (final edge in [top, bottom]) {
        for (var by = -48.0; by <= 48; by += 6) {
          await scrolledTo(tester, edge + by);
          final screen = await boundaryPixels(tester, find.byKey(_screen));
          final dots = _dotsOf(tester);
          expect(dots, hasLength(2));
          for (final Offset(:dx, :dy) in dots) {
            for (final y in [dy - 6, dy, dy + 6]) {
              if ((y - top).abs() < 2 || y < 0 || y >= height) continue;
              final at = Offset(dx, y);
              if (!done.contains(at) && done.inflate(24).contains(at)) continue;
              expect(
                _blueness(screen, at),
                done.contains(at)
                    ? lessThan(60)
                    : y < top
                    ? inInclusiveRange(80, 130)
                    : greaterThan(200),
                reason: '$by from $edge, at $at',
              );
            }
          }
        }
      }
    }, variant: _touch);
  }

  testWidgets('what lies over a field lies over its handles', (tester) async {
    await show(
      tester,
      Stack(
        children: [
          list(),
          const Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 100,
            child: ColoredBox(color: Color(0xFFFFFFFF)),
          ),
        ],
      ),
    );
    for (final by in [30.0, 10.0, 0.0, -10.0]) {
      final (shown, _, _) = await scrolledTo(tester, 100 + by);
      expect(shown.where((row) => row < 99), isEmpty, reason: '$by');
      expect(shown, isNotEmpty, reason: '$by');
    }
    final (shown, _, _) = await scrolledTo(tester, 70);
    expect(shown, isEmpty);
  }, variant: _touch);

  testWidgets("a search field's capsule cuts no handle", (tester) async {
    await show(
      tester,
      Center(
        child: SizedBox(width: 300, child: GlassSearchField(controller: text)),
      ),
    );
    final line = tester.getRect(_text);
    final field = tester.getRect(find.byType(GlassSearchField));
    expect(line.bottom + 13.5, greaterThan(field.bottom + 1));
    final shown = _rowsWithHandles(
      await boundaryPixels(tester, find.byKey(_screen)),
    );
    expect(shown.first, closeTo(line.top - 13.5, 3));
    expect(shown.last, closeTo(line.bottom + 13.5, 1.5));
  }, variant: _touch);

  testWidgets('handles follow lines that a scroll bar of the app puts into a '
      'layer of their own', (tester) async {
    text.text = [for (var i = 0; i < 12; i++) 'Line $i'].join('\n');
    await show(
      tester,
      ScrollConfiguration(
        behavior: const _WithBar(),
        child: Center(
          child: SizedBox(
            width: 300,
            child: GlassTextField(controller: text, maxLines: 6),
          ),
        ),
      ),
    );
    final render = tester.state<EditableTextState>(_text).renderEditable;
    void expectOnText() {
      final ends = render.getEndpointsForSelection(render.selection!);
      expect(_dotsOf(tester), [
        for (final (end, by) in [(ends.first, -1), (ends.last, 1)])
          within(
            distance: 0.5,
            from:
                render.localToGlobal(end.point) +
                Offset(0, by == 1 ? 5.25 : -render.preferredLineHeight - 5.25),
          ),
      ]);
    }

    expectOnText();
    text.selection = const TextSelection(baseOffset: 9, extentOffset: 20);
    await tester.pump();
    expectOnText();
    tester
        .state<ScrollableState>(
          find.descendant(of: _text, matching: find.byType(Scrollable)),
        )
        .position
        .jumpTo(10);
    await tester.pump();
    expectOnText();
  }, variant: _touch);

  testWidgets('handles leave with their line a list that ends in the page', (
    tester,
  ) async {
    await show(
      tester,
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 150),
        child: list(),
      ),
    );
    final frame = tester.getRect(find.byType(ListView));
    for (final by in [30.0, 10.0, 0.0, -10.0]) {
      final (shown, _, _) = await scrolledTo(tester, frame.top + by);
      expect(shown.where((row) => row < frame.top - 1), isEmpty);
      expect(shown, isNotEmpty, reason: '$by');
    }
    final (shown, _, _) = await scrolledTo(tester, frame.top - 30);
    expect(shown, isEmpty);
  }, variant: _touch);

  testWidgets('handles scroll under the header that their section pins', (
    tester,
  ) async {
    Widget sections(Widget header) => CustomScrollView(
      controller: scroll,
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 600)),
        header,
        const SliverToBoxAdapter(child: SizedBox(height: 2000)),
      ],
    );
    final rows = [
      const SliverToBoxAdapter(child: SizedBox(height: 100)),
      SliverToBoxAdapter(child: GlassTextField(controller: text)),
      const SliverToBoxAdapter(child: SizedBox(height: 700)),
    ];
    const header = ColoredBox(
      color: Color(0xFFFFFFFF),
      child: SizedBox(
        height: 40,
        width: double.infinity,
        child: Text('Section'),
      ),
    );
    for (final home in [
      sections(GlassPinnedSection(header: header, slivers: rows)),
      GlassPageScaffold(
        navigationBar: const GlassNavigationBar(title: Text('Form')),
        child: sections(GlassPinnedSection(header: header, slivers: rows)),
      ),
      sections(
        SliverMainAxisGroup(
          slivers: [
            const PinnedHeaderSliver(child: header),
            ...rows,
          ],
        ),
      ),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await show(tester, home);
      await scrolledTo(tester, 60);
      final end = tester.getRect(find.byWidget(header)).bottom;
      for (var by = 40.0; by > -30; by -= 6) {
        final (shown, from, to) = await scrolledTo(tester, end + by);
        expect(tester.getRect(find.byWidget(header)).bottom, end);
        expect(shown.where((row) => row < end - 1), isEmpty, reason: '$by');
        expect(shown.isNotEmpty, to > end + 1, reason: '$by');
        if (from > end) expect(shown.first, closeTo(from, 2));
      }
    }
  }, variant: _touch);

  testWidgets('a field in a header pinned under another keeps its handles', (
    tester,
  ) async {
    await show(
      tester,
      CustomScrollView(
        controller: scroll,
        slivers: [
          const PinnedHeaderSliver(child: SizedBox(height: 60)),
          PinnedHeaderSliver(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: GlassTextField(controller: text),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 2000)),
        ],
      ),
    );
    final line = tester.getRect(_text);
    expect(line.top, inInclusiveRange(80, 90));
    final shown = _rowsWithHandles(
      await boundaryPixels(tester, find.byKey(_screen)),
    );
    expect(shown.first, closeTo(line.top - 13.5, 2));
    expect(shown.last, closeTo(line.bottom + 13.5, 2));
  }, variant: _touch);

  testWidgets('handles scroll under a header pinned at the foot of the view', (
    tester,
  ) async {
    const header = ColoredBox(
      color: Color(0xFFFFFFFF),
      child: SizedBox(height: 40, width: double.infinity),
    );
    await show(
      tester,
      CustomScrollView(
        controller: scroll,
        reverse: true,
        slivers: [
          const SliverToBoxAdapter(child: SizedBox(height: 200)),
          SliverMainAxisGroup(
            slivers: [
              const PinnedHeaderSliver(child: header),
              const SliverToBoxAdapter(child: SizedBox(height: 600)),
              SliverToBoxAdapter(child: GlassTextField(controller: text)),
              const SliverToBoxAdapter(child: SizedBox(height: 2000)),
            ],
          ),
        ],
      ),
    );
    final end = tester.getRect(find.byWidget(header)).top;
    for (var by = -40.0; by < 30; by += 6) {
      final line = tester.getRect(_text);
      scroll.jumpTo(scroll.offset - line.center.dy + end + by);
      await tester.pump();
      final (:top, :bottom) = switch (tester.getRect(_text)) {
        Rect(:final top, :final bottom) => (top: top, bottom: bottom + 13.5),
      };
      final shown = _rowsWithHandles(
        await boundaryPixels(tester, find.byKey(_screen)),
      );
      expect(shown.where((row) => row > end + 1), isEmpty, reason: '$by');
      expect(shown.isNotEmpty, top - 13.5 < end - 1, reason: '$by');
      if (bottom < end) expect(shown.last, closeTo(bottom, 2));
    }
  }, variant: _touch);

  testWidgets('a button of the bar takes the tap a handle under it would', (
    tester,
  ) async {
    var pressed = 0;
    await show(
      tester,
      GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          leading: [
            GlassBarItem(
              label: const Text('Close'),
              onPressed: () => pressed++,
            ),
          ],
          title: const Text('Form'),
        ),
        child: list(),
      ),
    );
    final button = tester.getCenter(find.text('Close'));
    await scrolledTo(tester, button.dy);
    final handle = tester.getCenter(selectionHandles.first);
    await tester.tapAt(Offset(handle.dx, button.dy));
    await tester.pumpAndSettle();
    expect(pressed, 1);
  }, variant: _touch);
}
