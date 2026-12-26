import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conformance/harness.dart';
import 'conformance/registry.dart';

void main() {
  // The widget inspector and every framework error read each widget's
  // properties, where one that throws hides what the developer looks for.
  for (final entry in registry) {
    if (entry.id.startsWith('reference.')) continue;
    testWidgets('${entry.id} describes itself, enabled and disabled', (
      tester,
    ) async {
      for (final enabled in [true, if (entry.canDisable) false]) {
        await pumpEntry(tester, entry, enabled: enabled);
        for (final element in tester.allElements) {
          final described = <Diagnosticable>[
            element.widget,
            if (element case StatefulElement(:final state)) state,
            if (element is RenderObjectElement) element.renderObject,
          ];
          for (final each in described) {
            for (final property in each.toDiagnosticsNode().getProperties()) {
              expect(property.toString, returnsNormally);
            }
          }
        }
      }
      await drainEntry(tester);
    });
  }
}
