@Tags(['composer'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'ground_ride_test.dart';
import 'submitted_scene_binding.dart';
import 'test_part.dart';

void main() => runGroundRideTests(
  SubmittedSceneBinding(),
  part: TestPart(2, of: groundRideParts),
);
