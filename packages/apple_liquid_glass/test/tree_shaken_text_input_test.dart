// What an app does not use must not ship with it. A widget made on a path every
// app compiles keeps all it draws with in the release: one search field made
// for a tab bar without a search put Flutter's text input, 0.34 MB of a
// release's code, in every app with a tab bar.
//
// This test compiles an app as `flutter build --release` does, up to what tree
// shaking leaves of it.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// What Flutter's text input calls the platform by as a field takes the focus.
const _asksForTheKeyboard = 'TextInput.setClient';

Future<bool> _shipsTextInput(String home) async {
  final flutter = Platform.environment['FLUTTER_ROOT']!;
  final cache = '$flutter/bin/cache';
  final bin = '$cache/dart-sdk/bin';
  final folder = await Directory.systemTemp.createTemp('tree_shaken');
  try {
    final app = File('${folder.path}/main.dart')
      ..writeAsStringSync('''
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

void main() => runApp(GlassApp(home: $home));
''');
    final kernel = File('${folder.path}/app.dill');
    final result = await Process.run(
      '$bin/dartaotruntime${Platform.isWindows ? '.exe' : ''}',
      [
        '$bin/snapshots/frontend_server_aot.dart.snapshot',
        '--sdk-root',
        '$cache/artifacts/engine/common/flutter_patched_sdk_product/',
        '--target=flutter',
        '-Ddart.vm.product=true',
        '-Ddart.vm.profile=false',
        '--aot',
        '--tfa',
        '--no-embed-source-text',
        '--no-print-incremental-dependencies',
        '--packages',
        File('.dart_tool/package_config.json').absolute.path,
        '--output-dill',
        kernel.path,
        app.path,
      ],
    );
    expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
    return latin1
        .decode(kernel.readAsBytesSync())
        .contains(_asksForTheKeyboard);
  } finally {
    await folder.delete(recursive: true);
  }
}

const _tabs = '''
GlassTabScaffold(
  tabs: [
    for (final id in const ['one', 'two'])
      GlassTab(
        id: id,
        icon: const SizedBox(),
        label: Text(id),
        builder: (context) => GlassPageScaffold(
          navigationBar: GlassNavigationBar(title: Text(id)),
          child: GlassContentScroll(
            child: ListView(
              children: const [
                GlassListSection(children: [GlassListRow(title: Text('Row'))]),
              ],
            ),
          ),
        ),
      ),
  ],
)''';

void main() {
  test(
    'an app of tabs and lists without a text field ships no text input',
    () async {
      expect(await _shipsTextInput(_tabs), isFalse);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  // What the test above looks for is there where a field is.
  test('an app with a text field ships it', () async {
    expect(await _shipsTextInput('const GlassTextField()'), isTrue);
  }, timeout: const Timeout(Duration(minutes: 4)));
}
