// An item of a bar that shows something else on its page, as Select does as it
// turns into Done under one key: its capsule goes to the new width on the bar's
// spring, its neighbors with it, and the two looks dissolve, as
// `setToolbarItems(_:animated:)` has them on iOS 27.3.
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

const _red = Color(0xFFFF0000);
const _green = Color(0xFF00FF00);
const _screen = ValueKey('screen');

typedef _Look = ({double width, Color color});

const _Look _wide = (width: 110, color: _red);
const _Look _narrow = (width: 60, color: _green);

Widget _picture(_Look look) => SizedBox(
  width: look.width,
  height: 20,
  child: ColoredBox(color: look.color),
);

GlassBarItem _button(_Look look) => GlassBarItem(
  key: const ValueKey('subject'),
  icon: _picture(look),
  semanticLabel: 'Subject',
  onPressed: () {},
);

GlassBarItem _custom(_Look look) => GlassBarItem.custom(
  key: const ValueKey('subject'),
  child: _picture(look),
);

enum _Place() {
  navigation,
  toolbar,
}

final class _Bar(
  final WidgetTester tester,
  final _Place place,
  final GlassBarItem Function(_Look look) item, {
  final TextDirection textDirection = TextDirection.ltr,
}) {
  late final shown = ValueNotifier(_wide);

  Future<void> pump({
    GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    addTearDown(shown.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _screen,
        child: GlassTestApp(
          traits: traits,
          textDirection: textDirection,
          home: ValueListenableBuilder(
            valueListenable: shown,
            builder: (context, look, _) {
              final items = [
                const GlassBarItem.custom(
                  key: ValueKey('neighbor'),
                  child: SizedBox(width: 24, height: 20),
                ),
                const GlassBarSpacer(),
                item(look),
              ];
              return GlassPageScaffold(
                navigationBar: GlassNavigationBar(
                  title: const Text('Title'),
                  trailing: place == .navigation ? items : const [],
                ),
                toolbar: place == .toolbar
                    ? GlassToolbar(
                        items: [const GlassBarSpacer.flexible(), ...items],
                      )
                    : null,
                child: const ColoredBox(
                  color: Color(0xFFFFFFFF),
                  child: SizedBox.expand(),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.settleMotion();
  }

  /// The capsules from the leading end: the neighbor's and the subject's.
  List<GlassContainerBody> get capsules {
    final bodies = [
      for (final probe in tester.probeGlassContainers())
        for (final body in probe.shownByContainer)
          if ((body.rect.center.dy > 400) == (place == .toolbar)) body,
    ]..sort((a, b) => a.rect.left.compareTo(b.rect.left));
    return textDirection == .ltr ? bodies : bodies.reversed.toList();
  }

  Future<List<({double width, double neighbor})>> course(int frames) async => [
    for (var i = 0; i < frames; i++)
      await () async {
        await tester.pump(glassPumpStep);
        final [neighbor, subject] = capsules;
        for (final body in [neighbor, subject]) {
          expect((body.scaleX, body.scaleY), (1, 1), reason: 'frame $i');
        }
        return (width: subject.rect.width, neighbor: neighbor.rect.left);
      }(),
  ];

  /// How red and how green the line through the middle of the subject is, in
  /// points of a whole color.
  Future<({double red, double green})> colors() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_screen),
    );
    final subject = capsules.last.rect;
    final image = await imageNextTask(tester, boundary.toImage);
    final bytes = (await tester.runAsync(image.toByteData))!;
    var red = 0.0;
    var green = 0.0;
    final row = subject.center.dy.round() * image.width;
    for (var x = subject.left.floor(); x < subject.right.ceil(); x++) {
      final at = 4 * (row + x);
      final (r, g) = (bytes.getUint8(at), bytes.getUint8(at + 1));
      red += math.max(0, r - g) / 255;
      green += math.max(0, g - r) / 255;
    }
    image.dispose();
    return (red: red, green: green);
  }
}

double _past(Iterable<double> course) {
  final way = course.toList();
  final goes = way.last - way.first;
  return way.map((at) => (at - way.last) / goes).reduce(math.max);
}

void main() {
  for (final place in _Place.values) {
    for (final (name, item) in [('a button', _button), ('a view', _custom)]) {
      for (final reduced in [false, true]) {
        testWidgets('$name of a ${place.name} bar that turns narrow takes its '
            'capsule and its neighbor along on the spring of the items'
            '${reduced ? ' under Reduce Motion' : ''}', (tester) async {
          final bar = _Bar(tester, place, item);
          await bar.pump(
            traits: GlassTraitsOverrideData(
              reduceMotion: reduced,
              prefersCrossFade: false,
            ),
          );
          final [before, subject] = bar.capsules;
          bar.shown.value = _narrow;
          await tester.pump();
          final course = await bar.course(60);
          expect(course.first.width, closeTo(subject.rect.width, 0.5));
          expect(course.first.neighbor, closeTo(before.rect.left, 0.5));
          expect(course.last.width, closeTo(subject.rect.width - 50, 0.5));
          expect(course.last.neighbor, closeTo(before.rect.left + 50, 0.5));
          expect(
            _past(course.map((at) => at.width)),
            inInclusiveRange(0.02, 0.03),
          );
          expect(
            _past(course.map((at) => at.neighbor)),
            inInclusiveRange(0.02, 0.03),
          );
        });
      }
    }
  }

  for (final direction in TextDirection.values) {
    for (final reduced in [false, true]) {
      testWidgets('what a button showed dissolves into what it shows, the one '
          'shrinking and the other growing, ${direction.name}'
          '${reduced ? ' under Reduce Motion' : ''}', (tester) async {
        final bar = _Bar(
          tester,
          .toolbar,
          _button,
          textDirection: direction,
        );
        await bar.pump(
          traits: GlassTraitsOverrideData(
            reduceMotion: reduced,
            prefersCrossFade: false,
          ),
        );
        bar.shown.value = _narrow;
        await tester.pump();
        final reds = <double>[];
        final greens = <double>[];
        for (var i = 0; i < 40; i++) {
          final (:red, :green) = await bar.colors();
          reds.add(red);
          greens.add(green);
          await tester.pump(glassPumpStep);
        }
        expect(reds.first, closeTo(110, 1));
        expect(greens.first, closeTo(0, 1));
        expect(reds.last, 0);
        expect(greens.last, closeTo(60, 1));
        for (var i = 1; i < reds.length; i++) {
          expect((reds[i] - reds[i - 1]).abs(), lessThan(20), reason: '$i');
          expect((greens[i] - greens[i - 1]).abs(), lessThan(12), reason: '$i');
        }
      });
    }
  }

  testWidgets('a button that keeps its width shows its new look at once', (
    tester,
  ) async {
    final bar = _Bar(tester, .toolbar, _button);
    await bar.pump();
    bar.shown.value = (width: _wide.width, color: _green);
    await tester.pump();
    await tester.pump(glassPumpStep);
    final (:red, :green) = await bar.colors();
    expect(red, 0);
    expect(green, closeTo(110, 1));
    expect(bar.capsules.last.rect.width, greaterThan(110));
  });

  testWidgets('a capsule takes a width the app moves itself as it is', (
    tester,
  ) async {
    final bar = _Bar(tester, .toolbar, _custom);
    await bar.pump();
    final whole = bar.capsules.last.rect.width;
    for (var i = 1; i <= 40; i++) {
      bar.shown.value = (width: 110 - i.toDouble(), color: _red);
      await tester.pump(glassPumpStep);
      if (i == 1) continue;
      expect(
        bar.capsules.last.rect.width,
        closeTo(whole - i, 0.01),
        reason: 'frame $i',
      );
    }
  });
}
