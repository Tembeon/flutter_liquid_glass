// The files of a package to test again, each in a process of its own, after
// they failed in one they shared (lib/src/again.dart).
//
//   dart tool/ci/bin/again.dart <folder> <package>
//
// <folder> holds the reports tool/ci/test.sh leaves. It prints the run as
// bin/plan.dart gives it to a job, and fails where there is none.

import 'dart:convert';
import 'dart:io';

import 'package:glass_ci/src/again.dart';
import 'package:glass_ci/src/results.dart';
import 'package:glass_ci/src/workspace.dart';

void main(List<String> arguments) {
  final [folder, name] = arguments;
  final package = Workspace(
    Directory.fromUri(Platform.script.resolve('../../../')).path,
  ).packages.singleWhere((it) => it.name == name);
  final results = readResults(folder)[package.path];
  final run = results == null ? null : runAgain(package, results);
  if (run == null) {
    exitCode = 1;
  } else {
    stdout.writeln(jsonEncode(run));
  }
}
