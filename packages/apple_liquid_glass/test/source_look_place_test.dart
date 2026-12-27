import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// What draws a view a second time as it opens out of it.
enum _Kind(final String title) {
  page('a page'),
  fullScreen('a full screen'),
  sheet('a sheet'),
  menu('a context menu'),
  menuWithPreview('a context menu with a preview of its own');

  bool get isMenu => this == menu || this == menuWithPreview;
}

typedef _Look = ({
  double? size,
  Color? color,
  TextDirection direction,
  Size box,
  double icon,
  Color ground,
  Color tint,
});

/// A page with a card that takes all of its look from around it, in a place
/// that sets each part of it.
class const _Around({
  required final _Kind kind,
  required final MotionSource source,
  required final ValueNotifier<double> size,
  required final ValueNotifier<bool> shown,
  final Brightness? brightness,
}) extends StatelessWidget {
  static const _card = _Card();

  Widget get _opener => switch (kind) {
    .menu => const GlassContextMenu(menuChildren: _items, child: _card),
    .menuWithPreview => GlassContextMenu(
      menuChildren: _items,
      previewBuilder: (_) => const SizedBox.square(dimension: 260),
      child: _card,
    ),
    _ => GlassZoomSource(source: source, child: _card),
  };

  static const _items = [GlassMenuItem(title: 'Copy')];

  Widget _placed(Widget child) => Directionality(
    textDirection: TextDirection.rtl,
    child: GlassTraitsOverride(
      data: GlassTraitsOverrideData(brightness: brightness),
      child: GlassTintAdjustment(
        mode: GlassTintAdjustmentMode.dimmed,
        child: MediaQuery.withClampedTextScaling(
          minScaleFactor: 1.5,
          child: DefaultTextStyle(
            style: TextStyle(
              fontSize: size.value,
              color: const Color(0xFFFF0000),
            ),
            child: IconTheme(
              data: const IconThemeData(size: 33),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => GlassTestApp(
    traits: const GlassTraitsOverrideData(brightness: Brightness.dark),
    home: GlassPageScaffold(
      child: ListenableBuilder(
        listenable: Listenable.merge([size, shown]),
        builder: (context, _) =>
            _placed(Center(child: shown.value ? _opener : null)),
      ),
    ),
  );
}

class const _Card() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 200,
    height: 90,
    child: ColoredBox(
      color: GlassDynamicColor.resolve(
        GlassColors.secondarySystemBackground,
        context,
      ),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(color: GlassTheme.tintOf(context)),
            child: const SizedBox.square(dimension: 8),
          ),
          const Icon(IconData(0xe000)),
          const Text('Card'),
        ],
      ),
    ),
  );
}

void main() {
  Finder within(Element card, Type type) => find.descendant(
    of: find.byElementPredicate(
      (element) => identical(element, card),
      skipOffstage: false,
    ),
    matching: find.byType(type, skipOffstage: false),
    skipOffstage: false,
  );

  _Look lookOf(WidgetTester tester, Element card) {
    final text = tester.renderObject<RenderParagraph>(
      within(card, RichText).last,
    );
    final mark = tester.widget<DecoratedBox>(within(card, DecoratedBox));
    return (
      size: text.text.style?.fontSize,
      color: text.text.style?.color,
      direction: text.textDirection,
      box: text.size,
      icon: tester.getSize(within(card, Icon)).width,
      ground: tester.widget<ColoredBox>(within(card, ColoredBox)).color,
      tint: (mark.decoration as BoxDecoration).color!,
    );
  }

  List<Element> cards() => [
    ...find.byType(_Card, skipOffstage: false).evaluate(),
  ];

  Future<MotionSource> show(
    WidgetTester tester,
    _Kind kind, {
    required ValueNotifier<double> size,
    required ValueNotifier<bool> shown,
    Brightness? brightness,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    addTearDown(size.dispose);
    addTearDown(shown.dispose);
    final source = MotionSource();
    await tester.pumpWidget(
      _Around(
        kind: kind,
        source: source,
        size: size,
        shown: shown,
        brightness: brightness,
      ),
    );
    await tester.settleMotion();
    return source;
  }

  Future<void> open(
    WidgetTester tester,
    _Kind kind,
    MotionSource source,
  ) async {
    Widget page(BuildContext context) =>
        const GlassPageScaffold(child: SizedBox.expand());
    final card = cards().single;
    switch (kind) {
      case .menu || .menuWithPreview:
        final hold = await tester.startGesture(
          tester.getCenter(find.byType(_Card)),
        );
        for (var i = 0; i < 120 && cards().length < 2; i++) {
          await tester.pump(glassPumpStep);
        }
        await hold.up();
      case .page:
        unawaited(
          Navigator.of(
            card,
          ).push(GlassPageRoute<void>(source: source, builder: page)),
        );
      case .fullScreen:
        unawaited(
          showPresentation(
            card,
            glassFullScreenRoute<void>(source: source, builder: page),
          ),
        );
      case .sheet:
        unawaited(
          showPresentation(
            card,
            glassSheetRoute<void>(context: card, source: source, builder: page),
          ),
        );
    }
    await tester.pump();
    await tester.pump(glassPumpStep);
  }

  for (final kind in _Kind.values) {
    for (final brightness in [null, Brightness.light]) {
      testWidgets('${kind.title} draws the view it opens out of as it is where '
          'it stands${brightness == null ? '' : ', in light on a dark page'}', (
        tester,
      ) async {
        final size = ValueNotifier<double>(11);
        final source = await show(
          tester,
          kind,
          size: size,
          shown: ValueNotifier(true),
          brightness: brightness,
        );
        final stands = lookOf(tester, cards().single);
        expect(stands.size, 11);
        expect(stands.icon, 33);
        expect(stands.direction, TextDirection.rtl);

        await open(tester, kind, source);
        expect(cards(), hasLength(2));
        expect(lookOf(tester, cards().last), stands);
        await tester.settleMotion();

        size.value = 14;
        await tester.pump();
        await tester.pump(glassPumpStep);
        final larger = lookOf(tester, cards().first);
        expect(larger.size, 14);
        if (kind.isMenu) {
          expect(lookOf(tester, cards().last), larger);
          await tester.tapAt(const Offset(4, 4));
        } else {
          tester.state<NavigatorState>(find.byType(Navigator)).pop();
        }
        await tester.pump();
        await tester.pump(glassPumpStep);
        expect(cards(), hasLength(2));
        expect(lookOf(tester, cards().last), larger);
        await tester.settleMotion();
        expect(cards(), hasLength(1));
      });
    }

    if (kind.isMenu) continue;
    testWidgets('${kind.title} draws a view that has gone meanwhile as it was '
        'where it stood', (tester) async {
      final shown = ValueNotifier(true);
      final source = await show(
        tester,
        kind,
        size: ValueNotifier(11),
        shown: shown,
      );
      final stood = lookOf(tester, cards().single);
      await open(tester, kind, source);
      await tester.settleMotion();
      shown.value = false;
      await tester.pump();
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      await tester.pump(glassPumpStep);
      expect(lookOf(tester, cards().single), stood);
      await tester.settleMotion();
    });
  }
}
