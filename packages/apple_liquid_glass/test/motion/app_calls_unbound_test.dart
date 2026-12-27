@Tags(['alone'])
library;

import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

// No testWidgets here, nor in a file beside it in the process: it would make a
// binding.
void main() {
  test('without a binding the app hears at once', () {
    expect(BindingBase.debugBindingType(), isNull);
    final heard = <String>[];
    tellApp(() {
      heard.add('outer');
      tellApp(() => heard.add('inner'));
      heard.add('outer done');
    });
    expect(heard, ['outer', 'inner', 'outer done']);

    TestWidgetsFlutterBinding.ensureInitialized();
    tellApp(() => heard.add('bound'));
    expect(heard.last, 'bound');
  });
}
