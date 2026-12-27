// Run with `flutter test --enable-impeller --enable-flutter-gpu`.
@Tags(['composer'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_test/test_part.dart';

import 'ground_ride_workload.dart';
import 'submitted_scene_binding.dart';

/// How many files the host splits them into (ground_ride_1_test.dart).
const groundRideParts = 3;

void main() => runGroundRideTests(
  SubmittedSceneBinding(),
  testWidgets: TestPart(0, of: groundRideParts).testWidgets,
);
