import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The time of toasts in an app's test, which knows of the clock only what
/// the README says: its reset.
void main() {
  late BuildContext page;

  Future<void> pumpPage(WidgetTester tester, {Widget? child}) =>
      tester.pumpWidget(
        GlassTestApp(
          builder: (context, page) => GlassToaster(child: page!),
          home: Builder(
            builder: (context) {
              page = context;
              return child ?? const SizedBox.expand();
            },
          ),
        ),
      );

  GlassToastEntry show(String title) => showGlassToast(
    context: page,
    builder: (context, entry) => GlassToast(title: Text(title)),
  );

  // Waits [time] in steps of [step], as a test waits: by its pumps.
  Future<void> wait(
    WidgetTester tester,
    Duration time, {
    Duration step = const Duration(milliseconds: 500),
  }) async {
    for (var at = Duration.zero; at < time; at += step) {
      await tester.pump(step);
    }
  }

  const stay = GlassToaster.duration;
  const second = Duration(seconds: 1);

  testWidgets('a toast shown while another waits stays its own time', (
    tester,
  ) async {
    await pumpPage(tester);
    final first = show('First');
    await tester.settleMotion();
    await wait(tester, stay - second * 2);
    final next = show('Second');
    await wait(tester, stay - second);
    expect(first.isShown, isFalse);
    expect(next.isShown, isTrue);
    await wait(tester, second * 2);
    expect(next.isShown, isFalse);
    await tester.settleMotion();
    expect(find.byType(GlassToast), findsNothing);
  });

  testWidgets('a toast a finger held stays its time from the lift, while '
      'another waits', (tester) async {
    await pumpPage(tester);
    show('Upper');
    await tester.settleMotion();
    final held = show('Held');
    await tester.settleMotion();
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Held')),
    );
    await wait(tester, stay - second * 2);
    await finger.up();
    await wait(tester, stay - second);
    expect(held.isShown, isTrue);
    await wait(tester, second * 2);
    expect(held.isShown, isFalse);
  });

  testWidgets('what moves while a toast waits moves by frames, and does not '
      'jump to its end', (tester) async {
    final offset = MotionValue(Offset.zero);
    await pumpPage(
      tester,
      child: MotionTransition(offset: offset, child: const Text('Page')),
    );
    show('Saved');
    await tester.settleMotion();
    await wait(tester, second * 3);
    withSpring(
      const Spring.response(0.4),
      () => offset.target = const Offset(100, 0),
    );
    await tester.pumpMotionFrames(2);
    expect(offset.value.dx, inExclusiveRange(0, 50));
    await tester.settleMotion();
    expect(offset.value.dx, 100);
  });
}
