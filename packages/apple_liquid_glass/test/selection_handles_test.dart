import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

const _touch = TargetPlatformVariant({.iOS, .android});
const _screen = Key('screen');

final _text = find.byType(EditableText, skipOffstage: false);
final _handles = find.byWidgetPredicate(
  (widget) =>
      widget is CustomPaint && '${widget.painter.runtimeType}' == '_Lollipop',
);

/// The rows of [screen], a pixel to a point, in which a handle shows.
Set<int> _rowsWithHandles(RgbaPixels screen) => {
  for (var y = 0; y < screen.height; y++)
    for (var x = 0; x < screen.width; x++)
      if (screen.rgbaAt(x, y) case (:final r, :final g, :final b, a: _)
          when b > 200 && r < 60 && g < 150)
        y,
};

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
    expect(_handles, findsNWidgets(2));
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
    testWidgets('handles scroll under the bars of a page, $direction', (
      tester,
    ) async {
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

      for (var by = 40.0; by > -30; by -= 6) {
        final (shown, from, to) = await scrolledTo(tester, top + by);
        expect(shown.where((row) => row < top - 1), isEmpty, reason: '$by');
        expect(shown.isNotEmpty, to > top + 1, reason: '$by');
        if (from > top) expect(shown.first, closeTo(from, 2));
      }
      for (var by = -40.0; by < 30; by += 6) {
        final (shown, from, to) = await scrolledTo(tester, bottom + by);
        expect(shown.where((row) => row > bottom + 1), isEmpty, reason: '$by');
        expect(shown.isNotEmpty, from < bottom - 1, reason: '$by');
        if (to < bottom) expect(shown.last, closeTo(to, 2));
      }
    }, variant: _touch);
  }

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
    const header = SizedBox(
      height: 40,
      width: double.infinity,
      child: Text('Section'),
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
    const header = SizedBox(height: 40, width: double.infinity);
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
    final handle = tester.getCenter(_handles.first);
    await tester.tapAt(Offset(handle.dx, button.dy));
    await tester.pumpAndSettle();
    expect(pressed, 1);
  }, variant: _touch);
}
