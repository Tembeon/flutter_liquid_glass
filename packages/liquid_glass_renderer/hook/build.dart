import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_gpu_shaders/build.dart';
import 'package:flutter_gpu_shaders/environment.dart';
import 'package:hooks/hooks.dart';
import 'package:liquid_glass_renderer/src/rendering/shaders.dart';

final _flutterTool = {
  for (final program in ShaderProgram.values)
    if (program.compiler == ShaderCompiler.flutterTool) '${program.stem}.frag',
};

/// Compiles the shaders the Flutter tool does not build to [shaderBundles]:
/// each Flutter GPU bundle of [shaderBundleManifest] to
/// `<name>.shaderbundle`, and each program of [shaderSources] to
/// `<name>.iplr`, an Impeller runtime-effect library covering every backend
/// but SkSL ([ShaderCompiler.hook]).
///
/// Every build that draws this glass runs the hook on the same folder: an
/// app's once for each architecture, its tests', another app's from the same
/// pub cache. So they take turns, and [_Stamp] tells the next one that the
/// shaders it would compile are there.
void main(List<String> args) async {
  await build(args, (input, output) async {
    final root = input.packageRoot;
    final folder = Directory.fromUri(root.resolve(shaderBundles));
    await folder.create(recursive: true);
    final sources = _sourcesIn(root);
    final impellerc = await findImpellerC();
    final stamp = _Stamp(folder, File.fromUri(root.resolve(_stampName)));

    final turn = await File.fromUri(
      root.resolve('build/shaderbundles.lock'),
    ).open(mode: FileMode.write);
    await turn.lock(FileLock.blockingExclusive);
    try {
      final from = _digestOf(root, [...sources, File.fromUri(impellerc)]);
      if (!stamp.tells(from)) {
        stamp.remove();
        final compiled = await _compile(root, folder.uri, impellerc);
        for (final file in folder.listSync()) {
          if (!compiled.contains(file.uri.pathSegments.last)) {
            file.deleteSync(recursive: true);
          }
        }
        stamp.write(from);
      }
    } finally {
      await turn.unlock();
      await turn.close();
    }

    output.dependencies.addAll([
      for (final source in sources) source.uri,
      // A shader added or removed changes the listing.
      root.resolve(shaderSources),
      // `impellerc` ships in lockstep with the engine, so what it compiled is
      // valid for its SDK alone.
      impellerc,
      stamp.file.uri,
    ]);
    for (final name in _bundlesIn(root).keys) {
      registerShaderBundleDataAsset(
        buildInput: input,
        buildOutput: output,
        outputBundleFile: folder.uri.resolve('$name.shaderbundle'),
        legacyAssetKey: '$shaderBundles$name.shaderbundle',
        assetMode: ShaderBundleAssetMode.dataAssetsIfAvailable,
      );
    }
  });
}

const _stampName = 'build/shaderbundles.json';

/// What the shaders in [folder] were compiled from, and what they are: a build
/// of other sources, or one stopped halfway, leaves shaders it does not tell
/// of.
class const _Stamp(final Directory folder, final File file) {
  bool tells(String from) =>
      file.existsSync() && file.readAsStringSync() == _contents(from);

  void remove() {
    if (file.existsSync()) file.deleteSync();
  }

  void write(String from) {
    file.writeAsStringSync(_contents(from));
    try {
      // The hook's runner takes a dependency modified during a build for one
      // that changed since, and tells a change by the contents alone.
      file.setLastModifiedSync(DateTime.utc(2000));
    } on FileSystemException {
      // Then the next build runs the hook once more, which compiles nothing.
    }
  }

  String _contents(String from) => jsonEncode({
    'from': from,
    'shaders': _digestOf(folder.uri, folder.listSync().whereType<File>()),
  });
}

String _digestOf(Uri root, Iterable<File> files) {
  String line(File file) {
    final path = file.path.replaceFirst(root.toFilePath(), '');
    final contents = sha256.convert(file.readAsBytesSync());
    return '${path.replaceAll(r'\', '/')} $contents';
  }

  final lines = files.map(line).toList()..sort();
  return sha256.convert(utf8.encode(lines.join('\n'))).toString();
}

/// Everything the shaders are compiled from but the compiler, this hook's
/// arguments to it among them.
List<File> _sourcesIn(Uri root) => [
  File.fromUri(root.resolve('hook/build.dart')),
  File.fromUri(root.resolve(shaderBundleManifest)),
  ...Directory.fromUri(
    root.resolve(shaderSources),
  ).listSync(recursive: true).whereType<File>(),
];

/// The manifest `impellerc` takes of each Flutter GPU bundle, by its name.
Map<String, Object?> _bundlesIn(Uri root) => jsonDecode(
  File.fromUri(root.resolve(shaderBundleManifest)).readAsStringSync(),
) as Map<String, Object?>;

/// The names of the files compiled to [outputs].
Future<Set<String>> _compile(Uri root, Uri outputs, Uri impellerc) async {
  final shaders = root.resolve(shaderSources);
  final includes = [
    '--include=${shaders.toFilePath()}',
    '--include=${impellerc.resolve('./shader_lib').toFilePath()}',
  ];
  final jobs = {
    // The longest, so they start first.
    for (final MapEntry(key: name, value: manifest) in _bundlesIn(root).entries)
      '$name.shaderbundle': [
        '--shader-bundle=${jsonEncode(manifest)}',
        '--gles-language-version=300',
        '--include=${shaders.resolve('gpu/').toFilePath()}',
        ...includes,
      ],
    for (final file in Directory.fromUri(shaders).listSync())
      if (file.uri.pathSegments.last case final name
          when name.endsWith('.frag') && !_flutterTool.contains(name))
        '${name.substring(0, name.length - '.frag'.length)}.iplr': [
          '--runtime-stage-metal',
          '--runtime-stage-gles',
          '--runtime-stage-gles3',
          '--runtime-stage-vulkan',
          '--iplr',
          '--input=${file.path}',
          '--input-type=frag',
          // impellerc refuses to run without one. It is no output of the hook,
          // so it goes with the files of sources that went.
          '--spirv=${outputs.resolve('$name.spirv').toFilePath()}',
          ...includes,
        ],
  };

  final waiting = jobs.entries.iterator;
  Future<void> compileWaiting() async {
    while (waiting.moveNext()) {
      final MapEntry(key: name, value: arguments) = waiting.current;
      final result = await Process.run(impellerc.toFilePath(), [
        ...arguments,
        '--sl=${outputs.resolve(name).toFilePath()}',
      ], workingDirectory: root.toFilePath());
      if (result.exitCode != 0) {
        throw Exception(
          'Failed to compile "$name": ${result.stderr}\n${result.stdout}',
        );
      }
    }
  }

  await Future.wait([
    for (var i = 0; i < Platform.numberOfProcessors; i++) compileWaiting(),
  ]);
  return jobs.keys.toSet();
}
