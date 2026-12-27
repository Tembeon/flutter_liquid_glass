import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_shadow.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'path_outlines.dart';
import 'shared.dart';
import 'submitted_scene_binding.dart';

const _window = Size(200, 240);
const _paneSize = Size(100, 48);

/// Where a list lies, under the bar that holds [_button].
const _listRect = Rect.fromLTWH(20, 70, 160, 150);

/// Where glass of another layer lies, which may share a read with [_page]'s.
const _toolbarRect = Rect.fromLTWH(3, 70, 12, 150);

Widget _at(Rect rect, Widget child) =>
    Positioned.fromRect(rect: rect, child: child);

const _rounded = RawGlass(
  shape: LiquidRoundedRectangle(radius: 12),
  child: SizedBox.expand(),
);

Widget _button([Widget pane = _rounded]) =>
    _at(const Offset(50, 8) & _paneSize, pane);

/// Glass that glows as far as it reaches, the end of a list's cut off.
final _glowing = RawGlass.live(
  frame: ValueNotifier(
    const LiquidGlassShapeFrame(
      shape: LiquidRoundedRectangle(radius: 12),
      glow: LiquidGlassGlow(
        center: Offset(50, 24),
        sigma: 30,
        gain: 0.6,
        wash: 0.2,
      ),
    ),
  ),
  child: const SizedBox.expand(),
);

/// Glass the list shows whole.
Widget _whole([Widget pane = _rounded]) =>
    _at(const Offset(50, 120) & _paneSize, pane);

Widget _rows(Widget pane) => Column(
  children: [
    for (var i = 0; i < 6; i++)
      Padding(
        padding: const EdgeInsets.all(6),
        child: SizedBox.fromSize(size: _paneSize, child: pane),
      ),
  ],
);

Widget _list(
  double scrolled, {
  Widget pane = _rounded,
  Clip clip = Clip.hardEdge,
}) => _at(
  _listRect,
  SingleChildScrollView(
    clipBehavior: clip,
    controller: ScrollController(initialScrollOffset: scrolled),
    child: _rows(pane),
  ),
);

/// A row in a list that [offset] scrolls.
Widget _scrolled(ScrollController offset) => _at(
  _listRect,
  RepaintBoundary(
    child: SingleChildScrollView(controller: offset, child: _rows(_rounded)),
  ),
);

/// Rows that [window] shows a part of, in a layer of their own if [apart].
Widget _seenThrough(
  ValueNotifier<Rect> window, {
  BorderRadius corners = BorderRadius.zero,
  bool apart = false,
}) {
  final rows = ClipRRect(
    clipper: _Window(window, corners),
    child: OverflowBox(
      alignment: Alignment.topCenter,
      maxHeight: double.infinity,
      child: _rows(_rounded),
    ),
  );
  return _at(_listRect, apart ? RepaintBoundary(child: rows) : rows);
}

/// Two panes of one blend group, the upper as far as [seen] shows it, if any.
Widget _pair(ValueNotifier<Rect>? seen) => LiquidGlassBlendGroup(
  blend: 24,
  child: Stack(
    children: [
      if (seen != null)
        ClipRRect(
          clipper: _Window(seen, BorderRadius.zero),
          child: Stack(
            children: [_at(const Rect.fromLTWH(30, 60, 120, 60), _rounded)],
          ),
        ),
      _at(const Rect.fromLTWH(40, 128, 120, 60), _rounded),
    ],
  ),
);

Widget _page(List<Widget> glass, {required bool fake}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      for (var i = 0; i < 12; i++)
        Positioned(
          left: 0,
          right: 0,
          top: i * 20,
          height: 20,
          child: ColoredBox(
            color: i.isEven ? const Color(0xFF3060C0) : const Color(0xFFE0A040),
          ),
        ),
      Positioned.fill(
        child: RawGlassLayer(
          fake: fake,
          settings: const GlassOptics.ios27Regular(),
          child: Stack(clipBehavior: Clip.none, children: glass),
        ),
      ),
      Positioned.fill(
        child: RawGlassLayer(
          fake: fake,
          settings: const GlassOptics.ios27Regular(),
          child: Stack(children: [_at(_toolbarRect, _rounded)]),
        ),
      ),
    ],
  ),
);

class _Window extends CustomClipper<RRect> {
  _Window(this.at, this.corners) : super(reclip: at);

  final ValueNotifier<Rect> at;
  final BorderRadius corners;

  @override
  RRect getClip(Size size) => corners.toRRect(at.value);

  @override
  bool shouldReclip(_Window oldClipper) =>
      oldClipper.at != at || oldClipper.corners != corners;
}

void main() {
  final binding = SubmittedSceneBinding()
    ..captureEachAt(_window.width, _window.height);

  Future<Uint8List> drawn(
    WidgetTester tester,
    List<Widget> glass, {
    required bool fake,
  }) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_page(glass, fake: fake));
    await tester.pump();
    return binding.nextFrameBytes(tester);
  }

  // [inside] where [box] shows, [outside] elsewhere.
  Uint8List cutTo(Rect box, Uint8List inside, Uint8List outside) {
    final width = _window.width.toInt();
    final bytes = Uint8List.fromList(outside);
    for (var y = box.top.toInt(); y < box.bottom; y++) {
      final from = (y * width + box.left.toInt()) * 4;
      final to = (y * width + box.right.toInt()) * 4;
      bytes.setRange(from, to, inside, from);
    }
    return bytes;
  }

  // Glass a cut crosses is worked out at every pixel, which uncut glass is
  // only near its corners, and the edge of cut fake glass is another path.
  void expectAlike(Uint8List shown, Uint8List expected, String what) {
    var off = 0;
    for (var at = 0; at < shown.length; at += 4) {
      var difference = 0;
      for (var channel = at; channel < at + 4; channel++) {
        final by = (shown[channel] - expected[channel]).abs();
        if (by > difference) difference = by;
      }
      if (difference > 8) off++;
    }
    expect(off, lessThanOrEqualTo(12), reason: '$what: pixels that differ');
  }

  for (final (kind, fake: fake, copies: copies) in const [
    ('real glass', fake: false, copies: false),
    ('real glass over copies', fake: false, copies: true),
    ('fake glass', fake: true, copies: false),
  ]) {
    group(kind, () {
      setUp(() => debugLiquidGlassReadsCopies = copies);

      for (final (name, pane) in [
        ('glass', _rounded),
        (
          'glass with a shadow',
          const RawGlass(
            shape: LiquidRoundedRectangle(radius: 12),
            shadows: [
              ShapeShadow(
                color: Color(0x80000000),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
            child: SizedBox.expand(),
          ),
        ),
        (
          'glass along a path',
          const RawGlass(
            shape: LiquidPathShape(starPath),
            child: SizedBox.expand(),
          ),
        ),
      ]) {
        testWidgets(
          'a list cuts its rows of $name with other glass beside it',
          (tester) async {
            useView(tester, _window);
            final outside = await drawn(tester, [
              _whole(pane),
              _button(pane),
            ], fake: fake);
            for (final scrolled in <double>[0, 10, 30, 45]) {
              expectAlike(
                await drawn(tester, [
                  _list(scrolled, pane: pane),
                  _button(pane),
                ], fake: fake),
                cutTo(
                  _listRect,
                  await drawn(tester, [
                    _list(scrolled, pane: pane, clip: Clip.none),
                    _button(pane),
                  ], fake: fake),
                  outside,
                ),
                'scrolled $scrolled',
              );
            }
          },
        );
      }

      testWidgets('a row that glows lights nothing past the list', (
        tester,
      ) async {
        useView(tester, _window);
        Widget row(Widget pane) => _at(
          _listRect,
          ClipRect(
            child: Stack(
              clipBehavior: Clip.none,
              children: [_at(const Offset(30, -30) & _paneSize, pane)],
            ),
          ),
        );
        final dark = await drawn(tester, [
          row(_rounded),
          _button(),
        ], fake: fake);
        final lit = await drawn(tester, [row(_glowing), _button()], fake: fake);
        expect(largestDifference(dark, lit), greaterThan(20));
        expectAlike(lit, cutTo(_listRect, lit, dark), 'beside the list');
      });

      testWidgets('a clip around one glass of a blend group cuts that one '
          'alone', (tester) async {
        useView(tester, _window);
        const seen = Rect.fromLTWH(0, 60, 100, 60);
        Future<Uint8List> pairIn(Rect? seen) => drawn(tester, [
          _pair(seen == null ? null : ValueNotifier(seen)),
        ], fake: fake);
        expectAlike(
          await pairIn(seen),
          cutTo(
            seen,
            await pairIn(Offset.zero & _window),
            await pairIn(null),
          ),
          'pair',
        );
      });

      // Shows [page] at every step in turn, and each step on a page of its own,
      // whose copies may lie on other pixels than those the glass kept.
      Future<void> expectKeptAsAnew(
        WidgetTester tester, {
        required List<void Function()> steps,
        required List<Widget> Function() page,
        required List<Widget> Function() anew,
      }) async {
        useView(tester, _window);
        await tester.pumpWidget(_page(page(), fake: fake));
        await tester.pump();
        final kept = <Uint8List>[];
        for (final step in steps) {
          step();
          await tester.pump();
          kept.add(await binding.nextFrameBytes(tester));
        }
        for (final (index, step) in steps.indexed) {
          step();
          expect(
            largestDifference(
              kept[index],
              await drawn(tester, anew(), fake: fake),
            ),
            lessThanOrEqualTo(copies ? 8 : 1),
            reason: 'step $index',
          );
        }
      }

      testWidgets('a list that scrolls cuts its rows in every frame', (
        tester,
      ) async {
        final offset = ScrollController();
        addTearDown(offset.dispose);
        var scrolled = 0.0;
        await expectKeptAsAnew(
          tester,
          steps: [
            for (final to in <double>[4, 9, 30, 45, 47, 120, 60, 0])
              () {
                scrolled = to;
                if (offset.hasClients) offset.jumpTo(to);
              },
          ],
          page: () => [_scrolled(offset), _button()],
          anew: () => [_list(scrolled), _button()],
        );
      });

      for (final (name, corners, apart) in [
        ('a clip', BorderRadius.zero, false),
        ('a round clip', BorderRadius.circular(24), false),
        ('a clip in a layer of its own', BorderRadius.zero, true),
      ]) {
        testWidgets('$name that moves over resting glass cuts it in every '
            'frame', (tester) async {
          final window = ValueNotifier(Rect.zero);
          addTearDown(window.dispose);
          List<Widget> page() => [
            _seenThrough(window, corners: corners, apart: apart),
            _button(),
          ];
          await expectKeptAsAnew(
            tester,
            steps: [
              for (final to in const [
                Rect.fromLTWH(0, 0, 160, 150),
                Rect.fromLTWH(0, 20, 160, 100),
                Rect.fromLTWH(0, 24, 160, 100),
                Rect.fromLTWH(20, 24, 60, 100),
                Rect.fromLTWH(0, 24, 160, 0),
                Rect.fromLTWH(0, 10, 160, 60),
              ])
                () => window.value = to,
            ],
            page: page,
            anew: page,
          );
        });
      }

      testWidgets('a clip that moves over one glass of a blend group cuts it '
          'in every frame', (tester) async {
        final seen = ValueNotifier(Offset.zero & _window);
        addTearDown(seen.dispose);
        List<Widget> page() => [_pair(seen)];
        await expectKeptAsAnew(
          tester,
          steps: [
            for (final right in <double>[100, 104, 40, 0, 150])
              () => seen.value = Rect.fromLTRB(0, 0, right, _window.height),
          ],
          page: page,
          anew: page,
        );
      });

      testWidgets('glass and its clip that move as one stay cut alike', (
        tester,
      ) async {
        final at = ValueNotifier(Offset.zero);
        addTearDown(at.dispose);
        final window = ValueNotifier(const Rect.fromLTWH(0, 20, 160, 90));
        addTearDown(window.dispose);
        List<Widget> page() => [
          ValueListenableBuilder(
            valueListenable: at,
            builder: (context, offset, child) =>
                Transform.translate(offset: offset, child: child),
            child: Stack(
              clipBehavior: Clip.none,
              children: [_seenThrough(window), _button()],
            ),
          ),
        ];
        await expectKeptAsAnew(
          tester,
          steps: [
            for (final to in const [
              Offset(3, 0),
              Offset(3, 7),
              Offset(-8, 20),
              Offset.zero,
            ])
              () => at.value = to,
          ],
          page: page,
          anew: page,
        );
      });
    });
  }
}
