import 'dart:io';

import 'package:glass_ci/src/bundles.dart';
import 'package:test/test.dart';

const _imports = "import 'package:flutter_test/flutter_test.dart';\n";

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('bundles'));
  tearDown(() => root.deleteSync(recursive: true));

  String write(String path, [String source = 'void main() {}\n']) {
    File('${root.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync('$_imports$source');
    return path;
  }

  List<String> bundled(List<String> files, {int perKind = 4}) => writeBundles(
    root.path,
    [for (final file in files) (path: file, seconds: null)],
    perKind: perKind,
  );

  String read(String bundle) => File('${root.path}/$bundle').readAsStringSync();

  test('every file is in one bundle, by its path and with its tags', () {
    final files = [
      for (var i = 0; i < 40; i++) write('test/f${i}_test.dart'),
      write('test/deep/one_test.dart', "@Tags(['composer', 'macos_pixels'])\n"),
    ];
    final bundles = bundled(files);
    expect(bundles, hasLength(4));
    final all = bundles.map(read).join();
    for (final file in files) {
      expect("import '../../$file' as".allMatches(all), hasLength(1));
      expect("group('$file', test".allMatches(all), hasLength(1));
    }
    expect(
      all,
      contains(
        RegExp(
          r"group\('test/deep/one_test\.dart', test\d+\.main, "
          r"tags: \['composer', 'macos_pixels'\]\);",
        ),
      ),
    );
  });

  test('files under one config and of one binding share a bundle, and no '
      'others do', () {
    write('test/flutter_test_config.dart');
    write('test/motion/flutter_test_config.dart');
    final plain = write('test/a_test.dart');
    final usual = write(
      'test/b_test.dart',
      'void main() { TestWidgetsFlutterBinding.ensureInitialized(); }',
    );
    final recording = write(
      'test/c_test.dart',
      'void main() { final binding = RecordingBinding(); }',
    );
    final motion = write('test/motion/deep/d_test.dart');
    final bundles = {
      for (final bundle in bundled([plain, usual, recording, motion]))
        bundle: read(bundle),
    };
    expect(bundles, hasLength(3));
    expect(
      bundles['test/.bundles/0.dart'],
      allOf(contains("group('$plain'"), contains("group('$usual'")),
    );
    expect(
      bundles['test/.bundles/RecordingBinding0.dart'],
      contains("group('$recording'"),
    );
    expect(
      bundles['test/motion/.bundles/0.dart'],
      contains("import '../../../$motion' as"),
    );
  });

  test('a file that needs a process of its own has it', () {
    final alone = write('test/a_test.dart', "@Tags(['alone'])\n");
    final linux = write('test/b_test.dart', "@TestOn('linux')\n");
    final own = write('test/c_test.dart', 'void main() { _Binding(); }');
    final golden = write('test/d_test.dart', '// matchesGoldenFile(path)\n');
    expect(
      bundled([alone, linux, own, golden, write('test/e_test.dart')]),
      unorderedEquals([alone, linux, own, golden, 'test/.bundles/0.dart']),
    );
  });

  test('a few files that take minutes have a process each', () {
    final files = [for (var i = 0; i < 3; i++) write('test/f${i}_test.dart')];
    expect(
      writeBundles(root.path, [
        for (final file in files) (path: file, seconds: 90),
      ], perKind: 8),
      hasLength(3),
    );
  });

  test('bundles take about as long, and the longest starts first', () {
    final files = [for (var i = 0; i < 64; i++) write('test/f${i}_test.dart')];
    final bundles = writeBundles(root.path, [
      for (final (i, file) in files.indexed)
        (path: file, seconds: i == 9 ? 100.0 : 1.0 + i % 3),
    ], perKind: 8);
    int count(String bundle) => 'group('.allMatches(read(bundle)).length;
    expect(bundles, hasLength(8));
    expect(read(bundles.first), contains(files[9]));
    expect(count(bundles.first), 1);
    expect(bundles.skip(1).map(count), everyElement(inInclusiveRange(7, 11)));
  });
}
