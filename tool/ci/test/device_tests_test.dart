import 'dart:io';

import 'package:test/test.dart';

void main() {
  late Directory example;

  setUp(() {
    example = Directory.systemTemp.createTempSync('device_tests');
    for (final name in ['a_test', 'b_test', 'benchmark_test', 'device_tests']) {
      File(
        '${example.path}/integration_test/$name.dart',
      ).createSync(recursive: true);
    }
    final flutter = File('${example.path}/bin/flutter')
      ..createSync(recursive: true)
      ..writeAsStringSync(r'''
#!/usr/bin/env bash
for argument; do
  case $argument in --target=*) name=${argument##*/} ;; esac
done
name=${name%.dart}
echo "$name" >>ran
if [ -f "$name.log" ]; then cat "$name.log"; else echo "flutter: 00:00 +1: All tests passed!"; fi
echo "All tests passed."
[ ! -f "$name.code" ] || exit "$(cat "$name.code")"
''');
    Process.runSync('chmod', ['+x', flutter.path]);
  });
  tearDown(() => example.deleteSync(recursive: true));

  void write(String name, String content) =>
      File('${example.path}/$name').writeAsStringSync(content);

  List<String> ran() => File('${example.path}/ran').readAsLinesSync();

  ({int code, List<String> errors}) run([List<String> targets = const []]) {
    final script = File('device_tests.sh').absolute.path;
    final result = Process.runSync(
      'bash',
      [script, ...targets],
      workingDirectory: example.path,
      environment: {
        'PATH': '${example.path}/bin:${Platform.environment['PATH']}',
      },
    );
    return (
      code: result.exitCode,
      errors: [
        for (final line in (result.stdout as String).split('\n'))
          if (line.startsWith('::error file='))
            line.split('/integration_test/').last,
      ],
    );
  }

  test('runs every file but the benchmark, or those it is given', () {
    expect(run().code, 0);
    expect(ran(), ['a_test', 'b_test']);
    run(['integration_test/b_test.dart']);
    expect(ran(), ['a_test', 'b_test', 'b_test']);
  });

  test('a setUpAll that throws fails the file whose driver ends well, '
      'also where the log is cut before its last line', () {
    write('a_test.log', '''
flutter: 00:12 +77: in a backdrop filter: (setUpAll) [E]
flutter:   Bad state: no shader
flutter: 00:12 +77 -1: in a pass: a filter begins where its pass does
flutter: 00:14 +81 ~1 -1: (tearDownAll)
''');
    final (:code, :errors) = run();
    expect(code, 1);
    expect(errors, ['a_test.dart::A test or a setUpAll of it failed.']);
    expect(ran(), ['a_test', 'b_test'], reason: 'the files after it run too');
  });

  test('a file fails with its driver', () {
    write('b_test.code', '2');
    final (:code, :errors) = run();
    expect(code, 1);
    expect(errors, ['b_test.dart::flutter drive ended with 2.']);
  });

  test('a log without a test is no success', () {
    write('a_test.log', 'Built the app\n');
    final (:code, :errors) = run();
    expect(code, 1);
    expect(errors, ['a_test.dart::Its log shows no test.']);
  });
}
