@Tags(['composer'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_test/test_part.dart';

import 'ground_ride_test.dart';
import 'ground_ride_workload.dart';
import 'submitted_scene_binding.dart';

void main() => runGroundRideTests(
  SubmittedSceneBinding(),
  testWidgets: TestPart(1, of: groundRideParts).testWidgets,
);
