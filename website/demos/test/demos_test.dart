import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/registry.g.dart';
import 'package:glass_docs_demos/script.dart';
import 'package:glass_docs_demos/src/record/stage_demo.dart';
import 'package:glass_docs_demos/src/stage/demo.dart';
import 'package:glass_docs_demos/src/stage/host.dart';

import '../record/registry.g.dart';
import 'src/takes.dart';

const _fps = 30;

// Body text of 53 points for 17, the last of iOS's sizes.
const _largestText = 53 / 17;

/// Whether [list] stands on a panel in its page with a color of its own, not
/// white, as the one a keyboard gives way to.
bool _hasGround(Element list) {
  var found = false;
  list.visitAncestorElements((element) {
    final widget = element.widget;
    found =
        widget is ColoredBox &&
        widget.color.a == 1 &&
        widget.color.computeLuminance() < 0.95;
    return !found && widget is! GlassPageScaffold;
  });
  return found;
}

/// The cards of a grouped list are white in light, so they show only on a
/// page of the grouped background, or of a color of its own.
void _expectCardsShow(WidgetTester tester, String id) {
  for (final list in find.byType(GlassListSection).evaluate()) {
    if ((list.widget as GlassListSection).layout == GlassListLayout.plain) {
      continue;
    }
    final page = list.findAncestorWidgetOfExactType<GlassPageScaffold>();
    if (page == null || _hasGround(list)) continue;
    expect(page.backgroundColor, isNotNull, reason: '$id has cards on white');
  }
}

/// Panels drawn to the shape of a phone held upright, which an app would keep
/// upright.
const _upright = {'raw/deck', 'raw/paper', 'raw/transit'};

/// How far a bar's items stand in from a sideways phone's sides, past the
/// camera; the text of a page stands no closer.
const _sideways = 38;

/// What the clips around [box] leave to see of [part] of it, on the screen.
Rect _shownOf(RenderObject box, Rect part) {
  var shown = MatrixUtils.transformRect(box.getTransformTo(null), part);
  var child = box;
  for (var over = box.parent; over != null; over = over.parent) {
    if (over.describeApproximatePaintClip(child) case final clip?) {
      shown = shown.intersect(
        MatrixUtils.transformRect(over.getTransformTo(null), clip),
      );
    }
    child = over;
  }
  return shown;
}

/// The text on the screen of [tester] is clear of a sideways phone's sides,
/// but for what scrolls past them.
void _expectTextInside(WidgetTester tester, String id) {
  final screen = Offset.zero & DemoFrame.sideways.size;
  for (final element in find.byType(RichText).evaluate()) {
    if (Scrollable.maybeOf(element, axis: Axis.horizontal) != null) continue;
    final text = element.renderObject! as RenderParagraph;
    final words = text.text.toPlainText();
    final lines = text.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: words.length),
    );
    if (words.trim().isEmpty || lines.isEmpty) continue;
    final place = _shownOf(
      text,
      lines
          .map((line) => line.toRect())
          .reduce((all, line) => all.expandToInclude(line)),
    );
    if (place.isEmpty || !place.overlaps(screen)) continue;
    expect(
      place.left,
      greaterThanOrEqualTo(_sideways - 0.5),
      reason: '$id: "$words" runs under the camera',
    );
    expect(
      place.right,
      lessThanOrEqualTo(screen.right - _sideways + 0.5),
      reason: '$id: "$words" runs under the camera',
    );
  }
}

/// The sliders the fingers of a script take. Only the thumb is a handle, and it
/// trails the finger, so a drag that starts where the last one let go moves
/// nothing.
class _Sliders(final WidgetTester tester, final String id) {
  final _held = <Drag, (Element, double)>{};
  final _moved = <Drag>{};

  double _value(Element slider) => (slider.widget as GlassSlider).value;

  /// [drag] landed at [at].
  void down(Drag drag, Offset at) {
    for (final slider in find.byType(GlassSlider).evaluate()) {
      final box = slider.renderObject! as RenderBox;
      if (box.size.contains(box.globalToLocal(at))) {
        _held[drag] = (slider, _value(slider));
      }
    }
  }

  /// A frame was drawn.
  void look() {
    for (final MapEntry(key: drag, value: (slider, before)) in _held.entries) {
      if (!slider.mounted || _value(slider) != before) _moved.add(drag);
    }
  }

  /// [drag] is over: the slider it took, if any, has moved.
  void up(Drag drag) {
    if (_held.remove(drag) == null) return;
    expect(
      _moved,
      contains(drag),
      reason: '$id: the drag at ${drag.start} s misses its slider',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadFonts();
    drawOnlyWhatIsRead();
  });

  test('every script has its demo', () {
    expect(scripts.keys.toSet().difference(demos.keys.toSet()), isEmpty);
  });

  for (final MapEntry(key: id, value: demo) in demos.entries) {
    testWidgets('$id has its room on a phone', (tester) async {
      const width = 350.0;
      final Size(width: wide, :height) = demo.size;
      final least = demo.frame == DemoFrame.phone
          ? wide
          : math.min(demo.narrowest * demo.zoom, wide);
      tester.view.physicalSize = Size(
        width,
        math.min(height, width * height / least),
      );
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(DemoHost(demo: demo));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 6));
    });
    if (demo.frame == DemoFrame.phone) {
      for (final (place, size) in [
        (DemoFrame.sideways, DemoFrame.sideways.size),
        (DemoFrame.window, const Size(1900, 1000)),
      ]) {
        if (place == DemoFrame.sideways && _upright.contains(id)) continue;
        testWidgets('$id has its room in ${place.name}', (tester) async {
          try {
            await stageDemo(
              tester,
              demo: Demo(
                frame: place,
                width: size.width,
                height: size.height,
                backdrop: demo.backdrop,
                child: demo.child,
              ),
              script: const Script(seconds: 0),
              brightness: Brightness.light,
              fps: _fps,
              density: 1,
            );
            if (place == DemoFrame.sideways) _expectTextInside(tester, id);
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump(const Duration(seconds: 6));
          } finally {
            debugDisableShadows = true;
          }
        });
      }
      testWidgets('$id has its room at the largest text', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = _largestText;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final script = scripts[id] ?? const Script(seconds: 0);
        try {
          final player = await stageDemo(
            tester,
            demo: demo,
            script: Script(seconds: script.seconds, steps: script.steps),
            brightness: Brightness.light,
            fps: _fps,
            density: 1,
          );
          for (var frame = 0; frame <= script.seconds * _fps; frame++) {
            try {
              await player.play(frame);
              // ignore: avoid_catching_errors, the player's own answer
            } on StateError {
              // What the script taps next may stand off the page now, which
              // scrolls.
            }
            await tester.pump(const Duration(microseconds: 1000000 ~/ _fps));
            _expectCardsShow(tester, id);
          }
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 6));
        } finally {
          debugDisableShadows = true;
        }
      });
    }
    for (final brightness in Brightness.values) {
      testWidgets('$id plays in ${brightness.name}', tags: brightness.name, (
        tester,
      ) async {
        final script = scripts[id] ?? const Script(seconds: 0);
        final player = await stageDemo(
          tester,
          demo: demo,
          script: script,
          brightness: brightness,
          fps: _fps,
          density: 1,
        );
        final sliders = _Sliders(tester, id);
        final drags = [
          for (final step in script.steps)
            if (step is Drag && (step.by != Offset.zero || step.to != null))
              step,
        ];
        // Put back whatever a script throws, or every test after it fails.
        try {
          for (var frame = 0; frame <= script.seconds * _fps; frame++) {
            await player.play(frame);
            for (final drag in drags) {
              if (frame == player.frameAt(drag.start)) {
                sliders.down(drag, player.touches.marks.last.at);
              }
            }
            await tester.pump(const Duration(microseconds: 1000000 ~/ _fps));
            sliders.look();
            for (final drag in drags) {
              if (frame == player.frameAt(drag.end)) sliders.up(drag);
            }
          }
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 6));
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}
