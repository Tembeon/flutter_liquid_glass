import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/matched.dart'
    show RenderMatched;
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _card = Key('card');
const _container = Key('container');
const _island = Rect.fromLTWH(40, 300, 120, 60);

const _neighbour = Rect.fromLTWH(170, 300, 60, 60);

class const _Page({
  // The island stands in a container beside a neighbour it would shrink
  // into if it left alone.
  final bool contained = false,
  // The container lies deeper than the bar's items, so the bar resolves
  // first in a round.
  final bool deep = false,
  // The bar's item of the island's key stands in the title's place.
  final bool title = false,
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
    Widget contained = GlassContainer(
      key: _container,
      spacing: 12,
      child: card,
    );
    for (var i = 0; widget.deep && i < 300; i++) {
      contained = Padding(padding: EdgeInsets.zero, child: contained);
    }
    return contained;
  }

  @override
  Widget build(BuildContext context) {
    final compose = GlassBarItem(
      key: const ValueKey(#compose),
      icon: const SizedBox.square(dimension: 20),
      semanticLabel: 'Compose',
      onPressed: () {},
    );
    return GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('Notes'),
        titleItem: item && widget.title ? compose : null,
        trailing: [if (item && !widget.title) compose],
      ),
      child: Builder(builder: _content),
    );
  }
}

// What the containers [containers] find draw now, in global coordinates:
// each island's own body, each union's and each body leaving, or with
// [onlyLeaving] the leaving ones alone.
List<Rect> _drawn(
  WidgetTester tester,
  Finder containers, {
  bool onlyLeaving = false,
}) => [
  for (final element in containers.evaluate())
    if (GlassContainer.debugDrawn(element) case final drawing)
      for (final (frame, box) in [
        if (!onlyLeaving)
          for (final MapEntry(key: island, value: frame)
              in drawing.islands.entries)
            (frame, island.findRenderObject()! as RenderBox),
        for (final frame in [
          if (!onlyLeaving) ...drawing.unions,
          ...drawing.leaving,
        ])
          (frame, element.findRenderObject()! as RenderBox),
      ])
        if (frame.rect ?? Offset.zero & box.size case final rect
            when frame.opacity > 0 && !rect.isEmpty)
          rect.shift(box.localToGlobal(Offset.zero)),
];

// The glass the page's container draws of islands that left.
List<Rect> _ghosts(WidgetTester tester) =>
    _drawn(tester, find.byKey(_container), onlyLeaving: true);

// The bar's glass bodies drawn now.
List<Rect> _barGlass(WidgetTester tester) => _drawn(
  tester,
  find.descendant(
    of: find.byType(GlassBarView),
    matching: find.byType(GlassContainer),
  ),
);

void main() {
  Future<_PageState> pump(
    WidgetTester tester, {
    bool contained = false,
    bool deep = false,
    bool title = false,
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
        builder: (context, page) => GlassTestScope(
          child: traits == null
              ? page!
              : MotionTraitsOverride(
                  reduceMotion: traits.reduceMotion,
                  prefersCrossFade: traits.prefersCrossFade,
                  child: page!,
                ),
        ),
        home: _Page(contained: contained, deep: deep, title: title),
      ),
    );
    for (var i = 0; i < 30; i++) {
      await tester.pump(glassPumpStep);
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
    await tester.pump(glassPumpStep);
    final start = _barGlass(tester);
    expect(
      start.any((rect) => (rect.center - _island.center).distance < 20),
      isTrue,
      reason: 'the capsule starts where the island was: $start',
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(glassPumpStep);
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
      await tester.pump(glassPumpStep);
    }
    final rest = _barGlass(tester);
    expect(rest.every((rect) => rect.center.dy < 60), isTrue, reason: '$rest');
  });

  testWidgets("a page's island flies into the bar's title item of its key, "
      'which fills the title room, and back out', (tester) async {
    final page = await pump(tester, title: true);
    page.move(true);
    await tester.pump();
    await tester.pump(glassPumpStep);
    final start = _barGlass(tester);
    expect(
      start.any((rect) => (rect.center - _island.center).distance < 20),
      isTrue,
      reason: 'the capsule starts where the island was: $start',
    );
    for (var i = 0; i < 90; i++) {
      await tester.pump(glassPumpStep);
    }
    final rest = _barGlass(tester);
    expect(rest, hasLength(1), reason: '$rest');
    expect(rest.single.center.dy, lessThan(60));
    expect(rest.single.width, greaterThan(300), reason: 'the room: $rest');
    page.move(false);
    await tester.pump();
    await tester.pump(glassPumpStep);
    expect(_barGlass(tester), isEmpty, reason: 'the glass flew out');
  });

  testWidgets("under Reduce Motion a page's island flies into the bar's "
      'capsule of its key critically damped', (tester) async {
    final page = await pump(
      tester,
      traits: const MotionTraits(reduceMotion: true, prefersCrossFade: false),
    );
    page.move(true);
    await tester.pump();
    final path = <double>[];
    for (var i = 0; i < 90; i++) {
      await tester.pump(glassPumpStep);
      final glass = _barGlass(tester);
      expect(glass, hasLength(1), reason: 'frame $i: $glass');
      path.add(glass.single.center.dy);
    }
    final rest = path.last;
    expect(rest, lessThan(60));
    expect(path.first, greaterThan(rest + 100), reason: 'from the island');
    for (var i = 1; i < path.length; i++) {
      expect(
        path[i],
        inInclusiveRange(rest - 0.01, path[i - 1] + 0.01),
        reason: 'frame $i: no swell past the capsule, $path',
      );
    }
  });

  testWidgets("a capsule's identity flies out into the page's island, and "
      'the bar draws none of it', (
    tester,
  ) async {
    final page = await pump(tester);
    page.move(true);
    for (var i = 0; i < 90; i++) {
      await tester.pump(glassPumpStep);
    }
    page.move(false);
    await tester.pump();
    await tester.pump(glassPumpStep);
    final island = tester.renderObject<RenderMatched>(
      find.descendant(of: find.byKey(_card), matching: find.byType(Matched)),
    );
    expect(island.debugPresented, isNull, reason: 'it reports, not moves');
    for (var i = 0; i < 4; i++) {
      expect(
        _barGlass(tester),
        isEmpty,
        reason: 'frame $i: the glass flew out; the bar draws none of it',
      );
      await tester.pump(glassPumpStep);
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
    expect(_barGlass(tester), isEmpty);
    for (var i = 0; i < 120; i++) {
      await tester.pump(glassPumpStep);
    }
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'it lands');
    expect(_barGlass(tester), isEmpty);
  });

  testWidgets(
    "an island of a container that flies into a capsule leaves no ghost "
    'shrinking into its neighbour',
    (tester) async {
      final page = await pump(tester, contained: true);
      expect(_ghosts(tester), isEmpty);
      page.move(true);
      await tester.pump();
      await tester.pump(glassPumpStep);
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
        await tester.pump(glassPumpStep);
      }
      for (var i = 0; i < 90; i++) {
        await tester.pump(glassPumpStep);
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
        await tester.pump(glassPumpStep);
      }
      page.show(island: true, item: true);
      for (var i = 0; i < 90; i++) {
        await tester.pump(glassPumpStep);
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
        await tester.pump(glassPumpStep);
      }
      for (var i = 0; i < 120; i++) {
        await tester.pump(glassPumpStep);
      }
      expect(tester.binding.hasScheduledFrame, isFalse, reason: 'it lands');
    },
  );
}
