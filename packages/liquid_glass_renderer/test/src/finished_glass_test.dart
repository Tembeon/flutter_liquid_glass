// Run with `flutter test --enable-impeller --enable-flutter-gpu`.
@Tags(['composer'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_test/test_part.dart';

import 'finished_glass_workload.dart';
import 'submitted_scene_binding.dart';

/// How many files the host splits them into (finished_glass_1_test.dart).
const finishedGlassParts = 2;

void main() => runFinishedGlassTests(
  SubmittedSceneBinding(),
  testWidgets: TestPart(0, of: finishedGlassParts).testWidgets,
);
