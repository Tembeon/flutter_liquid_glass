// What impellerc makes of the fragment shaders, held where a GPU showed that
// it matters and no host draws the difference.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/rendering/shaders.dart';

// The engine's shader compiler lies beside the tester that runs this.
final _engine = File(Platform.resolvedExecutable).parent;
final _impellerc = File('${_engine.path}/impellerc');

final String? _skip = _impellerc.existsSync()
    ? null
    : 'no impellerc beside the tester';

Uint8List _compile(String shader, String stage) {
  final out = Directory.systemTemp.createTempSync('shader_output');
  try {
    final result = Process.runSync(_impellerc.path, [
      stage,
      '--input=$shader',
      '--sl=${out.path}/shader.iplr',
      '--spirv=${out.path}/shader.spv',
      '--include=${_engine.path}/shader_lib',
      '--include=$shaderSources',
    ]);
    if (result.exitCode != 0) fail('impellerc $shader:\n${result.stderr}');
    return File('${out.path}/shader.iplr').readAsBytesSync();
  } finally {
    out.deleteSync(recursive: true);
  }
}

// The words of the SPIR-V module a library holds, from its magic number on.
Uint32List _spirvOf(Uint8List library) {
  const magic = 0x07230203;
  final data = ByteData.sublistView(library);
  for (var i = 0; i + 4 <= library.length; i++) {
    if (data.getUint32(i, Endian.little) != magic) continue;
    final length = i < 4
        ? library.length
        : data.getUint32(i - 4, Endian.little);
    return Uint32List.fromList([
      for (var at = i; at < i + length; at += 4)
        data.getUint32(at, Endian.little),
    ]);
  }
  fail('No SPIR-V in the library.');
}

// How many inputs [module] has, and how many of them are mediump.
({int all, int mediump}) _inputsOf(Uint32List module) {
  const decorate = 71;
  const relaxedPrecision = 0;
  const variable = 59;
  const input = 1;
  final relaxed = <int>{};
  final inputs = <int>{};
  // An instruction's first word holds its length and its code; the first
  // follows the module's header of five words.
  for (var at = 5; at < module.length; at += module[at] >> 16) {
    switch (module[at] & 0xFFFF) {
      case decorate when module[at + 2] == relaxedPrecision:
        relaxed.add(module[at + 1]);
      case variable when module[at + 3] == input:
        inputs.add(module[at + 2]);
    }
  }
  return (all: inputs.length, mediump: inputs.intersection(relaxed).length);
}

void main() {
  final shaders = [
    for (final file in Directory(shaderSources).listSync())
      if (file.path.endsWith('.frag')) file.path,
  ]..sort();

  // As a 16-bit float, which a Mali GPU takes for mediump under Vulkan, it
  // counts in twos from 2048 on: every pair of rows low on a tall screen drew
  // alike.
  test('the place of a fragment is highp', () {
    for (final shader in shaders) {
      final inputs = _inputsOf(
        _spirvOf(_compile(shader, '--runtime-stage-vulkan')),
      );
      expect(inputs.all, 1, reason: shader);
      expect(inputs.mediump, 0, reason: shader);
    }
  }, skip: _skip);

  // Skia folds such a choice into a comma expression, which the GLSL compiler
  // of a PowerVR GE8320 rejects: the glass is not drawn, and its shader is
  // compiled again every frame.
  test('no shader Skia runs chooses between two equal constants', () {
    final equalSides = RegExp(r'\? *(-?[\d.]+) *: *\1 *[;,)]');
    expect('x ? 1.0 : 1.0;', matches(equalSides));
    final forSkia = [
      for (final shader in shaders)
        if (File('pubspec.yaml').readAsStringSync().contains('- $shader'))
          shader,
    ];
    expect(forSkia, isNotEmpty);
    for (final shader in forSkia) {
      final sksl = String.fromCharCodes(_compile(shader, '--sksl'));
      expect(sksl, contains('FlutterFragCoord'), reason: shader);
      expect(equalSides.stringMatch(sksl), isNull, reason: shader);
    }
  }, skip: _skip);
}
