// The overlay of a compact date picker as the picker goes: with its page, which
// is popped or covered by another, with its tab, or by itself. An open one goes
// with it, and none opens for a touch from before.
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/presentation.dart'
    show DismissTrigger, PresentationHandle;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The way the picker goes.
enum _Leave() {
  popped,
  covered,
  removed,
}

final class _Stage(
  final WidgetTester tester, {
  final GlassDatePickerMode mode = GlassDatePickerMode.date,
  final TextDirection direction = TextDirection.ltr,
  final bool reduced = false,
  final VoidCallback? onPicked,
}) {
  final navigator = GlobalKey<NavigatorState>();
  final _value = ValueNotifier(DateTime(2026, 10, 3, 9, 41));
  final _there = ValueNotifier(true);

  Widget _page(int depth) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(title: Text('Page $depth')),
    child: Center(
      child: depth == 1
          ? ListenableBuilder(
              listenable: Listenable.merge([_value, _there]),
              builder: (_, _) => _there.value
                  ? GlassCompactDatePicker(
                      value: _value.value,
                      today: DateTime(2026, 10, 3),
                      mode: mode,
                      onChanged: (value) {
                        _value.value = value;
                        onPicked?.call();
                      },
                    )
                  : const SizedBox(),
            )
          : Text('Content $depth'),
    ),
  );

  Future<void> pump() async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: Directionality(
          textDirection: direction,
          child: MotionTraitsOverride(
            reduceMotion: reduced,
            prefersCrossFade: reduced,
            child: Navigator(
              key: navigator,
              onGenerateInitialRoutes: (_, _) => [
                for (final depth in [0, 1])
                  GlassPageRoute<void>(builder: (_) => _page(depth)),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
  }

  Finder get label => find.text('Oct 3, 2026');

  Future<void> open() async {
    await tester.tap(label);
    await tester.settleMotion();
    expect(_month, findsOneWidget);
  }

  void leave(_Leave how) {
    switch (how) {
      case _Leave.popped:
        navigator.currentState!.pop();
      case _Leave.covered:
        navigator.currentState!
            .push(GlassPageRoute<void>(builder: (_) => _page(2)))
            .ignore();
      case _Leave.removed:
        _there.value = false;
    }
  }
}

Finder get _month => find.text('October 2026');

double _shown(GlassContinuityProbe probe) {
  final opacity = RegExp(r'opacity ([\d.]+)');
  return probe.drawn
      .where((line) => line.startsWith('"October 2026"'))
      .map((line) => double.parse(opacity.firstMatch(line)![1]!))
      .fold(0, (most, one) => one > most ? one : most);
}

void main() {
  // The overlay goes as a fade of 0.3 seconds that begins with the way of the
  // page, and stands still meanwhile.
  Future<void> expectGoes(_Stage stage) async {
    final tester = stage.tester;
    final stood = tester.getRect(_month);
    final probe = GlassContinuityProbe(tester)..sample();
    var before = _shown(probe);
    expect(before, 1);
    for (var frame = 1; frame <= 20; frame++) {
      await probe.pump(1);
      final now = _shown(probe);
      expect(now, inInclusiveRange(before - 0.1, before), reason: '$frame');
      if (now > 0) expect(tester.getRect(_month), stood, reason: '$frame');
      if (frame == 10) expect(now, inInclusiveRange(0.3, 0.6));
      before = now;
    }
    expect(before, lessThan(0.05));
    await tester.settleMotion();
    expect(_month, findsNothing);
    expect(
      probe.takeJumps().where((jump) => jump.widget.contains('October 2026')),
      isEmpty,
    );
  }

  for (final how in _Leave.values) {
    for (final (variant, direction, reduced) in [
      ('', TextDirection.ltr, false),
      (', right to left', TextDirection.rtl, false),
      (', under Reduce Motion', TextDirection.ltr, true),
    ]) {
      final name = 'the overlay of a picker that is ${how.name}$variant';

      testWidgets('$name fades out where it stands', (tester) async {
        final stage = _Stage(tester, direction: direction, reduced: reduced);
        await stage.pump();
        await stage.open();
        stage.leave(how);
        await expectGoes(stage);
      });

      testWidgets('$name as it opens goes without a jump', (tester) async {
        for (final frames in [9, 11, 13, 16, 24]) {
          final stage = _Stage(tester, direction: direction, reduced: reduced);
          await stage.pump();
          final probe = GlassContinuityProbe(tester)..sample();
          await tester.tap(stage.label);
          await probe.pump(frames);
          stage.leave(how);
          await probe.pump(60);
          expect(_month, findsNothing, reason: '$frames');
          expect(
            probe.takeJumps().where((jump) => jump.widget.contains('October')),
            isEmpty,
            reason: '$frames',
          );
          await tester.pumpWidget(const SizedBox());
          await tester.settleMotion();
        }
      });

      testWidgets('$name does not show for a touch from before', (
        tester,
      ) async {
        final stage = _Stage(tester, direction: direction, reduced: reduced);
        await stage.pump();
        await tester.tap(stage.label);
        await tester.pumpMotionFrames(4);
        stage.leave(how);
        final probe = GlassContinuityProbe(tester)..sample();
        for (var frame = 0; frame < 60; frame++) {
          await probe.pump(1);
          expect(_shown(probe), 0, reason: 'frame $frame');
        }
        expect(_month, findsNothing);
      });
    }
  }

  for (final how in _Leave.values) {
    testWidgets('a picker that is ${how.name} as a day is picked takes its '
        'overlay along', (tester) async {
      late final _Stage stage;
      stage = _Stage(tester, onPicked: () => stage.leave(how));
      await stage.pump();
      await stage.open();
      await tester.tap(find.text('15'));
      await tester.settleMotion();
      expect(_month, findsNothing);
      expect(stage._value.value.day, 15);
    });
  }

  testWidgets('the overlay goes as it changes from the days to the wheels', (
    tester,
  ) async {
    final stage = _Stage(tester, mode: GlassDatePickerMode.dateAndTime);
    await stage.pump();
    await tester.tap(find.textContaining('2026').first);
    await tester.settleMotion();
    await tester.tap(find.textContaining('9:41').first);
    await tester.pumpMotionFrames(16);
    stage.leave(_Leave.popped);
    final probe = GlassContinuityProbe(tester)..sample();
    await probe.pump(60);
    expect(_month, findsNothing);
    expect(
      probe.takeJumps().where((jump) => jump.widget.contains('October')),
      isEmpty,
    );
  });

  testWidgets('the overlay stays open under a dialog', (tester) async {
    final stage = _Stage(tester);
    await stage.pump();
    await stage.open();
    showGlassAlert<Object>(
      context: stage.navigator.currentContext!,
      title: const Text('Alert'),
    ).ignore();
    await tester.settleMotion();
    expect(find.text('Alert'), findsOneWidget);
    expect(_month, findsOneWidget);
  });

  testWidgets('the picker of a page that comes back opens again', (
    tester,
  ) async {
    final stage = _Stage(tester);
    await stage.pump();
    await stage.open();
    stage.leave(_Leave.covered);
    await tester.pumpMotionFrames(10);
    stage.navigator.currentState!.pop();
    await tester.settleMotion();
    expect(_month, findsNothing);
    await stage.open();
  });

  testWidgets('the overlay goes with the tab of its picker', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final tabs = GlassTabController();
    addTearDown(tabs.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          controller: tabs,
          tabs: [
            GlassTab(
              id: 'picker',
              label: const Text('Picker'),
              icon: const SizedBox.square(dimension: 20),
              builder: (_) => Center(
                child: GlassCompactDatePicker(
                  value: DateTime(2026, 10, 3),
                  today: DateTime(2026, 10, 3),
                  onChanged: (_) {},
                ),
              ),
            ),
            GlassTab(
              id: 'other',
              label: const Text('Other'),
              icon: const SizedBox.square(dimension: 20),
              builder: (_) => const Center(child: Text('Content')),
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    await tester.tap(find.text('Oct 3, 2026'));
    await tester.settleMotion();
    expect(_month, findsOneWidget);
    tabs.selectedTab = 'other';
    await tester.settleMotion();
    expect(_month, findsNothing);
  });

  testWidgets('the overlay goes with the sheet of its picker, which code '
      'closes under it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    late BuildContext page;
    late BuildContext sheet;
    await tester.pumpWidget(
      GlassTestApp(
        home: Builder(
          builder: (context) {
            page = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    showGlassSheet<void>(
      context: page,
      builder: (context) {
        sheet = context;
        return Center(
          child: GlassCompactDatePicker(
            value: DateTime(2026, 10, 3),
            today: DateTime(2026, 10, 3),
            onChanged: (_) {},
          ),
        );
      },
    ).ignore();
    await tester.settleMotion();
    await tester.tap(find.text('Oct 3, 2026'));
    await tester.settleMotion();
    expect(_month, findsOneWidget);
    PresentationHandle.of(sheet).dismiss(DismissTrigger.programmatic);
    final probe = GlassContinuityProbe(tester)..sample();
    await probe.pump(12);
    expect(_shown(probe), lessThan(0.5));
    await tester.settleMotion();
    expect(_month, findsNothing);
  });
}
