@Tags(['composer'])
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/filter_plan_site.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_filter_layer.dart';

import 'shared.dart';
import 'submitted_scene_binding.dart';

// Mixes each channel from the others and shifts it, so that a pixel filtered
// twice, in part or not at all reads apart from one filtered once.
const _matrix = <double>[
  0.5, 0.3, 0.2, 0, 20, //
  0.1, 0.6, 0.2, 0, -10, //
  0.3, 0.3, 0.3, 0, 5, //
  0, 0, 0, 1, 0, //
];

const _rows = 40;
const _rowHeight = 13.7;
const _filteredRows = [5, 6];
const _left = 30.3;
const _right = 20.7;
const _view = Size(200, 160);

Color _block(int row, int column) => Color.fromARGB(
  255,
  (row * 37 + column * 101) % 256,
  (row * 91 + column * 59) % 256,
  (row * 53 + column * 17) % 256,
);

Widget _filter({required bool enabled}) => LiquidGlassBackdropFilter(
  enabled: enabled,
  effect: const LiquidGlassFilterEffect.image(
    ui.ColorFilter.matrix(_matrix),
    reach: 0,
  ),
  child: const SizedBox.expand(),
);

// Rows of three colored blocks, painted in one picture under the filters.
// Two rows that tile have a color filter each over their blocks, or one
// filter stands over the list.
Widget _list(
  ScrollController controller, {
  required bool filters,
  bool standing = false,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    fit: StackFit.expand,
    children: [
      ListView(
        controller: controller,
        children: [
          SizedBox(
            height: _rows * _rowHeight,
            child: Stack(
              children: [
                Column(
                  children: [
                    for (var row = 0; row < _rows; row++)
                      SizedBox(
                        height: _rowHeight,
                        child: Row(
                          children: [
                            for (var column = 0; column < 3; column++)
                              Expanded(
                                child: ColoredBox(
                                  color: _block(row, column),
                                  child: const SizedBox.expand(),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
                if (!standing)
                  for (final row in _filteredRows)
                    Positioned(
                      left: _left,
                      right: _right,
                      top: row * _rowHeight,
                      height: _rowHeight,
                      child: _filter(enabled: filters),
                    ),
              ],
            ),
          ),
        ],
      ),
      if (standing)
        Positioned(
          left: _left,
          right: _right,
          top: 40.4,
          height: 30.6,
          child: _filter(enabled: filters),
        ),
    ],
  ),
);

List<LiquidGlassBackdropFilterLayer> _layers(WidgetTester tester) =>
    tester.layers.whereType<LiquidGlassBackdropFilterLayer>().toList();

// [plain] seen through the matrix, channel by channel.
int _through(Uint8List plain, int at, int channel) {
  var value = _matrix[channel * 5 + 4];
  for (var input = 0; input < 4; input++) {
    value += _matrix[channel * 5 + input] * plain[at + input];
  }
  return value.round().clamp(0, 255);
}

void main() {
  final binding = SubmittedSceneBinding();

  setUp(() => debugLiquidGlassReadsCopies = true);

  Future<Uint8List> capture(WidgetTester tester) async {
    binding
      ..captureNextScene = true
      ..scheduleFrame();
    await tester.pump();
    final image = (await tester.runAsync(() => binding.captured!))!;
    final bytes = (await tester.runAsync(image.toByteData))!;
    image.dispose();
    return bytes.buffer.asUint8List();
  }

  Future<List<LiquidGlassFrameReport>> scroll(
    WidgetTester tester, {
    required bool standing,
  }) async {
    tester.view
      ..physicalSize = _view * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _list(controller, filters: true, standing: standing),
    );
    final reports = <LiquidGlassFrameReport>[];
    LiquidGlassFrameReports.addListener(reports.add);
    addTearDown(() => LiquidGlassFrameReports.removeListener(reports.add));
    for (var frame = 1; frame <= 20; frame++) {
      controller.jumpTo(frame * 0.7);
      await tester.pump();
      for (final layer in _layers(tester)) {
        expect(layer.serves, isTrue);
        expect(layer.debugImageCopy, isNull);
      }
    }
    return reports;
  }

  for (final standing in [true, false]) {
    final where = standing
        ? 'over a list that scrolls under it'
        : 'on a list that scrolls';
    testWidgets(
      'a color filter $where is drawn from a copy in the frame, and no frame '
      'draws an image of it',
      (tester) async {
        final reports = await scroll(tester, standing: standing);
        expect(
          reports.map(
            (report) => report.picturesRecorded + report.imagesDrawn,
          ),
          everyElement(0),
        );
      },
      skip: skipProperGlassTests,
    );
  }

  for (final dpr in [2.625, 3.0]) {
    for (final fromImage in [false, true]) {
      testWidgets(
        'at $dpr device pixels a point, two color filters that tile are '
        'drawn from ${fromImage ? 'images' : 'a copy in the frame'} as '
        'the matrix over what lies under them, each pixel once',
        (tester) async {
          tester.view
            ..physicalSize = _view * dpr
            ..devicePixelRatio = dpr;
          addTearDown(tester.view.reset);
          binding
            ..captureWidth = (_view.width * dpr).round()
            ..captureHeight = (_view.height * dpr).round();
          final controller = ScrollController();
          addTearDown(controller.dispose);
          await tester.pumpWidget(_list(controller, filters: false));
          controller.jumpTo(3.3);
          await tester.pump();
          final plain = await capture(tester);

          await tester.pumpWidget(_list(controller, filters: true));
          controller.jumpTo(3.4);
          await tester.pump();
          controller.jumpTo(3.3);
          await tester.pump();
          if (fromImage) {
            for (var frame = 0; frame < 120; frame++) {
              if (_layers(tester).every((l) => l.debugImageCopy != null)) {
                break;
              }
              tester.binding.scheduleFrame();
              await tester.pump();
            }
          }
          final copied = await capture(tester);
          for (final layer in _layers(tester)) {
            expect(layer.serves, isTrue);
            expect(
              layer.debugImageCopy != null,
              fromImage,
              reason: fromImage ? 'drawn from an image' : 'drawn in the frame',
            );
          }

          final width = binding.captureWidth;
          final top = _filteredRows.first * _rowHeight - 3.3;
          final bottom = (_filteredRows.last + 1) * _rowHeight - 3.3;
          final right = _view.width - _right;
          var seams = 0;
          for (var y = 0; y < binding.captureHeight; y++) {
            for (var x = 0; x < width; x++) {
              final at = (y * width + x) * 4;
              final px = (x + 0.5) / dpr;
              final py = (y + 0.5) / dpr;
              final reach = 1 / dpr;
              final inside =
                  px > _left + reach &&
                  px < right - reach &&
                  py > top + reach &&
                  py < bottom - reach;
              final outside =
                  px < _left - reach ||
                  px > right + reach ||
                  py < top - reach ||
                  py > bottom + reach;
              bool near(int Function(int channel) want) => [
                for (var c = 0; c < 3; c++) (copied[at + c] - want(c)).abs(),
              ].every((apart) => apart <= 1);
              final filtered = near((c) => _through(plain, at, c));
              final asItWas = near((c) => plain[at + c]);
              if (inside) {
                expect(filtered, isTrue, reason: 'filtered at ($x, $y)');
              } else if (outside) {
                expect(asItWas, isTrue, reason: 'left alone at ($x, $y)');
              } else if (!filtered && !asItWas) {
                seams++;
              }
            }
          }
          expect(seams, 0, reason: 'pixels filtered in part or twice');
        },
        skip: skipProperGlassTests,
      );
    }
  }
}
