import 'dart:io';

import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('walks');
    File(
      '${root.path}/packages/apple_liquid_glass/test/continuity_walks/'
      'continuity_walks_0_test.dart',
    ).createSync(recursive: true);
    File('${root.path}/packages/apple_liquid_glass/test/list_walk_test.dart')
        .writeAsStringSync('for (var seed = walkFrom; ; seed++) {}');
    Directory('${root.path}/tool').createSync();
    Link('${root.path}/tool/ci').createSync(Directory.current.path);
    final flutter = File('${root.path}/bin/flutter')
      ..createSync(recursive: true)
      ..writeAsStringSync(r'''
#!/usr/bin/env bash
for argument; do
  case $argument in
  --file-reporter=json:*) report=${argument#*json:} ;;
  *_test.dart) echo "$argument" >>"$FAKE/ran" ;;
  esac
done
cp "$FAKE/report.json" "$report"
exit "$(cat "$FAKE/code")"
''');
    Process.runSync('chmod', ['+x', flutter.path]);
  });
  tearDown(() => root.deleteSync(recursive: true));

  ({int code, String summary}) walk({required bool passes}) {
    final result = passes ? 'success' : 'failure';
    File('${root.path}/code').writeAsStringSync(passes ? '0' : '1');
    File('${root.path}/report.json').writeAsStringSync('''
{"suite":{"id":0,"path":"${root.path}/packages/apple_liquid_glass/test/list_walk_test.dart"},"type":"suite","time":0}
{"test":{"id":1,"name":"no row jumps (7)","suiteID":0,"groupIDs":[2]},"type":"testStart","time":0}
{"testID":1,"result":"$result","skipped":false,"hidden":false,"type":"testDone","time":900}
''');
    final summary = File('${root.path}/summary.md');
    final run = Process.runSync(
      'bash',
      ['${root.path}/tool/ci/walks.sh', '2', '7'],
      environment: {
        'PATH': '${root.path}/bin:${Platform.environment['PATH']}',
        'FAKE': root.path,
        'GITHUB_STEP_SUMMARY': summary.path,
      },
    );
    expect(summary.existsSync(), isTrue, reason: '${run.stderr}');
    return (code: run.exitCode, summary: summary.readAsStringSync());
  }

  test('walks that find nothing end well and are counted', () {
    final (:code, :summary) = walk(passes: true);
    expect(code, 0);
    expect(summary, contains('### 1 tests passed'));
    expect(summary, isNot(contains('To repeat one')));
    expect(File('${root.path}/ran').readAsLinesSync(), [
      'test/continuity_walks/continuity_walks_0_test.dart',
      'test/list_walk_test.dart',
    ]);
  });

  test('a walk that fails fails the job, and its page names it', () {
    final (:code, :summary) = walk(passes: false);
    expect(code, 1);
    expect(summary, contains('### 1 of 1 tests failed'));
    expect(summary, contains('no row jumps (7)'));
    expect(summary, contains('--dart-define=FROM=7'));
  });
}
