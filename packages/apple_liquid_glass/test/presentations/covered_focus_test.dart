import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

late NavigatorState _navigator;
final _routes = <String, Route<Object?>>{};

/// What [name] shows: tells [_focused] its route.
Widget _named(String name, Widget child) => Builder(
  builder: (context) {
    _routes[name] = ModalRoute.of(context)!;
    return child;
  },
);

Widget _field(String name) =>
    _named(name, const GlassTextField(autofocus: true));

/// The name of the route that has the focus.
String? _focused() {
  final route = ModalRoute.of(FocusManager.instance.primaryFocus!.context!);
  for (final MapEntry(key: name, :value) in _routes.entries) {
    if (identical(value, route)) return name;
  }
  return null;
}

/// An app whose home is a navigator of its own.
Future<void> _pump(WidgetTester tester) async {
  GlassTestWindows.iPhone.apply(tester);
  _routes.clear();
  await tester.pumpWidget(
    GlassTestApp(
      home: Navigator(
        onGenerateRoute: (settings) => GlassPageRoute<void>(
          settings: settings,
          builder: (context) {
            _navigator = Navigator.of(context);
            return _named('home', const SizedBox.expand());
          },
        ),
      ),
    ),
  );
  await tester.settleMotion();
}

BuildContext get _context => (_routes['home']! as ModalRoute).subtreeContext!;

void _showSheet({bool dims = true}) => unawaited(
  showGlassSheet<void>(
    context: _context,
    detents: const [GlassSheetDetent.medium],
    largestUndimmedDetent: dims ? null : GlassSheetDetent.medium,
    builder: (_) => _field('sheet'),
  ),
);

void _showAlert([PresentationLevel level = PresentationLevel.window]) =>
    unawaited(
      showGlassAlert<int>(
        context: _context,
        level: level,
        title: _named('alert', const Text('Alert')),
        actions: const [GlassAlertAction(value: 1, child: Text('OK'))],
      ),
    );

void _push() => unawaited(
  _navigator.push(GlassPageRoute<void>(builder: (_) => _field('page'))),
);

void main() {
  testWidgets('an alert that opens in one frame with a sheet over it has the '
      'focus, and the field of the sheet has it after', (tester) async {
    await _pump(tester);
    _showSheet();
    _showAlert();
    await tester.settleMotion();
    expect(_focused(), 'alert');
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.tap(find.text('OK'));
    await tester.settleMotion();
    expect(_focused(), 'sheet');
    expect(tester.testTextInput.isVisible, isTrue);
  });

  for (final (name, show) in [
    ('an alert', () => _showAlert(PresentationLevel.page)),
    ('a page', _push),
  ]) {
    testWidgets('$name that comes in under a sheet leaves the focus to it, and '
        'has it once the sheet has gone', (tester) async {
      await _pump(tester);
      _showSheet();
      await tester.settleMotion();
      expect(_focused(), 'sheet');
      show();
      await tester.settleMotion();
      expect(_focused(), 'sheet');
      expect(tester.testTextInput.isVisible, isTrue);
      _routes['sheet']!.navigator!.pop();
      await tester.settleMotion();
      expect(_focused(), name.split(' ').last);
    });
  }

  testWidgets('a page pushed beside an undimmed sheet takes the focus', (
    tester,
  ) async {
    await _pump(tester);
    _showSheet(dims: false);
    await tester.settleMotion();
    _push();
    await tester.settleMotion();
    expect(_focused(), 'page');
  });
}
