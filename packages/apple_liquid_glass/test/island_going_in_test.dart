import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'scenarios/scenario_support.dart';
import 'support/capturing_view.dart';

const _renderers = <GlassRenderer>[
  LiquidGlassRenderer(),
  FakeGlassRenderer(),
  FlatGlassRenderer(),
];

const double _height = 60;

/// An island `a` of [onto] [lead] from the start of a row, and while [there]
/// two more 12 apart from it and from each other, `b` of [glass] and, in one
/// union with it, `c`, where [united]; or `a` and `b` in one, where [joined].
class const _Row({
  required final bool there,
  final bool neighbour = true,
  final double lead = 0,
  final Glass glass = const Glass.regular(),
  final Glass onto = const Glass.regular(),
  final bool united = false,
  final bool joined = false,
  final bool slides = false,
  final Color? mark,
  final GlassRenderer? renderer,
  final TextDirection direction = TextDirection.ltr,
}) extends StatelessWidget {
  Widget _island(String id) => GlassIsland(
    key: ValueKey(id),
    id: id,
    union: joined || united && id != 'a' ? #one : null,
    glass: id == 'a' ? onto : glass,
    child: SizedBox(
      width: 90,
      height: _height,
      child: switch (mark) {
        final mark? when id != 'a' => Center(
          child: ColoredBox(
            color: mark,
            child: const SizedBox.square(dimension: 20),
          ),
        ),
        _ => null,
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final children = [
      SizedBox(key: const ValueKey('lead'), width: lead),
      if (neighbour)
        _island('a')
      else
        const SizedBox(key: ValueKey('gone'), width: 90, height: _height),
      if (there)
        for (final id in ['b', if (united) 'c']) ...[
          SizedBox(key: ValueKey('gap-$id'), width: 12),
          _island(id),
        ],
    ];
    return scenarioApp(
      Directionality(
        textDirection: direction,
        child: ColoredBox(
          color: const Color(0xFF6090C0),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: GlassContainer(
              spacing: 40,
              child: SizedBox(
                width: 400,
                height: _height,
                child: slides
                    ? MotionLayout(
                        layoutBuilder: (context, children) =>
                            Row(children: children),
                        children: children,
                      )
                    : Row(children: children),
              ),
            ),
          ),
        ),
      ),
      renderer: renderer,
    );
  }
}

class const _Host(final _Row row) extends StatefulWidget {
  @override
  State<_Host> createState() => _HostState();
}

class _HostState() extends State<_Host> {
  late _Row _row = widget.row;

  void show(_Row row) => setState(() => _row = row);

  @override
  Widget build(BuildContext context) => _row;
}

Future<void> _turn(WidgetTester tester, _Row row) async {
  final host = tester.state<_HostState>(find.byType(_Host));
  withGlassContainerAnimation(() => host.show(row));
  await tester.pump();
}

final Finder _a = find.byKey(const ValueKey('a'));

/// The one body that shows beside the neighbour's, or null once none does.
GlassContainerBody? _goingIn(WidgetTester tester) {
  final probe = tester.probeGlassContainer();
  final neighbour = probe.island(_a);
  return probe.bodies
      .where((body) => body.isShown && body != neighbour)
      .singleOrNull;
}

/// That body in each frame until none shows.
Stream<GlassContainerBody> _way(WidgetTester tester) async* {
  for (var body = _goingIn(tester); body != null; body = _goingIn(tester)) {
    yield body;
    await tester.pump(glassPumpStep);
  }
}

void main() {
  setUpAll(precacheGlass);

  for (final renderer in _renderers) {
    testWidgets('the glass of $renderer that shrinks into its neighbour stays '
        'as dense as that, while what lies on it fades', (tester) async {
      const black = Color(0xFF000000);
      final view = CapturingView(
        tester,
        logicalSize: const Size(440, 100),
        pixelRatio: 1,
      );
      Future<List<int>> middles({Color? mark}) async {
        _Row row({required bool there}) =>
            _Row(there: there, mark: mark, renderer: renderer);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          View(view: view, child: _Host(row(there: true))),
          wrapWithView: false,
        );
        await tester.settleMotion();
        await _turn(tester, row(there: false));
        return [
          await for (final body in _way(tester))
            (await view.pixels()).at(body.scaledRect.center).g,
        ];
      }

      final glass = await middles();
      expect(glass.length, greaterThan(8));
      for (final (i, level) in glass.indexed) {
        expect(level, closeTo(glass.first, 4), reason: 'glass, frame $i');
      }

      final marked = await middles(mark: black);
      expect(marked.first, 0);
      for (final (i, level) in marked.indexed.skip(1)) {
        expect(
          level,
          greaterThanOrEqualTo(marked[i - 1] - 2),
          reason: 'content, frame $i',
        );
        expect(
          level - marked[i - 1],
          lessThan(60),
          reason: 'content, frame $i',
        );
      }
      expect(marked.last, closeTo(glass.last, 20));
    });
  }

  const blue = Glass.regular(tint: Color(0xFF0000FF));
  for (final renderer in _renderers) {
    for (final united in [false, true]) {
      for (final (name, glass, onto) in const [
        ('plain glass into blue', Glass.regular(), blue),
        ('blue glass into plain', blue, Glass.regular()),
      ]) {
        testWidgets('$name, united: $united, takes its color on the way, '
            '$renderer', (tester) async {
          final view = CapturingView(
            tester,
            logicalSize: const Size(440, 100),
            pixelRatio: 1,
          );
          _Row row({required bool there}) => _Row(
            there: there,
            glass: glass,
            onto: onto,
            united: united,
            renderer: renderer,
          );
          await tester.pumpWidget(
            View(view: view, child: _Host(row(there: true))),
            wrapWithView: false,
          );
          await tester.settleMotion();
          await _turn(tester, row(there: false));
          await tester.pumpMotionFrames(6);
          final back = _goingIn(tester)!;
          Future<int> redAt(Offset at) async => (await view.pixels()).at(at).r;
          final turning = await redAt(back.scaledRect.center);
          await _turn(tester, row(there: true));
          expect(
            await redAt(back.scaledRect.center),
            closeTo(turning, 12),
            reason: 'as it comes back',
          );
          await tester.settleMotion();

          await _turn(tester, row(there: false));
          var before = await redAt(_goingIn(tester)!.scaledRect.center);
          late Offset last;
          await for (final body in _way(tester)) {
            last = body.scaledRect.center;
            final red = await redAt(last);
            expect(red, closeTo(before, 60));
            before = red;
          }
          expect(await redAt(last), closeTo(before, 6), reason: 'as it goes');
        });
      }
    }
  }

  for (final (name, united, slides) in const [
    ('an island', false, false),
    ('an island whose layout keeps it', false, true),
    ('a union', true, false),
  ]) {
    for (final direction in TextDirection.values) {
      testWidgets('$name goes only once its glass lies in that of its '
          'neighbour, $direction', (tester) async {
        _Row row({required bool there}) => _Row(
          there: there,
          united: united,
          slides: slides,
          direction: direction,
        );
        await tester.pumpWidget(_Host(row(there: true)));
        await tester.settleMotion();
        await _turn(tester, row(there: false));
        var frames = 0;
        late Rect last;
        await for (final body in _way(tester)) {
          expect(body.opacity, 1, reason: 'frame $frames');
          last = body.scaledRect;
          frames++;
        }
        expect(frames, greaterThan(8));
        final neighbour = tester.probeGlassContainer().island(_a)!.scaledRect;
        expect(
          neighbour.inflate(4).expandToInclude(last),
          neighbour.inflate(4),
        );
        await tester.settleMotion();
        expect(_goingIn(tester), isNull);
      });
    }
  }

  for (final (name, next) in const [
    ('goes too', _Row(there: false, neighbour: false)),
    ('moves from over it', _Row(there: false, lead: 250)),
  ]) {
    testWidgets('from the frame its neighbour $name, its glass fades with its '
        'content, without a jump', (tester) async {
      await tester.pumpWidget(const _Host(_Row(there: true)));
      await tester.settleMotion();
      await _turn(tester, const _Row(there: false));
      await tester.pumpMotionFrames(4);
      expect(_goingIn(tester)!.opacity, 1);
      await _turn(tester, next);
      double shown() => tester
          .probeGlassContainer()
          .leaving
          .where((body) => body.isShown)
          .map((body) => body.opacity)
          .fold(0, math.max);
      expect(shown(), greaterThan(0.8));
      var before = shown();
      var paled = false;
      while (shown() > 0) {
        expect(before - shown(), lessThan(0.3));
        before = shown();
        paled |= before < 0.5;
        await tester.pump(glassPumpStep);
      }
      expect(paled, isTrue);
    });
  }

  testWidgets('glass of another kind than its neighbour fades with its '
      'content', (tester) async {
    await tester.pumpWidget(
      const _Host(_Row(there: true, glass: Glass.clear())),
    );
    await tester.settleMotion();
    await _turn(tester, const _Row(there: false, glass: Glass.clear()));
    await tester.pumpMotionFrames(6);
    expect(_goingIn(tester)!.opacity, inExclusiveRange(0, 1));
  });

  testWidgets('an island that comes back on its way in keeps its glass and '
      'its place', (tester) async {
    await tester.pumpWidget(const _Host(_Row(there: true)));
    await tester.settleMotion();
    await _turn(tester, const _Row(there: false));
    await tester.pumpMotionFrames(6);
    final body = _goingIn(tester)!;
    await _turn(tester, const _Row(there: true));
    final back = tester.probeGlassContainer().island(
      find.byKey(const ValueKey('b')),
    )!;
    expect(
      (back.scaledRect.center - body.scaledRect.center).distance,
      lessThan(6),
    );
    for (var i = 0; i < 30; i++) {
      expect(
        tester
            .probeGlassContainer()
            .island(find.byKey(const ValueKey('b')))!
            .opacity,
        1,
        reason: 'frame $i',
      );
      await tester.pump(glassPumpStep);
    }
  });

  testWidgets('glass that has gone in its neighbour does not show again as its '
      'island comes back into one union with it', (tester) async {
    _Row row({required bool there, bool joined = true}) =>
        _Row(there: there, joined: joined, slides: true);
    Iterable<GlassContainerBody> shown() =>
        tester.probeGlassContainer().bodies.where((body) => body.isShown);

    await tester.pumpWidget(_Host(row(there: true, joined: false)));
    await tester.settleMotion();
    await _turn(tester, row(there: false));
    await tester.pumpMotionFrames(8);
    expect(shown(), hasLength(2));
    while (shown().length > 1) {
      await tester.pump(glassPumpStep);
    }
    await tester.pumpMotionFrames(2);
    await _turn(tester, row(there: true));
    for (var i = 0; i < 30; i++) {
      expect(shown(), hasLength(1), reason: 'frame $i');
      await tester.pump(glassPumpStep);
    }
  });
}
