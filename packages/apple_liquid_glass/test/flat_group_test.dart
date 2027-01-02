// The one body close surfaces of a group run together into on flat glass: what
// it looks like, whose it is, and that it stands where its members do in every
// frame. How high its neck is, against real glass: island_neck_host_test.dart.

import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_test/same_bytes.dart';

import 'support/capturing_view.dart';

const _scene = Key('scene');
const _size = Size(400, 200);
const _ratio = 2.0;
const _spacing = 40.0;

const _blue = Glass.regular(tint: Color(0xFF007AFF));
const _orange = Glass.regular(tint: Color(0xFFFF9500));
const _clear = Glass.clear();
const _white = Color(0xFFFFFFFF);
const _black = Color(0xFF000000);

typedef _Pixel = ({int r, int g, int b, int a});

int _apart(_Pixel a, _Pixel b) => [
  (a.r - b.r).abs(),
  (a.g - b.g).abs(),
  (a.b - b.b).abs(),
].reduce(math.max);

_Pixel _mean(RgbaPixels pixels, Rect rect) {
  var (r, g, b, a, count) = (0, 0, 0, 0, 0);
  for (var y = rect.top; y < rect.bottom; y += 1 / _ratio) {
    for (var x = rect.left; x < rect.right; x += 1 / _ratio) {
      final pixel = pixels.at(Offset(x, y));
      r += pixel.r;
      g += pixel.g;
      b += pixel.b;
      a += pixel.a;
      count++;
    }
  }
  return (r: r ~/ count, g: g ~/ count, b: b ~/ count, a: a ~/ count);
}

Widget _surface({
  Glass glass = _blue,
  Size size = const Size(100, 60),
  Widget? child,
  Key? key,
}) => GlassSurface(
  key: key,
  glass: glass,
  child: SizedBox.fromSize(size: size, child: child),
);

Widget _at(double left, Widget child, {double top = 70}) =>
    Positioned(left: left, top: top, child: child);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Color ground = _white,
  GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
  double? spacing = _spacing,
}) async {
  tester.view
    ..devicePixelRatio = _ratio
    ..physicalSize = _size * _ratio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _scene,
      child: GlassTestApp(
        traits: traits,
        home: ColoredBox(
          color: ground,
          child: GlassGroup(
            spacing: spacing,
            child: child,
          ),
        ),
      ),
    ),
  );
}

Future<RgbaPixels> _pixels(WidgetTester tester) =>
    boundaryPixels(tester, find.byKey(_scene), pixelRatio: _ratio);

void main() {
  // Two surfaces of 100 by 60, 8 points apart: the neck's middle is at 204.
  const neck = Offset(204, 100);

  testWidgets('each part of the body wears the look of its own member', (
    tester,
  ) async {
    Widget pair({required bool alone}) => Stack(
      children: [
        _at(100, _surface()),
        if (!alone) _at(208, _surface(glass: _orange)),
      ],
    );
    await _pump(tester, pair(alone: false));
    final joined = await _pixels(tester);
    await _pump(tester, pair(alone: true));
    final alone = await _pixels(tester);

    // Past the reach of its neighbour a member looks as it does on its own,
    // its rim and its shadow included. A sample of a pixel falls on either side
    // of an edge a hundredth of a point away, so squares of 2 points are
    // compared.
    var worst = 0;
    for (double y = 60; y < 145; y += 2) {
      for (double x = 85; x < 150; x += 2) {
        final square = Rect.fromLTWH(x, y, 2, 2);
        worst = math.max(
          worst,
          _apart(_mean(joined, square), _mean(alone, square)),
        );
      }
    }
    expect(worst, lessThanOrEqualTo(12));

    final blue = joined.at(const Offset(130, 100));
    final orange = joined.at(const Offset(280, 100));
    final between = joined.at(neck);
    expect(blue, (r: 0, g: 122, b: 255, a: 255));
    expect(orange, (r: 255, g: 149, b: 0, a: 255));
    expect(between.r, closeTo(128, 12));
    expect(between.b, closeTo(128, 12));
  });

  testWidgets('clear and regular glass run together with their own kind '
      'alone', (tester) async {
    for (final (left, right, joined) in [
      (const Glass.clear(), const Glass.clear(), true),
      (const Glass.regular(), const Glass.regular(), true),
      (const Glass.clear(), const Glass.regular(), false),
    ]) {
      await _pump(
        tester,
        Stack(
          children: [
            _at(100, _surface(glass: left)),
            _at(208, _surface(glass: right)),
          ],
        ),
        ground: _black,
      );
      expect(
        (await _pixels(tester)).at(neck).r > 0,
        joined,
        reason: '$left beside $right',
      );
    }
  });

  testWidgets('the body is opaque under Reduce Transparency, its neck too', (
    tester,
  ) async {
    Future<_Pixel> neckOver(Color ground, Brightness brightness) async {
      await _pump(
        tester,
        Stack(
          children: [
            _at(100, _surface(glass: const Glass.regular())),
            _at(208, _surface(glass: const Glass.regular())),
          ],
        ),
        ground: ground,
        traits: GlassTraitsOverrideData(
          brightness: brightness,
          reduceTransparency: true,
        ),
      );
      return (await _pixels(tester)).at(neck);
    }

    for (final (brightness, color) in [
      (Brightness.light, (r: 255, g: 255, b: 255, a: 255)),
      (Brightness.dark, (r: 0x2C, g: 0x2C, b: 0x2E, a: 255)),
    ]) {
      expect(await neckOver(_black, brightness), color);
      expect(await neckOver(const Color(0xFF00FF00), brightness), color);
    }
  });

  testWidgets('the neck follows a member in the frame that moves it', (
    tester,
  ) async {
    final left = ValueNotifier<double>(270);
    addTearDown(left.dispose);
    // Moved by paint alone, under a boundary: the group is told of nothing.
    Widget moving(ValueNotifier<double> left) => Stack(
      children: [
        _at(100, _surface()),
        ListenableBuilder(
          listenable: left,
          builder: (context, child) => Transform.translate(
            offset: Offset(left.value, 70),
            child: child,
          ),
          child: RepaintBoundary(child: _surface()),
        ),
      ],
    );
    await _pump(tester, moving(left));
    var last = 0;
    for (double x = 260; x >= 204; x -= 8) {
      left.value = x;
      await tester.pump();
      final drawn = await _pixels(tester);
      var tall = 0;
      for (var y = 60.0; y < 140; y += 1 / _ratio) {
        if (_apart(drawn.at(Offset((200 + x) / 2, y)), (
              r: 255,
              g: 255,
              b: 255,
              a: 255,
            )) >
            128) {
          tall++;
        }
      }
      expect(tall, greaterThanOrEqualTo(last), reason: 'at $x');
      last = tall;
      if (x >= 240) expect(tall, 0, reason: 'at $x');

      final still = ValueNotifier(x);
      addTearDown(still.dispose);
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, moving(still));
      final rested = await _pixels(tester);
      expect(drawn.bytes, sameBytesAs(rested.bytes), reason: 'at $x');
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, moving(left));
    }
    expect(last / _ratio, closeTo(39, 1));
  });

  testWidgets('one that is not drawn has no part in the body', (tester) async {
    for (final (name, hide) in <(String, Widget Function(Widget))>[
      ('offstage', (child) => Offstage(child: child)),
      ('at no opacity', (child) => Opacity(opacity: 0, child: child)),
      (
        'hidden by the motion library',
        (child) => MotionVisibility(
          visible: const AlwaysStoppedAnimation(false),
          child: child,
        ),
      ),
      (
        'posed at no opacity',
        (child) => MotionPosed(
          pose: const MotionPose(opacity: 0),
          child: child,
        ),
      ),
    ]) {
      await _pump(
        tester,
        Stack(
          children: [
            _at(92, hide(_surface(glass: _orange))),
            _at(200, _surface()),
            _at(308, _surface()),
          ],
        ),
      );
      final drawn = await _pixels(tester);
      expect(
        drawn.at(const Offset(150, 100)),
        (r: 255, g: 255, b: 255, a: 255),
        reason: name,
      );
      // The other two still run together, though it came first.
      expect(
        drawn.at(const Offset(304, 100)),
        (r: 0, g: 122, b: 255, a: 255),
        reason: name,
      );
    }
  });

  testWidgets('one faded by what is around it draws a body of its own', (
    tester,
  ) async {
    for (final (name, fade) in <(String, Widget Function(Widget))>[
      ('Opacity', (child) => Opacity(opacity: 0.5, child: child)),
      (
        'MotionPosed',
        (child) => MotionPosed(
          pose: const MotionPose(opacity: 0.5),
          child: child,
        ),
      ),
    ]) {
      await _pump(
        tester,
        Stack(
          children: [
            _at(100, _surface()),
            _at(208, fade(_surface())),
          ],
        ),
      );
      final drawn = await _pixels(tester);
      expect(drawn.at(neck).r, greaterThan(200), reason: name);
      expect(
        drawn.at(const Offset(150, 100)),
        (r: 0, g: 122, b: 255, a: 255),
        reason: name,
      );
      expect(drawn.at(const Offset(260, 100)).r, closeTo(128, 2), reason: name);
    }
  });

  testWidgets('those faded, blurred or clipped together keep their body in '
      'there', (tester) async {
    for (final (name, veil) in <(String, Widget Function(Widget))>[
      ('Opacity', (child) => Opacity(opacity: 0.5, child: child)),
      (
        'FadeTransition',
        (child) => FadeTransition(
          opacity: const AlwaysStoppedAnimation(0.5),
          child: child,
        ),
      ),
      (
        'MotionPosed at half opacity',
        (child) => MotionPosed(
          pose: const MotionPose(opacity: 0.5),
          child: child,
        ),
      ),
      (
        'MotionPosed with a blur',
        (child) => MotionPosed(
          pose: const MotionPose(opacity: 0.5, blur: 1),
          child: child,
        ),
      ),
      ('ClipRect', (child) => ClipRect(child: child)),
    ]) {
      await _pump(
        tester,
        veil(
          Stack(
            children: [
              _at(100, top: 20, _surface()),
              _at(208, top: 20, _surface()),
              _at(154, top: 140, _surface(size: const Size(100, 40))),
            ],
          ),
        ),
      );
      final drawn = await _pixels(tester);
      expect(
        _apart(
          drawn.at(const Offset(204, 50)),
          drawn.at(const Offset(204, 160)),
        ),
        lessThanOrEqualTo(2),
        reason: name,
      );
    }
  });

  for (final (name, zooms, reduceMotion) in [
    ('slides', false, false),
    ('fades', false, true),
    ('zooms', true, false),
  ]) {
    testWidgets('a page that $name takes the body of its surfaces with it', (
      tester,
    ) async {
      final navigator = GlobalKey<NavigatorState>();
      final source = MotionSource();
      Widget pages() => Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reduceMotion),
          child: Stack(
            children: [
              _at(
                0,
                top: 0,
                MotionSourceBox(
                  source: source,
                  child: const SizedBox(width: 9, height: 9),
                ),
              ),
              Positioned.fill(
                child: Navigator(
                  key: navigator,
                  onGenerateRoute: (_) => GlassPageRoute<void>(
                    builder: (_) => const SizedBox.expand(),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await _pump(tester, pages());
      navigator.currentState!
          .push(
            GlassPageRoute<void>(
              source: zooms ? source : null,
              builder: (_) => GlassGroup(
                spacing: _spacing,
                child: Stack(
                  children: [
                    _at(100, top: 20, _surface(key: const Key('left'))),
                    _at(208, top: 20, _surface(key: const Key('right'))),
                    _at(
                      154,
                      top: 140,
                      _surface(
                        key: const Key('alone'),
                        size: const Size(100, 40),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
          .ignore();
      await tester.settleMotion();

      // The neck is drawn as the one that stands alone in the page is, and
      // where the page has it.
      Future<bool> together(String reason) async {
        Rect rectOf(String key) => tester.getRect(find.byKey(Key(key)));
        final between = Offset.lerp(
          rectOf('left').centerRight,
          rectOf('right').centerLeft,
          0.5,
        )!;
        final alone = rectOf('alone').center;
        // The app's debug banner lies in the corner.
        if (between.dx > _size.width - 60) return false;
        final drawn = await _pixels(tester);
        expect(
          _apart(drawn.at(between), drawn.at(alone)),
          lessThanOrEqualTo(2),
          reason: reason,
        );
        return true;
      }

      expect(await together('at rest'), isTrue);
      navigator.currentState!.pop();
      await tester.pump();
      var seen = 0;
      for (var frame = 0; frame < 8; frame++) {
        await tester.pump(const Duration(milliseconds: 8));
        if (await together('frame $frame')) seen++;
      }
      expect(seen, greaterThan(2));
      await tester.settleMotion();
    });
  }

  for (final reduceMotion in [false, true]) {
    testWidgets('surfaces of two pages stay apart as one page '
        '${reduceMotion ? 'fades' : 'slides'} over the other', (tester) async {
      GlassPageRoute<void> page(Widget surface) =>
          GlassPageRoute<void>(builder: (_) => Stack(children: [surface]));
      Future<List<int>> pictureOf(double spacing, int frame) async {
        final navigator = GlobalKey<NavigatorState>();
        await _pump(
          tester,
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(disableAnimations: reduceMotion),
              child: Navigator(
                key: navigator,
                onGenerateRoute: (_) => page(_at(100, _surface())),
              ),
            ),
          ),
          spacing: spacing,
        );
        navigator.currentState!.push(page(_at(20, _surface()))).ignore();
        await tester.pump();
        await tester.pump(Duration(milliseconds: 40 * frame));
        final drawn = await _pixels(tester);
        await tester.settleMotion();
        return drawn.bytes;
      }

      for (var frame = 1; frame < 8; frame++) {
        final near = await pictureOf(_spacing, frame);
        final apart = await pictureOf(1, frame);
        expect(listEquals(near, apart), isTrue, reason: 'frame $frame');
      }
    });
  }

  testWidgets('a surface in the content of another has no part in the body', (
    tester,
  ) async {
    await _pump(
      tester,
      Stack(
        children: [
          _at(
            100,
            _surface(
              child: Align(
                alignment: Alignment.centerRight,
                child: _surface(glass: _orange, size: const Size(20, 20)),
              ),
            ),
          ),
          _at(208, _surface()),
        ],
      ),
    );
    final drawn = await _pixels(tester);
    expect(drawn.at(neck), (r: 0, g: 122, b: 255, a: 255));
    expect(drawn.at(const Offset(190, 100)).r, 255);
  });

  testWidgets('the content of every member lies over the body', (
    tester,
  ) async {
    const mark = ColoredBox(color: Color(0xFFFF0000));
    Widget marked(double left) => _at(
      left,
      _surface(
        child: const Center(
          child: SizedBox.square(dimension: 20, child: mark),
        ),
      ),
    );
    // In a stack, and in a scroll view, which draws its first sliver last.
    for (final (name, child) in <(String, Widget)>[
      ('a stack', Stack(children: [marked(100), marked(208)])),
      (
        'a scroll view',
        Center(
          child: SizedBox(
            width: 208,
            height: 100,
            child: CustomScrollView(
              scrollDirection: Axis.horizontal,
              slivers: [
                for (final gap in [8.0, 0.0])
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(right: gap),
                      child: Center(
                        child: _surface(
                          child: const Center(
                            child: SizedBox.square(dimension: 20, child: mark),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ]) {
      await _pump(tester, child);
      final drawn = await _pixels(tester);
      final marks = [
        for (final element in find.byWidget(mark).evaluate())
          tester.getCenter(find.byElementPredicate((at) => at == element)),
      ];
      expect(marks, hasLength(2));
      for (final center in marks) {
        expect(
          drawn.at(center),
          (r: 255, g: 0, b: 0, a: 255),
          reason: '$name, at $center',
        );
      }
      expect(
        drawn.at(Offset.lerp(marks.first, marks.last, 0.5)!),
        (r: 0, g: 122, b: 255, a: 255),
        reason: name,
      );
    }
  });

  testWidgets('glass that lies over glass of another kind lies under the '
      'content of both', (tester) async {
    const mark = ColoredBox(color: Color(0xFFFF0000));
    const red = (r: 255, g: 0, b: 0, a: 255);
    Widget marked({required Glass glass, required Alignment at}) => _surface(
      glass: glass,
      child: Align(
        alignment: at,
        child: const SizedBox.square(dimension: 20, child: mark),
      ),
    );
    Widget pair({required double clear}) => Stack(
      children: [
        _at(100, marked(glass: _blue, at: Alignment.center)),
        _at(clear, marked(glass: _clear, at: Alignment.centerRight)),
      ],
    );
    // From 120 on the clear one covers the mark of the other.
    await _pump(tester, pair(clear: 120));
    var drawn = await _pixels(tester);
    expect(drawn.at(const Offset(150, 100)), red);
    expect(drawn.at(const Offset(210, 100)), red);
    // It still lies over the body of the other, by which it is lighter.
    expect(drawn.at(const Offset(110, 100)), (r: 0, g: 122, b: 255, a: 255));
    expect(drawn.at(const Offset(180, 100)).r, greaterThan(40));

    // In the frame that takes it off the other, and brings it back.
    await _pump(tester, pair(clear: 240));
    drawn = await _pixels(tester);
    expect(drawn.at(const Offset(180, 100)), (r: 0, g: 122, b: 255, a: 255));
    expect(drawn.at(const Offset(150, 100)), red);
    expect(drawn.at(const Offset(330, 100)), red);
    await _pump(tester, pair(clear: 120));
    drawn = await _pixels(tester);
    expect(drawn.at(const Offset(150, 100)), red);
    expect(drawn.at(const Offset(180, 100)).r, greaterThan(40));
  });

  testWidgets('a scroll takes the body along, cut where its view ends', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    // Chips of 60, 8 points apart, in a view from 100 to 300.
    Widget chips() => Center(
      child: SizedBox(
        width: 200,
        height: 100,
        child: ListView.builder(
          controller: controller,
          scrollDirection: Axis.horizontal,
          itemCount: 40,
          itemExtent: 68,
          itemBuilder: (context, index) => Align(
            alignment: Alignment.centerLeft,
            child: _surface(size: const Size.square(60)),
          ),
        ),
      ),
    );
    await _pump(tester, chips());
    for (final offset in [0.0, 3.0, 40.0, 64.0, 67.0, 69.0, 700.0, 333.0]) {
      controller.jumpTo(offset);
      await tester.pump();
      final drawn = await _pixels(tester);
      // From 2 on, past the rim of the first chip.
      for (final x in [
        for (var x = 1.0; x < 100; x++) x,
        for (var x = 102.0; x < _size.width; x++) x,
      ]) {
        expect(
          drawn.at(Offset(x, 100)),
          x >= 100 && x < 300
              ? (r: 0, g: 122, b: 255, a: 255)
              : (r: 255, g: 255, b: 255, a: 255),
          reason: 'at $x, scrolled to $offset',
        );
      }
    }
  });

  testWidgets('the body goes on as the member that draws it leaves', (
    tester,
  ) async {
    Widget row({required bool first}) => ClipRect(
      child: Stack(
        children: [
          if (first) _at(92, _surface(key: const Key('first'))),
          _at(200, _surface(key: const Key('second'))),
          _at(308, _surface(key: const Key('third'))),
        ],
      ),
    );
    await _pump(tester, row(first: true));
    expect((await _pixels(tester)).at(const Offset(196, 100)).r, 0);
    await _pump(tester, row(first: false));
    final drawn = await _pixels(tester);
    expect(drawn.at(const Offset(150, 100)).r, 255);
    expect(drawn.at(const Offset(250, 100)).r, 0);
    expect(drawn.at(const Offset(304, 100)).r, 0);

    // The last one that is left draws its own.
    await _pump(
      tester,
      ClipRect(
        child: Stack(children: [_at(308, _surface(key: const Key('third')))]),
      ),
    );
    final last = await _pixels(tester);
    expect(last.at(const Offset(350, 100)).r, 0);
    expect(last.at(const Offset(304, 100)).r, greaterThan(200));
  });

  testWidgets('surfaces of a group that merges none stay apart', (
    tester,
  ) async {
    final pair = Stack(
      children: [_at(100, _surface()), _at(208, _surface())],
    );
    await _pump(tester, pair);
    expect((await _pixels(tester)).at(neck).r, 0);
    await _pump(tester, pair, spacing: null);
    expect((await _pixels(tester)).at(neck).r, greaterThan(200));
    await _pump(tester, pair);
    expect((await _pixels(tester)).at(neck).r, 0);
  });
}
