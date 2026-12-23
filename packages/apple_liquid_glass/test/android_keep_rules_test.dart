// R8 renames the classes of an app's release build, Flutter's embedding among
// them, and nothing but a release build on a device would miss a name: a class
// lib/ looks up through JNI by name, outside Android's own, needs a rule in
// android/consumer-rules.pro, which reaches the app's build only while the
// pubspec makes the package an Android plugin.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _lookup = RegExp(r"JClass\.forName\(\s*r?'([^']+)'");

void main() {
  test('R8 keeps the name of each app class looked up through JNI', () {
    final named = {
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.endsWith('.g.dart'))
          for (final match in _lookup.allMatches(file.readAsStringSync()))
            match[1]!.replaceAll('/', '.'),
    }..removeWhere((name) => name.startsWith(RegExp(r'(android|java)\.')));
    expect(named, contains('io.flutter.embedding.android.FlutterView'));

    final rules = File('android/consumer-rules.pro');
    expect(rules.existsSync(), isTrue, reason: '${rules.path} is missing');
    final lines = rules.readAsLinesSync();
    for (final name in named) {
      expect(lines, contains('-keepnames class $name'));
    }
    expect(
      File('android/build.gradle').readAsStringSync(),
      contains("consumerProguardFiles 'consumer-rules.pro'"),
    );
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains(RegExp(r'\n +android:\n +ffiPlugin: true\n')),
    );
  });
}
