@Tags(['composer'])
library;

import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/copy_levels.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/plan/read_layout.dart';

ui.Picture _noise(Size size) {
  final random = Random(5);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  for (var y = 0.0; y < size.height; y += 2) {
    for (var x = 0.0; x < size.width; x += 3) {
      canvas.drawRect(
        Rect.fromLTWH(x, y, 3, 2),
        Paint()..color = Color(0xFF000000 | random.nextInt(0xFFFFFF)),
      );
    }
  }
  return recorder.endRecording();
}

typedef _Pixels = ({Uint8List bytes, int width});

// The layer of a copy that lies at [origin] of it, with the levels [strip]
// beside it.
Future<_Pixels> _drawn(LevelStrip strip, Offset origin) async {
  final size = strip.size + origin;
  final passes = CopyLevelPasses.of(strip, origin)!;
  final builder = ui.SceneBuilder();
  passes.push(builder, Offset.zero, size);
  builder.addPicture(Offset.zero, _noise(strip.copy + origin));
  passes.pop(builder);
  final scene = builder.build();
  final image = scene.toImageSync(size.width.ceil(), size.height.ceil());
  scene.dispose();
  final bytes = await image.toByteData();
  final width = image.width;
  image.dispose();
  return (bytes: bytes!.buffer.asUint8List(), width: width);
}

// The weights, by its pixel, of a tent reaching [reach] around [middle] of an
// axis, each pixel by as much of it as lies from [from] to [to] and, past
// [first] and [last], added to the pixel there; none where it reaches past
// an end that lies inside a pixel.
Map<int, double> _tent(
  double middle,
  double reach, {
  required double first,
  required double last,
  double from = double.negativeInfinity,
  double to = double.infinity,
}) {
  final weights = <int, double>{};
  for (var pixel = (middle - reach).floor(); pixel < middle + reach; pixel++) {
    final weight =
        max<double>(1 - (pixel + 0.5 - middle).abs() / reach, 0) *
        clampDouble(min(pixel + 1.0, to) - max(pixel.toDouble(), from), 0, 1);
    final at = clampDouble(pixel.toDouble(), first, last);
    if (weight > 0 && at != at.floorToDouble()) return const {};
    if (weight > 0) weights[at.toInt()] = (weights[at.toInt()] ?? 0) + weight;
  }
  return weights;
}

// The most any channel of the cell drawn at ([x], [y]) of [pixels] lies from
// the average of the pixels [across] and [down] weigh; null where they weigh
// none.
double? _off(
  _Pixels pixels,
  int x,
  int y,
  Map<int, double> across,
  Map<int, double> down,
) {
  final (:bytes, :width) = pixels;
  var total = 0.0;
  final sum = [0.0, 0.0, 0.0];
  for (final MapEntry(key: row, value: weightDown) in down.entries) {
    for (final MapEntry(key: column, value: weight) in across.entries) {
      final at = (row * width + column) * 4;
      total += weight * weightDown;
      for (var channel = 0; channel < 3; channel++) {
        sum[channel] += bytes[at + channel] * weight * weightDown;
      }
    }
  }
  if (total < 1e-3) return null;
  final cell = (y * width + x) * 4;
  return [
    for (var channel = 0; channel < 3; channel++)
      (bytes[cell + channel] - sum[channel] / total).abs(),
  ].reduce(max);
}

void main() {
  testWidgets("every cell of a level is its tent's average", (tester) async {
    await tester.runAsync(precacheLiquidGlass);
    expect(CopyLevelPasses.ready, isTrue);
    for (final (name, levels, band) in <(String, CopyLevels, Rect?)>[
      ('a blur', const CopyLevels(least: 2, most: 9), null),
      ('a fill of one cell of level 2', const CopyLevels(fill: 2), null),
      ('a fill of an odd count of cells', const CopyLevels(fill: 19), null),
      ('a fill of an even count of cells', const CopyLevels(fill: 16), null),
      ('a fill read as rows', const CopyLevels(fill: 40), null),
      (
        'a blur past the copy',
        const CopyLevels(least: 2, most: 9, fill: 12, margin: 3),
        null,
      ),
      (
        "a scroll edge's fill",
        const CopyLevels(fill: 12, bandFill: 15),
        const Rect.fromLTRB(3, 5, 82, 48),
      ),
      (
        "a scroll edge's fill read as rows",
        const CopyLevels(fill: 12, bandFill: 40),
        const Rect.fromLTRB(3, 5, 82, 48),
      ),
    ]) {
      for (final (origin, grid) in const [
        (Offset.zero, Offset.zero),
        (Offset.zero, Offset(37, -213)),
        (Offset(1.5, 0), Offset(5.5, 12)),
        (Offset(2, 0.5), Offset(38, -213.5)),
      ]) {
        final strip = LevelStrip(
          levels,
          devicePixelRatio: 1,
          share: 1,
          copy: const Size(90, 62),
          grid: grid,
          band: band,
        );
        final corner = origin.translate(strip.left, strip.top);
        expect(
          (corner.dx % 1, corner.dy % 1),
          (0, 0),
          reason: 'the cells of $name at $origin lie on whole pixels',
        );
        final pixels = (await tester.runAsync(() => _drawn(strip, origin)))!;
        final within = strip.band ?? Offset.zero & strip.copy;
        final left = corner.dx.toInt();
        final top = (origin.dy + strip.cellsTop).toInt();
        const source = 1 << coarseSourceLevel;
        final sourceLeft = left + strip.columnOf(coarseSourceLevel);
        final sourceCells = strip.cellsOf(coarseSourceLevel);

        var worst = 0.0;
        // Holds the cells of [stride] from column [first], [reach] of their
        // strides either side of each averaged from the copy, or [coarse]
        // from level 2 beside it.
        void hold(
          int first,
          int across,
          int down,
          int stride,
          int reach, {
          required bool coarse,
        }) {
          Map<int, double> weights(int cell, int cells, {required bool x}) {
            final at = x ? grid.dx : grid.dy;
            final start = x ? origin.dx : origin.dy;
            final (from, to) = x
                ? (within.left, within.right)
                : (within.top, within.bottom);
            if (!coarse) {
              final held = cell.clamp(0, cells - 1);
              return _tent(
                ((at / stride).floor() + held + 0.5) * stride - at + start,
                (reach * stride).toDouble(),
                first: start + from,
                last: start + to - 1,
              );
            }
            final held = strip.covers ? cell : cell.clamp(0, cells - 1);
            final base = x ? sourceLeft : top;
            final last = (x ? sourceCells.width : sourceCells.height).toInt();
            final zero = (at / source).floor() - base;
            return _tent(
              ((at / stride).floor() + held + 0.5) * stride / source - zero,
              reach * stride / source,
              first: (base - levelRing).toDouble(),
              last: (base + last - 1 + levelRing).toDouble(),
              from: strip.covers ? (at + from) / source - zero : -1e6,
              to: strip.covers ? (at + to) / source - zero : 1e6,
            );
          }

          for (var y = -levelRing; y < down + levelRing; y++) {
            for (var x = -levelRing; x < across + levelRing; x++) {
              final off = _off(
                pixels,
                first + x,
                top + y,
                weights(x, across, x: true),
                weights(y, down, x: false),
              );
              if (off != null) worst = max(worst, off);
            }
          }
        }

        for (var k = strip.first; k <= strip.last; k++) {
          final cells = strip.cellsOf(k);
          hold(
            left + strip.columnOf(k),
            cells.width.toInt(),
            cells.height.toInt(),
            1 << k,
            strip.reach,
            coarse: k > coarseSourceLevel,
          );
        }
        for (final (isBand, stride, at) in [
          (false, strip.fillStride, strip.fillCellsAt),
          (true, strip.bandFillStride, strip.bandFillCellsAt),
        ]) {
          if (stride == 0) continue;
          final (across, down) = strip.fillCellsOf(band: isBand);
          hold(
            (origin.dx + at.dx).toInt(),
            across,
            down,
            stride,
            levelReach,
            coarse: true,
          );
        }
        // Half a level of rounding, and once more where the rows round too.
        expect(worst, lessThan(1), reason: '$name at $origin, $grid');
      }
    }
  }, skip: !ui.ImageFilter.isShaderFilterSupported);
}
