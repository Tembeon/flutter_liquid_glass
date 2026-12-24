// The keyboard's focus ring on glass that moves: every frame, its pixels
// surround the part that has the focus, where the part is drawn then.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _shot = Key('shot');

// The ring under Increase Contrast, opaque on any ground: systemBlue at
// Cupertino's focus lightness and saturation.
bool _isRing(int r, int g, int b) =>
    (r - 110).abs() < 14 && (g - 159).abs() < 14 && (b - 242).abs() < 14;

/// The bounds of the ring's pixels, or null where none is drawn.
Future<Rect?> _ring(WidgetTester tester) async {
  final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(_shot));
  final pixels = await tester.runAsync(() async {
    final image = await box.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint8List();
  });
  final width = box.size.width.round();
  Rect? bounds;
  for (var i = 0; i < pixels!.length; i += 4) {
    if (!_isRing(pixels[i], pixels[i + 1], pixels[i + 2])) continue;
    final at = i ~/ 4;
    final pixel = Rect.fromLTWH(
      (at % width).toDouble(),
      (at ~/ width).toDouble(),
      1,
      1,
    );
    bounds = bounds?.expandToInclude(pixel) ?? pixel;
  }
  return bounds;
}

/// Focuses the smallest Tab stop around [text], from the keyboard.
Future<void> _focus(WidgetTester tester, String text) async {
  final at = tester.getCenter(find.text(text).last);
  for (var i = 0; i < 20; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final rect = FocusManager.instance.primaryFocus!.rect;
    if (rect.contains(at) && rect.width < 300) break;
  }
  await tester.settleMotion();
}

/// Where [text] is drawn: the ring is held to that, not to the frame the
/// focus node says it has.
Rect _textRect(WidgetTester tester, String text) {
  final box = tester.renderObject<RenderBox>(find.text(text).last);
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

typedef _Scene = ({
  Widget home,
  String focus,
  String ringed,
  Future<void> Function(WidgetTester tester) start,
});

void main() {
  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) =>
      tester.sendKeyEvent(key);

  _Scene button() => (
    home: Center(
      child: GlassButton(onPressed: () {}, child: const Text('Go')),
    ),
    focus: 'Go',
    ringed: 'Go',
    start: (tester) => press(tester, LogicalKeyboardKey.space),
  );
  _Scene segments() {
    var value = 0;
    return (
      home: Center(
        child: SizedBox(
          width: 300,
          child: StatefulBuilder(
            builder: (context, setState) => GlassSegmentedControl<int>(
              groupValue: value,
              onChanged: (next) => setState(() => value = next),
              segments: const [
                GlassSegment(value: 0, label: Text('Day')),
                GlassSegment(value: 1, label: Text('Week')),
              ],
            ),
          ),
        ),
      ),
      focus: 'Day',
      ringed: 'Week',
      start: (tester) => press(tester, LogicalKeyboardKey.arrowRight),
    );
  }

  _Scene tab() => (
    home: GlassTabScaffold(
      tabs: [
        for (final name in ['One', 'Two'])
          GlassTab(
            id: name,
            icon: const SizedBox.square(dimension: 24),
            label: Text(name),
            builder: (_) => const SizedBox.expand(),
          ),
      ],
    ),
    focus: 'One',
    ringed: 'Two',
    start: (tester) => press(tester, LogicalKeyboardKey.arrowRight),
  );
  _Scene barItem() {
    final wide = ValueNotifier(false);
    return (
      home: ValueListenableBuilder(
        valueListenable: wide,
        builder: (context, wide, _) => GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            trailing: [
              GlassBarItem(
                key: const ValueKey('edit'),
                label: const Text('Edit'),
                onPressed: () {},
              ),
              if (wide)
                GlassBarItem(
                  key: const ValueKey('add'),
                  label: const Text('Add'),
                  onPressed: () {},
                ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
      focus: 'Edit',
      ringed: 'Edit',
      start: (tester) async {
        withSpring(const Spring.response(0.4), () => wide.value = true);
      },
    );
  }

  final scenes = <String, _Scene Function()>{
    'a button pressed by a key': button,
    'a segment the arrows select': segments,
    'a tab the arrows select': tab,
    'a bar item that gives way to a new one': barItem,
  };
  for (final renderer in const <GlassRenderer>[
    FlatGlassRenderer(),
    FakeGlassRenderer(),
  ]) {
    for (final MapEntry(key: name, value: scene) in scenes.entries) {
      testWidgets('the ring of $name stays around it, '
          '${renderer.runtimeType}', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final (:home, :focus, :ringed, :start) = scene();
        await tester.pumpWidget(
          RepaintBoundary(
            key: _shot,
            child: WidgetsApp(
              color: const Color(0xFF000000),
              debugShowCheckedModeBanner: false,
              pageRouteBuilder: <T>(settings, builder) =>
                  GlassPageRoute<T>(builder: builder, settings: settings),
              builder: (context, page) => ColoredBox(
                color: const Color(0xFFFFFFFF),
                child: GlassScope(
                  renderer: renderer,
                  traits: const GlassTraitsOverrideData(highContrast: true),
                  child: page!,
                ),
              ),
              home: home,
            ),
          ),
        );
        await tester.settleMotion();
        await _focus(tester, focus);
        expect(await _ring(tester), isNotNull, reason: 'at rest');
        await start(tester);
        for (var frame = 0; frame < 30; frame++) {
          await tester.pump(glassPumpStep);
          if (frame.isOdd) continue;
          final ring = await _ring(tester);
          expect(ring, isNotNull, reason: 'frame $frame');
          final text = _textRect(tester, ringed);
          expect(
            ring!.inflate(1).contains(text.topLeft) &&
                ring.inflate(1).contains(text.bottomRight),
            isTrue,
            reason: 'frame $frame: ring $ring, "$ringed" at $text',
          );
          expect(
            (ring.center.dx - text.center.dx).abs(),
            lessThan(1.5),
            reason: 'frame $frame: ring $ring, "$ringed" at $text',
          );
        }
        await tester.settleMotion();
      });
    }
  }
}
