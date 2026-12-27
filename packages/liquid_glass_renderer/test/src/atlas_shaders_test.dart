import 'dart:convert';
import 'dart:io';

import 'package:flutter_gpu/gpu.dart' as gpu;
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/rendering/atlas_shaders.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/shaders.dart';

import 'shared.dart';

void main() {
  final files = {
    shaderBundleManifest: AtlasShader.manifest,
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
  test('the plain bundle names the backend it is loaded for, on each', () {
    final bundle = latin1.decode(
      File(AtlasBundle.plain.key).readAsBytesSync(),
    );
    for (final member in ['uMetal', 'uVulkan', 'uOpenGLES']) {
      expect(bundle, contains(member));
    }
    expect(bundle, isNot(contains('uUnknown')));
    // What flutter_tester draws with on every host, a Mac too.
    expect(FlutterGpuGeometryRenderer.debugBackend, 'vulkan');
  }, skip: skipProperGlassTests);

  // The renderer packs the uniforms of every pass as the plain shapes' lie,
  // and a backend that writes one target a pass draws with bundles that no
  // other loads.
  test('each bundle holds its shaders, their uniforms as the others', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final libraries = {
      for (final bundle in AtlasBundle.values)
        bundle: await gpu.ShaderLibrary.fromAsset(bundle.key),
    };
    List<int?> layoutOf(AtlasShader shader, String block, List<String> names) {
      final found = libraries[shader.bundle]?[shader.name];
      expect(found, isNotNull, reason: shader.name);
      final slot = found!.getUniformSlot(block);
      return [slot.sizeInBytes, ...names.map(slot.getMemberOffsetInBytes)];
    }

    List<int?> shapesOf(AtlasShader shader) => layoutOf(
      shader,
      'GeometryUniforms',
      const [
        'uShapeData',
        'uRseData',
        'uShapeBounds',
        'uShapeLens',
        'uShapeCuts',
        'uShapeCutCorners',
        'uLookTints',
        'uLookResponses',
      ],
    );
    List<int?> fieldOf(AtlasShader shader) => layoutOf(
      shader,
      'TileFieldUniforms',
      const ['uBufferToGrid', 'uGridShift', 'uFieldSize'],
    );
    final shapes = shapesOf(
      const AtlasShader(AtlasBody.shapes, AtlasLooks.none),
    );
    final field = fieldOf(const AtlasShader(AtlasBody.field, AtlasLooks.none));
    expect(shapes, isNot(contains(null)));
    expect(field, isNot(contains(null)));
    for (final shader in AtlasShader.all) {
      final isField = shader.body == AtlasBody.field;
      if (isField) expect(fieldOf(shader), field, reason: shader.name);
      if (!isField || shader.looks != AtlasLooks.none) {
        expect(shapesOf(shader), shapes, reason: shader.name);
      }
    }
  }, skip: skipProperGlassTests);

  test('every atlas shader has its file', () {
    for (final shader in AtlasShader.all) {
      expect(File(shader.file).existsSync(), isTrue, reason: shader.name);
    }
  });
}
