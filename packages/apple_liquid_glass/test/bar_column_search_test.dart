import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/duo_column.dart';

// iPhone Duo's search page beside its column of bars: the fold passport,
// "Search tab" and "Motion" (iOS 27.2 simulator).

const _title = Key('title');
const _body = Key('body');

Widget _results({
  String title = 'Results',
  List<GlassBarEntry> trailing = const [],
  Widget body = const SizedBox.expand(key: _body),
}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: Text(title, key: _title),
    trailing: trailing,
  ),
  child: body,
);

Future<GlassSearchController> _pump(
  WidgetTester tester,
  DuoPose pose, {
  Widget? results,
  TextDirection direction = TextDirection.ltr,
}) async {
  final controller = GlassSearchController();
  addTearDown(controller.dispose);
  pose.window.apply(tester);
  await tester.pumpWidget(
    duoApp(_app(controller, results), pose, direction: direction),
  );
  await tester.settleMotion();
  return controller;
}

Widget _app(GlassSearchController controller, [Widget? results]) =>
    GlassTabScaffold(
      tabs: [
        for (final name in ['One', 'Two', 'Three'])
          GlassTab(
            id: name,
            icon: SizedBox.square(key: Key(name), dimension: 24),
            label: Text(name),
            builder: (_) => GlassPageScaffold(
              navigationBar: GlassNavigationBar(title: Text('$name page')),
              child: const SizedBox.expand(),
            ),
          ),
      ],
      search: GlassTabBarSearch(controller: controller),
      searchBuilder: (_) => results ?? _results(),
    );

Future<void> _tapSearchTab(WidgetTester tester) => tester.tapAt(
  tester.getRect(find.byType(RawGlassSelector)).bottomCenter -
      const Offset(0, 31),
);

final _field = find.byType(GlassSearchField);
final _titleText = find.byKey(_title);
final _closeButton = find.descendant(
  of: find.byType(GlassPageScaffold),
  matching: find.byType(GlassButton),
);

Rect _glassOf(WidgetTester tester, Finder part) => tester.getRect(
  find.descendant(of: part, matching: find.byType(GlassSurface)).first,
);

bool _focused(WidgetTester tester) => [
  for (final element in find.byType(EditableText).evaluate())
    (element.widget as EditableText).focusNode.hasFocus,
].contains(true);

int _textFieldsRead(WidgetTester tester) => find.semantics
    .byPredicate((node) => node.flagsCollection.isTextField)
    .evaluate()
    .length;

// How much of what [finder] finds the transitions around it let through.
double _shownOf(WidgetTester tester, Finder finder) {
  var shown = 1.0;
  tester.element(finder).visitAncestorElements((element) {
    if (element.widget case MotionTransition(:final opacity?)) {
      shown *= opacity.value;
    }
    return true;
  });
  return shown;
}

void main() {
  for (final (direction, title, field, active, close) in const [
    (
      TextDirection.ltr,
      20.0,
      Rect.fromLTWH(627, 24, 240, 48),
      Rect.fromLTWH(527, 24, 280, 48),
      Rect.fromLTWH(819, 24, 48, 48),
    ),
    (
      TextDirection.rtl,
      867.0,
      Rect.fromLTWH(20, 24, 240, 48),
      Rect.fromLTWH(80, 24, 280, 48),
      Rect.fromLTWH(20, 24, 48, 48),
    ),
  ]) {
    testWidgets('on the inner display the field rests at the end of the row, '
        'and is wider beside a close button while the search is active, '
        '$direction', (tester) async {
      double titleStart() => switch (tester.getRect(_titleText)) {
        final rect when direction == TextDirection.ltr => rect.left,
        final rect => rect.right,
      };
      final controller = await _pump(tester, duoInner, direction: direction);
      await _tapSearchTab(tester);
      await tester.settleMotion();
      expect(controller.isOpen, isTrue);
      expect(_focused(tester), isFalse);
      expect(_glassOf(tester, _field), field);
      expect(_shownOf(tester, _closeButton), 0);
      expect(titleStart(), title);

      await tester.tap(_field);
      var width = field.width;
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 1000 ~/ 120));
        final glass = _glassOf(tester, _field);
        expect(glass.width, greaterThanOrEqualTo(width - 2), reason: '$i');
        width = glass.width;
        expect(titleStart(), title);
        expect(tester.getCenter(_closeButton), close.center);
      }
      await tester.settleMotion();
      expect(_focused(tester), isTrue);
      expect(_glassOf(tester, _field), active);
      expect(_glassOf(tester, _closeButton), close);
      expect(_shownOf(tester, _closeButton), 1);
      expect(_shownOf(tester, _titleText), 1);

      await tester.enterText(_field, 'bird');
      await tester.tap(_closeButton);
      await tester.settleMotion();
      expect(controller.text, isEmpty);
      expect(controller.isOpen, isTrue);
      expect(_focused(tester), isFalse);
      expect(_glassOf(tester, _field), field);
      expect(_shownOf(tester, _closeButton), 0);
    });
  }

  testWidgets('the close button grows where it stands, and only fades in under '
      'Reduce Motion', (tester) async {
    for (final reduceMotion in [false, true]) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduceMotion);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pump(tester, duoInner);
      await _tapSearchTab(tester);
      await tester.settleMotion();
      await tester.tap(_field);
      await tester.pumpMotionFrames(6);
      final glass = _glassOf(tester, _closeButton);
      expect(glass.center, const Offset(843, 48));
      expect(
        glass.width,
        reduceMotion ? 48 : allOf(greaterThan(9.6), lessThan(48)),
      );
      expect(
        _shownOf(tester, _closeButton),
        allOf(greaterThan(0), lessThan(1)),
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the title and the items of the row end 12 points before the '
      'field', (tester) async {
    await _pump(
      tester,
      duoInner,
      results: _results(
        title: 'A title that is far too long for what the field leaves it',
        trailing: [GlassBarItem(label: const Text('Select'), onPressed: () {})],
      ),
    );
    await _tapSearchTab(tester);
    await tester.settleMotion();
    double itemEnd() =>
        drawnGlassOf(tester).firstWhere((rect) => rect.top == 24).right;
    void expectRoomBefore(double field) {
      expect(_glassOf(tester, _field).left, field);
      expect(itemEnd(), closeTo(field - 12, 0.01));
      final title = tester.getRect(_titleText);
      expect(title.left, 20);
      expect(title.right, lessThanOrEqualTo(field - 24));
    }

    // They make room as the field comes, and take it as it goes.
    Future<void> expectApart() async {
      for (var i = 0; i < 120; i++) {
        await tester.pumpMotionFrames(1);
        final gap = _glassOf(tester, _field).left - itemEnd();
        expect(gap, inInclusiveRange(11, 13), reason: 'frame $i');
      }
      await tester.settleMotion();
    }

    expectRoomBefore(627);
    await tester.tap(_field);
    await expectApart();
    expectRoomBefore(527);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await expectApart();
    expectRoomBefore(627);
  });

  testWidgets('on the cover the field fills the row while the search is '
      'active, and shows no more once it ends', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = await _pump(tester, duoCover);
    await _tapSearchTab(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(controller.isOpen, isTrue);
    expect(_focused(tester), isFalse);
    expect(_shownOf(tester, _field), 0);
    expect(_shownOf(tester, _titleText), 1);
    expect(_textFieldsRead(tester), 0);

    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump();
    expect(_focused(tester), isTrue);
    await tester.settleMotion();
    expect(_glassOf(tester, _field), const Rect.fromLTWH(20, 24, 307, 44));
    expect(
      _glassOf(tester, _closeButton),
      const Rect.fromLTWH(338, 24, 44, 44),
    );
    expect(_shownOf(tester, _field), 1);
    expect(_shownOf(tester, _titleText), 0);
    expect(_textFieldsRead(tester), 1);
    expect(tester.getRect(find.byKey(_body)).top, -4);

    await tester.enterText(_field, 'bird');
    await tester.tap(_closeButton);
    await tester.settleMotion();
    expect(controller.text, isEmpty);
    expect(controller.isOpen, isTrue);
    expect(_field, findsNothing);
    expect(_shownOf(tester, _titleText), 1);
    expect(_textFieldsRead(tester), 0);
    expect(tester.getRect(find.byKey(_body)).top, 0);
    semantics.dispose();
  });

  testWidgets('a tap on the search tab with its page in sight gives the field '
      'the focus', (tester) async {
    for (final pose in [duoCover, duoInner]) {
      final controller = await _pump(tester, pose);
      await _tapSearchTab(tester);
      await tester.settleMotion();
      if (_focused(tester)) {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.settleMotion();
      }
      expect(_focused(tester), isFalse);
      expect(controller.isOpen, isTrue);
      await _tapSearchTab(tester);
      await tester.settleMotion();
      expect(_focused(tester), isTrue, reason: '${pose.window}');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('another tab ends the search, and the search tab starts it '
      'again on the cover', (tester) async {
    final controller = await _pump(tester, duoCover);
    controller.openView();
    await tester.settleMotion();
    expect(_focused(tester), isTrue);
    await tester.tap(find.byKey(const Key('Two')).first);
    await tester.settleMotion();
    expect(controller.isOpen, isFalse);
    expect(find.text('Two page'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    await _tapSearchTab(tester);
    await tester.settleMotion();
    expect(_focused(tester), isTrue);
    expect(_shownOf(tester, _field), 1);
  });

  testWidgets('a search given up before its field took the focus leaves the '
      'focus alone', (tester) async {
    final controller = await _pump(tester, duoCover);
    controller.openView();
    await tester.pumpMotionFrames(6);
    controller.closeView();
    await tester.settleMotion();
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('the row goes away with the content, and stands while the search '
      'is active', (tester) async {
    for (final pose in [duoCover, duoInner]) {
      await _pump(
        tester,
        pose,
        results: _results(
          body: ListView(
            children: [
              for (var i = 0; i < 40; i++)
                SizedBox(height: 60, child: Text('Row $i')),
            ],
          ),
        ),
      );
      await _tapSearchTab(tester);
      await tester.settleMotion();
      if (_focused(tester)) {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.settleMotion();
      }
      final top = tester.getTopLeft(_titleText).dy;
      await tester.drag(find.text('Row 5'), const Offset(0, -300));
      await tester.settleMotion();
      expect(tester.getTopLeft(_titleText).dy, top - 58);
      await _tapSearchTab(tester);
      await tester.settleMotion();
      expect(_focused(tester), isTrue);
      expect(_glassOf(tester, _field).top, 24);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.settleMotion();
      expect(tester.getTopLeft(_titleText).dy, top - 58);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('an active search keeps its text and focus as the phone unfolds '
      'and folds', (tester) async {
    final controller = await _pump(tester, duoCover);
    await _tapSearchTab(tester);
    await tester.settleMotion();
    await tester.enterText(_field, 'bird');
    Future<void> show(DuoPose pose) async {
      pose.window.apply(tester);
      await tester.pumpWidget(duoApp(_app(controller), pose));
    }

    await show(duoInner);
    expect(_glassOf(tester, _field), const Rect.fromLTWH(527, 24, 280, 48));
    expect(_shownOf(tester, _titleText), 1);
    expect(tester.getRect(find.byKey(_body)).top, 0);
    await tester.settleMotion();
    expect(_glassOf(tester, _field), const Rect.fromLTWH(527, 24, 280, 48));
    expect(tester.getRect(find.byKey(_body)).top, 0);
    expect(_focused(tester), isTrue);
    expect(controller.text, 'bird');

    await show(duoCover);
    expect(_glassOf(tester, _field), const Rect.fromLTWH(20, 24, 307, 44));
    expect(_shownOf(tester, _titleText), 0);
    expect(tester.getRect(find.byKey(_body)).top, -4);
    await tester.settleMotion();
    expect(_glassOf(tester, _field), const Rect.fromLTWH(20, 24, 307, 44));
    expect(tester.getRect(find.byKey(_body)).top, -4);
    expect(_focused(tester), isTrue);
  });

  testWidgets(
    'sideways the field fills the row beside the column on the left',
    (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        await _pump(tester, duoCoverCameraLeft, direction: direction);
        await _tapSearchTab(tester);
        await tester.settleMotion();
        final row = _glassOf(
          tester,
          _field,
        ).expandToInclude(_glassOf(tester, _closeButton));
        expect((row.left, row.right), (84, 658), reason: '$direction');
        expect(_glassOf(tester, _field).width, 678 - 84 - 20 - 55);
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets("a page over the search page's first has no field", (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await _pump(
      tester,
      duoCover,
      results: Navigator(
        key: navigator,
        onGenerateRoute: (settings) =>
            GlassPageRoute<void>(builder: (_) => _results()),
      ),
    );
    await _tapSearchTab(tester);
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    navigator.currentState!.push(
      GlassPageRoute<void>(
        builder: (_) => const GlassPageScaffold(
          navigationBar: GlassNavigationBar(title: Text('Found')),
          child: SizedBox.expand(),
        ),
      ),
    );
    await tester.settleMotion();
    expect(find.text('Found'), findsOneWidget);
    expect(_field, findsNothing);
  });

  testWidgets(
    'the search page of a scaffold pushed over a page has its field',
    (
      tester,
    ) async {
      final controller = GlassSearchController();
      addTearDown(controller.dispose);
      duoInner.window.apply(tester);
      await tester.pumpWidget(
        duoApp(const GlassPageScaffold(child: SizedBox.expand()), duoInner),
      );
      unawaited(
        tester
            .state<NavigatorState>(find.byType(Navigator))
            .push(GlassPageRoute<void>(builder: (_) => _app(controller))),
      );
      await tester.settleMotion();
      await _tapSearchTab(tester);
      await tester.settleMotion();
      expect(_glassOf(tester, _field), const Rect.fromLTWH(627, 24, 240, 48));
    },
  );

  testWidgets('of two pages one over the other the upper has the field of '
      'their search', (tester) async {
    await _pump(
      tester,
      duoCover,
      results: GlassArrangement(
        layout: const GlassArrangementLayout.split(axes: {Axis.vertical}),
        primary: _results(title: 'Upper'),
        secondary: _results(title: 'Lower'),
      ),
    );
    await _tapSearchTab(tester);
    await tester.settleMotion();
    expect(_field, findsOneWidget);
    expect(_glassOf(tester, _field), const Rect.fromLTWH(20, 24, 307, 44));
  });

  testWidgets(
    'the search page of a scaffold under another page has its field',
    (
      tester,
    ) async {
      final controller = GlassSearchController();
      addTearDown(controller.dispose);
      duoCover.window.apply(tester);
      await tester.pumpWidget(
        duoApp(
          GlassArrangement(
            layout: const GlassArrangementLayout.split(axes: {Axis.vertical}),
            primary: _results(title: 'Upper'),
            secondary: _app(controller, _results(title: 'Lower')),
          ),
          duoCover,
        ),
      );
      controller.openView();
      await tester.settleMotion();
      expect(_glassOf(tester, _field), const Rect.fromLTWH(20, 349, 307, 44));
    },
  );
}
