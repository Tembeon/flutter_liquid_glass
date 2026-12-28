@Tags(['composer'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_test/test_part.dart';

import 'finished_glass_test.dart';
import 'finished_glass_workload.dart';
import 'submitted_scene_binding.dart';

void main() => runFinishedGlassTests(
  SubmittedSceneBinding(),
  testWidgets: TestPart(1, of: finishedGlassParts).testWidgets,
);
