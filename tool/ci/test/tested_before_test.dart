import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  late Directory folder;
  final script = File('tested_before.sh').absolute.path;

  String git(List<String> arguments) {
    final result = Process.runSync(
      'git',
      ['-c', 'user.name=a', '-c', 'user.email=a@b.c', ...arguments],
      workingDirectory: '${folder.path}/branch',
    );
    if (result.exitCode != 0) fail('git $arguments: ${result.stderr}');
    return (result.stdout as String).trim();
  }

  String commit(String content) {
    File('${folder.path}/branch/file').writeAsStringSync(content);
    git(['add', '.']);
    git(['commit', '--quiet', '--message', content]);
    return git(['rev-parse', 'HEAD']);
  }

  setUp(() {
    folder = Directory.systemTemp.createTempSync('tested_before');
    Directory('${folder.path}/branch').createSync();
    git(['init', '--quiet', '--initial-branch=main']);
    git(['remote', 'add', 'origin', '.']);
    git(['config', 'uploadpack.allowAnySHA1InWant', 'true']);
    final gh = File('${folder.path}/gh')
      ..writeAsStringSync(r'''
#!/usr/bin/env bash
case $2 in
  repos/o/r/actions/workflows/main.yaml/runs\?event=pull_request\&status=success*) jq -r "$4" "${0%/*}/runs.json" ;;
  repos/o/r/actions/runs/*/jobs*) jq -r "$4" "${0%/*}/jobs.json" ;;
  *) exit 1 ;;
esac
''');
    Process.runSync('chmod', ['+x', gh.path]);
  });
  tearDown(() => folder.deleteSync(recursive: true));

  void tested(String head, {String? passed = 'success'}) {
    File('${folder.path}/runs.json').writeAsStringSync(
      jsonEncode({
        'workflow_runs': [
          {
            'id': 5,
            'head_sha': head,
            'head_commit': {
              'tree_id': git(['rev-parse', '$head^{tree}']),
            },
          },
        ],
      }),
    );
    File('${folder.path}/jobs.json').writeAsStringSync(
      jsonEncode({
        'jobs': [
          {'name': 'Analyze', 'conclusion': 'success'},
          if (passed != null) {'name': 'CI passed', 'conclusion': passed},
        ],
      }),
    );
  }

  bool skips(String green, {int attempt = 1}) =>
      Process.runSync(
        script,
        ['main.yaml', green],
        workingDirectory: '${folder.path}/branch',
        environment: {
          'PATH': '${folder.path}:${Platform.environment['PATH']}',
          'GITHUB_REPOSITORY': 'o/r',
          'GITHUB_RUN_ATTEMPT': '$attempt',
        },
      ).exitCode ==
      0;

  /// main with a commit, a pull request on it, and the squash of that, which
  /// [meanwhile] came before.
  ({String green, String head}) merged({String? meanwhile}) {
    final green = commit('green');
    git(['checkout', '--quiet', '-b', 'change']);
    commit('half');
    final head = commit('whole');
    git(['checkout', '--quiet', 'main']);
    if (meanwhile != null) commit(meanwhile);
    commit('whole');
    return (green: green, head: head);
  }

  test('the squash of a tested pull request is not tested again', () {
    final (:green, :head) = merged();
    tested(head);
    expect(skips(green), isTrue);
  });

  test('a push whose files no run checked is tested', () {
    final (:green, :head) = merged();
    tested(head);
    commit('other');
    expect(skips(git(['rev-parse', 'HEAD^'])), isFalse);
    expect(skips(green), isFalse);
  });

  test('a commit before it that no green run checked is tested with it', () {
    final (:green, :head) = merged(meanwhile: 'unchecked');
    tested(head);
    expect(skips(green), isFalse);
  });

  test('a pull request behind its base was tested with other files', () {
    final (green: _, :head) = merged(meanwhile: 'later');
    tested(head);
    expect(skips(git(['rev-parse', 'HEAD^'])), isFalse);
  });

  test("a draft's run tested nothing", () {
    final (:green, :head) = merged();
    tested(head, passed: null);
    expect(skips(green), isFalse);
    tested(head, passed: 'skipped');
    expect(skips(green), isFalse);
  });

  test('a run started again by hand tests', () {
    final (:green, :head) = merged();
    tested(head);
    expect(skips(green, attempt: 2), isFalse);
  });

  test('where GitHub does not answer, the push is tested', () {
    final (:green, head: _) = merged();
    expect(skips(green), isFalse);
  });
}
