import 'dart:io';

import 'package:glass_ci/src/tagged.dart';
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('tagged'));
  tearDown(() => root.deleteSync(recursive: true));

  void write(String path, String source) => File('${root.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(source);

  List<String> tagged(String selector) => taggedFiles(root.path, selector);

  test('finds the tags of a file, of a test and of a golden test', () {
    write('test/plain_test.dart', "testWidgets('golden hour', (_) {});");
    write('test/file_test.dart', "@Tags(['composer', 'macos_pixels'])\n");
    write('test/one_test.dart', "testWidgets('a', (_) {}, tags: 'golden');");
    write('test/some_test.dart', "test('a', () {}, tags: ['golden', 'slow']);");
    write('test/alchemist_test.dart', "goldenTest('a', fileName: 'a');");
    write('test/support/golden.dart', "@Tags(['golden'])\n");
    expect(tagged('golden'), [
      'test/alchemist_test.dart',
      'test/one_test.dart',
      'test/some_test.dart',
    ]);
    expect(tagged('golden || macos_pixels'), [
      'test/alchemist_test.dart',
      'test/file_test.dart',
      'test/one_test.dart',
      'test/some_test.dart',
    ]);
    expect(tagged('none'), isEmpty);
  });

  test('finds a tag that depends, whatever line it is on', () {
    write('test/a_test.dart', '''
testWidgets('a', (_) {}, tags: !isFake && f(1, 2)
    ? 'golden'
    : null, skip: true);''');
    expect(tagged('golden'), ['test/a_test.dart']);
    expect(tagged('composer'), isEmpty);
  });

  test('takes a tag that is worked out for any', () {
    write('test/a_test.dart', "testWidgets('a', tags: kind.name, (_) {});");
    expect(tagged('golden'), ['test/a_test.dart']);
  });

  test('looks into the files a test imports', () {
    write('test/a_test.dart', "import 'src/deep/workload.dart';\n");
    write('test/b_test.dart', "import 'src/other.dart';\n");
    write('test/src/deep/workload.dart', "import '../more.dart';\n");
    write(
      'test/src/more.dart',
      "export 'deep/workload.dart';\n"
          "void more() => test('a', () {}, tags: 'golden');",
    );
    write('test/src/other.dart', '');
    expect(tagged('golden'), ['test/a_test.dart']);
  });

  test('a selector that narrows finds every file', () {
    write('test/a_test.dart', '');
    expect(tagged('golden && !slow'), ['test/a_test.dart']);
  });
}
