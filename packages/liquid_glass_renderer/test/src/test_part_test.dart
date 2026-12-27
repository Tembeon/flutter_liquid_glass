import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_test/test_part.dart';

void main() {
  test(
    'every part of a split test file has a file that runs it',
    expectEveryPartRuns,
  );
}
