import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  late Directory machine;

  setUp(() {
    machine = Directory.systemTemp.createTempSync('heavy');
    _program('${machine.path}/bin/uname', r'echo "$SYSTEM"');
    _program('${machine.path}/bin/nice', r'shift 2; exec "$@"');
    _program('${machine.path}/job', r'''
echo "$1 starts" >>"$LOG"
sleep "${2:-0}"
echo "$1 ends" >>"$LOG"
exit "${3:-0}"''');
  });
  tearDown(() => machine.deleteSync(recursive: true));

  List<String> log() {
    final file = File('${machine.path}/log');
    return file.existsSync() ? file.readAsLinesSync() : const [];
  }

  Future<({int code, String errors})> heavy(
    List<String> command, {
    String system = 'Darwin',
    Map<String, String> environment = const {},
  }) async {
    final run = await Process.start(
      File('heavy.sh').absolute.path,
      command,
      environment: {
        for (final name in ['GITHUB_ACTIONS', 'GLASS_AT_ONCE', 'GLASS_HEAVY'])
          name: '',
        'SYSTEM': system,
        'LOG': '${machine.path}/log',
        'GLASS_SLOTS': '${machine.path}/slots',
        'XDG_CONFIG_HOME': '${machine.path}/config',
        'PATH': '${machine.path}/bin:${Platform.environment['PATH']}',
        ...environment,
      },
    );
    final errors = run.stderr.transform(utf8.decoder).join();
    return (code: await run.exitCode, errors: await errors);
  }

  Future<List<String>> two({
    String system = 'Darwin',
    Map<String, String> environment = const {},
  }) async {
    final program = '${machine.path}/job';
    await Future.wait([
      for (final name in ['a', 'b'])
        heavy(
          [program, name, '1'],
          system: system,
          environment: environment,
        ),
    ]);
    return [for (final line in log()) line.split(' ').last];
  }

  test('a Mac by hand runs one at a time', () async {
    expect(await two(), ['starts', 'ends', 'starts', 'ends']);
  });

  test('a Mac nobody is at runs as many as it is told', () async {
    expect(
      await two(environment: {'GLASS_AT_ONCE': '2'}),
      ['starts', 'starts', 'ends', 'ends'],
    );
  });

  test('Linux and GitHub run them as they come', () async {
    expect(await two(system: 'Linux'), ['starts', 'starts', 'ends', 'ends']);
    File('${machine.path}/log').deleteSync();
    expect(
      await two(environment: {'GITHUB_ACTIONS': 'true'}),
      ['starts', 'starts', 'ends', 'ends'],
    );
  });

  test('what a heavy command runs does not wait for it', () async {
    final run = await heavy([
      File('heavy.sh').absolute.path,
      '${machine.path}/job',
      'inner',
    ]).timeout(const Duration(seconds: 20));
    expect(run.code, 0);
    expect(log(), ['inner starts', 'inner ends']);
  });

  test('the exit code of the command is its own', () async {
    final run = await heavy(['${machine.path}/job', 'a', '0', '79']);
    expect(run.code, 79);
  });

  test('nothing starts where the machine says no', () async {
    final asks = '${machine.path}/config/liquid_glass/before_heavy';
    _program(asks, r'echo "asked for $2" >>"$LOG"; exit 1');
    final refused = await heavy(['${machine.path}/job', 'a']);
    expect(refused.code, 75);
    expect(refused.errors, contains(asks));
    expect(log(), ['asked for a']);

    _program(asks, 'exit 0');
    expect((await heavy(['${machine.path}/job', 'a'])).code, 0);
    expect(log().last, 'a ends');
  });
}

void _program(String path, String script) {
  File(path)
    ..createSync(recursive: true)
    ..writeAsStringSync('#!/usr/bin/env bash\n$script\n');
  Process.runSync('chmod', ['+x', path]);
}
