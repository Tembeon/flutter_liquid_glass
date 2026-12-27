import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  late Directory bin;

  setUp(() => bin = Directory.systemTemp.createTempSync('later_push'));
  tearDown(() => bin.deleteSync(recursive: true));

  void gh(String script) {
    final file = File('${bin.path}/gh')
      ..writeAsStringSync('#!/usr/bin/env bash\n$script\n');
    Process.runSync('chmod', ['+x', file.path]);
  }

  void runs(Map<int, String> statuses) {
    File('${bin.path}/runs.json').writeAsStringSync(
      jsonEncode({
        'workflow_runs': [
          for (final MapEntry(key: number, value: status) in statuses.entries)
            {'run_number': number, 'status': status},
        ],
      }),
    );
    gh(r'''
[[ "$2" = repos/o/r/actions/workflows/main.yaml/runs\?*branch=beta* ]] &&
  jq -r "$4" "${0%/*}/runs.json"''');
  }

  bool waits({int run = 7, int attempt = 1}) =>
      Process.runSync(
        './later_push.sh',
        ['main.yaml'],
        environment: {
          'PATH': '${bin.path}:${Platform.environment['PATH']}',
          'GITHUB_REPOSITORY': 'o/r',
          'GITHUB_REF_NAME': 'beta',
          'GITHUB_RUN_NUMBER': '$run',
          'GITHUB_RUN_ATTEMPT': '$attempt',
        },
      ).exitCode ==
      0;

  test('a run whose branch was pushed to again leaves it to the later run', () {
    runs({9: 'pending', 8: 'completed', 7: 'in_progress', 6: 'completed'});
    expect(waits(), isTrue);
    expect(waits(run: 9), isFalse);
  });

  test('no run waits for one that is over, or stands behind it', () {
    runs({9: 'completed', 8: 'completed', 7: 'in_progress', 6: 'queued'});
    expect(waits(), isFalse);
  });

  test('a run started again by hand goes on', () {
    runs({9: 'pending', 7: 'in_progress'});
    expect(waits(attempt: 2), isFalse);
  });

  test('where GitHub does not answer, the run goes on', () {
    gh('exit 1');
    expect(waits(), isFalse);
  });
}
