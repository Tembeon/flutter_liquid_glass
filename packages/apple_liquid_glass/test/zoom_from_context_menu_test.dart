import 'package:apple_liquid_glass/apple_liquid_glass.dart';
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

Widget _look() => const SizedBox(
  key: _card,
  width: 200,
  height: 80,
  child: ColoredBox(color: Color(0xFF3478F6), child: Text(_words)),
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

typedef _Shown = ({GlobalKey<NavigatorState> navigator, MotionSource source});

Future<_Shown> _show(
  WidgetTester tester, {
  Widget? child,
  WidgetBuilder? previewBuilder,
  _Open open = _zoomPage,
  bool reduceMotion = false,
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
            alignment: const Alignment(0, -0.5),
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
