import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/duo_column.dart';

// The search field of a page beside iPhone Duo's column of bars, as captured on
// the iOS 27.3 simulator.

const _title = Key('title');
const _body = Key('body');

Widget _page({
  String title = 'Results',
  List<GlassBarEntry> trailing = const [],
  Widget body = const SizedBox.expand(key: _body),
  GlassSearchController? controller,
  GlassNavigationSearchPlacement placement =
      GlassNavigationSearchPlacement.automatic,
}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    largeTitle: Text(title, key: _title),
    trailing: trailing,
    searchField: GlassSearchField(controller: controller),
    searchPlacement: placement,
  ),
  child: body,
);

Future<void> _pump(
  WidgetTester tester,
  DuoPose pose,
  Widget page, {
  TextDirection direction = TextDirection.ltr,
}) async {
  pose.window.apply(tester);
  await tester.pumpWidget(duoApp(page, pose, direction: direction));
  await tester.settleMotion();
}

final Finder _field = find.byType(GlassSearchField);
final Finder _titleText = find.byKey(_title);
final Finder _closeButton = find.descendant(
  of: find.byType(GlassPageScaffold),
  matching: find.byType(GlassButton),
);

Rect _glassOf(WidgetTester tester, Finder part) => tester.getRect(
  find.descendant(of: part, matching: find.byType(GlassSurface)).first,
);

bool _focused(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus;

double _titleSize(WidgetTester tester) =>
    DefaultTextStyle.of(tester.element(_titleText)).style.fontSize!;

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

ListView _rows() => ListView(
  children: [
    for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('Row $i')),
  ],
);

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
    testWidgets('on the inner display the field stands at the end of the row, '
        'wider beside a close button while the search is active, with the '
        "title at an inline title's size, $direction", (tester) async {
      double titleStart() => switch (tester.getRect(_titleText)) {
        final rect when direction == TextDirection.ltr => rect.left,
        final rect => rect.right,
      };
      final controller = GlassSearchController();
      addTearDown(controller.dispose);
      await _pump(
        tester,
        duoInner,
        _page(controller: controller),
        direction: direction,
      );
      expect(controller.isOpen, isFalse);
      expect(_glassOf(tester, _field), field);
      expect(_shownOf(tester, _closeButton), 0);
      expect(titleStart(), title);
      expect(_titleSize(tester), 28);
      expect(tester.getRect(find.byKey(_body)).top, 0);

      await tester.tap(_field);
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 1000 ~/ 120));
        expect(titleStart(), moreOrLessEquals(title, epsilon: 0.01));
        expect(tester.getCenter(_closeButton), close.center);
        expect(_glassOf(tester, _field).top, 24);
      }
      await tester.settleMotion();
      expect(controller.isOpen, isTrue);
      expect(_focused(tester), isTrue);
      expect(_glassOf(tester, _field), active);
      expect(_glassOf(tester, _closeButton), close);
      expect(_shownOf(tester, _closeButton), 1);
      expect(_shownOf(tester, _titleText), 1);
      expect(_titleSize(tester), 17);
      expect(tester.getRect(find.byKey(_body)).top, 0);

      await tester.enterText(_field, 'bird');
      await tester.tap(_closeButton);
      await tester.settleMotion();
      expect(controller.text, isEmpty);
      expect(controller.isOpen, isFalse);
      expect(_focused(tester), isFalse);
      expect(_glassOf(tester, _field), field);
      expect(_shownOf(tester, _closeButton), 0);
      expect(_titleSize(tester), 28);
    });
  }

  for (final (pose, placement, field, active, close) in const [
    (
      duoCover,
      GlassNavigationSearchPlacement.automatic,
      Rect.fromLTWH(20, 82, 362, 48),
      Rect.fromLTWH(20, 24, 303, 48),
      Rect.fromLTWH(334, 24, 48, 48),
    ),
    (
      duoInner,
      GlassNavigationSearchPlacement.stacked,
      Rect.fromLTWH(20, 82, 847, 48),
      Rect.fromLTWH(20, 24, 788, 48),
      Rect.fromLTWH(819, 24, 48, 48),
    ),
  ]) {
    testWidgets('under the title the field is 48 points tall, and rises into '
        'the row as the search starts, ${pose.window}', (tester) async {
      await _pump(tester, pose, _page(placement: placement));
      Rect stacked(Finder part) => tester.getRect(
        part == _field ? find.byType(GlassSearchField) : part,
      );
      expect(stacked(_field), field);
      expect(_shownOf(tester, _titleText), 1);
      expect(_titleSize(tester), 28);

      await tester.tap(_field);
      await tester.settleMotion();
      expect(_focused(tester), isTrue);
      expect(stacked(_field), active);
      expect(stacked(_closeButton), close);
      expect(_shownOf(tester, _titleText), 0);

      await tester.tap(_closeButton);
      await tester.settleMotion();
      expect(stacked(_field), field);
      expect(_shownOf(tester, _titleText), 1);
    });
  }

  testWidgets("the field in the row swells as the search starts, as a bar's "
      'capsules do, its top where it stands, and passes its place', (
    tester,
  ) async {
    await _pump(tester, duoInner, _page());
    await tester.tap(_field);
    final glass = <Rect>[];
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 1000 ~/ 120));
      glass.add(_glassOf(tester, _field));
    }
    double least(double Function(Rect) of) => glass.map(of).reduce(math.min);
    double most(double Function(Rect) of) => glass.map(of).reduce(math.max);
    final highest = glass.indexWhere(
      (rect) => rect.height == most((rect) => rect.height),
    );
    expect(least((rect) => rect.left), closeTo(520, 1));
    expect(most((rect) => rect.width), closeTo(291.6, 2.5));
    expect(most((rect) => rect.height), closeTo(58.1, 0.5));
    expect(
      glass.skip(highest).map((rect) => rect.height).reduce(math.min),
      closeTo(46.9, 0.3),
    );
    await tester.settleMotion();
  });

  testWidgets('the close button grows where it stands, and under Reduce Motion '
      'only fades in, beside a field that does not swell', (tester) async {
    for (final reduceMotion in [false, true]) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduceMotion);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pump(tester, duoInner, _page());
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
      expect(
        _glassOf(tester, _field).height,
        reduceMotion ? 48 : greaterThan(48),
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the title goes to its other size with the search, and back, '
      'with no jump', (tester) async {
    final controller = GlassSearchController();
    addTearDown(controller.dispose);
    await _pump(tester, duoInner, _page(controller: controller));
    var last = tester.getRect(_titleText);
    for (final turn in [controller.openView, controller.closeView]) {
      turn();
      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(glassPumpStep);
        final title = tester.getRect(_titleText);
        expect(title.height, moreOrLessEquals(last.height, epsilon: 2));
        expect(title.left, last.left);
        expect(title.center.dy, moreOrLessEquals(last.center.dy, epsilon: 2));
        last = title;
      }
      await tester.settleMotion();
      last = tester.getRect(_titleText);
    }
  });

  testWidgets('the title and the items of the row end 12 points before the '
      'field, and make way for it as it swells', (tester) async {
    await _pump(
      tester,
      duoInner,
      _page(
        title: 'A title that is far too long for what the field leaves it',
        trailing: [GlassBarItem(label: const Text('Select'), onPressed: () {})],
      ),
    );
    double itemEnd() =>
        drawnGlassOf(tester).firstWhere((rect) => rect.top == 24).right;
    void expectRoomBefore(double field) {
      expect(_glassOf(tester, _field).left, field);
      expect(itemEnd(), closeTo(field - 12, 0.01));
      final title = tester.getRect(_titleText);
      expect(title.left, 20);
      expect(title.right, lessThanOrEqualTo(field - 24));
    }

    Future<void> expectApart() async {
      for (var i = 0; i < 120; i++) {
        await tester.pumpMotionFrames(1);
        final gap = _glassOf(tester, _field).left - itemEnd();
        expect(gap, inInclusiveRange(-3, 15), reason: 'frame $i');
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

  for (final pose in [duoCover, duoInner]) {
    testWidgets('an active search stays over the content that scrolls, '
        '${pose.window}', (tester) async {
      await _pump(tester, pose, _page(body: _rows()));
      await tester.tap(_field);
      await tester.settleMotion();
      final field = tester.getRect(_field);
      expect(field.top, 24);
      await tester.drag(find.text('Row 4'), const Offset(0, -240));
      await tester.settleMotion();
      expect(tester.getRect(_field), field);
      expect(_shownOf(tester, _field), 1);
    });
  }

  testWidgets('the field in the row goes away with it as the content scrolls', (
    tester,
  ) async {
    await _pump(tester, duoInner, _page(body: _rows()));
    await tester.drag(find.text('Row 5'), const Offset(0, -300));
    await tester.settleMotion();
    expect(tester.getRect(_field).top, 24 - 58);
    expect(_shownOf(tester, _field), 0);
  });

  testWidgets('an active search keeps its text and focus as the phone unfolds '
      'and folds, and stands in its other place at once', (tester) async {
    final controller = GlassSearchController();
    addTearDown(controller.dispose);
    final page = _page(controller: controller);
    await _pump(tester, duoCover, page);
    await tester.tap(_field);
    await tester.settleMotion();
    await tester.enterText(_field, 'bird');
    Future<void> show(DuoPose pose) async {
      pose.window.apply(tester);
      await tester.pumpWidget(duoApp(page, pose));
    }

    void expectSearching() {
      expect(controller.isOpen, isTrue);
      expect(controller.text, 'bird');
      expect(_focused(tester), isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    }

    await show(duoInner);
    expect(_glassOf(tester, _field), const Rect.fromLTWH(527, 24, 280, 48));
    expect(_shownOf(tester, _closeButton), 1);
    expect(_shownOf(tester, _titleText), 1);
    expect(_titleSize(tester), 17);
    expect(tester.getRect(find.byKey(_body)).top, 0);
    expectSearching();
    await tester.settleMotion();
    expect(_glassOf(tester, _field), const Rect.fromLTWH(527, 24, 280, 48));
    expect(_shownOf(tester, _titleText), 1);
    expectSearching();

    await show(duoCover);
    expect(tester.getRect(_field), const Rect.fromLTWH(20, 24, 303, 48));
    expect(_shownOf(tester, _titleText), 0);
    expect(tester.getRect(find.byKey(_body)).top, -58);
    expectSearching();
    await tester.settleMotion();
    expect(tester.getRect(_field), const Rect.fromLTWH(20, 24, 303, 48));
    expect(_shownOf(tester, _titleText), 0);
    expectSearching();

    await tester.tap(_closeButton);
    await tester.settleMotion();
    expect(controller.isOpen, isFalse);
    expect(tester.getRect(_field), const Rect.fromLTWH(20, 82, 362, 48));
    expect(_shownOf(tester, _titleText), 1);
  });

  testWidgets('an app moves the field under the title and back into the row, '
      'and an active search goes on in either place', (tester) async {
    final controller = GlassSearchController();
    addTearDown(controller.dispose);
    Future<void> show(GlassNavigationSearchPlacement placement) async {
      await tester.pumpWidget(
        duoApp(_page(controller: controller, placement: placement), duoInner),
      );
      await tester.settleMotion();
    }

    await _pump(tester, duoInner, _page(controller: controller));
    await tester.tap(_field);
    await tester.settleMotion();
    await tester.enterText(_field, 'bird');
    await show(GlassNavigationSearchPlacement.stacked);
    expect(_glassOf(tester, _field).left, 20);
    expect(controller.text, 'bird');
    expect(_focused(tester), isTrue);
    await show(GlassNavigationSearchPlacement.automatic);
    expect(_glassOf(tester, _field), const Rect.fromLTWH(527, 24, 280, 48));
    expect(controller.text, 'bird');
    expect(_focused(tester), isTrue);
  });

  testWidgets('a controller opens and closes the search in the row, and one '
      'that is open as the page comes, or takes the place of another, has it '
      'there at once', (tester) async {
    final closed = GlassSearchController();
    addTearDown(closed.dispose);
    final open = GlassSearchController()..openView();
    addTearDown(open.dispose);
    const active = Rect.fromLTWH(527, 24, 280, 48);
    const resting = Rect.fromLTWH(627, 24, 240, 48);

    await _pump(tester, duoInner, _page(controller: closed));
    closed.openView();
    await tester.settleMotion();
    expect(_glassOf(tester, _field), active);
    expect(_focused(tester), isFalse);
    closed.closeView();
    await tester.settleMotion();
    expect(_glassOf(tester, _field), resting);

    await _pump(tester, duoInner, _page(controller: open));
    expect(_glassOf(tester, _field), active);
    await _pump(tester, duoInner, _page(controller: closed));
    expect(_glassOf(tester, _field), resting);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(duoApp(_page(controller: open), duoInner));
    expect(_glassOf(tester, _field), active);
    await tester.settleMotion();
  });

  testWidgets('a field that comes and goes leaves the bar as it was', (
    tester,
  ) async {
    Widget page({required bool searched}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        largeTitle: const Text('Results', key: _title),
        searchField: searched ? const GlassSearchField() : null,
      ),
      child: const SizedBox.expand(key: _body),
    );
    for (final pose in [duoCover, duoInner]) {
      await _pump(tester, pose, page(searched: true));
      await tester.tap(_field);
      await tester.settleMotion();
      await tester.pumpWidget(duoApp(page(searched: false), pose));
      await tester.settleMotion();
      expect(_field, findsNothing);
      expect(_shownOf(tester, _titleText), 1, reason: '${pose.window}');
      expect(_titleSize(tester), 28);
      expect(tester.getRect(find.byKey(_body)).top, 0);
      await tester.pumpWidget(duoApp(page(searched: true), pose));
      await tester.settleMotion();
      expect(
        tester.getRect(_field),
        pose == duoCover
            ? const Rect.fromLTWH(20, 82, 362, 48)
            : const Rect.fromLTWH(627, 24, 240, 48),
      );
    }
  });
}
