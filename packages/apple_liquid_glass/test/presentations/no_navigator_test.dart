import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets("a sheet shown from the app's own context says which context to "
      'give', (tester) async {
    late BuildContext app;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          app = context;
          return const GlassTestApp(home: SizedBox());
        },
      ),
    );
    expect(
      () => showGlassSheet<void>(
        context: app,
        builder: (context) => const SizedBox(),
      ),
      throwsA(
        isA<FlutterError>().having(
          (error) => error.toString(),
          'message',
          allOf(
            startsWith('A presentation found no Navigator above its context.'),
            contains('navigatorKey.currentContext'),
          ),
        ),
      ),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    showGlassSheet<void>(
      context: navigator.context,
      builder: (context) => const Text('Sheet'),
    ).ignore();
    await tester.settleMotion();
    expect(find.text('Sheet'), findsOneWidget);
  });
}
