// Every build that draws glass runs hook/build.dart on one folder of shaders:
// an app's once for each architecture it builds for, its tests', another
// app's from the same pub cache. Compiling them takes most of a minute, so a
// build takes what another left, unless that was compiled from anything else.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks/hooks.dart';
import 'package:liquid_glass_renderer/src/rendering/shaders.dart';

import '../../hook/build.dart' as hook;

const _compiled = {
  'dot.iplr',
  'line.iplr',
  'tiles.shaderbundle',
  'more_tiles.shaderbundle',
};

String _shader(String color) =>
    '''
out vec4 color;
void main() { color = $color; }
''';

void main() {
  late Directory package;

  File file(String path) => File.fromUri(package.uri.resolve(path));

  void write(String path, String contents) => file(path)
    ..createSync(recursive: true)
    ..writeAsStringSync(contents);

  File compiled(String name) => file('$shaderBundles$name');

  /// Runs the hook, and gives the names of the shaders it wrote.
  Future<Set<String>> build() async {
    final longAgo = DateTime.utc(2001);
    final folder = Directory.fromUri(package.uri.resolve(shaderBundles));
    if (folder.existsSync()) {
      for (final old in folder.listSync().whereType<File>()) {
        old.setLastModifiedSync(longAgo);
      }
    }
    await testBuildHook(
      mainMethod: hook.main,
      extensions: const [],
      check: (input, output) {},
    );
    return {
      for (final shader in folder.listSync().whereType<File>())
        if (!shader.lastModifiedSync().isAtSameMomentAs(longAgo))
          shader.uri.pathSegments.last,
    };
  }

  setUp(() {
    final before = Directory.current;
    package = Directory.systemTemp.createTempSync('shader_hook');
    Directory.current = package;
    addTearDown(() {
      Directory.current = before;
      package.deleteSync(recursive: true);
    });
    write('pubspec.yaml', 'name: liquid_glass_renderer\n');
    write('hook/build.dart', '');
    write(shaderBundleManifest, '''
{
  "tiles": {
    "Tile": {"type": "fragment", "file": "${shaderSources}gpu/tile.glsl"}
  },
  "more_tiles": {
    "Other": {"type": "fragment", "file": "${shaderSources}gpu/other.glsl"}
  }
}
''');
    write('${shaderSources}gpu/tile.glsl', _shader('vec4(1.0)'));
    write('${shaderSources}gpu/other.glsl', _shader('vec4(0.0)'));
    write('${shaderSources}color.glsl', 'const vec4 kColor = vec4(1.0);\n');
    write(
      '${shaderSources}dot.frag',
      '#include "color.glsl"\n${_shader('kColor')}',
    );
    write('${shaderSources}line.frag', _shader('vec4(0.5)'));
  });

  test('a build compiles the shaders, and the next one nothing', () async {
    expect(await build(), _compiled);
    expect(await build(), isEmpty);
  });

  test('a file that a shader includes compiles them again', () async {
    await build();
    final before = compiled('dot.iplr').readAsBytesSync();
    write('${shaderSources}color.glsl', 'const vec4 kColor = vec4(0.2);\n');
    expect(await build(), _compiled);
    expect(compiled('dot.iplr').readAsBytesSync(), isNot(before));
  });

  test(
    'a shader left by another build of other sources is not taken',
    () async {
      await build();
      final before = compiled('line.iplr').readAsBytesSync();
      compiled('line.iplr').writeAsStringSync('something else');
      expect(await build(), _compiled);
      expect(compiled('line.iplr').readAsBytesSync(), before);
    },
  );

  test('a shader whose source went is not left among the assets', () async {
    await build();
    file('${shaderSources}line.frag').deleteSync();
    await build();
    expect(compiled('line.iplr').existsSync(), isFalse);
    expect(await build(), isEmpty);
  });

  test('a build that failed leaves the next one everything to do', () async {
    await build();
    write('${shaderSources}line.frag', 'void main() { nothing }');
    await expectLater(build(), throwsA(isA<Exception>()));
    write('${shaderSources}line.frag', _shader('vec4(0.5)'));
    expect(await build(), _compiled);
  });
}
