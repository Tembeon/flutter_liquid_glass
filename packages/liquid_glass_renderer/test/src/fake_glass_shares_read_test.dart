// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass over a
// copy is drawn by a runtime effect, which only Impeller draws. Without them
// the test skips.
//
// Fake glass that frosts alike and lies near other such glass draws from one
// copy with it, as liquid glass does: the first of it draws the bodies of all,
// over the shadows they cast.
@Tags(['composer'])
library;

import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_shadow.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

const _view = Size(240, 200);

const _regular = GlassOptics.ios27Regular();

const _shadow = [
  ShapeShadow(
    color: Color(0x80000000),
    blurRadius: 8,
    offset: Offset(0, 3),
  ),
];

Widget _glass(
  Rect rect, {
  GlassOptics settings = _regular,
  LiquidShape shape = const LiquidRoundedSuperellipse(radius: 16),
  bool fake = true,
  int shapes = 1,
  double? blend,
  double scale = 1,
  double opacity = 1,
  List<ShapeShadow> shadows = const [],
  CustomClipper<Rect>? clips,
}) {
  final row = Row(
    spacing: 6,
    children: [
      for (var i = 0; i < shapes; i++)
        Expanded(
          child: ClipRect(
            clipper: clips,
            clipBehavior: clips == null ? Clip.none : Clip.antiAlias,
            child: RawGlass(shape: shape, child: const SizedBox.expand()),
          ),
        ),
    ],
  );
  return Positioned.fromRect(
    key: ValueKey(rect.topLeft),
    rect: rect,
    child: RepaintBoundary(
      child: Opacity(
        opacity: opacity,
        child: Transform.scale(
          scale: scale,
          child: RawGlassLayer(
            fake: fake,
            settings: settings,
            shadows: shadows,
            child: blend == null
                ? row
                : LiquidGlassBlendGroup(blend: blend, child: row),
          ),
        ),
      ),
    ),
  );
}

class _Rows(final double shift) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xFF70F010), BlendMode.src);
    for (var row = 0; row < size.height / 10; row++) {
      canvas.drawRect(
        Rect.fromLTWH(8.0 + shift + row * 6, row * 10 + shift, 120, 5),
        Paint()..color = Color(0xFF000000 | (row * 0x3A7F51 & 0xFFFFFF)),
      );
    }
  }

  @override
  bool shouldRepaint(_Rows old) => old.shift != shift;
}

class const _Snapshot({
  required final bool allowed,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_Snapshot> createState() => _SnapshotState();
}

class _SnapshotState extends State<_Snapshot> {
  late final _controller = SnapshotController(
    allowSnapshotting: widget.allowed,
  );

  @override
  void didUpdateWidget(_Snapshot old) {
    super.didUpdateWidget(old);
    _controller.allowSnapshotting = widget.allowed;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SnapshotWidget(
    controller: _controller,
    mode: SnapshotMode.permissive,
    child: widget.child,
  );
}

Widget _page(List<Widget> glass, {Widget? under}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: under ?? CustomPaint(painter: _Rows(0)),
        ),
      ),
      ...glass,
    ],
  ),
);

const _left = Rect.fromLTWH(20.3, 20.4, 50, 44);
const _middle = Rect.fromLTWH(94.6, 20.4, 50, 44);
const _right = Rect.fromLTWH(168.2, 26.1, 50, 44);
const _below = Rect.fromLTWH(20.3, 90.4, 120, 60);

void main() {
  late LiquidGlassFrameReport report;
  void hear(LiquidGlassFrameReport heard) => report = heard;
  setUp(() {
    debugLiquidGlassReadsCopies = true;
    LiquidGlassFrameReports.addListener(hear);
  });
  tearDown(() => LiquidGlassFrameReports.removeListener(hear));

  List<int> reads() => [for (final read in report.reads) read.glassCount];

  Future<void> show(WidgetTester tester, Widget page) async {
    await tester.runAsync(precacheLiquidGlass);
    useView(tester, _view * 3, pixelRatio: 3);
    await tester.pumpWidget(page);
  }

  testWidgets('twelve fake glasses over a page that moves read it once', (
    tester,
  ) async {
    var images = 0;
    for (var i = 0; i < 12; i++) {
      await show(
        tester,
        _page([
          for (var at = 0; at < 12; at++)
            _glass(
              Rect.fromLTWH(8.0 + at % 4 * 58, 8.0 + at ~/ 4 * 60, 44, 44),
            ),
        ], under: CustomPaint(painter: _Rows(i * 1.7))),
      );
      images += report.imagesDrawn;
    }
    expect(reads(), [12]);
    expect(images, 0);
    expect(report.passes, lessThanOrEqualTo(3));
  }, skip: skipProperGlassTests);

  testWidgets('fake glasses in rows of a phone read once a row', (
    tester,
  ) async {
    await tester.runAsync(precacheLiquidGlass);
    useView(tester, const Size(1080, 2400), pixelRatio: 2.625);
    await tester.pumpWidget(
      _page([
        for (var at = 0; at < 12; at++)
          _glass(
            Rect.fromLTWH(24.0 + at % 4 * 90, 140.0 + at ~/ 4 * 170, 60, 60),
          ),
      ]),
    );
    expect(reads(), [4, 4, 4]);
  }, skip: skipProperGlassTests);

  testWidgets('fake glasses over a video read it once', (tester) async {
    await show(
      tester,
      _page([
        _glass(_left),
        _glass(_middle),
        _glass(_right),
      ], under: const Texture(textureId: 7)),
    );
    expect(reads(), [3]);
    expect(report.reads.single.source, LiquidGlassReadSource.scene);
  }, skip: skipProperGlassTests);

  final apart = <String, List<Widget>>{
    'that overlap': [
      _glass(_left),
      _glass(_left.shift(const Offset(30, 10))),
    ],
    'of two blurs': [
      _glass(_left),
      _glass(_middle, settings: const GlassOptics.ios27Regular(blur: 3)),
    ],
    'fake and liquid': [_glass(_left), _glass(_middle, fake: false)],
    'liquid and fake': [_glass(_left, fake: false), _glass(_middle)],
    'one of them pressed': [_glass(_left), _glass(_middle, scale: 0.96)],
    'one of them fading': [_glass(_left), _glass(_middle, opacity: 0.5)],
    'one of them in a clip that cuts it': [
      _glass(_left),
      Positioned.fill(
        child: ClipRect(
          clipper: const KeepsRect(Rect.fromLTRB(100, 0, 240, 200)),
          child: Stack(children: [_glass(_middle)]),
        ),
      ),
    ],
    'with a page painted between them': [
      _glass(_left),
      Positioned.fromRect(
        rect: _middle.inflate(10),
        child: const RepaintBoundary(
          child: ColoredBox(color: Color(0xFF0000FF)),
        ),
      ),
      _glass(_middle),
    ],
  };
  for (final MapEntry(key: name, value: glass) in apart.entries) {
    testWidgets('glasses $name keep to reads of their own', (tester) async {
      await show(tester, _page(glass));
      expect(reads(), [1, 1]);
    }, skip: skipProperGlassTests);
  }

  Future<Uint8List> drawn(
    WidgetTester tester,
    List<Widget> pages, {
    required double pixelRatio,
    bool shares = true,
    ReadForce force = ReadForce.scene,
    Future<void> Function()? change,
    int rest = 0,
  }) async {
    await tester.runAsync(precacheLiquidGlass);
    debugGlassPolicy = PlanPolicy(
      forceSource: (_, _) => force,
      joinsReads: shares,
      passPixels: 1000000000,
    );
    final view = CapturingView(
      tester,
      physicalSize: _view * pixelRatio,
      devicePixelRatio: pixelRatio,
    );
    for (final page in pages) {
      await tester.pumpWidget(
        View(view: view, child: page),
        wrapWithView: false,
      );
    }
    await change?.call();
    for (var i = 0; i < rest; i++) {
      tester.binding.scheduleFrame();
      await tester.pump();
    }
    final pixels = await view.bytes(tester);
    await tester.pumpWidget(const SizedBox());
    return pixels;
  }

  final beside = <String, List<Widget>>{
    'three buttons': [_glass(_left), _glass(_middle), _glass(_right)],
    'ovals and a capsule': [
      _glass(_left, shape: const LiquidOval()),
      _glass(_middle, shape: const LiquidOval()),
      _glass(_below, shape: const LiquidRoundedSuperellipse(radius: 30)),
    ],
    'layers of several shapes': [
      _glass(_below, shapes: 3),
      _glass(_middle),
    ],
    'shapes that run together': [
      _glass(_below, shapes: 2, blend: 20),
      _glass(_middle),
    ],
    'glass that casts shadows': [
      _glass(_left, shadows: _shadow),
      _glass(_right, shadows: _shadow),
      _glass(_below, shadows: _shadow),
    ],
    'glass past the edges of the screen': [
      _glass(const Rect.fromLTWH(-20.3, -10.2, 60, 60)),
      _glass(const Rect.fromLTWH(210.3, 30.2, 60, 60)),
      _glass(const Rect.fromLTWH(100.3, 180.2, 60, 60)),
    ],
    'glass in one clip': [
      Positioned.fill(
        child: ClipRect(
          clipper: const KeepsRect(Rect.fromLTRB(30, 30, 200, 120)),
          child: Stack(
            children: [_glass(_left), _glass(_middle), _glass(_right)],
          ),
        ),
      ),
    ],
  };
  for (final MapEntry(key: name, value: glass) in beside.entries) {
    for (final pixelRatio in const [1.0, 2.625, 3.0]) {
      for (final force in ReadForce.values) {
        testWidgets('$name draw from one ${force.name} what they draw from '
            'their own at a pixel ratio of $pixelRatio', (tester) async {
          final page = [_page(glass)];
          final together = await drawn(
            tester,
            page,
            pixelRatio: pixelRatio,
            force: force,
          );
          expect(reads(), hasLength(lessThan(3)));
          expect(reads().first, greaterThan(1));
          final own = await drawn(
            tester,
            page,
            pixelRatio: pixelRatio,
            force: force,
            shares: false,
          );
          expect(largestDifference(together, own), lessThanOrEqualTo(6));
        }, skip: skipProperGlassTests);
      }
    }
  }

  // Each page after the first has one glass leave the read or come into it.
  List<Widget> row({
    bool first = true,
    double pressed = 1,
    double opacity = 1,
  }) => [
    if (first) _glass(_left, shadows: _shadow),
    _glass(_right, scale: pressed, opacity: opacity, shadows: _shadow),
    _glass(_below, shadows: _shadow),
  ];
  final changes = <String, List<List<Widget>>>{
    'its lead goes': [row(), row(first: false)],
    'a lead comes': [row(first: false), row()],
    'one is pressed': [row(), row(pressed: 0.9)],
    'one is let go': [row(), row(pressed: 0.9), row()],
    'one hides': [row(), row(opacity: 0)],
    'one fades': [row(), row(opacity: 0.5)],
    'one shows again': [row(), row(opacity: 0), row()],
  };
  final over = _glass(
    const Rect.fromLTWH(10, 10, 220, 160),
    settings: const GlassOptics.ios27Regular(blur: 2),
  );
  for (final MapEntry(key: name, value: pages) in changes.entries) {
    for (final (where, glass) in [('', null), (' under glass', over)]) {
      testWidgets('glass$where keeps its body and shadow as $name', (
        tester,
      ) async {
        final fresh = await drawn(tester, [
          _page([...pages.last, ?glass]),
        ], pixelRatio: 3);
        for (final since in const <List<double>>[
          [],
          [3, 0],
        ]) {
          final after = await drawn(tester, [
            for (final page in pages) _page([...page, ?glass]),
            for (final shift in since)
              _page([
                ...pages.last,
                ?glass,
              ], under: CustomPaint(painter: _Rows(shift))),
          ], pixelRatio: 3);
          expect(largestDifference(after, fresh), 0, reason: '$since');
        }
      }, skip: skipProperGlassTests);
    }
  }

  testWidgets('a snapshot of one glass holds its body and shadow, and the '
      'screen has them back', (tester) async {
    Widget page({required bool snapshot}) => _page([
      _glass(_left, shadows: _shadow),
      _glass(_right, shadows: _shadow),
      Positioned.fromRect(
        rect: _below.inflate(12),
        child: _Snapshot(
          allowed: snapshot,
          child: Stack(
            children: [
              _glass(const Offset(12, 12) & _below.size, shadows: _shadow),
            ],
          ),
        ),
      ),
    ]);
    for (final last in [true, false]) {
      final after = await drawn(tester, [
        page(snapshot: false),
        page(snapshot: true),
        if (!last) page(snapshot: false),
      ], pixelRatio: 3);
      final fresh = await drawn(tester, [page(snapshot: last)], pixelRatio: 3);
      expect(largestDifference(after, fresh), 0, reason: 'snapshot $last');
    }
  }, skip: skipProperGlassTests);

  testWidgets('glass in clips of its own casts its shadow once while the plan '
      'stands', (tester) async {
    final clipped = _glass(
      _below,
      shapes: 2,
      shadows: _shadow,
      clips: const KeepsRect(Rect.fromLTRB(-3, -20, 70, 63)),
    );
    final page = _page([_glass(_left, shadows: _shadow), clipped]);
    final after = await drawn(
      tester,
      [
        page,
      ],
      pixelRatio: 3,
      rest: 3,
    );
    expect(reads(), [2]);
    final fresh = await drawn(tester, [page], pixelRatio: 3);
    expect(largestDifference(after, fresh), 0);
  }, skip: skipProperGlassTests);

  testWidgets('glass of one read moves along with its ground as it was drawn', (
    tester,
  ) async {
    await tester.runAsync(precacheLiquidGlass);
    useView(tester, _view * 2.625, pixelRatio: 2.625);
    var made = 0;
    for (var frame = 0; frame < 24; frame++) {
      await tester.pumpWidget(
        _page([
          Positioned.fill(
            child: Transform.translate(
              offset: Offset(0, frame * 7 / 2.625),
              child: OpaqueGround(
                color: const Color(0xFFF2F2F7),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: CustomPaint(painter: _Rows(0)),
                      ),
                    ),
                    _glass(_left, shadows: _shadow),
                    _glass(_middle, shadows: _shadow),
                    _glass(_right, shadows: _shadow),
                  ],
                ),
              ),
            ),
          ),
        ]),
      );
      if (frame > 12) made += report.picturesRecorded + report.imagesDrawn;
    }
    expect(made, 0);
  }, skip: skipProperGlassTests);

  // NEAR: the copy under glass holds the glass of one read on another grid than
  // that of two, which the frost of the glass over it hides but for a few
  // levels.
  for (final force in ReadForce.values) {
    testWidgets('glass over glasses of one ${force.name} shows all of them', (
      tester,
    ) async {
      final page = [
        _page([
          _glass(_left, shadows: _shadow),
          _glass(_middle, shadows: _shadow),
          _glass(
            const Rect.fromLTWH(10, 10, 150, 70),
            settings: const GlassOptics.ios27Regular(blur: 2),
          ),
        ]),
      ];
      final together = await drawn(tester, page, pixelRatio: 3, force: force);
      expect(reads(), [2, 1]);
      final own = await drawn(
        tester,
        page,
        pixelRatio: 3,
        force: force,
        shares: false,
      );
      expect(largestDifference(together, own), lessThanOrEqualTo(10));
    }, skip: skipProperGlassTests);
  }
}
