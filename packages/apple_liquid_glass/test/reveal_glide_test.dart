import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final field = find.byType(GlassTextField, skipOffstage: false);

  // The caret's place is that of the device pixel nearest to it.
  const pixel = 1 / 3;

  Widget fieldIn({
    required double offset,
    required double above,
    bool inner = false,
    bool bar = false,
    FocusNode? focusNode,
  }) {
    final scroll = ScrollController(initialScrollOffset: offset);
    addTearDown(scroll.dispose);
    final field = GlassTextField(
      placeholder: 'Subject',
      focusNode: focusNode,
    );
    final list = ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 130, 20, 1900),
      children: [
        // One child, so that the list lays the field out where it stands also
        // while that is far below what the keyboard leaves of the page.
        Padding(
          padding: EdgeInsets.only(top: above - 130),
          child: inner
              ? ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [field],
                )
              : field,
        ),
      ],
    );
    return GlassTestApp(
      home: GlassPageScaffold(
        navigationBar: const GlassNavigationBar(title: Text('Draft')),
        resizeToAvoidBottomInset: !bar,
        child: bar
            ? GlassKeyboardBar(
                bar: const SizedBox(height: 50),
                child: GlassContentScroll(child: list),
              )
            : list,
      ),
    );
  }

  // Taps the field at `at` and returns how far it goes in each frame, as it is
  // drawn, while `keyboard` tells how high the keyboard stands. With `first`
  // the field stands still in the focus by then, and that is done to it, and
  // `then` as the frames begin. With `focus` that takes the focus, and nothing
  // is tapped.
  Future<List<double>> steps(
    WidgetTester tester,
    Widget app, {
    required Alignment at,
    double Function(int frame)? keyboard,
    VoidCallback? first,
    VoidCallback? then,
    FocusNode? focus,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app);
    await tester.settleMotion();
    if (focus != null) {
      focus.requestFocus();
    } else {
      final box = tester.getRect(field).deflate(3);
      await tester.tapAt(at.withinRect(box));
    }
    if (first != null) {
      await tester.settleMotion();
      first();
      await tester.settleMotion();
      then?.call();
    }
    final steps = <double>[];
    var from = tester.getTopLeft(field);
    for (var frame = 0; frame < 56; frame++) {
      if (keyboard != null) {
        tester.view.viewInsets = FakeViewPadding(
          bottom: keyboard(frame) * tester.view.devicePixelRatio,
        );
      }
      await tester.pump(const Duration(milliseconds: 16));
      final to = tester.getTopLeft(field);
      steps.add(to.dy - from.dy);
      from = to;
    }
    return steps;
  }

  double Function(int) rises(int after) =>
      (frame) => 336 * ((frame - after + 1) / 20).clamp(0.0, 1.0);

  void scrollTo(WidgetTester tester, double offset) =>
      Scrollable.of(tester.element(field)).position.jumpTo(offset);

  double sum(List<double> steps) => steps.fold(0, (a, b) => a + b);
  double fastest(List<double> steps) =>
      steps.map((step) => step.abs()).reduce(math.max);

  // Where a way of `way` points stands `frames` of the test after it began, on
  // the law measured on iOS.
  double due(double way, int frames) =>
      way * (1 - math.cos(math.pi * math.min(1, frames * 0.016 / 0.3))) / 2;

  for (final (offset, tapped) in [
    (60.0, true),
    (150.0, false),
    (300.0, false),
  ]) {
    testWidgets('a field that takes the focus comes back from under the bar in '
        '0.3 s, eased in and out, ${tapped ? 'tapped' : 'given the focus'} '
        'at $offset', (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final along = await steps(
        tester,
        fieldIn(offset: offset, above: 130, focusNode: focus),
        at: Alignment.bottomCenter,
        focus: tapped ? null : focus,
      );
      final way = sum(along);
      expect(way, greaterThan(50));
      final started = along.indexWhere((step) => step != 0);
      var gone = 0.0;
      for (final (i, step) in along.skip(started).indexed) {
        gone += step;
        expect(
          gone,
          moreOrLessEquals(due(way, i + 1), epsilon: way * 0.01 + pixel),
          reason: 'frame ${i + 1} of $along',
        );
      }
    });
  }

  testWidgets('what is typed out of view comes back faster, as Flutter brings '
      'its caret', (tester) async {
    final along = await steps(
      tester,
      fieldIn(offset: 0, above: 130),
      at: Alignment.center,
      first: () => scrollTo(tester, 60),
      then: () => tester.testTextInput.enterText('a'),
    );
    expect(sum(along), greaterThan(50));
    expect(along.where((step) => step != 0), hasLength(lessThan(9)));
  });

  for (final after in [0, 1, 3, 8]) {
    testWidgets('a field half under the bar glides out of it as it is tapped, '
        'also as the keyboard comes $after frames later', (tester) async {
      Future<List<double>> tapped([double Function(int)? keyboard]) => steps(
        tester,
        fieldIn(offset: 60, above: 130),
        at: Alignment.bottomCenter,
        keyboard: keyboard,
      );
      final alone = await tapped();
      final along = await tapped(rises(after));
      expect(sum(alone), greaterThan(50));
      expect(sum(along), moreOrLessEquals(sum(alone), epsilon: pixel));
      expect(fastest(along), lessThan(fastest(alone) * 1.15), reason: '$along');
    });
  }

  // Holds that the field goes on the measured law, and returns how far it went.
  double expectGlide(List<double> along) {
    final way = sum(along);
    final started = along.indexWhere((step) => step.abs() > pixel);
    var gone = sum(along.sublist(0, started));
    // The second frame shows less of the way than a pixel where that is short.
    final first = gone == 0 ? 1 : 2;
    for (final (i, step) in along.skip(started).indexed) {
      gone += step;
      expect(
        gone,
        moreOrLessEquals(
          due(way, i + first),
          epsilon: way.abs() * 0.01 + pixel,
        ),
        reason: 'frame ${i + 1} of $along',
      );
    }
    return way;
  }

  // Holds that the field stands until the keyboard does, `stands` frames in,
  // and then goes as expectGlide has it.
  double expectAfterKeyboard(List<double> along, {required int stands}) {
    expect(along.take(stands), everyElement(0), reason: '$along');
    final started = along.indexWhere((step) => step.abs() > pixel);
    // The first frame of a glide shows no way yet, and the second hardly any.
    expect(started - stands, inInclusiveRange(3, 5), reason: '$along');
    return expectGlide(along);
  }

  for (final after in [0, 1, 3]) {
    testWidgets('a field at the foot of the page goes up once the keyboard '
        'stands, which comes $after frames later', (tester) async {
      for (final (inner, bar) in [
        (false, false),
        (false, true),
        (true, false),
        (true, true),
      ]) {
        final along = await steps(
          tester,
          fieldIn(
            offset: bar ? 260 : 200,
            above: 930,
            inner: inner,
            bar: bar,
          ),
          at: Alignment.topCenter,
          keyboard: rises(after),
        );
        final way = expectAfterKeyboard(along, stands: after + 19);
        expect(way, lessThan(-100), reason: '$inner $bar');
        expect(
          tester.getRect(field).bottom,
          lessThan(GlassTestWindows.iPhone.size.height - 336 - (bar ? 50 : 0)),
        );
      }
    });
  }

  for (final (where, above, offset) in [
    ('under the bar', 130.0, 60.0),
    ('above the page', 330.0, 500.0),
    ('below the page', 1000.0, 0.0),
    ('under the keyboard', 1000.0, 420.0),
  ]) {
    testWidgets('a field in the focus that the page has scrolled $where glides '
        'into view once the keyboard stands', (tester) async {
      final along = await steps(
        tester,
        fieldIn(offset: math.max(0, above - 300), above: above),
        at: Alignment.center,
        keyboard: rises(0),
        first: () => scrollTo(tester, offset),
      );
      final way = expectAfterKeyboard(along, stands: 19);
      expect(way.abs(), greaterThan(50));
      final rect = tester.getRect(field);
      expect(rect.top, greaterThan(100));
      expect(
        rect.bottom,
        lessThan(GlassTestWindows.iPhone.size.height - 336),
      );
    });
  }

  testWidgets(
    'a field below the page that takes the focus goes twice: into the '
    'page at once, and above the keyboard once that stands',
    (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final along = await steps(
        tester,
        fieldIn(offset: 0, above: 1200, focusNode: focus),
        at: Alignment.center,
        keyboard: rises(0),
        focus: focus,
      );
      expect(expectGlide(along.sublist(0, 21)), lessThan(-300));
      expect(expectGlide(along.sublist(21)), inExclusiveRange(-336, -250));
      expect(
        tester.getRect(field).bottom,
        lessThan(GlassTestWindows.iPhone.size.height - 336),
      );
    },
  );

  testWidgets('a field that loses the focus as the keyboard rises stays where '
      'it is', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final along = await steps(
      tester,
      fieldIn(offset: 200, above: 930, focusNode: focus),
      at: Alignment.topCenter,
      keyboard: (frame) {
        if (frame == 12) focus.unfocus();
        return rises(0)(frame);
      },
    );
    expect(sum(along), 0, reason: '$along');
  });

  testWidgets('a keyboard that changes once in the middle of the glide leaves '
      'it to go on', (tester) async {
    Future<List<double>> tapped([double Function(int)? keyboard]) => steps(
      tester,
      fieldIn(offset: 60, above: 130),
      at: Alignment.bottomCenter,
      keyboard: keyboard,
    );
    final alone = await tapped();
    final along = await tapped((frame) => frame < 3 ? 0 : 44);
    expect(sum(along), moreOrLessEquals(sum(alone), epsilon: pixel));
    expect(fastest(along), lessThan(fastest(alone) * 1.15), reason: '$along');
  });

  for (final (reverse, around) in [
    (false, 'another list'),
    (true, 'a list from the bottom'),
  ]) {
    testWidgets(
      'a field in a list of $around glides out of both',
      (tester) async {
        final outer = ScrollController(
          initialScrollOffset: reverse ? 366 : 1060,
        );
        final inner = ScrollController(initialScrollOffset: 240);
        addTearDown(outer.dispose);
        addTearDown(inner.dispose);
        Future<List<double>> tapped([double Function(int)? keyboard]) => steps(
          tester,
          GlassTestApp(
            home: ListView(
              reverse: reverse,
              controller: outer,
              padding: EdgeInsets.zero,
              children: [
                const SizedBox(height: 1000),
                SizedBox(
                  height: 300,
                  child: ListView(
                    controller: inner,
                    padding: EdgeInsets.zero,
                    children: const [
                      SizedBox(height: 302),
                      GlassTextField(
                        placeholder: 'Subject',
                        scrollPadding: EdgeInsets.all(100),
                      ),
                      SizedBox(height: 600),
                    ],
                  ),
                ),
                const SizedBox(height: 1000),
              ],
            ),
          ),
          at: Alignment.bottomCenter,
          keyboard: keyboard,
        );
        final alone = await tapped();
        final (outside, inside) = (outer.offset, inner.offset);
        expect(outside, isNot(reverse ? 366 : 1060));
        expect(inside, isNot(240));
        final along = await tapped(rises(3));
        const within = pixel + precisionErrorTolerance;
        expect(outer.offset, moreOrLessEquals(outside, epsilon: within));
        expect(inner.offset, moreOrLessEquals(inside, epsilon: within));
        expect(
          fastest(along),
          lessThan(fastest(alone) * 1.15),
          reason: '$along',
        );
      },
    );
  }
}
