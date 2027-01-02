// Prints the test files of the package in the working directory that may hold
// a test with one of the tags of a selector, a line each
// (lib/src/tagged.dart).
//
//   dart tool/ci/bin/tagged.dart 'golden || macos_pixels'

import 'dart:io';

import 'package:glass_ci/src/tagged.dart';

void main(List<String> arguments) {
  taggedFiles(Directory.current.path, arguments.single).forEach(print);
}
