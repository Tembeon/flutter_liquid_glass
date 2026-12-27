import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:liquid_glass_renderer/src/painting/impeller_blur.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_backdrop_effect.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_pass_work.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/plan/read_layout.dart';

/// One pass over [size] that reads [reads] texels a pixel, or none counted.
@internal
LiquidGlassPassWork passOver(Size size, {int reads = 0}) {
  final pixels = _pixels(size);
  return LiquidGlassPassWork(passes: 1, pixels: pixels, reads: pixels * reads);
}

/// [work] of one pass that writes [pixels] fewer pixels, and reads as many
/// fewer texels for each.
@internal
LiquidGlassPassWork lessPixels(LiquidGlassPassWork work, int pixels) {
  final left = max(work.pixels - pixels, 0);
  return LiquidGlassPassWork(
    passes: work.passes,
    pixels: left,
    reads: work.pixels == 0 ? 0 : work.reads * left ~/ work.pixels,
  );
}

/// What is drawn over [size] of a target that a pass of its own accounts for.
@internal
LiquidGlassPassWork contentOver(Size size) =>
    LiquidGlassPassWork(pixels: _pixels(size));

int _pixels(Size size) => size.width.ceil() * size.height.ceil();

/// What a backdrop filter over [size] draws every frame: Impeller's blur of
/// what it reads where it [blurs], and the filter's own pass.
@internal
Map<LiquidGlassPassKind, LiquidGlassPassWork> backdropFilterWork(
  Size size, {
  required bool blurs,
}) => {
  if (blurs) LiquidGlassPassKind.blur: impellerBlurOver(size),
  LiquidGlassPassKind.glass: passOver(size),
};

/// Whether Impeller blurs what [filter] reads: a frost, or an image filter
/// that reaches past its clip and changes no colour, as a blur does.
@internal
bool blursBackdrop(ResolvedBackdropFilter filter) =>
    filter.frost != null || (filter.color == null && filter.reach > 0);

/// Impeller's blur of [size]: its passes, each counted over all of it.
@internal
LiquidGlassPassWork impellerBlurOver(Size size) => LiquidGlassPassWork(
  passes: ImpellerBlur.passes,
  pixels: ImpellerBlur.passes * _pixels(size),
);

/// The passes that draw [strip]'s levels in a layer of [layer] pixels,
/// drawing the fill cells [fills], as copy_levels_pass.glsl reads them: a
/// pixel that writes no cell reads one texel, a cell of a level its tent's
/// pairs, a pair of texels read between them once. A tent that weighs its
/// pixels by how much of them lies inside the copy ([LevelStrip.covers])
/// reads none past it but the last of the pairs it reads at a time. A fill
/// level the strip reads as rows (`LevelStrip.fillRows`) is read so where
/// [rows], else whole.
@internal
LiquidGlassPassWork levelPassesWork(
  LevelStrip strip,
  Size layer, {
  required FillDraws fills,
  required bool rows,
}) {
  final area = _pixels(layer);
  LiquidGlassPassWork pass(int written, int tent) => LiquidGlassPassWork(
    passes: 1,
    pixels: area,
    reads: max(area - written, 0) + tent,
  );

  var written = 0;
  var tent = 0;
  void level(int k, {required int sourceLevel}) {
    final cells = strip.cellsOf(k);
    final (across, down) = (cells.width.toInt(), cells.height.toInt());
    final (:pairsAcross, :pairsDown) = _tentPairs(
      strip,
      (
        left: -levelRing,
        top: -levelRing,
        right: across - 1 + levelRing,
        bottom: down - 1 + levelRing,
      ),
      stride: 1 << k,
      reach: strip.reach,
      source: 1 << sourceLevel,
    );
    written += (across + 2 * levelRing) * (down + 2 * levelRing);
    tent += pairsAcross * pairsDown;
  }

  for (var k = strip.first; k <= min(strip.last, coarseSourceLevel); k++) {
    level(k, sourceLevel: 0);
  }
  var work = pass(written, tent);
  if (strip.passes == 1) return work;

  written = 0;
  tent = 0;
  for (var k = coarseSourceLevel + 1; k <= strip.last; k++) {
    level(k, sourceLevel: coarseSourceLevel);
  }
  var rowWritten = 0;
  var rowTent = 0;
  void fill(int stride, FillCells? drawn, {required bool band}) {
    if (stride <= 0) return;
    final (across, down) = strip.fillCellsOf(band: band);
    final cells =
        drawn ??
        (
          left: -levelRing,
          top: -levelRing,
          right: across - 1 + levelRing,
          bottom: down - 1 + levelRing,
        );
    final columns = cells.right - cells.left + 1;
    final cellRows = cells.bottom - cells.top + 1;
    const source = 1 << coarseSourceLevel;
    final readsRows = rows && (band ? strip.bandFillRows : strip.fillRows);
    final (:pairsAcross, :pairsDown) = _tentPairs(
      strip,
      cells,
      stride: stride,
      reach: levelReach,
      source: source,
      atOnceAcross: readsRows ? 4 : 2,
    );
    written += columns * cellRows;
    if (!readsRows) {
      tent += pairsAcross * pairsDown;
      return;
    }
    // Each row twice: a loop that reads four texels takes two of a column.
    tent += columns * pairsDown * 2;
    final sourceRows =
        strip.cellsOf(coarseSourceLevel).height.toInt() + 2 * levelRing;
    final side = levelReach * stride ~/ source;
    final reach = cellRows * stride ~/ source + 2 * side + 2;
    final rowsDrawn = min(reach, sourceRows);
    rowWritten += columns * rowsDrawn;
    rowTent += pairsAcross * rowsDrawn;
  }

  fill(strip.fillStride, fills.fill, band: false);
  fill(strip.bandFillStride, fills.bandFill, band: true);
  work += pass(written, tent);
  if (strip.passes == 3) work += pass(rowWritten, rowTent);
  return work;
}

// The pairs the tents of [cells] of a level of [stride] copy pixels a cell,
// each tent reaching [reach] of them, read along each axis of a level of
// [source] copy pixels a cell, two at a time down and [atOnceAcross] across,
// all the cells' added up.
({int pairsAcross, int pairsDown}) _tentPairs(
  LevelStrip strip,
  FillCells cells, {
  required int stride,
  required int reach,
  required int source,
  int atOnceAcross = 2,
}) {
  final side = reach * stride ~/ source;
  int along(
    int from,
    int to,
    double grid,
    double start,
    double end, {
    int atOnce = 2,
  }) {
    if (!strip.covers || source == 1) {
      return (to - from + 1) * (side / atOnce).ceil() * atOnce;
    }
    final zero = (grid / stride).floor() * stride;
    final first = ((grid + start) / source).floor();
    var pairs = 0;
    for (var cell = from; cell <= to; cell++) {
      final middle = (zero + (cell + 0.5) * stride) / source;
      final reads =
          min(middle + side - 0.5, (grid + end) / source) -
          max((middle - side - 0.5).floor() + 1, first);
      pairs += max((reads / 2 / atOnce).ceil(), 1) * atOnce;
    }
    return pairs;
  }

  final within = strip.within;
  final grid = strip.grid;
  return (
    pairsAcross: along(
      cells.left,
      cells.right,
      grid.dx,
      within.left,
      within.right,
      atOnce: atOnceAcross,
    ),
    pairsDown: along(
      cells.top,
      cells.bottom,
      grid.dy,
      within.top,
      within.bottom,
    ),
  );
}
