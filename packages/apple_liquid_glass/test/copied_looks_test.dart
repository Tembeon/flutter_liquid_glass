import 'dart:typed_data';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A control that builds a widget of the app's twice shows a Matched in it as it
// shows any other widget: one of the builds has the identity, and both draw.

const _colors = [Color(0xFFFF2D55), Color(0xFF34C759), Color(0xFF3478F6)];
final _root = GlobalKey();

Widget _dot(int i, {required bool matched}) {
  final dot = SizedBox.square(
    dimension: 20,
    child: ColoredBox(color: _colors[i]),
  );
  return matched ? Matched(id: i, child: dot) : dot;
}

Widget _rows() => GlassContentScroll(
  child: ListView(
    children: [
      for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('$i')),
    ],
  ),
);

Future<Uint8List> _pixels(WidgetTester tester) async {
  final root = _root.currentContext!.findRenderObject()!;
  final data = await tester.runAsync(() async {
    final image = await (root as RenderRepaintBoundary).toImage();
    return await image.toByteData();
  });
  return data!.buffer.asUint8List();
}

Future<void> _show(WidgetTester tester, Widget home) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _root,
      child: GlassTestApp(key: UniqueKey(), home: home),
    ),
  );
  await tester.settleMotion();
}

Future<void> _scroll(WidgetTester tester) => tester.timedDrag(
  find.byType(ListView),
  const Offset(0, -200),
  const Duration(milliseconds: 200),
);

// The pictures of what [build] shows, at rest and in every third frame after
// [act].
Future<List<Uint8List>> _shown(
  WidgetTester tester,
  Widget home,
  Future<void> Function() act,
) async {
  await _show(tester, home);
  final pictures = [await _pixels(tester)];
  await act();
  await tester.pump();
  for (var frame = 0; frame < 48; frame++) {
    await tester.pump(glassPumpStep);
    if (frame % 3 == 0) pictures.add(await _pixels(tester));
  }
  await tester.settleMotion();
  return pictures..add(await _pixels(tester));
}

// How many pixels of two pictures are of another color. The edge of a moving
// lens is, by a hair of time, where a dot that does not show is 400.
int _apart(Uint8List a, Uint8List b) {
  var apart = 0;
  for (var pixel = 0; pixel < a.length; pixel += 4) {
    if ([0, 1, 2].any((i) => (a[pixel + i] - b[pixel + i]).abs() > 64)) apart++;
  }
  return apart;
}

void main() {
  Future<void> same(
    WidgetTester tester,
    Widget Function({required bool matched}) home,
    Future<void> Function() act,
  ) async {
    final plain = await _shown(tester, home(matched: false), act);
    final matched = await _shown(tester, home(matched: true), act);
    for (final (i, picture) in plain.indexed) {
      expect(_apart(picture, matched[i]), lessThan(100), reason: 'picture $i');
    }
  }

  testWidgets('a segmented control', (tester) async {
    await same(
      tester,
      ({required matched}) {
        var value = 0;
        return Center(
          child: SizedBox(
            width: 300,
            child: StatefulBuilder(
              builder: (context, setState) => GlassSegmentedControl<int>(
                value: value,
                onChanged: (next) => setState(() => value = next),
                segments: [
                  for (var i = 0; i < 3; i++)
                    GlassSegment(
                      value: i,
                      label: _dot(i, matched: matched),
                    ),
                ],
              ),
            ),
          ),
        );
      },
      () => tester.tapAt(const Offset(300, 437)),
    );
  });

  for (final (what, act) in <(String, Future<void> Function(WidgetTester))>[
    ('as another tab is chosen', (tester) => tester.tap(find.text('C').last)),
    (
      'as it folds into a circle',
      _scroll,
    ),
  ]) {
    testWidgets('a tab bar $what', (tester) async {
      await same(
        tester,
        ({required matched}) => GlassTabScaffold(
          minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
          tabs: [
            for (final (i, name) in ['A', 'B', 'C'].indexed)
              GlassTab(
                id: name,
                icon: _dot(i, matched: matched),
                label: Text(name),
                builder: (_) => _rows(),
              ),
          ],
        ),
        () => act(tester),
      );
    });
  }

  testWidgets('a navigation bar whose large title scrolls into its row', (
    tester,
  ) async {
    await same(
      tester,
      ({required matched}) => GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          largeTitle: _dot(0, matched: matched),
        ),
        child: _rows(),
      ),
      () => _scroll(tester),
    );
  });

  testWidgets('a source in a tab is on its glyph, in the row and in the circle '
      'the bar folds into', (tester) async {
    final source = MotionSource();
    await _show(
      tester,
      GlassTabScaffold(
        minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
        tabs: [
          for (final (i, name) in ['A', 'B'].indexed)
            GlassTab(
              id: name,
              icon: i == 0
                  ? MotionSourceBox(
                      source: source,
                      child: _dot(0, matched: true),
                    )
                  : _dot(i, matched: true),
              label: Text(name),
              builder: (_) => _rows(),
            ),
        ],
      ),
    );
    Future<Rect> drawn() async {
      final pixels = await _pixels(tester);
      Rect? all;
      for (var i = 0; i < pixels.length; i += 4) {
        if (pixels[i] != 0xFF ||
            pixels[i + 1] != 0x2D ||
            pixels[i + 2] != 0x55) {
          continue;
        }
        final at = Offset(
          (i ~/ 4 % 402).toDouble(),
          (i ~/ 4 ~/ 402).toDouble(),
        );
        final pixel = at & const Size.square(1);
        all = all?.expandToInclude(pixel) ?? pixel;
      }
      return all!;
    }

    final row = source.geometry!.rect;
    expect(await drawn(), row);
    await _scroll(tester);
    await tester.settleMotion();
    expect(await drawn(), source.geometry!.rect);
    expect(source.geometry!.rect.left, lessThan(row.left - 40));
  });
}
