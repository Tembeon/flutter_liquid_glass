import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const double _height = 50;

// A scroll view under two fingers follows the last of them on Android and the
// one that goes the farthest on iOS.
const _drags = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

/// Hears the touches on the host whole.
final class _Host() extends Interaction {
  int downs = 0;

  @override
  InteractionUpdate handle(InteractionInput input) {
    if (input is PointerDownInput) downs++;
    return InteractionUpdate.none;
  }
}

/// Hears the wheel before the list does.
final class _Wheel() extends Interaction {
  final List<Offset> deltas = [];

  @override
  Set<InputKind> get takes => const {InputKind.wheel};

  @override
  bool goesBeforeScrolls(Axis axis) => axis == Axis.vertical;

  @override
  InteractionUpdate handle(InteractionInput input) {
    if (input is PointerScrollInput) deltas.add(input.scrollDelta);
    return InteractionUpdate.none;
  }
}

/// A hundred rows of [_height] as zones above the list that shows them.
class const _Rows({
  required final ScrollController scroll,
  required final List<int> taps,
  required final Interaction host,
  final bool slides = false,
  final bool takesStops = false,
  final List<Interaction> ofFirst = const [],
}) extends StatefulWidget {
  @override
  State<_Rows> createState() => _RowsState();
}

class _RowsState() extends State<_Rows> {
  late final _presses = [
    for (var i = 0; i < 100; i++)
      PressInteraction(
        role: InteractionRole.content,
        onTap: (t) => widget.taps.add(i),
      ),
  ];

  InputZoneFrame _frameOf(int row) => InputZoneFrame(
    Rect.fromLTWH(0, row * _height - widget.scroll.offset, 800, _height),
    clip: const Rect.fromLTWH(0, 0, 800, 600),
  );

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: InputZones<int>(
      zones: [
        for (var i = 0; i < 100; i++)
          InputZone(
            id: i,
            interactions: [_presses[i], if (i == 0) ...widget.ofFirst],
          ),
      ],
      frameOf: _frameOf,
      frames: widget.scroll,
      slides: widget.slides,
      slidesFrom: (position) => true,
      takesStops: widget.takesStops,
      interactions: [widget.host],
      child: ListView.builder(
        controller: widget.scroll,
        itemCount: 100,
        itemExtent: _height,
        itemBuilder: (context, i) => const SizedBox.expand(),
      ),
    ),
  );
}

void main() {
  late ScrollController scroll;
  late List<int> taps;
  late _Host host;

  setUp(() {
    scroll = ScrollController();
    taps = [];
    host = _Host();
  });
  tearDown(() => scroll.dispose());

  Future<void> show(
    WidgetTester tester, {
    bool slides = false,
    bool takesStops = false,
  }) => tester.pumpWidget(
    _Rows(
      scroll: scroll,
      taps: taps,
      host: host,
      slides: slides,
      takesStops: takesStops,
    ),
  );

  Future<void> glide(WidgetTester tester) async {
    await tester.fling(find.byType(ListView), const Offset(0, -200), 1500);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final before = scroll.offset;
    await tester.pump(const Duration(milliseconds: 16));
    expect(scroll.offset, greaterThan(before));
  }

  for (final slides in [false, true]) {
    final kind = slides ? 'zones a finger slides over' : 'zones';
    testWidgets('a touch that stops a gliding list reaches none of the $kind '
        'in it; the next one does', (tester) async {
      await show(tester, slides: slides);
      await glide(tester);
      final heard = host.downs;
      final finger = await tester.startGesture(const Offset(400, 310));
      final stopped = scroll.offset;
      await tester.pump(const Duration(milliseconds: 50));
      await finger.moveBy(const Offset(0, 5));
      await tester.pump(const Duration(milliseconds: 50));
      await finger.up();
      await tester.pumpAndSettle();
      expect(scroll.offset, stopped);
      expect(host.downs, heard + 1);
      expect(taps, isEmpty);

      await tester.tapAt(const Offset(400, 310));
      expect(taps, [(stopped + 310) ~/ _height]);
    });
  }

  for (final slides in [false, true]) {
    final kind = slides ? 'zones a finger slides over' : 'zones';
    testWidgets('a touch that stops a gliding list presses one of the $kind '
        'where they take it, unless it drags the list on', (tester) async {
      await show(tester, slides: slides, takesStops: true);
      await glide(tester);
      final finger = await tester.startGesture(const Offset(400, 310));
      final stopped = scroll.offset;
      await tester.pump(const Duration(milliseconds: 80));
      await finger.up();
      expect(scroll.offset, stopped);
      expect(taps, [(stopped + 310) ~/ _height]);
      taps.clear();

      await glide(tester);
      final caught = await tester.startGesture(const Offset(400, 310));
      final from = scroll.offset;
      for (var i = 0; i < 5; i++) {
        await caught.moveBy(const Offset(0, -20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(scroll.offset, greaterThan(from + 60));
      await caught.up();
      await tester.pumpAndSettle();
      expect(taps, isEmpty);
    });
  }

  testWidgets('a second finger on a list that a first one drags reaches no '
      'zone', (tester) async {
    await show(tester);
    final first = await tester.startGesture(const Offset(200, 400));
    for (var i = 0; i < 5; i++) {
      await first.moveBy(const Offset(0, -20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(scroll.offset, greaterThan(0));
    await tester.tapAt(const Offset(600, 300));
    expect(taps, isEmpty);
    await first.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a finger that may slide over zones keeps the one it holds, and '
      'the list where it is, whatever a second one does', (tester) async {
    await show(tester, slides: true);
    final first = await tester.startGesture(const Offset(200, 120));
    await tester.pump(const Duration(milliseconds: 200));
    final second = await tester.startGesture(const Offset(600, 400));
    for (var i = 0; i < 10; i++) {
      await second.moveBy(const Offset(0, -20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(scroll.offset, 0);
    await second.up();
    expect(taps, isEmpty);
    await first.up();
    expect(taps, [120 ~/ _height]);
    await tester.pumpAndSettle();

    final next = await tester.startGesture(const Offset(600, 400));
    for (var i = 0; i < 5; i++) {
      await next.moveBy(const Offset(0, -20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(scroll.offset, greaterThan(0));
    await next.up();
    await tester.pumpAndSettle();
  }, variant: _drags);

  testWidgets('a second finger takes the list on from the one that drags it '
      'over zones it may slide over', (tester) async {
    await show(tester, slides: true);
    final first = await tester.startGesture(const Offset(200, 400));
    for (var i = 0; i < 5; i++) {
      await first.moveBy(const Offset(0, -20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final dragged = scroll.offset;
    expect(dragged, greaterThan(0));
    final second = await tester.startGesture(const Offset(600, 400));
    for (var i = 0; i < 5; i++) {
      await second.moveBy(const Offset(0, -20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(scroll.offset, greaterThan(dragged));
    await second.up();
    await first.up();
    await tester.pumpAndSettle();
    expect(taps, isEmpty);
  }, variant: _drags);

  testWidgets('the wheel scrolls the list, unless the zone under it or the '
      'host goes before the scrolls', (tester) async {
    final ofHost = _Wheel();
    final ofFirst = _Wheel();
    Future<void> roll(double y) async {
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: Offset(400, y),
          scrollDelta: const Offset(0, 30),
        ),
      );
      await tester.pump();
    }

    await tester.pumpWidget(
      _Rows(scroll: scroll, taps: taps, host: host, ofFirst: [ofFirst]),
    );
    await roll(_height / 2);
    expect(ofFirst.deltas, const [Offset(0, 30)]);
    expect(scroll.offset, 0);
    await roll(_height * 3 / 2);
    expect(ofFirst.deltas, hasLength(1));
    expect(scroll.offset, 30);
    await tester.pumpWidget(_Rows(scroll: scroll, taps: taps, host: ofHost));
    await roll(_height * 3 / 2);
    expect(ofHost.deltas, const [Offset(0, 30)]);
    expect(scroll.offset, 30);
  });

  testWidgets('a zone on a bar above the gliding list takes the touch', (
    tester,
  ) async {
    var tapped = 0;
    final frames = ValueNotifier(0);
    addTearDown(frames.dispose);
    final press = [PressInteraction(onTap: (t) => tapped++)];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: InputZones<int>(
          zones: [InputZone(id: 0, interactions: press)],
          frameOf: (id) =>
              const InputZoneFrame(Rect.fromLTWH(0, 0, 800, _height)),
          frames: frames,
          child: Stack(
            children: [
              ListView.builder(
                controller: scroll,
                itemCount: 100,
                itemExtent: _height,
                itemBuilder: (context, i) => const SizedBox.expand(),
              ),
              const SizedBox(
                width: 800,
                height: _height,
                child: ColoredBox(color: Color(0xFF888888)),
              ),
            ],
          ),
        ),
      ),
    );
    await glide(tester);
    await tester.tapAt(const Offset(400, 20));
    expect(tapped, 1);
    await tester.pumpAndSettle();
  });
}
