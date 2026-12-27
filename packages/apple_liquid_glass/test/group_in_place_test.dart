import 'dart:math' as math;
import 'dart:typed_data';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

const _screen = Key('screen');
const _source = Key('source');
const _body = SizedBox.square(dimension: 60);

/// The most levels a channel of a pixel differs by.
int _difference(Uint8List a, Uint8List b) {
  var most = 0;
  for (var i = 0; i < a.length; i++) {
    most = math.max(most, (a[i] - b[i]).abs());
  }
  return most;
}

enum _Around() {
  group,
  container;

  Widget over(Widget child) => switch (this) {
    group => GlassGroup(
      merge: const GlassMerge.spacing(40),
      child: child,
    ),
    container => GlassContainer(spacing: 40, child: child),
  };

  Widget get glass => switch (this) {
    group => const GlassSurface(
      glass: Glass.regular(tint: Color(0xFF007AFF)),
      child: _body,
    ),
    container => const GlassIsland(child: _body),
  };
}

/// What [act] shows of [child] in its frames, on [renderer].
Future<List<Uint8List>> _frames(
  WidgetTester tester,
  Widget child, {
  required GlassRenderer renderer,
  required Brightness brightness,
  required TextDirection direction,
  required Future<void> Function(Future<void> Function() frame) act,
}) async {
  await tester.pumpWidget(
    RepaintBoundary(
      key: _screen,
      child: GlassTestApp(
        renderer: renderer,
        traits: GlassTraitsOverrideData(brightness: brightness),
        textDirection: direction,
        home: ColoredBox(color: const Color(0xFF884400), child: child),
      ),
    ),
  );
  final frames = <Uint8List>[];
  await act(() async {
    final pixels = await boundaryPixels(
      tester,
      find.byKey(_screen),
      pixelRatio: 2,
    );
    frames.add(pixels.bytes);
  });
  await tester.pumpWidget(const SizedBox());
  return frames;
}

/// Glass a group is around, though it is drawn elsewhere or not at all: what
/// is around it, given the glass, and what happens to it.
final _scenes =
    <
      String,
      (
        Widget Function(Widget glass),
        Future<void> Function(
          WidgetTester tester,
          Future<void> Function() frame,
        ),
      )
    >{
      for (final (kind, route) in <(String, Route<void> Function(Widget page))>[
        ('page', (page) => GlassPageRoute(builder: (_) => page)),
        (
          'page that fades',
          (page) => PageRouteBuilder(
            pageBuilder: (_, _, _) => page,
            transitionsBuilder: (_, animation, _, child) =>
                FadeTransition(opacity: animation, child: child),
          ),
        ),
        (
          'page with no transition',
          (page) => PageRouteBuilder(
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
            pageBuilder: (_, _, _) => page,
          ),
        ),
      ])
        for (final still in [false, if (kind == 'page') true])
          for (final ground in [if (kind != 'page that fades') false, true])
            'a $kind${ground ? ' with a ground' : ''}'
                '${still ? ' under Reduce Motion' : ''}': (
              (glass) => _Pages(
                still: still,
                route: (start) => route(
                  _Page(start: start, ground: ground, child: glass),
                ),
              ),
              _pushAndPop,
            ),
      'two close pieces on a page with a ground': (
        (glass) => _Pages(
          still: false,
          route: (start) => GlassPageRoute(
            builder: (_) => _Page(
              start: start,
              ground: true,
              child: _close(glass),
            ),
          ),
        ),
        _pushAndPop,
      ),
      'two close pieces in an overlay portal': (
        (glass) => OverlayPortal(
          controller: OverlayPortalController()..show(),
          overlayChildBuilder: (_) => PositionedDirectional(
            start: 60,
            top: 70,
            child: _close(glass),
          ),
          child: const SizedBox.square(dimension: 10),
        ),
        (tester, frame) => frame(),
      ),
      'an overlay portal': (
        (glass) => OverlayPortal(
          controller: OverlayPortalController()..show(),
          overlayChildBuilder: (_) =>
              PositionedDirectional(start: 60, top: 70, child: glass),
          child: const SizedBox.square(dimension: 10),
        ),
        (tester, frame) => frame(),
      ),
      'a tooltip': (
        (glass) => Center(
          child: GlassTooltip(message: 'A hint', child: glass),
        ),
        (tester, frame) async {
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await mouse.addPointer(location: Offset.zero);
          await mouse.moveTo(tester.getCenter(find.byType(GlassTooltip)));
          await tester.pump(const Duration(seconds: 3));
          await tester.settleMotion();
          await frame();
          await mouse.removePointer();
        },
      ),
      'a menu and the button it opened from': (
        (_) => Align(
          alignment: Alignment.topCenter,
          child: GlassMenuAnchor(
            menuChildren: [
              for (final title in ['One', 'Two', 'Three'])
                GlassMenuItem(title: title, onPressed: () {}),
            ],
            builder: (context, controller, child) => GlassButton(
              key: _source,
              onPressed: controller.open,
              child: const Text('More'),
            ),
          ),
        ),
        (tester, frame) async {
          await frame();
          await tester.tap(find.byKey(_source));
          await tester.pump();
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 50));
            await frame();
          }
          await tester.settleMotion();
          await frame();
          await tester.tapAt(const Offset(10, 190));
          await tester.pump();
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 50));
            await frame();
          }
          await tester.settleMotion();
          await frame();
        },
      ),
    };

Widget _close(Widget glass) => Row(
  mainAxisSize: MainAxisSize.min,
  spacing: 10,
  children: [glass, glass],
);

final _navigator = GlobalKey<NavigatorState>();

Future<void> _pushAndPop(
  WidgetTester tester,
  Future<void> Function() frame,
) async {
  final pages = tester.state<_PagesState>(find.byType(_Pages));
  await frame();
  pages.push();
  await tester.pump();
  for (var i = 0; i < 2; i++) {
    await tester.pump(const Duration(milliseconds: 70));
    await frame();
  }
  await tester.settleMotion();
  await tester.pump(const Duration(seconds: 1));
  await frame();
  _navigator.currentState!.pop();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 70));
  await frame();
  await tester.settleMotion();
  await tester.pump(const Duration(seconds: 1));
  await frame();
}

class const _Pages({
  required final bool still,
  required final Route<void> Function(double start) route,
}) extends StatefulWidget {
  @override
  State<_Pages> createState() => _PagesState();
}

class _PagesState() extends State<_Pages> {
  void push() => _navigator.currentState!.push(widget.route(240)).ignore();

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: widget.still),
    child: Navigator(
      key: _navigator,
      onGenerateRoute: (_) => widget.route(60),
    ),
  );
}

class const _Page({
  required final double start,
  required final bool ground,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final page = Stack(
      children: [
        PositionedDirectional(start: start, top: 70, child: child),
      ],
    );
    return ground
        ? ColoredBox(color: const Color(0xFF00AA44), child: page)
        : page;
  }
}

void main() {
  for (final renderer in const [
    FlatGlassRenderer(),
    FakeGlassRenderer(),
    LiquidGlassRenderer(),
  ]) {
    for (final (brightness, direction) in [
      (Brightness.light, TextDirection.ltr),
      if (renderer is! FlatGlassRenderer) (Brightness.dark, TextDirection.rtl),
    ]) {
      for (final MapEntry(key: what, value: (build, act)) in _scenes.entries) {
        testWidgets('the glass of $what draws the same with a group around, '
            '${renderer.runtimeType} ${brightness.name}', (tester) async {
          tester.view
            ..devicePixelRatio = 2
            ..physicalSize = const Size(800, 400);
          addTearDown(tester.view.reset);
          for (final around in _Around.values) {
            Future<List<Uint8List>> frames(Widget scene) => _frames(
              tester,
              scene,
              renderer: renderer,
              brightness: brightness,
              direction: direction,
              act: (frame) => act(tester, frame),
            );
            final alone = await frames(build(around.glass));
            final held = await frames(around.over(build(around.glass)));
            expect(held, hasLength(alone.length));
            for (var i = 0; i < alone.length; i++) {
              expect(
                _difference(held[i], alone[i]),
                lessThanOrEqualTo(1),
                reason: '$around, frame $i',
              );
            }
          }
        });
      }
    }
  }
}
