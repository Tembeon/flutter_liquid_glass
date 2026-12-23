import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _spinner = find.byType(GlassActivityIndicator);

Future<void> _pump(WidgetTester tester, VoidCallback? onPressed) =>
    tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassButton.prominent(
            onPressed: onPressed,
            awaitsOnPressed: true,
            child: const Text('Save'),
          ),
        ),
      ),
    );

Future<void> _tap(WidgetTester tester) async {
  await tester.tap(find.byType(GlassButton).first);
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('it loads until the work is done and starts it once', (
    tester,
  ) async {
    final works = <Completer<void>>[];
    await _pump(tester, () async {
      works.add(Completer());
      await works.last.future;
    });
    expect(_spinner, findsNothing);

    await _tap(tester);
    expect(_spinner, findsOneWidget);
    await _tap(tester);
    expect(works, hasLength(1));

    works.single.complete();
    await tester.pump();
    await tester.settleMotion();
    expect(_spinner, findsNothing);
    await _tap(tester);
    expect(works, hasLength(2));
    works.last.complete();
    await tester.pump();
  });

  testWidgets("an error ends the wait and stays the app's", (tester) async {
    final errors = <Object>[];
    await runZonedGuarded(() async {
      final work = Completer<void>();
      await _pump(tester, () => work.future);
      await _tap(tester);
      expect(_spinner, findsOneWidget);
      work.completeError(StateError('offline'));
      await tester.pump();
      await tester.pump();
    }, (error, _) => errors.add(error));
    expect(_spinner, findsNothing);
    expect(errors.single, isStateError);
  });

  testWidgets('the page may go before the work is done', (tester) async {
    final work = Completer<void>();
    await _pump(tester, () => work.future);
    await _tap(tester);
    await tester.pumpWidget(const SizedBox());
    work.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a press that gives no future to wait for is told so', (
    tester,
  ) async {
    await _pump(tester, () {});
    final errors = <Object>[];
    await runZonedGuarded(
      () => _tap(tester),
      (error, _) => errors.add(error),
    );
    expect(errors.single, isAssertionError);
  });

  testWidgets('without an onPressed it is disabled', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, null);
    expect(
      tester.getSemantics(find.text('Save')),
      isSemantics(isEnabled: false, hasTapAction: false),
    );
    semantics.dispose();
  });
}
