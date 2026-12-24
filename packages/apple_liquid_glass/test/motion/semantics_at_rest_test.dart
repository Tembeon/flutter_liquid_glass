// What a screen reader is told of a move by paint alone: where it rests, not
// each frame on the way. The frames in between gather no semantics.
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/motion/widgets/resolve.dart'
    show semanticsHeldFor;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 10);

class const _Slides(final ValueNotifier<double> x, {required super.child})
    extends SingleChildRenderObjectWidget {
  @override
  _RenderSlides createRenderObject(BuildContext context) => _RenderSlides(x);
}

class _RenderSlides(final ValueNotifier<double> x)
    extends RenderProxyBox
    with RenderMotionFollowMixin {
  this {
    motionFollow.hear([(x, _moved)]);
  }

  int marks = 0;

  void _moved() {
    markNeedsPaint();
    markNeedsSemanticsAtRest();
  }

  @override
  void markNeedsSemanticsUpdate() {
    marks++;
    super.markNeedsSemanticsUpdate();
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(x.value, 0, 0, 1);

  @override
  void paint(PaintingContext context, Offset offset) =>
      super.paint(context, offset + Offset(x.value, 0));
}

// Where a screen reader finds what is labelled 'moves'.
double _readAt() {
  final node = find.semantics.byLabel('moves').evaluate().single;
  var left = node.rect.topLeft;
  for (SemanticsNode? at = node; at != null; at = at.parent) {
    if (at.transform case final transform?) {
      left = MatrixUtils.transformPoint(transform, left);
    }
  }
  return left.dx /
      TestWidgetsFlutterBinding
          .instance
          .platformDispatcher
          .views
          .first
          .devicePixelRatio;
}

void main() {
  late ValueNotifier<double> x;
  setUp(() => x = ValueNotifier(0));
  tearDown(() => x.dispose());

  Future<_RenderSlides> pumpSlides(WidgetTester tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: _Slides(
            x,
            child: Semantics(
              container: true,
              label: 'moves',
              child: const SizedBox.square(dimension: 40),
            ),
          ),
        ),
      ),
    );
    return tester.renderObject<_RenderSlides>(find.byType(_Slides))..marks = 0;
  }

  // Moves by one in each of [frames] frames, each asking for the next as a
  // motion does.
  Future<void> move(WidgetTester tester, int frames) async {
    for (var i = 0; i < frames; i++) {
      tester.binding.scheduleFrameCallback((_) {
        x.value++;
        if (i < frames - 1) tester.binding.scheduleFrame();
      });
      await tester.pump(_frame);
    }
  }

  testWidgets('a move is read once, where it rests, in the frame it rests in', (
    tester,
  ) async {
    final box = await pumpSlides(tester);
    await move(tester, 20);
    expect(box.marks, 1);
    expect(_readAt(), 20);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a move that stops while the frames go on is read in the next', (
    tester,
  ) async {
    final box = await pumpSlides(tester);
    for (var i = 0; i < 5; i++) {
      tester.binding.scheduleFrameCallback((_) {
        x.value++;
        tester.binding.scheduleFrame();
      });
      await tester.pump(_frame);
    }
    expect(box.marks, 0);
    await tester.pump(_frame);
    expect(box.marks, 1);
    expect(_readAt(), 5);
  });

  testWidgets('a move that goes on is read twice a second', (tester) async {
    final box = await pumpSlides(tester);
    final each = (semanticsHeldFor * 1e6).round() ~/ _frame.inMicroseconds;
    await move(tester, each * 3);
    expect(box.marks, inInclusiveRange(3, 4));
    expect(_readAt(), each * 3);
  });

  testWidgets('one that goes on its way leaves nothing to read', (
    tester,
  ) async {
    await pumpSlides(tester);
    tester.binding.scheduleFrameCallback((_) {
      x.value++;
      tester.binding.scheduleFrame();
    });
    await tester.pump(_frame);
    await tester.pumpWidget(const SizedBox());
    var owners = 0;
    tester.binding.rootPipelineOwner.visitChildren(
      (view) => view.visitChildren((_) => owners++),
    );
    expect(owners, 0);
  });

  for (final (policy, reads) in [
    (MotionSemanticsPolicy.atRest, 1),
    (MotionSemanticsPolicy.everyFrame, 20),
  ]) {
    testWidgets('zones that move over 20 frames are read $reads times under '
        '${policy.name}', (tester) async {
      var updates = 0;
      void count() => updates++;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: InputZones<int>(
              zones: const [
                InputZone(
                  id: 0,
                  semantics: SemanticsProperties(label: 'moves'),
                ),
              ],
              frames: x,
              semanticsPolicy: policy,
              frameOf: (_) => InputZoneFrame(Rect.fromLTWH(x.value, 0, 40, 40)),
              child: const SizedBox(width: 400, height: 40),
            ),
          ),
        ),
      );
      // The first change of the zones describes them.
      await move(tester, 1);
      final semantics = tester.binding.renderViews.single.owner!.semanticsOwner!
        ..addListener(count);
      addTearDown(() => semantics.removeListener(count));
      await move(tester, 20);
      expect(updates, reads);
      expect(_readAt(), 21);
    });
  }
}
