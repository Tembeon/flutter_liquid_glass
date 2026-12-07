/// Test helpers for apps built with `apple_liquid_glass`: actions on its
/// widgets as a user takes them, finders for what its widgets draw, a wait
/// for its motion to settle, and a scope whose glass draws the same on
/// every machine.
///
/// Add it to `dev_dependencies` beside `flutter_test`:
///
/// ```dart
/// testWidgets('the alarm turns on', (tester) async {
///   await tester.pumpWidget(
///     WidgetsApp(
///       color: const Color(0xFF000000),
///       pageRouteBuilder: <T>(settings, builder) =>
///           GlassPageRoute<T>(builder: builder, settings: settings),
///       builder: (context, page) => GlassTestScope(child: page!),
///       home: const AlarmPage(),
///     ),
///   );
///   await tester.selectGlassTab('Alarms');
///   await tester.toggleGlassSwitch(find.byType(GlassSwitch));
///   await tester.pickGlassMenuItem(find.text('Repeat'), 'Weekdays');
///   expect(find.text('Weekdays'), findsOneWidget);
/// });
/// ```
library;

export 'package:apple_liquid_glass/kinesis/testing.dart' show ManualMotionClock;

export 'src/finders.dart' show GlassFinders, GlassSemanticsFinders;
export 'src/island_probe.dart'
    show
        GlassContainerBody,
        GlassContainerBodyKind,
        GlassContainerProbe,
        GlassContainerProbing;
export 'src/motion_clock.dart' show MotionClockTester;
export 'src/test_scope.dart' show GlassTestScope;
export 'src/tester.dart' show GlassTester, glassPumpStep;
