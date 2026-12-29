import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

// A page zooms back into the title item of the page below it, and that one is
// left before the zoom has settled, as two quick swipes back do: the item is
// the next page's from there on, whatever still zooms back into it.

const _red = Color(0xFFFF0000);
const _green = Color(0xFF00FF00);
const _screen = ValueKey('screen');
const _key = ValueKey('subject');

// The middle of the title item's capsule on every page here.
const _middle = Offset(201, 84);

Widget _content(String name, Color color) => SizedBox(
  width: 80,
  height: 20,
  child: ColoredBox(
    color: color,
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: Text(name, style: const TextStyle(fontSize: 6)),
    ),
  ),
);

GlassBarItem _button(String name, Color color, {MotionSource? zoomSource}) =>
    GlassBarItem(
      key: _key,
      icon: _content(name, color),
      semanticLabel: name,
      zoomSource: zoomSource,
      onPressed: () {},
    );

enum const _Next(final String name) {
  custom('custom content'),
  button('a button'),
  zoomSource('a button with a zoom source of its own');

  GlassBarItem get item => switch (this) {
    custom => GlassBarItem.custom(
      key: _key,
      child: Center(child: _content('Search', _green)),
    ),
    button => _button('Search', _green),
    zoomSource => _button('Search', _green, zoomSource: MotionSource()),
  };
}

Widget _page(
  GlassBarItem titleItem, {
  GlassTitleItemWidth width = const GlassTitleItemWidth.fill(),
  List<GlassBarEntry> trailing = const [],
}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: const Text('Title'),
    titleItem: titleItem,
    titleItemWidth: width,
    trailing: trailing,
  ),
  child: const ColoredBox(color: Color(0xFFFFFFFF)),
);

Widget _nextPage(_Next next) => _page(
  next.item,
  trailing: [
    GlassBarItem(
      icon: const SizedBox.square(dimension: 22),
      semanticLabel: 'Add',
      onPressed: () {},
    ),
  ],
);

final class _App(final WidgetTester tester) {
  final _navigator = GlobalKey<NavigatorState>();

  /// The zoom source of the title item of the page that is left.
  final source = MotionSource();

  late final GlassContinuityProbe probe;

  NavigatorState get navigator => _navigator.currentState!;

  /// Shows a page with [next] in its title and the one with the user over it,
  /// and, where [gap] is given, the profile that zoomed out of the user, popped
  /// or, by a finger that [drags] it, thrown back [gap] frames ago.
  Future<void> open(
    _Next next, {
    required int? gap,
    bool drags = false,
    TextDirection textDirection = TextDirection.ltr,
    GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
    GlassRenderer renderer = const FlatGlassRenderer(),
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _screen,
        child: GlassTestApp(
          key: UniqueKey(),
          navigatorKey: _navigator,
          textDirection: textDirection,
          traits: traits,
          renderer: renderer,
          home: _nextPage(next),
        ),
      ),
    );
    await tester.settleMotion();
    push(
      _page(
        _button('Sam', _red, zoomSource: source),
        width: const GlassTitleItemWidth.fitted(),
      ),
    );
    await tester.settleMotion();
    if (gap != null) {
      openProfile();
      await tester.settleMotion();
    }
    probe = GlassContinuityProbe(tester);
    if (gap == null) return;
    if (drags) {
      final finger = await tester.startGesture(const Offset(200, 300));
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(const Offset(0, 30));
        await probe.pump(1);
      }
      await finger.up();
    } else {
      navigator.pop();
    }
    await probe.pump(gap);
  }

  void push(Widget page) => unawaited(
    navigator.push(GlassPageRoute<void>(builder: (_) => page)),
  );

  void openProfile() => unawaited(
    navigator.push(
      GlassPageRoute<void>(
        source: source,
        builder: (_) => const GlassPageScaffold(
          navigationBar: GlassNavigationBar(),
          child: ColoredBox(color: Color(0xFF0000FF)),
        ),
      ),
    ),
  );

  /// How much of [text] the frame on screen draws, 0 where it draws none.
  double shown(String text) => probe.drawn
      .where((line) => line.startsWith('"$text"'))
      .map(
        (line) => double.parse(
          RegExp(r'opacity ([\d.]+)').firstMatch(line)!.group(1)!,
        ),
      )
      .fold(0, (most, opacity) => opacity > most ? opacity : most);

  /// The shares of red and green in the middle of the item, frame by frame.
  Future<List<({double red, double green})>> course(int frames) async => [
    for (var i = 0; i < frames; i++)
      await () async {
        await tester.pump(glassPumpStep);
        final (:r, :g, b: _, a: _) = await boundaryPixelAt(
          tester,
          find.byKey(_screen),
          _middle,
        );
        return (red: r / 255, green: g / 255);
      }(),
  ];
}

final Map<String, Future<void> Function(_App app, _Next next)> _leaves = {
  'popped': (app, _) async => app.navigator.pop(),
  'swiped away': (app, _) async {
    final finger = await app.tester.startGesture(const Offset(5, 400));
    var shown = app.shown('Sam');
    for (var i = 0; i < 8; i++) {
      await finger.moveBy(const Offset(24, 0));
      await app.probe.pump(1);
      final now = app.shown('Sam');
      expect(now, greaterThanOrEqualTo(shown), reason: 'move $i');
      shown = now;
    }
    await finger.up();
  },
  'covered': (app, next) async => app.push(_nextPage(next)),
  'replaced': (app, next) async => unawaited(
    app.navigator.pushReplacement(
      GlassPageRoute<void>(builder: (_) => _nextPage(next)),
    ),
  ),
};

void main() {
  // The course of the item as the page is popped, [gap] frames after another
  // set off back into it or at rest.
  Future<List<({double red, double green})>> popped(
    WidgetTester tester,
    _Next next, {
    int? gap,
    bool drags = false,
    TextDirection textDirection = TextDirection.ltr,
    GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
    GlassRenderer renderer = const FlatGlassRenderer(),
  }) async {
    final app = _App(tester);
    await app.open(
      next,
      gap: gap,
      drags: drags,
      textDirection: textDirection,
      traits: traits,
      renderer: renderer,
    );
    expect(app.source.isHidden, gap != null);
    app.navigator.pop();
    await tester.pump();
    final course = await app.course(30);
    await tester.settleMotion();
    return course;
  }

  void expectSame(
    List<({double red, double green})> course,
    List<({double red, double green})> rested, {
    required int gap,
  }) {
    for (final (i, at) in course.indexed) {
      final reason = 'frame $i, $gap frames into the zoom';
      expect(at.red, closeTo(rested[i].red, 0.02), reason: reason);
      expect(at.green, closeTo(rested[i].green, 0.02), reason: reason);
    }
  }

  for (final next in _Next.values) {
    for (final direction in TextDirection.values) {
      testWidgets('what a title item showed on a page popped while another '
          'still zooms back into it dissolves into ${next.name} as it does '
          'with no zoom (${direction.name})', (tester) async {
        final rested = await popped(tester, next, textDirection: direction);
        expect(rested.first.red, greaterThan(0.95));
        expect(rested.last.green, greaterThan(0.99));
        for (final gap in [20, 30]) {
          final course = await popped(
            tester,
            next,
            gap: gap,
            textDirection: direction,
          );
          expectSame(course, rested, gap: gap);
        }
      });
    }

    for (final MapEntry(key: how, value: leave) in _leaves.entries) {
      for (final gap in [5, 13, 30]) {
        testWidgets(
          'the bar goes over to ${next.name} of the next page with no '
          'jump where the page is $how $gap frames after another set off back '
          'into its title item',
          (tester) async {
            final app = _App(tester);
            await app.open(next, gap: gap);
            await leave(app, next);
            await app.probe.pump(24);
            expect(app.shown('Sam'), 0);
            expect(app.shown('Search'), 1);
            await app.probe.pump(100);
            expect(app.probe.takeJumps(), isEmpty);
            expect(app.source.isHidden, isFalse);
          },
        );
      }
    }
  }

  for (final (how, traits, renderer) in [
    (
      'in the dark',
      const GlassTraitsOverrideData(brightness: Brightness.dark),
      const FlatGlassRenderer(),
    ),
    (
      'under Reduce Motion',
      const GlassTraitsOverrideData(
        reduceMotion: true,
        prefersCrossFade: false,
      ),
      const FlatGlassRenderer(),
    ),
    (
      'on simplified glass',
      const GlassTraitsOverrideData(),
      const FakeGlassRenderer(),
    ),
    (
      'on full glass',
      const GlassTraitsOverrideData(),
      const LiquidGlassRenderer(),
    ),
  ]) {
    testWidgets('it goes over with no zoom in the way $how too', (
      tester,
    ) async {
      final rested = await popped(
        tester,
        _Next.custom,
        traits: traits,
        renderer: renderer,
      );
      expect(rested.last.green, greaterThan(0.99));
      final course = await popped(
        tester,
        _Next.custom,
        gap: 30,
        // Under Reduce Motion a page zooms back only under a finger.
        drags: traits.reduceMotion ?? false,
        traits: traits,
        renderer: renderer,
      );
      expectSame(course, rested, gap: 30);
    }, skip: renderer is! FlatGlassRenderer && skipWithoutCopies);
  }

  for (final gap in [5, 13, 30]) {
    testWidgets('where pages cross-fade it goes over with no jump $gap frames '
        'after a finger let go of the page over it', (tester) async {
      final app = _App(tester);
      await app.open(
        _Next.custom,
        gap: gap,
        drags: true,
        traits: const GlassTraitsOverrideData(reduceMotion: true),
      );
      expect(app.source.isHidden, isTrue);
      app.navigator.pop();
      await app.probe.pump(32);
      expect(app.shown('Sam'), 0);
      expect(app.shown('Search'), 1);
      await app.probe.pump(100);
      expect(app.probe.takeJumps(), isEmpty);
      expect(app.source.isHidden, isFalse);
    });
  }

  for (final stay in [6, 12, 20, 40]) {
    testWidgets('where pages cross-fade a page opened $stay frames after it '
        'left has its bar come in with no jump', (tester) async {
      final app = _App(tester);
      await app.open(
        _Next.custom,
        gap: 30,
        drags: true,
        traits: const GlassTraitsOverrideData(reduceMotion: true),
      );
      app.navigator.pop();
      await app.probe.pump(stay);
      app.push(_page(_button('Mail', const Color(0xFF00FFFF))));
      await app.probe.pump(34);
      expect(app.shown('Sam'), 0);
      expect(app.shown('Mail'), 1);
      await app.probe.pump(100);
      expect(app.probe.takeJumps(), isEmpty);
    });
  }

  testWidgets(
    'a page swiped a part of the way and let go keeps what zooms back '
    'into its title item whole',
    (tester) async {
      final app = _App(tester);
      await app.open(_Next.custom, gap: 30);
      final finger = await tester.startGesture(const Offset(5, 400));
      for (final by in [24.0, 24.0, 24.0, 24.0, -12.0, -12.0, -12.0]) {
        await finger.moveBy(Offset(by, 0));
        await app.probe.pump(1);
        expect(app.shown('Sam'), 1);
      }
      await finger.up();
      for (var i = 0; i < 60; i++) {
        await app.probe.pump(1);
        expect(app.shown('Sam'), 1, reason: 'frame $i');
      }
      expect(app.probe.takeJumps(), isEmpty);
      await tester.settleMotion();
      expect(app.source.isHidden, isFalse);
    },
  );

  testWidgets('a page covered and shown again while another still zooms back '
      'into its title item shows that as before, and opens the other out of it '
      'again', (tester) async {
    final app = _App(tester);
    await app.open(_Next.custom, gap: 13);
    app.push(_nextPage(_Next.custom));
    await app.probe.pump(10);
    app.navigator.pop();
    await app.probe.pump(30);
    expect(app.shown('Sam'), 1);
    expect(app.probe.takeJumps(), isEmpty);
    app.openProfile();
    await app.probe.pump(4);
    expect(app.source.isHidden, isTrue);
    expect(app.source.geometry!.opacity, 1);
    await tester.settleMotion();
    app.navigator.pop();
    await tester.settleMotion();
    expect(app.source.isHidden, isFalse);
    expect(app.source.geometry!.rect.center, offsetMoreOrLessEquals(_middle));
  });
}
