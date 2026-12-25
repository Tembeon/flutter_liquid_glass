import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/rendering/atlas_shaders.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/shaders.dart';

import 'shared.dart';

void main() {
  final files = {
    '$geometryBundleName.shaderbundle.json': AtlasShader.bundle,
    for (final shader in AtlasShader.all)
      if (shader.source case final source?) shader.file: source,
  };
  for (final MapEntry(key: path, value: text) in files.entries) {
    test('$path is written from AtlasShader', () {
      expectGeneratedFile(path, text);
    });
  }

  test('no atlas shader reads a texture with implicit derivatives', () {
    // ANGLE marks a loop around such a read [loop] on Direct3D, and
    // d3dcompiler_47 faults on the looks' shape loops under that mark.
    final sources = Directory('lib/assets/shaders/gpu')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.glsl'));
    for (final file in sources) {
      expect(
        file.readAsStringSync(),
        isNot(contains(RegExp(r'\btexture\s*\('))),
        reason: file.path,
      );
    }
  });

  // Taken for another backend, OpenGL ES would be given a pass of several
  // color attachments, which aborts the process there.
  test('the bundle names the backend it is loaded for, on each', () {
    final bundle = latin1.decode(
      File('$shaderBundles$geometryBundleName.shaderbundle').readAsBytesSync(),
    );
    for (final member in ['uMetal', 'uVulkan', 'uOpenGLES']) {
      expect(bundle, contains(member));
    }
    expect(bundle, isNot(contains('uUnknown')));
    // What flutter_tester draws with on every host, a Mac too.
    expect(FlutterGpuGeometryRenderer.debugBackend, 'vulkan');
  }, skip: skipProperGlassTests);

  test('every atlas shader has its file', () {
    for (final shader in AtlasShader.all) {
      expect(File(shader.file).existsSync(), isTrue, reason: shader.name);
    }
  });
}
