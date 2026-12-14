import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart' show focusedLabel;

const _frame = Duration(milliseconds: 16);

Widget _app(
  GlobalKey<NavigatorState> navigator, {
  GlassAlertStyle? theme,
  Widget home = const ColoredBox(
    color: Color(0xFFFFFFFF),
    child: Center(child: Text('Home')),
  ),
}) => WidgetsApp(
  navigatorKey: navigator,
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => GlassTestScope(
    theme: GlassThemeData(styles: [?theme]),
    child: child!,
  ),
  home: home,
);

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(402 * 3, 874 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 60; i++) {
    await tester.pump(_frame);
  }
}

// A builder body of the alert's fields over its actions.
Widget _fieldsOverActions(BuildContext context, GlassAlertDetails details) =>
    SizedBox(
      width: 280,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlassAlertFields(fields: details.textFields),
          GlassAlertActions(
            actions: details.actions,
            onChosen: details.onChosen,
          ),
        ],
      ),
    );

// Whether the two labels stand side by side, as a row of two buttons.
bool _inRow(WidgetTester tester, Finder a, Finder b) =>
    (tester.getCenter(a).dy - tester.getCenter(b).dy).abs() < 1;

void main() {
  testWidgets('two short Text.rich labels stand in a row, as plain ones do', (
    tester,
  ) async {
    await _phone(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(navigator));
    unawaited(
      showGlassAlert(
        navigator.currentContext!,
        title: const Text('Keep?'),
        actions: const [
          GlassAlertAction.cancel(child: Text.rich(TextSpan(text: 'No'))),
          GlassAlertAction(
            child: Text.rich(
              TextSpan(
                text: 'Y',
                children: [TextSpan(text: 'es')],
              ),
            ),
          ),
        ],
      ),
    );
    await _settle(tester);
    expect(_inRow(tester, find.text('No'), find.text('Yes')), isTrue);
  });

  testWidgets('at AX3 a Text.rich label too wide for half the platter at its '
      'scaled size stands in a column, as its plain twin does', (
    tester,
  ) async {
    await _phone(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(navigator));
    Future<bool> row(List<GlassAlertAction> actions) async {
      unawaited(
        showGlassAlert(
          navigator.currentContext!,
          title: const Text('Remove?'),
          actions: actions,
        ),
      );
      await _settle(tester);
      final inRow = _inRow(tester, find.text('Cancel'), find.text('Remove'));
      Navigator.of(navigator.currentContext!).pop();
      await _settle(tester);
      return inRow;
    }

    const rich = [
      GlassAlertAction.cancel(child: Text.rich(TextSpan(text: 'Cancel'))),
      GlassAlertAction(child: Text.rich(TextSpan(text: 'Remove'))),
    ];
    const plain = [
      GlassAlertAction.cancel(child: Text('Cancel')),
      GlassAlertAction(child: Text('Remove')),
    ];
    expect(await row(rich), isTrue, reason: 'both fit at 1x');
    expect(await row(plain), isTrue);
    tester.platformDispatcher.textScaleFactorTestValue = 40 / 17;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pump();
    expect(await row(plain), isFalse);
    expect(await row(rich), isFalse, reason: 'measured at the text scale');
  });

  testWidgets('a label of an icon beside a text stands in a column', (
    tester,
  ) async {
    await _phone(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(navigator));
    unawaited(
      showGlassAlert(
        navigator.currentContext!,
        title: const Text('Share?'),
        actions: const [
          GlassAlertAction.cancel(child: Text('No')),
          GlassAlertAction(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(dimension: 17),
                Text('Yes'),
              ],
            ),
          ),
        ],
      ),
    );
    await _settle(tester);
    expect(_inRow(tester, find.text('No'), find.text('Yes')), isFalse);
  });

  testWidgets('a focus node given to the second text field takes the focus '
      'when the app asks', (tester) async {
    await _phone(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(navigator));
    final second = FocusNode();
    addTearDown(second.dispose);
    unawaited(
      showGlassAlert(
        navigator.currentContext!,
        title: const Text('Sign in'),
        textFields: [
          const GlassAlertTextField(placeholder: 'Name'),
          GlassAlertTextField(placeholder: 'Password', focusNode: second),
        ],
        actions: const [GlassAlertAction(child: Text('OK'))],
      ),
    );
    await _settle(tester);
    final fields = find.byType(EditableText);
    EditableTextState field(int i) =>
        tester.state<EditableTextState>(fields.at(i));
    expect(field(0).widget.focusNode.hasFocus, isTrue);
    second.requestFocus();
    await tester.pump();
    expect(second.hasFocus, isTrue);
    expect(field(1).widget.focusNode, same(second));
    expect(field(0).widget.focusNode.hasFocus, isFalse);
  });

  testWidgets('a GlassAlert in a page chooses through onChosen: a finger '
      'slides to another button, and the arrows and Return choose', (
    tester,
  ) async {
    await _phone(tester);
    final chosen = <String?>[];
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(
        navigator,
        home: ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: Center(
            child: GlassAlert(
              title: const Text('Pick'),
              actions: const [
                GlassAlertAction(isDefaultAction: true, child: Text('One')),
                GlassAlertAction(child: Text('Two')),
                GlassAlertAction.cancel(child: Text('Cancel')),
              ],
              onChosen: (action) => chosen.add((action.child as Text).data),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    expect(tester.getRect(find.byType(GlassSurface)).width, 320);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('One')),
    );
    await tester.pump(_frame);
    await gesture.moveTo(tester.getCenter(find.text('Two')));
    await tester.pump(_frame);
    await gesture.up();
    await _settle(tester);
    expect(chosen, ['Two']);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _settle(tester);
    expect(chosen, ['Two', 'Cancel']);
  });

  testWidgets('GlassAlertActions alone stand two short labels in a row and '
      'choose through onChosen', (tester) async {
    await _phone(tester);
    final chosen = <String?>[];
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(
        navigator,
        home: Center(
          child: SizedBox(
            width: 288,
            child: GlassAlertActions(
              actions: const [
                GlassAlertAction(child: Text('Yes')),
                GlassAlertAction.cancel(child: Text('No')),
              ],
              onChosen: (action) => chosen.add((action.child as Text).data),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    expect(_inRow(tester, find.text('No'), find.text('Yes')), isTrue);
    expect(
      tester.getCenter(find.text('No')).dx,
      lessThan(tester.getCenter(find.text('Yes')).dx),
      reason: 'the cancel action first in a row',
    );
    await tester.tap(find.text('Yes'));
    await _settle(tester);
    expect(chosen, ['Yes']);
  });

  testWidgets('a body from the style builder shows in the presentation and '
      'completes it with the action it chooses', (tester) async {
    await _phone(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(navigator));
    GlassAlertDetails? given;
    GlassAlertAction? result;
    var done = false;
    const keep = GlassAlertAction(child: Text('Keep'));
    unawaited(
      showGlassAlert(
        navigator.currentContext!,
        title: const Text('Panel'),
        actions: const [
          GlassAlertAction.cancel(child: Text('Cancel')),
          keep,
        ],
        style: GlassAlertStyle(
          builder: (context, details) {
            given = details;
            return SizedBox(
              key: const ValueKey('panel'),
              width: 200,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  details.title!,
                  GlassAlertActions(
                    actions: details.actions,
                    onChosen: details.onChosen,
                    form: details.form,
                  ),
                ],
              ),
            );
          },
        ),
      ).then((value) {
        result = value;
        done = true;
      }),
    );
    await _settle(tester);
    expect(find.byKey(const ValueKey('panel')), findsOneWidget);
    expect(find.byType(GlassAlert), findsNothing);
    expect(given!.form, GlassAlertForm.alert);
    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('panel')),
        matching: find.byType(GlassPresentationBoundary),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Keep'));
    await _settle(tester);
    expect(done, isTrue);
    expect(result, same(keep));
  });

  testWidgets('in a builder body of fields over actions the first field '
      'takes the focus, not the default action', (tester) async {
    await _phone(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(navigator));
    unawaited(
      showGlassAlert(
        navigator.currentContext!,
        textFields: const [GlassAlertTextField(placeholder: 'Name')],
        actions: const [
          GlassAlertAction(isDefaultAction: true, child: Text('OK')),
        ],
        style: const GlassAlertStyle(builder: _fieldsOverActions),
      ),
    );
    await _settle(tester);
    expect(
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .widget
          .focusNode
          .hasFocus,
      isTrue,
    );
  });

  testWidgets('guard: in a builder body of an alert with no text field the '
      'enabled default action takes the focus', (tester) async {
    final semantics = tester.ensureSemantics();
    await _phone(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(navigator));
    unawaited(
      showGlassAlert(
        navigator.currentContext!,
        actions: const [
          GlassAlertAction.cancel(child: Text('Cancel')),
          GlassAlertAction(isDefaultAction: true, child: Text('OK')),
        ],
        style: const GlassAlertStyle(builder: _fieldsOverActions),
      ),
    );
    await _settle(tester);
    expect(focusedLabel(tester), 'OK');
    semantics.dispose();
  });

  testWidgets("a theme's metrics lay the platter 280 wide with corners of 20", (
    tester,
  ) async {
    await _phone(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(
        navigator,
        theme: const GlassAlertStyle(
          metrics: GlassAlertMetrics(width: 280, cornerRadius: 20),
        ),
      ),
    );
    unawaited(
      showGlassAlert(
        navigator.currentContext!,
        title: const Text('Narrow'),
        actions: const [GlassAlertAction(child: Text('OK'))],
      ),
    );
    await _settle(tester);
    final platter = find.byType(GlassSurface).last;
    expect(tester.getRect(platter).width, 280);
    expect(tester.getRect(platter).center.dx, 201);
    expect(
      tester.widget<GlassSurface>(platter).frame!.value.shape,
      const LiquidRoundedSuperellipse(radius: 20),
    );
  });

  testWidgets('an action is pressed in the frame a finger touches it, not '
      'held back for the scroll view of the content', (tester) async {
    await _phone(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(navigator));
    unawaited(
      showGlassAlert(
        navigator.currentContext!,
        title: const Text('Press'),
        actions: const [
          GlassAlertAction(
            isDefaultAction: true,
            child: Text('OK'),
          ),
        ],
        style: const GlassAlertStyle(
          defaultActionFillColor: Color(0xFF0000AA),
        ),
      ),
    );
    await _settle(tester);
    final capsule = find
        .ancestor(of: find.text('OK'), matching: find.byType(CustomPaint))
        .first;
    expect(capsule, paints..rrect(color: const Color(0xFF0000AA)));
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('OK')),
    );
    await tester.pump(_frame);
    expect(
      capsule,
      paints..rrect(color: const Color(0xFF0000AA).withValues(alpha: 0.4)),
    );
    await gesture.cancel();
    await _settle(tester);
  });
}
