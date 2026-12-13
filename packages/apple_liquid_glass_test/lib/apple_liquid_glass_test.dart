/// Test helpers for apps built with `apple_liquid_glass`.
///
/// - `GlassTester`: actions a user takes on the package's widgets, each
///   ending in `GlassTester.settleMotion`, the wait for the motion of the
///   binding's clock to rest, which pumps by `glassPumpStep`.
/// - `GlassFinders` and `GlassSemanticsFinders`: finders for what the
///   widgets draw and read to assistive technology.
/// - `MotionClockTester`: frames of a `ManualMotionClock` a tree moves on,
///   and checks that it moves on that clock alone.
/// - `GlassContainerProbing.probeGlassContainer`: the glass bodies a
///   `GlassContainer` draws, as a `GlassContainerProbe`.
/// - `GlassTestScope`: a `GlassScope` whose glass draws the same on every
///   machine.
/// - `MotionHapticRecorder`: a haptic player that records what the widgets
///   play, given as a `MotionHapticScope`'s player around the app.
/// - `GlassTestKeyboard` and `GlassKeyboardTester`: a software keyboard a
///   test raises, drags and lowers, given as `GlassScope.keyboardReader`.
/// - `GlassAccessibilitySetting` and `GlassAccessibilitySettings`: the
///   Dynamic Type sizes and accessibility traits iOS offers, one row each,
///   and `GlassAccessibilitySetting.wrap`, which applies one inside the
///   shell a test pumps.
///
/// Add it to `dev_dependencies` beside `flutter_test`. The motion clock is
/// the process's: reset it before each test, or values still moving and
/// actions it scheduled (a toast's stay) carry over from the test before.
///
/// ```dart
/// setUp(MotionClock.debugReset);
///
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

export 'package:apple_liquid_glass/kinesis/testing.dart'
    show
        ManualMotionClock,
        MotionHapticCall,
        MotionHapticEvent,
        MotionHapticRecorder;

export 'src/accessibility.dart'
    show GlassAccessibilitySetting, GlassAccessibilitySettings;
export 'src/finders.dart' show GlassFinders, GlassSemanticsFinders;
export 'src/island_probe.dart'
    show
        GlassContainerBody,
        GlassContainerBodyKind,
        GlassContainerProbe,
        GlassContainerProbing;
export 'src/keyboard.dart' show GlassKeyboardTester, GlassTestKeyboard;
export 'src/motion_clock.dart' show MotionClockTester;
export 'src/test_scope.dart' show GlassTestScope;
export 'src/tester.dart' show GlassTester, glassPumpStep;
