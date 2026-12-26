// Blocks of lanes: what a shader reads of them, and when two are the same.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';

void main() {
  final values = {
    for (final lane in BandLane.values)
      lane: [for (var i = 0; i < lane.width; i++) lane.index + i / 8],
  };

  test('a block holds its lanes in their order, in whole vec4s', () {
    final block = laneBlock(BandLane.values, values);
    expect(block, hasLength(laneBlockFloats(BandLane.values)));
    expect(block.length % 4, 0);
    for (final lane in BandLane.values) {
      final at = laneOffset(BandLane.values, lane);
      expect(block.sublist(at, at + lane.width), values[lane]);
    }
    final written = BandLane.values.fold(0, (sum, lane) => sum + lane.width);
    expect(block.skip(written), everyElement(0));
  });

  test('two blocks are the same by their floats, however they are held', () {
    final block = laneBlock(BandLane.values, values);
    expect(sameFloats(block, laneBlock(BandLane.values, values)), isTrue);
    expect(sameFloats(block, [...block]), isTrue);
    for (final other in [
      Float64List.fromList(block)..last = 1,
      [...block]..first += 1,
      block.sublist(1),
      <double>[],
    ]) {
      expect(sameFloats(block, other), isFalse);
      expect(sameFloats(other, block), isFalse);
    }
  });
}
