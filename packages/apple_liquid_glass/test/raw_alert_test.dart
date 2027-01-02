import 'dart:async';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'presentations/support.dart' show alertApp, focusedLabel;

const _leave = GlassAlertAction(value: 'Leave', child: Text('Leave'));
const _stay = GlassAlertAction(
  value: 'Stay',
  isDefaultAction: true,
  child: Text('Stay'),
);
const _later = GlassAlertAction(value: 'Later', child: Text('Later'));

Widget _plank(String name) =>
    SizedBox(width: 200, height: 40, child: Text('a plank for $name'));

Widget _stacked(BuildContext context, RawGlassAlertActionsDetails details) =>
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++) ...[
          Text('before $i'),
          details.button(i, child: _plank('$i')),
        ],
      ],
    );

Finder _plankOf(int index) => find.text('a plank for $index');

Widget _actions({
  List<GlassAlertAction<String>> actions = const [_leave, _stay, _later],
  ValueChanged<String>? onChosen,
  RawGlassAlertActionsBuilder builder = _stacked,
  InputZoneArrows arrows = InputZoneArrows.vertical,
  bool autofocus = true,
  EdgeInsets scrollPadding = EdgeInsets.zero,
}) => GlassTestApp(
  home: Center(
    child: RawGlassAlertActions<String>(
      actions: actions,
      onChosen: (action) => onChosen?.call(action.value!),
      arrows: arrows,
      autofocus: autofocus,
      scrollPadding: scrollPadding,
      builder: builder,
    ),
  ),
);

Future<void> _keys(WidgetTester tester, List<LogicalKeyboardKey> keys) async {
  for (final key in keys) {
    await tester.sendKeyEvent(key);
    await tester.pump();
  }
}

void main() {
  group('the buttons of a body of an app', () {
    testWidgets('a finger slides between them over what stands there, and '
        'chooses the one it lifts from', (tester) async {
      final haptics = MotionHapticRecorder();
      final chosen = <String>[];
      late RawGlassAlertActionsDetails details;
      await tester.pumpWidget(
        MotionHapticScope(
          player: haptics,
          child: _actions(
            onChosen: chosen.add,
            builder: (context, given) {
              details = given;
              return _stacked(context, given);
            },
          ),
        ),
      );
      final finger = await tester.startGesture(tester.getCenter(_plankOf(0)));
      await tester.pump();
      expect(details.states(0).value, contains(WidgetState.pressed));
      await finger.moveTo(tester.getCenter(find.text('before 1')));
      await tester.pump();
      await finger.moveTo(tester.getCenter(_plankOf(2)));
      await tester.pump();
      expect(details.states(0).value, isNot(contains(WidgetState.pressed)));
      expect(details.states(2).value, contains(WidgetState.pressed));
      expect(haptics.played, contains(MotionHaptic.selection));
      expect(chosen, isEmpty);
      await finger.up();
      expect(chosen, ['Later']);
    });

    testWidgets('the default one has the focus from the start, the arrows go '
        'between them, and Return and Space choose', (tester) async {
      final chosen = <String>[];
      await tester.pumpWidget(_actions(onChosen: chosen.add));
      await tester.pump();
      await _keys(tester, [
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.space,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.enter,
      ]);
      expect(chosen, ['Stay', 'Later', 'Leave']);
    });

    testWidgets('one with autofocus off leaves the focus alone, and a row '
        'takes the arrows along it', (tester) async {
      final chosen = <String>[];
      await tester.pumpWidget(
        _actions(
          onChosen: chosen.add,
          autofocus: false,
          arrows: InputZoneArrows.horizontal,
          builder: (context, details) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                details.button(
                  i,
                  child: SizedBox(width: 80, height: 40, child: Text('$i')),
                ),
            ],
          ),
        ),
      );
      await tester.pump();
      await _keys(tester, [LogicalKeyboardKey.enter]);
      expect(chosen, isEmpty);
      await _keys(tester, [
        LogicalKeyboardKey.tab,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.enter,
      ]);
      expect(chosen, ['Stay']);
    });

    testWidgets('one that its listenable turns off takes nothing, and says so '
        'in its states, until it is on again', (tester) async {
      final enabled = ValueNotifier(false);
      final controller = WidgetStatesController();
      addTearDown(enabled.dispose);
      addTearDown(controller.dispose);
      final chosen = <String>[];
      late RawGlassAlertActionsDetails details;
      await tester.pumpWidget(
        _actions(
          actions: [
            GlassAlertAction(
              value: 'Send',
              enabledListenable: enabled,
              statesController: controller,
              child: const Text('Send'),
            ),
            _stay,
            _later,
          ],
          onChosen: chosen.add,
          builder: (context, given) {
            details = given;
            return _stacked(context, given);
          },
        ),
      );
      await tester.tap(_plankOf(0), warnIfMissed: false);
      expect(chosen, isEmpty);
      expect(details.states(0).value, contains(WidgetState.disabled));
      expect(controller.value, contains(WidgetState.disabled));
      enabled.value = true;
      await tester.pump();
      expect(details.states(0).value, isNot(contains(WidgetState.disabled)));
      await tester.tap(_plankOf(0));
      expect(chosen, ['Send']);
      expect(controller.value, isNot(contains(WidgetState.disabled)));
    });

    testWidgets('past the edge of a scroll view one that comes to the focus '
        'scrolls into view with the room asked for, and takes a tap there', (
      tester,
    ) async {
      final chosen = <String>[];
      await tester.pumpWidget(
        _actions(
          onChosen: chosen.add,
          scrollPadding: const EdgeInsets.all(10),
          builder: (context, details) => SizedBox(
            width: 240,
            height: 200,
            child: ListView(
              children: [
                const SizedBox(height: 300, child: Text('Terms')),
                for (var i = 0; i < 3; i++)
                  details.button(i, child: _plank('$i')),
                const SizedBox(height: 300),
              ],
            ),
          ),
        ),
      );
      final view = tester.getRect(find.byType(ListView));
      await _keys(tester, [LogicalKeyboardKey.arrowUp]);
      final first = find.ancestor(
        of: _plankOf(0),
        matching: find.byType(SizedBox),
      );
      expect(tester.getRect(first.first).bottom, view.bottom - 10);
      await tester.tap(_plankOf(0));
      expect(chosen, ['Leave']);
      await _keys(tester, [
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowDown,
      ]);
      await tester.tap(_plankOf(2));
      expect(chosen, ['Leave', 'Later']);
    });

    testWidgets('a screen reader reads each where it stands, by its label, or '
        'by what is drawn where the label is no text', (tester) async {
      final semantics = tester.ensureSemantics();
      final chosen = <String>[];
      await tester.pumpWidget(
        _actions(
          onChosen: chosen.add,
          actions: const [
            _leave,
            _stay,
            GlassAlertAction(value: 'Drawn', child: SizedBox()),
          ],
        ),
      );
      final read = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ];
      expect(
        read,
        containsAllInOrder([
          'before 0',
          'Leave',
          'before 1',
          'Stay',
          'before 2',
          'a plank for 2',
        ]),
      );
      expect(read, isNot(contains('a plank for 0')));
      expect(
        tester.getSemantics(find.bySemanticsLabel('Stay')),
        isSemantics(isButton: true, hasTapAction: true, label: 'Stay'),
      );
      tester.semantics.performAction(
        find.semantics.byLabel('Leave'),
        SemanticsAction.tap,
      );
      expect(chosen, ['Leave']);
      semantics.dispose();
    });

    testWidgets('fewer actions in another order answer as they then stand', (
      tester,
    ) async {
      final chosen = <String>[];
      Widget two(BuildContext context, RawGlassAlertActionsDetails details) =>
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 2; i++)
                details.button(i, child: _plank('$i')),
            ],
          );
      await tester.pumpWidget(_actions(onChosen: chosen.add));
      await tester.pumpWidget(
        _actions(
          actions: const [_later, _leave],
          onChosen: chosen.add,
          builder: two,
        ),
      );
      await tester.pump();
      await tester.tap(_plankOf(0));
      await tester.tap(_plankOf(1));
      expect(chosen, ['Later', 'Leave']);
    });
  });

  group('the place of an alert of an app', () {
    const body = Key('body');

    Future<AlertMotion> pump(
      WidgetTester tester, {
      double keyboard = 0,
      EdgeInsets margin = EdgeInsets.zero,
      AlignmentGeometry alignment = Alignment.center,
      AlignmentGeometry pivot = Alignment.center,
      Offset? anchorPoint,
      bool reduceMotion = false,
      AlertMotion? motion,
    }) async {
      final moved = motion ?? AlertMotion(clock: ManualMotionClock());
      await tester.pumpWidget(
        GlassTestApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                viewInsets: EdgeInsets.only(bottom: keyboard),
                disableAnimations: reduceMotion,
              ),
              child: RawGlassAlert(
                motion: moved,
                margin: margin,
                alignment: alignment,
                pivot: pivot,
                anchorPoint: anchorPoint,
                child: const SizedBox(key: body, width: 200, height: 100),
              ),
            ),
          ),
        ),
      );
      return moved;
    }

    Rect rect(WidgetTester tester) => tester.getRect(find.byKey(body));

    Future<AlertMotion> shown(WidgetTester tester) async {
      final clock = ManualMotionClock();
      final motion = AlertMotion(clock: clock);
      await pump(tester, motion: motion);
      motion.open(0);
      clock.advanceTo(5);
      await tester.pump();
      return motion;
    }

    testWidgets('is the middle of the safe area above the keyboard, in from '
        'the margin', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final motion = await shown(tester);
      final screen = tester.getRect(find.byType(GlassTestApp));
      final safe = MediaQuery.paddingOf(tester.element(find.byKey(body)));
      final area = safe.deflateRect(screen);
      expect(rect(tester).center, offsetMoreOrLessEquals(area.center));
      await pump(
        tester,
        motion: motion,
        keyboard: 300,
        margin: const EdgeInsets.fromLTRB(40, 0, 0, 20),
      );
      expect(
        rect(tester).center,
        offsetMoreOrLessEquals(
          Rect.fromLTRB(40, area.top, screen.right, screen.bottom - 320).center,
        ),
      );
      await pump(
        tester,
        motion: motion,
        alignment: AlignmentDirectional.topEnd,
        margin: const EdgeInsets.all(12),
      );
      expect(
        rect(tester).topRight,
        offsetMoreOrLessEquals(Offset(screen.right - 12, area.top + 12)),
      );
    });

    testWidgets('is the part of a split view its anchor point is on', (
      tester,
    ) async {
      GlassTestWindows.iPadPro11.apply(tester);
      tester.view.displayFeatures = const [
        DisplayFeature(
          bounds: Rect.fromLTWH(400, 0, 20, 4000),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureFlat,
        ),
      ];
      addTearDown(tester.view.resetDisplayFeatures);
      final motion = await shown(tester);
      expect(rect(tester).center.dx, moreOrLessEquals(200));
      await pump(
        tester,
        motion: motion,
        anchorPoint: const Offset(600, 100),
      );
      expect(rect(tester).left, greaterThan(420));
    });

    testWidgets('it comes in to from a larger size about its pivot, and under '
        'Reduce Motion stands at it', (tester) async {
      final clock = ManualMotionClock();
      final motion = AlertMotion(clock: clock);
      await pump(tester, motion: motion, pivot: Alignment.topCenter);
      motion.open(0);
      clock.advanceTo(0.05);
      await tester.pump();
      final coming = rect(tester);
      expect(coming.width, greaterThan(205));
      clock.advanceTo(5);
      await tester.pump();
      final rest = rect(tester);
      expect(rest.size, const Size(200, 100));
      expect(
        coming.topCenter,
        offsetMoreOrLessEquals(rest.topCenter, epsilon: 0.01),
      );
    });
  });

  group('the parts of a stock alert', () {
    Future<BuildContext> pump(
      WidgetTester tester, {
      GlassTestWindow window = GlassTestWindows.iPhone,
      GlassAlertStyle? style,
    }) async {
      window.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(alertApp(navigator, style: style));
      return navigator.currentContext!;
    }

    testWidgets('a button builder of the theme draws each action in the colors '
        'of its alert, in the place and with the input of the stock ones', (
      tester,
    ) async {
      final given = <GlassAlertActionDetails>[];
      final context = await pump(
        tester,
        style: GlassAlertStyle(
          actionBuilder: (context, details) {
            given.add(details);
            return SizedBox(
              height: 70,
              child: ColoredBox(
                color: details.style.defaultActionFillColor!,
                child: details.action.child,
              ),
            );
          },
        ),
      );
      const fill = Color(0xFF8B5A2B);
      final answer = showGlassAlert<String>(
        context: context,
        title: const Text('Leave?'),
        actions: const [
          GlassAlertCancel(child: Text('No')),
          GlassAlertAction(
            value: 'yes',
            isDefaultAction: true,
            child: Text('Yes'),
          ),
        ],
        style: const GlassAlertStyle(defaultActionFillColor: fill),
      );
      await tester.settleMotion();
      expect(find.byType(GlassAlertActionButton), findsNothing);
      final boards = find.byWidgetPredicate(
        (widget) => widget is ColoredBox && widget.color == fill,
      );
      expect(boards, findsNWidgets(2));
      final no = tester.getRect(boards.first);
      final yes = tester.getRect(boards.last);
      expect(no.top, yes.top);
      expect(no.height, 70);
      expect(yes.width, moreOrLessEquals(no.width));
      expect(yes.left, greaterThan(no.right));
      expect(
        given.map((details) => details.action.value).toSet(),
        {null, 'yes'},
      );
      await tester.tapAt(yes.center);
      await tester.settleMotion();
      expect(await answer, 'yes');
    });

    testWidgets('the stock button in a builder wears a style of its own over '
        "its alert's, and follows its states", (tester) async {
      final context = await pump(tester);
      const ink = Color(0xFF00AA11);
      unawaited(
        showGlassAlert(
          context: context,
          title: const Text('Leave?'),
          actions: const [
            GlassAlertAction(value: 1, child: Text('One')),
            GlassAlertAction(value: 2, destructive: true, child: Text('Two')),
          ],
          style: GlassAlertStyle(
            actionColor: const Color(0xFF0000FF),
            metrics: const GlassAlertMetrics(buttonHeight: 60),
            actionBuilder: (context, details) => details.action.value == 1
                ? GlassAlertActionButton(
                    details: details,
                    style: const GlassAlertStyle(actionColor: ink),
                  )
                : Padding(
                    padding: const EdgeInsets.all(4),
                    child: GlassAlertActionButton(details: details),
                  ),
          ),
        ),
      );
      await tester.settleMotion();
      Color? inkOf(String label) => tester
          .renderObject<RenderParagraph>(
            find.descendant(
              of: find.text(label),
              matching: find.byType(RichText),
              matchRoot: true,
            ),
          )
          .text
          .style
          ?.color;
      expect(inkOf('One'), ink);
      expect(inkOf('Two'), isNot(ink));
      final buttons = find.byType(GlassAlertActionButton);
      expect(
        tester.getSize(buttons.first).height,
        GlassAlertMetrics.ios.buttonHeight,
      );
      expect(tester.getSize(buttons.last).height, 60);
    });

    testWidgets("a background of an app's own stands under an alert and under "
        "an action sheet's popover, whose arrow it gets, and fades with "
        'them', (tester) async {
      final given = <GlassAlertBackgroundDetails>[];
      final context = await pump(
        tester,
        window: GlassTestWindows.iPadPro11,
        style: GlassAlertStyle(
          backgroundBuilder: (context, details) {
            given.add(details);
            return DecoratedBox(
              key: const Key('paper'),
              decoration: const BoxDecoration(color: Color(0xFFF7F2E2)),
              child: details.popoverShape == null
                  ? null
                  : GlassAlertBackground(details: details),
            );
          },
        ),
      );
      unawaited(
        showGlassAlert(
          context: context,
          title: const Text('Keep?'),
          actions: const [GlassAlertAction(value: 1, child: Text('Yes'))],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(given.last.popoverShape, isNull);
      expect(given.last.opacity.value, allOf(greaterThan(0), lessThan(1)));
      await tester.settleMotion();
      expect(given.last.opacity.value, 1);
      expect(
        tester.getRect(find.byKey(const Key('paper'))),
        tester.getRect(find.byType(GlassAlert)),
      );
      await tester.pickGlassAlertAction('Yes');
      given.clear();
      unawaited(
        showGlassActionSheet(
          context: context,
          anchor: const GlassAnchor.rect(Rect.fromLTWH(180, 600, 40, 40)),
          actions: const [GlassAlertAction(value: 1, child: Text('Yes'))],
        ),
      );
      await tester.settleMotion();
      expect(given.last.popoverShape, isNotNull);
      expect(find.byType(GlassAlertBackground), findsOneWidget);
      expect(
        tester.getRect(find.byKey(const Key('paper'))).height,
        greaterThan(tester.getRect(find.byType(GlassAlert)).height),
      );
      await tester.pickGlassAlertAction('Yes');
    });

    testWidgets('the focus of an alert stands on its default button whoever '
        'draws it', (tester) async {
      final context = await pump(
        tester,
        style: GlassAlertStyle(
          actionBuilder: (context, details) => details.action.child,
        ),
      );
      unawaited(
        showGlassAlert(
          context: context,
          title: const Text('Keep?'),
          actions: const [
            GlassAlertCancel(child: Text('No')),
            GlassAlertAction(
              value: 1,
              isDefaultAction: true,
              child: Text('Yes'),
            ),
          ],
        ),
      );
      await tester.settleMotion();
      expect(focusedLabel(tester), 'Yes');
    });
  });
}
