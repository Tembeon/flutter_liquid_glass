import 'dart:io';

import 'package:apple_liquid_glass/src/docs/doctor.dart';
import 'package:flutter_test/flutter_test.dart';

// The files of Flutter's template around the place a switch goes.
const _runners = {
  'ios/Runner/Info.plist':
      '<plist version="1.0">\n<dict>\n\t<key>CFBundleName</key>\n'
      '\t<string>x</string>\n\t<key>Scenes</key>\n\t<dict>\n\t</dict>\n'
      '</dict>\n</plist>\n',
  'macos/Runner/Info.plist':
      '<plist version="1.0">\n<dict>\n\t<key>CFBundleName</key>\n'
      '\t<string>x</string>\n</dict>\n</plist>\n',
  'android/app/src/main/AndroidManifest.xml':
      '<manifest>\n    <application android:label="x">\n'
      '        <activity android:name=".MainActivity" />\n'
      '    </application>\n</manifest>\n',
  'windows/runner/main.cpp':
      'int wWinMain() {\r\n  flutter::DartProject project(L"data");\r\n\r\n'
      '  return EXIT_SUCCESS;\r\n}\r\n',
  'linux/runner/my_application.cc':
      'static void activate() {\n'
      '  g_autoptr(FlDartProject) project = fl_dart_project_new();\n'
      '  fl_dart_project_set_dart_entrypoint_arguments(project, args);\n}\n',
};

const _main = '''
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await precacheGlass();
  runApp(
    WidgetsApp(
      builder: (context, child) => GlassScope(child: child!),
      home: const Home(),
    ),
  );
}
''';

void main() {
  late Directory app;
  setUp(() => app = Directory.systemTemp.createTempSync('doctor'));
  tearDown(() => app.deleteSync(recursive: true));

  File fileOf(String path) => File('${app.path}/$path');
  void write(String path, String text) => fileOf(path)
    ..createSync(recursive: true)
    ..writeAsStringSync(text);

  (int, String) run([List<String> arguments = const []]) {
    final out = StringBuffer();
    final code = runDoctor(arguments, app: app, out: out);
    return (code, '$out');
  }

  void writeApp({String main = _main, String pubspec = 'name: x\n'}) {
    write('pubspec.yaml', pubspec);
    write('lib/main.dart', main);
  }

  test('an app with every step done misses nothing', () {
    writeApp();
    final (code, says) = run();
    expect(code, 0);
    expect(says, isNot(contains('[!]')));
  });

  test('a GlassApp has the scope, the wait and the toaster', () {
    for (final app in ['GlassApp(', 'GlassApp.router(']) {
      writeApp(main: 'void main() => runApp($app)); showGlassToast(');
      expect(run().$1, 0, reason: app);
    }
  });

  test('--fix turns Flutter GPU on once in each platform folder, and nothing '
      'else', () {
    writeApp();
    _runners.forEach(write);
    final (before, asked) = run();
    expect(before, 1);
    for (final MapEntry(key: path, value: text) in _runners.entries) {
      expect(asked, contains('Add this to $path, '));
      expect(fileOf(path).readAsStringSync(), text, reason: 'only asked');
    }

    expect(run(['--fix']).$1, 0);
    final (after, says) = run();
    expect(after, 0);
    expect('Flutter GPU is on.'.allMatches(says), hasLength(5));

    final fixed = {
      for (final path in _runners.keys) path: fileOf(path).readAsStringSync(),
    };
    for (final MapEntry(key: path, value: text) in fixed.entries) {
      final lines = _runners[path]!.split('\n');
      expect(
        text.split('\n').where(lines.contains),
        lines,
        reason: '$path keeps its lines',
      );
    }
    expect(
      fixed['ios/Runner/Info.plist'],
      endsWith('\t<true/>\n</dict>\n</plist>\n'),
    );
    expect(
      fixed['windows/runner/main.cpp'],
      contains(
        '("data");\r\n  project.set_enable_flutter_gpu(true);\r\n'.replaceFirst(
          '("',
          '(L"',
        ),
      ),
    );
    run(['--fix']);
    for (final path in _runners.keys) {
      expect(fileOf(path).readAsStringSync(), fixed[path]);
    }
  });

  test('--fix turns a switch on that is off, misspelled or commented out', () {
    writeApp();
    for (final line in [
      '<key>FLTEnableFlutterGPU</key>\n\t<false/>',
      '<key>FLTEnableFlutterGpu</key>\n\t<true/>',
      '<!-- <key>FLTEnableFlutterGPU</key><true/> -->',
    ]) {
      final text = '<plist>\n<dict>\n\t$line\n</dict>\n</plist>\n';
      write('ios/Runner/Info.plist', text);
      expect(run().$1, 1, reason: line);
      expect(run(['--fix']).$1, 0, reason: line);
      expect(run().$1, 0, reason: line);
      expect(
        '<key>FLTEnableFlutterGPU</key>\n\t<true/>'.allMatches(
          fileOf('ios/Runner/Info.plist').readAsStringSync(),
        ),
        hasLength(1),
      );
    }
  });

  test('a runner that is not the one of the template is left alone', () {
    writeApp();
    const path = 'windows/runner/main.cpp';
    write(path, 'int main() {}');
    final (code, says) = run(['--fix']);
    expect(code, 1);
    expect(says, contains('could not be added'));
    expect(says, contains('project.set_enable_flutter_gpu(true);'));
    expect(fileOf(path).readAsStringSync(), 'int main() {}');
  });

  test('what the code misses is named with what to write', () {
    for (final (main, pubspec, says) in [
      ('void main() => runApp(x);', '', ['No GlassScope', 'No precacheGlass']),
      ('// GlassScope(', '', ['No GlassScope']),
      ('home: GlassScope(child: x)', '', ['around home']),
      ('$_main showGlassToast(', '', ['no GlassToaster']),
      ('$_main CupertinoIcons.add', '', ['cupertino_icons']),
    ]) {
      writeApp(main: main, pubspec: pubspec);
      final (code, text) = run();
      expect(code, 1);
      expect(text, stringContainsInOrder(says), reason: main);
    }
    writeApp(
      main: '$_main showGlassToast( GlassToaster( CupertinoIcons.add',
      pubspec: 'dependencies:\n  cupertino_icons: ^1.0.8\n',
    );
    expect(run().$1, 0);
  });

  test('a folder that is no app, and an option it has not, are refused', () {
    expect(run().$1, 64);
    writeApp();
    expect(run(['--force']).$1, 64);
    final (code, says) = run(['--help']);
    expect(code, 0);
    expect(says, contains('--fix'));
  });

  test("the package's example is set up", () {
    app = Directory.systemTemp.createTempSync('doctor');
    final out = StringBuffer();
    final code = runDoctor(
      const [],
      app: Directory('example'),
      out: out,
    );
    expect(code, 0, reason: '$out');
  });
}
