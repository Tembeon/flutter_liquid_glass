import 'package:flutter_test/flutter_test.dart' as flutter_test;

/// Every [of]th of the tests it is asked for, from the one at [part] on.
///
/// A file whose tests take minutes runs on alone after all others, so it is
/// split into files that each run a part of it.
class TestPart(final int part, {required final int of}) {
  /// All of them.
  new all() : this(0, of: 1);

  var _asked = 0;

  /// flutter_test's `testWidgets`, where it is the test's turn.
  void testWidgets(
    String description,
    flutter_test.WidgetTesterCallback callback, {
    bool? skip,
  }) {
    if (_asked++ % of == part) {
      flutter_test.testWidgets(description, callback, skip: skip);
    }
  }
}
