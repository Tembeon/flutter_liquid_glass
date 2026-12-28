import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/motion/widgets/source.dart'
    show RenderMotionSourceBox;
import 'package:apple_liquid_glass/src/widgets/navigation/page_route.dart'
    show zoomsFromGlass;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A context menu draws what it holds a second time, so the GlassZoomSource in
// it stands twice while the menu shows, and in the page alone once it has gone.

const _card = Key('card');
const _page = Key('page');
const _screen = Rect.fromLTWH(0, 0, 402, 874);
const _large = Rect.fromLTRB(0, 62, 402, 874);

// Two lines at its own width, and more at a narrower one.
const _words = 'Ranunculus asiaticus, the Persian buttercup, in a pot';

Widget _look([Size size = const Size(200, 80)]) => SizedBox.fromSize(
  key: _card,
  size: size,
  child: const ColoredBox(color: Color(0xFF3478F6), child: Text(_words)),
);

Widget _opened(BuildContext _) => const ColoredBox(
  key: _page,
  color: Color(0xFFFFFFFF),
  child: SizedBox.expand(),
);

typedef _Open = Route<void> Function(BuildContext context, MotionSource source);

Route<void> _zoomPage(BuildContext _, MotionSource source) =>
    GlassPageRoute<void>(source: source, builder: _opened);

Route<void> _fullScreen(BuildContext _, MotionSource source) =>
    glassFullScreenRoute<void>(source: source, builder: _opened);

Route<void> _sheet(BuildContext context, MotionSource source) =>
    glassSheetRoute<void>(context: context, source: source, builder: _opened);

Route<void> _mediumSheet(BuildContext context, MotionSource source) =>
    glassSheetRoute<void>(
      context: context,
      source: source,
      detents: const [GlassSheetDetent.medium],
      builder: _opened,
    );

typedef _Shown = ({GlobalKey<NavigatorState> navigator, MotionSource source});

Future<_Shown> _show(
  WidgetTester tester, {
  Widget? child,
  WidgetBuilder? previewBuilder,
  _Open open = _zoomPage,
  bool reduceMotion = false,
  Alignment place = const Alignment(0, -0.5),
}) async {
  GlassTestWindows.iPhone.apply(tester);
  final navigator = GlobalKey<NavigatorState>();
  final source = MotionSource(debugLabel: 'card');
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData.fromView(
        tester.view,
      ).copyWith(disableAnimations: reduceMotion),
      child: GlassTestApp(
        navigatorKey: navigator,
        home: ColoredBox(
          color: const Color(0xFFF2F2F7),
          child: Align(
            alignment: place,
            child: GlassContextMenu(
              previewBuilder: previewBuilder,
              menuChildren: [
                GlassMenuItem(
                  title: 'Open',
                  onPressed: () => navigator.currentState!.push(
                    open(navigator.currentContext!, source),
                  ),
                ),
              ],
              child: GlassZoomSource(source: source, child: child ?? _look()),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.settleMotion();
  return (navigator: navigator, source: source);
}

// A card whose preview opens what [open] makes as it is tapped.
Future<NavigatorState> _showPreview(WidgetTester tester, _Open open) async {
  GlassTestWindows.iPhone.apply(tester);
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    GlassTestApp(
      navigatorKey: navigator,
      home: ColoredBox(
        color: const Color(0xFFF2F2F7),
        child: Align(
          alignment: const Alignment(0.6, -0.5),
          child: GlassContextMenu(
            previewBuilder: _wide,
            onPreviewPressed: (preview) => navigator.currentState!.push(
              open(navigator.currentContext!, preview),
            ),
            menuChildren: const [GlassMenuItem(title: 'Copy')],
            child: _look(),
          ),
        ),
      ),
    ),
  );
  await tester.settleMotion();
  return navigator.currentState!;
}

String _told(Size size) =>
    '${size.width.toStringAsFixed(1)} x ${size.height.toStringAsFixed(1)}';

// How wide and tall the cards are laid out, frame by frame until the motion
// rests; a sheet at rest gives its copy no size.
Future<Set<String>> _looks(WidgetTester tester) async {
  final sizes = <String>{};
  await tester.pump();
  for (var frame = 0; frame < 120; frame++) {
    await tester.pump(glassPumpStep);
    for (final text in find.text(_words).evaluate()) {
      if (!text.size!.isEmpty) sizes.add(_told(text.size!));
    }
  }
  await tester.settleMotion();
  return sizes;
}

Widget _preview(BuildContext _) => const SizedBox(
  width: 260,
  height: 200,
  child: ColoredBox(color: Color(0xFFFF3B30)),
);

// Two lines at its own width too, and more at the card's.
const _lookedAt = 'Ranunculus asiaticus as its context menu shows it, in a pot';

Widget _wide(BuildContext _) => const SizedBox(
  width: 300,
  height: 200,
  child: ColoredBox(
    color: Color(0xFF34C759),
    child: Center(child: Text(_lookedAt)),
  ),
);

Widget _square(BuildContext _) => const SizedBox.square(
  dimension: 260,
  child: ColoredBox(color: Color(0xFFFF9500)),
);

void main() {
  for (final (what, preview, open, reduceMotion)
      in <(String, WidgetBuilder?, _Open, bool)>[
        (
          'a page zooms out of a source in a context menu',
          null,
          _zoomPage,
          false,
        ),
        (
          "a page zooms out of a source under the app's preview",
          _preview,
          _zoomPage,
          false,
        ),
        (
          'a page fades in from a source in a context menu under Reduce Motion',
          null,
          _zoomPage,
          true,
        ),
        (
          'a full screen page zooms out of a source in a context menu',
          null,
          _fullScreen,
          false,
        ),
        (
          'a sheet zooms out of a source in a context menu',
          null,
          _sheet,
          false,
        ),
        (
          "a sheet zooms out of a source under the app's preview",
          _preview,
          _sheet,
          false,
        ),
      ]) {
    testWidgets('$what, and back into it, its look laid out as the source is', (
      tester,
    ) async {
      final said = <String?>[];
      final print = debugPrint;
      debugPrint = (message, {wrapWidth}) => said.add(message);
      addTearDown(() => debugPrint = print);
      final (:navigator, :source) = await _show(
        tester,
        previewBuilder: preview,
        open: open,
        reduceMotion: reduceMotion,
      );
      final rest = tester.getRect(find.byKey(_card));
      final laid = _told(tester.getSize(find.text(_words)));

      await tester.openGlassContextMenu(find.byKey(_card));
      await tester.tap(find.text('Open').last);
      expect(await _looks(tester), {laid});
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.byKey(_page)),
        open == _sheet ? _large : _screen,
      );
      expect(source.geometry?.rect, isNotNull);

      navigator.currentState!.pop();
      expect(await _looks(tester), {laid});
      expect(find.byKey(_page), findsNothing);
      expect(tester.getRect(find.byKey(_card)), rest);
      expect(source.isHidden, isFalse);
      debugPrint = print;
      expect(said, isEmpty, reason: 'the app holds the source once');
    });
  }

  // The copy of the card under the preview covers the square: laid out as the
  // card is and larger, a row's four times as wide as the screen.
  for (final (size, what, open, under, preview) in [
    for (final size in const [Size(200, 80), Size(360, 60)])
      for (final (what, open) in [('page', _zoomPage), ('sheet', _sheet)])
        for (final (under, preview) in <(String, WidgetBuilder?)>[
          ("the app's square preview", _square),
          ('its lifted copy', null),
        ])
          (size, what, open, under, preview),
  ]) {
    {
      testWidgets('a $what grows out of where a card of ${_told(size)} is, '
          'under $under, and goes back there', (
        tester,
      ) async {
        final (:navigator, :source) = await _show(
          tester,
          child: _look(size),
          previewBuilder: preview,
          open: open,
        );
        final rest = tester.getRect(find.byKey(_card));
        await tester.openGlassContextMenu(find.byKey(_card));
        expect(source.geometry?.rect, rest);

        await tester.tap(find.text('Open').last);
        await tester.pump();
        var shown = rest;
        for (var frame = 0; frame < 120; frame++) {
          await tester.pump(glassPumpStep);
          final next = tester.getRect(find.byKey(_page));
          if (frame == 0) {
            expect(next.topLeft, rest.topLeft);
            expect(next.width, rest.width);
          }
          expect(next.left, inInclusiveRange(-0.5, shown.left + 0.5));
          expect(next.right, inInclusiveRange(shown.right - 0.5, 402.5));
          expect(source.geometry!.rect.width, lessThanOrEqualTo(rest.width));
          shown = next;
        }

        navigator.currentState!.pop();
        await tester.pump();
        while (find.byKey(_page).evaluate().isNotEmpty) {
          shown = tester.getRect(find.byKey(_page));
          expect(shown.left, greaterThan(-0.5));
          expect(shown.right, lessThan(402.5));
          await tester.pump(glassPumpStep);
        }
        expect(shown.left, moreOrLessEquals(rest.left, epsilon: 1));
        expect(shown.top, moreOrLessEquals(rest.top, epsilon: 1));
        expect(shown.width, moreOrLessEquals(rest.width, epsilon: 1));
        expect(source.geometry?.rect, rest);
      });
    }
  }

  // The copy under the page is as large as it was lifted at the pick and lies
  // where the card is once the menu has closed.
  for (final (what, open) in const [
    ('page', _zoomPage),
    ('full screen page', _fullScreen),
    ('sheet', _sheet),
    ('sheet at the medium detent', _mediumSheet),
  ]) {
    for (final low in [false, true]) {
      testWidgets('the lifted copy goes back into its place under a $what '
          'that grows out of ${low ? 'a low' : 'the'} card', (tester) async {
        final (navigator: _, :source) = await _show(
          tester,
          open: open,
          place: low ? const Alignment(0, 0.95) : const Alignment(0, -0.5),
        );
        final rest = tester.getRect(find.byKey(_card));
        await tester.openGlassContextMenu(find.byKey(_card));
        final copy = find
            .byWidgetPredicate(
              (widget) => widget is GlassZoomSource && widget.source == source,
            )
            .last;
        Rect at() => tester.getRect(copy);
        final lifted = at();
        expect(lifted.width, greaterThan(rest.width + 10));

        final probe = GlassContinuityProbe(tester);
        await tester.tap(find.text('Open').last);
        await probe.pump(1);
        while (!source.isHidden) {
          expect(at(), within(distance: 0.5, from: lifted));
          await probe.pump(1);
        }
        // The page below recedes and takes the place along.
        final place = find.byWidgetPredicate(
          (widget) => widget is GlassZoomSource && widget.source == source,
          skipOffstage: false,
        );
        expect(place, findsNWidgets(2));
        var away = double.infinity;
        var shows = 0;
        while (place.evaluate().length > 1) {
          final home = tester.getRect(place.first);
          final now = tester.getRect(place.last);
          away = math.max(
            (now.topLeft - home.topLeft).distance,
            (now.bottomRight - home.bottomRight).distance,
          );
          final box = tester.renderObject<RenderMotionSourceBox>(
            find
                .descendant(
                  of: place.last,
                  matching: find.byType(MotionSourceBox, skipOffstage: false),
                  skipOffstage: false,
                )
                .first,
          );
          if (box.paintsChild(box.child!)) shows++;
          await probe.pump(1);
        }
        expect(away, lessThan(1));
        expect(shows, greaterThan(8));
        await probe.pump(30);
        expect(probe.takeJumps(), isEmpty);
      });
    }
  }

  // The menu goes as what was opened out of its preview comes or goes back, and
  // the card shows the source from then on.
  for (final (what, open) in const [
    ('page', _zoomPage),
    ('full screen page', _fullScreen),
    ('sheet', _sheet),
    ('sheet at the medium detent', _mediumSheet),
  ]) {
    for (final frames in const [8, 16, 25, 40]) {
      testWidgets("a $what out of the app's preview that goes back after "
          '$frames frames draws the preview and the card as each is laid out', (
        tester,
      ) async {
        final navigator = await _showPreview(tester, open);
        final rest = tester.getRect(find.byKey(_card));
        final card = _told(tester.getSize(find.text(_words)));
        await tester.openGlassContextMenu(find.byKey(_card));
        final preview = _told(tester.getSize(find.text(_lookedAt)));

        await tester.tap(find.text(_lookedAt), warnIfMissed: false);
        final probe = GlassContinuityProbe(tester);
        final cards = <String>{};
        final previews = <String>{};
        Future<void> pump(int frames) async {
          for (var frame = 0; frame < frames; frame++) {
            await probe.pump(1);
            for (final (text, sizes) in [
              (_words, cards),
              (_lookedAt, previews),
            ]) {
              for (final drawn in find.text(text).evaluate()) {
                if (!drawn.size!.isEmpty) sizes.add(_told(drawn.size!));
              }
            }
          }
        }

        await pump(frames);
        expect(find.byKey(_page), findsOneWidget);
        probe.takeJumps();
        navigator.pop();
        await pump(90);
        expect(probe.takeJumps(), isEmpty);
        expect(cards, {card});
        expect(previews, {preview});
        await tester.settleMotion();
        expect(find.byKey(_page), findsNothing);
        expect(find.text(_lookedAt), findsNothing);
        expect(tester.getRect(find.byKey(_card)), rest);
      });
    }
  }

  testWidgets('a glass button is the source it was once the context menu '
      'around it has gone', (tester) async {
    final (navigator: _, :source) = await _show(
      tester,
      child: GlassButton(onPressed: () {}, child: const Text('Row')),
    );
    expect(zoomsFromGlass(source), isTrue);
    await tester.openGlassContextMenu(find.text('Row'));
    expect(zoomsFromGlass(source), isTrue);
    await tester.tapAt(const Offset(200, 860));
    await tester.settleMotion();
    expect(find.text('Open'), findsNothing);
    expect(zoomsFromGlass(source), isTrue);
  });

  testWidgets('a source two widgets hold is the one that is left once the '
      'other holds another', (tester) async {
    final shared = MotionSource();
    final own = MotionSource();
    final first = GlassZoomSource(
      source: shared,
      child: GlassButton(onPressed: () {}, child: const Text('Row')),
    );
    Future<void> hold(MotionSource second) => tester.pumpWidget(
      GlassTestApp(
        home: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            first,
            GlassZoomSource(source: second, child: _look()),
          ],
        ),
      ),
    );
    await hold(shared);
    expect(zoomsFromGlass(shared), isFalse);
    await hold(own);
    expect(zoomsFromGlass(shared), isTrue);
    expect(zoomsFromGlass(own), isFalse);
  });
}
