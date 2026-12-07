import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/matched.dart'
    show RenderMatched;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);
const _card = Key('card');
const _island = Rect.fromLTWH(40, 300, 120, 60);

const _neighbour = Rect.fromLTWH(170, 300, 60, 60);

class const _Page({
  // The island stands in a container beside a neighbour it would shrink
  // into if it left alone.
  final bool contained = false,
  // The container lies deeper than the bar's items, so the bar resolves
  // first in a round.
  final bool deep = false,
}) extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  bool island = true;
  bool item = false;

  void move(bool bar) => setState(() {
    island = !bar;
    item = bar;
  });

  void show({required bool island, required bool item}) => setState(() {
    this.island = island;
    this.item = item;
  });

  Widget _content(BuildContext context) {
    final card = Stack(
      children: [
        if (island)
          Positioned.fromRect(
            rect: _island,
            child: Builder(
              builder: (context) => GlassIsland(
                key: _card,
                id: #compose,
                namespace: GlassNavigationBar.namespaceOf(context),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        if (widget.contained)
          Positioned.fromRect(
            rect: _neighbour,
            child: const GlassIsland(id: #other, child: SizedBox.expand()),
          ),
      ],
    );
    if (!widget.contained) return card;
    Widget contained = GlassContainer(spacing: 12, child: card);
    for (var i = 0; widget.deep && i < 300; i++) {
      contained = Padding(padding: EdgeInsets.zero, child: contained);
    }
    return contained;
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: const Text('Notes'),
      trailing: [
        if (item)
          GlassBarItem(
            key: const ValueKey(#compose),
            icon: const SizedBox.square(dimension: 20),
            semanticLabel: 'Compose',
            onPressed: () {},
          ),
      ],
    ),
    child: Builder(builder: _content),
  );
}

// The glass a container draws of islands that left, in global coordinates.
List<Rect> _ghosts(WidgetTester tester) => [
  for (final surface in tester.widgetList<GlassSurface>(
    find.descendant(
      of: find.byType(GlassContainer),
      matching: find.byType(GlassSurface),
    ),
  ))
    if (surface.frame?.value case final frame?
        when frame.opacity > 0 &&
            frame.rect != null &&
            !frame.rect!.isEmpty &&
            find
                .ancestor(
                  of: find.byWidget(surface),
                  matching: find.byType(GlassIsland),
                )
                .evaluate()
                .isEmpty)
      frame.rect!.shift(tester.getTopLeft(find.byWidget(surface))),
];

// The bar's glass bodies drawn now, in global coordinates.
List<Rect> _barGlass(WidgetTester tester) => [
  for (final surface in tester.widgetList<GlassSurface>(
    find.byType(GlassSurface),
  ))
    if (surface.frame?.value case final frame?
        when frame.opacity > 0 && frame.rect != null && !frame.rect!.isEmpty)
      frame.rect!.shift(
        tester.getTopLeft(find.byWidget(surface)),
      ),
];

void main() {
  setUp(MotionClock.debugReset);

  Future<_PageState> pump(
    WidgetTester tester, {
    bool contained = false,
    bool deep = false,
    MotionTraits? traits,
  }) async {
    tester.view.physicalSize = const Size(402 * 3, 874 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, page) => GlassScope(
          renderer: const FlatGlassRenderer(),
          child: traits == null
              ? page!
              : MotionTraitsOverride(
                  reduceMotion: traits.reduceMotion,
                  prefersCrossFade: traits.prefersCrossFade,
                  child: page!,
                ),
        ),
        home: _Page(contained: contained, deep: deep),
      ),
    );
    for (var i = 0; i < 30; i++) {
      await tester.pump(_frame);
    }
    return tester.state<_PageState>(find.byType(_Page));
  }

  testWidgets("a page's island flies into the bar's capsule of its key", (
    tester,
  ) async {
    final page = await pump(tester);
    expect(_barGlass(tester).where((rect) => rect.overlaps(_island)), isEmpty);
    page.move(true);
    await tester.pump();
    await tester.pump(_frame);
    final start = _barGlass(tester);
    expect(
      start.any((rect) => (rect.center - _island.center).distance < 20),
      isTrue,
      reason: 'the capsule starts where the island was: $start',
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(_frame);
    }
    final mid = _barGlass(tester);
    expect(
      mid.any(
        (rect) =>
            rect.center.dy < _island.center.dy - 40 && rect.center.dy > 60,
      ),
      isTrue,
      reason: 'on its way up: $mid',
    );
    for (var i = 0; i < 90; i++) {
      await tester.pump(_frame);
    }
    final rest = _barGlass(tester);
    expect(rest.every((rect) => rect.center.dy < 60), isTrue, reason: '$rest');
  });

  testWidgets("under Reduce Motion a page's island cuts into the bar's "
      'capsule of its key', (tester) async {
    final page = await pump(
      tester,
      traits: const MotionTraits(reduceMotion: true, prefersCrossFade: false),
    );
    page.move(true);
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await tester.pump(_frame);
      final glass = _barGlass(tester);
      expect(
        glass.every((rect) => rect.center.dy < 60),
        isTrue,
        reason: 'frame $i: $glass',
      );
    }
  });

  testWidgets("a capsule's identity flies out into the page's island", (
    tester,
  ) async {
    final page = await pump(tester);
    page.move(true);
    for (var i = 0; i < 90; i++) {
      await tester.pump(_frame);
    }
    page.move(false);
    await tester.pump();
    await tester.pump(_frame);
    final island = tester.renderObject<RenderMatched>(
      find.descendant(of: find.byKey(_card), matching: find.byType(Matched)),
    );
    expect(island.debugPresented, isNull, reason: 'it reports, not moves');
    for (var i = 0; i < 4; i++) {
      await tester.pump(_frame);
    }
    final body = tester
        .widget<GlassSurface>(
          find.descendant(
            of: find.byKey(_card),
            matching: find.byType(GlassSurface),
          ),
        )
        .frame!
        .value
        .rect!
        .shift(tester.getTopLeft(find.byKey(_card)));
    expect(
      body.center.dy,
      lessThan(_island.center.dy - 40),
      reason: "the island's glass comes down from the capsule: $body",
    );
    expect(
      _barGlass(tester).where((rect) => rect.overlaps(_island)),
      isEmpty,
      reason: "the bar's leaving capsule does not draw over the island",
    );
    for (var i = 0; i < 120; i++) {
      await tester.pump(_frame);
    }
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'it lands');
    expect(_barGlass(tester).where((rect) => rect.overlaps(_island)), isEmpty);
  });

  testWidgets(
    "an island of a container that flies into a capsule leaves no ghost "
    'shrinking into its neighbour',
    (tester) async {
      final page = await pump(tester, contained: true);
      expect(_ghosts(tester), isEmpty);
      page.move(true);
      await tester.pump();
      await tester.pump(_frame);
      final start = _barGlass(tester);
      expect(
        start.any((rect) => (rect.center - _island.center).distance < 20),
        isTrue,
        reason: 'the capsule starts where the island was: $start',
      );
      for (var i = 0; i < 12; i++) {
        expect(
          _ghosts(tester),
          isEmpty,
          reason: 'frame $i: the capsule took the identity',
        );
        await tester.pump(_frame);
      }
      for (var i = 0; i < 90; i++) {
        await tester.pump(_frame);
      }
      expect(_ghosts(tester), isEmpty);
    },
  );

  testWidgets(
    'an island of a container that hands its identity back to the capsule '
    'standing in the bar leaves no ghost when the bar resolves first',
    (tester) async {
      final page = await pump(tester, contained: true, deep: true);
      page.show(island: false, item: true);
      for (var i = 0; i < 90; i++) {
        await tester.pump(_frame);
      }
      page.show(island: true, item: true);
      for (var i = 0; i < 90; i++) {
        await tester.pump(_frame);
      }
      expect(
        _barGlass(tester).where((rect) => rect.center.dy < 60),
        isEmpty,
        reason: 'the island owns the identity: the capsule draws no glass',
      );
      page.show(island: false, item: true);
      await tester.pump();
      for (var i = 0; i < 12; i++) {
        expect(
          _ghosts(tester),
          isEmpty,
          reason: 'frame $i: the capsule took the identity back',
        );
        await tester.pump(_frame);
      }
      for (var i = 0; i < 120; i++) {
        await tester.pump(_frame);
      }
      expect(tester.binding.hasScheduledFrame, isFalse, reason: 'it lands');
    },
  );
}
