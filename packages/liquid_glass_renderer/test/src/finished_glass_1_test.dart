@Tags(['composer'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'finished_glass_test.dart';
import 'submitted_scene_binding.dart';
import 'test_part.dart';

void main() => runFinishedGlassTests(
  SubmittedSceneBinding(),
  part: TestPart(1, of: finishedGlassParts),
);
