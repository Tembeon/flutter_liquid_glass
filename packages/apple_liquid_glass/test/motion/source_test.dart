import 'dart:ui' as ui;

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/motion/widgets/source.dart'
    show MotionSourceInternal, MotionSourceLease;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/described.dart';

const _first = Rect.fromLTWH(10, 20, 30, 40);
const _second = Rect.fromLTWH(100, 200, 50, 60);

Widget _boxes(
  MotionSource source, {
  required bool first,
  required bool second,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      if (first)
        Positioned.fromRect(
          key: const ValueKey('first'),
          rect: _first,
          child: MotionSourceBox(
            source: source,
            child: const ColoredBox(color: Color(0xFF00FF00)),
          ),
        ),
      if (second)
        Positioned.fromRect(
          key: const ValueKey('second'),
          rect: _second,
          child: MotionSourceBox(
            source: source,
            child: const ColoredBox(color: Color(0xFF0000FF)),
          ),
        ),
    ],
  ),
);

class _OtherView(WidgetTester tester) extends TestFlutterView {
  this
    : super(
        view: tester.view,
        platformDispatcher: tester.platformDispatcher,
        display: tester.view.display,
      );

  @override
  int get viewId => 100;

  @override
  void render(ui.Scene scene, {Size? size}) {}

  @override
  void updateSemantics(ui.SemanticsUpdate update) {}
}

class const _Faint({super.child}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFaint();
}

class _RenderFaint() extends RenderProxyBox implements MotionVeil {
  @override
  double fadeOf(RenderObject child) => 0.6;

  @override
  bool blursOrClips(RenderObject child) => false;
}

void main() {
  testWidgets('of two boxes showing one source the later answers where it '
      'is, and the other once the later leaves', (tester) async {
    final source = MotionSource();
    await tester.pumpWidget(_boxes(source, first: true, second: true));
    expect(source.geometry?.rect, _second);
    await tester.pumpWidget(_boxes(source, first: true, second: false));
    expect(source.geometry?.rect, _first);
    await tester.pumpWidget(_boxes(source, first: false, second: false));
    expect(source.geometry, isNull);
  });

  testWidgets('a box that measures its corners answers them in place of its '
      'own, each time it is asked, and its own where it measures none', (
    tester,
  ) async {
    final source = MotionSource();
    BorderRadius? measured;
    await tester.pumpWidget(
      Center(
        child: MotionSourceBox(
          source: source,
          borderRadius: BorderRadius.circular(4),
          measureBorderRadius: (box) {
            expect(box.size, const Size(80, 40));
            return measured;
          },
          child: const SizedBox(width: 80, height: 40),
        ),
      ),
    );
    expect(source.geometry!.borderRadius, BorderRadius.circular(4));
    measured = BorderRadius.circular(20);
    expect(source.geometry!.borderRadius, measured);
  });

  testWidgets('corners past what the box has room for are those it draws, a '
      'capsule for any large radius', (tester) async {
    final link = MotionSource();
    Future<BorderRadius> corners(BorderRadius given) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            child: SizedBox(
              width: 200,
              height: 44,
              child: MotionSourceBox(
                source: link,
                borderRadius: given,
                child: const SizedBox(),
              ),
            ),
          ),
        ),
      );
      return link.geometry!.borderRadius;
    }

    expect(await corners(.circular(1000)), BorderRadius.circular(22));
    expect(await corners(.circular(22)), BorderRadius.circular(22));
    expect(await corners(.circular(16)), BorderRadius.circular(16));
    expect(
      await corners(
        const .only(topLeft: .circular(66), bottomLeft: .circular(22)),
      ),
      const BorderRadius.only(
        topLeft: .circular(33),
        bottomLeft: .circular(11),
      ),
    );
  });

  testWidgets('corners given by start and end stand where the reading '
      'direction puts them, and turn with it', (tester) async {
    final source = MotionSource();
    for (final (direction, corners) in [
      (
        TextDirection.ltr,
        const BorderRadius.only(topLeft: Radius.circular(12)),
      ),
      (
        TextDirection.rtl,
        const BorderRadius.only(topRight: Radius.circular(12)),
      ),
    ]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: direction,
          child: Center(
            child: MotionSourceBox(
              source: source,
              borderRadius: const BorderRadiusDirectional.only(
                topStart: Radius.circular(12),
              ),
              child: const SizedBox(width: 80, height: 40),
            ),
          ),
        ),
      );
      expect(source.geometry!.borderRadius, corners);
    }
  });

  testWidgets('a box shown at another size than it is laid out at answers '
      'both', (tester) async {
    final source = MotionSource();
    Future<SourceGeometry> shown(Matrix4 transform) async {
      await tester.pumpWidget(
        Transform(
          transform: transform,
          child: _boxes(source, first: true, second: false),
        ),
      );
      return source.geometry!;
    }

    expect(
      await shown(Matrix4.translationValues(0.1, 0.7, 0)),
      SourceGeometry(rect: _first.shift(const Offset(0.1, 0.7))),
    );
    final smaller = await shown(Matrix4.diagonal3Values(0.5, 0.5, 1));
    expect(smaller.rect, const Rect.fromLTWH(5, 10, 15, 20));
    expect(smaller.laidOutSize, _first.size);
    expect(smaller, isNot(SourceGeometry(rect: smaller.rect)));
    final moved = smaller.shift(const Offset(3, 4));
    expect(moved.rect, const Rect.fromLTWH(8, 14, 15, 20));
    expect(moved.laidOutSize, _first.size);
    final back = smaller.transformed(Matrix4.diagonal3Values(2, 2, 1));
    expect(back, const SourceGeometry(rect: _first));
  });

  testWidgets('a box shown at another size than it is laid out at answers '
      'the corners it shows, and each of them by its own scale', (
    tester,
  ) async {
    final source = MotionSource();
    Future<SourceGeometry> shown(Matrix4 transform) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: Transform(
              transform: transform,
              child: MotionSourceBox(
                source: source,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(8),
                  bottomRight: Radius.elliptical(10, 20),
                ),
                child: const SizedBox(width: 80, height: 40),
              ),
            ),
          ),
        ),
      );
      return source.geometry!;
    }

    expect(
      (await shown(Matrix4.translationValues(3, 4, 0))).borderRadius,
      const BorderRadius.only(
        topLeft: Radius.circular(8),
        bottomRight: Radius.elliptical(10, 20),
      ),
    );
    expect(
      (await shown(Matrix4.diagonal3Values(1.5, 1.5, 1))).borderRadius,
      const BorderRadius.only(
        topLeft: Radius.circular(12),
        bottomRight: Radius.elliptical(15, 30),
      ),
    );
    final stretched = await shown(Matrix4.diagonal3Values(2, 0.5, 1));
    expect(
      stretched.borderRadius,
      const BorderRadius.only(
        topLeft: Radius.elliptical(16, 4),
        bottomRight: Radius.elliptical(20, 10),
      ),
    );
    final turned = await shown(
      Matrix4.rotationZ(0.4)..scaleByDouble(1.5, 1.5, 1, 1),
    );
    expect(turned.borderRadius.topLeft.x, moreOrLessEquals(12));
    expect(turned.borderRadius.topLeft.y, moreOrLessEquals(12));
  });

  testWidgets('a source shows as much as what it stands in is drawn at', (
    tester,
  ) async {
    final source = MotionSource();
    Future<double> shownIn(Widget Function(Widget box) around) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: around(
            MotionSourceBox(
              source: source,
              child: const SizedBox(width: 80, height: 40),
            ),
          ),
        ),
      );
      return source.geometry!.opacity;
    }

    expect(await shownIn((box) => Center(child: box)), 1);
    expect(
      await shownIn(
        (box) => Opacity(
          opacity: 0.8,
          child: FadeTransition(
            opacity: const AlwaysStoppedAnimation(0.5),
            child: box,
          ),
        ),
      ),
      closeTo(0.4, 1e-9),
    );
    expect(
      await shownIn(
        (box) => CustomScrollView(
          slivers: [
            SliverOpacity(
              opacity: 0.3,
              sliver: SliverToBoxAdapter(child: box),
            ),
          ],
        ),
      ),
      0.3,
    );
    expect(
      await shownIn(
        (box) => MotionPosed(
          pose: const MotionPose(opacity: 0.25),
          child: _Faint(child: box),
        ),
      ),
      closeTo(0.25 * 0.6, 1e-9),
    );
    expect(
      await shownIn(
        (box) => Column(
          children: [
            box,
            Opacity(
              opacity: 0.5,
              child: MotionCopy(child: MotionSourceBox(source: source)),
            ),
          ],
        ),
      ),
      1,
      reason: 'a copy says nothing of the source',
    );
  });

  testWidgets('a box a global key moves in a build joins after the others: '
      'it answers where the source is', (tester) async {
    final source = MotionSource();
    final key = GlobalKey();
    Widget moved({required bool padded}) {
      final box = MotionSourceBox(key: key, source: source);
      return Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Positioned.fromRect(
              key: const ValueKey('first'),
              rect: _first,
              child: padded
                  ? Padding(padding: const EdgeInsets.all(5), child: box)
                  : box,
            ),
            Positioned.fromRect(
              key: const ValueKey('second'),
              rect: _second,
              child: MotionSourceBox(source: source),
            ),
          ],
        ),
      );
    }

    await tester.pumpWidget(moved(padded: false));
    expect(source.geometry?.rect, _second);
    await tester.pumpWidget(moved(padded: true));
    expect(source.geometry?.rect, _first.deflate(5));
  });

  testWidgets('of boxes in two views the one that joined later answers '
      'where the source is', (tester) async {
    final source = MotionSource();
    final other = _OtherView(tester);
    Widget views({required bool second}) => ViewCollection(
      views: [
        View(
          view: tester.view,
          child: _boxes(source, first: true, second: false),
        ),
        View(
          view: other,
          child: _boxes(source, first: false, second: second),
        ),
      ],
    );
    await tester.pumpWidget(views(second: false), wrapWithView: false);
    expect(source.geometry?.rect, _first);
    await tester.pumpWidget(views(second: true), wrapWithView: false);
    expect(source.geometry?.rect, _second);
  });

  testWidgets('a lease taken before any box shows the source hides the box '
      'that comes later, and the source keeps no box that left', (
    tester,
  ) async {
    final source = MotionSource();
    final MotionSourceLease(:release) = source.lease();
    expect(source.isHidden, isTrue);
    await tester.pumpWidget(_boxes(source, first: true, second: false));
    final box = find.byType(MotionSourceBox);
    expect(tester.renderObject(box), paintsNothing);
    expect(source.debugViewCount, 1);
    expect(source.geometry?.rect, _first);
    release();
    release();
    expect(source.isHidden, isFalse);
    await tester.pump();
    expect(tester.renderObject(box), isNot(paintsNothing));
    await tester.pumpWidget(_boxes(source, first: false, second: false));
    expect(source.debugViewCount, 0);
  });

  testWidgets('a lease lets as much of the source show as it says, and of two '
      'the one that shows less counts', (tester) async {
    final source = MotionSource();
    await tester.pumpWidget(_boxes(source, first: true, second: false));
    final box = find.byType(MotionSourceBox);
    List<int?> alphas() => [
      for (final layer in tester.layers)
        if (layer is MotionTransitionLayer) layer.alpha,
    ];
    final lease = source.lease();
    await tester.pump();
    expect(source.isHidden, isTrue);
    expect(tester.renderObject(box), paintsNothing);
    lease.shown = 0.4;
    await tester.pump();
    expect((source.isHidden, source.shown), (false, 0.4));
    expect(alphas(), [102]);
    final other = source.lease();
    await tester.pump();
    expect((source.isHidden, source.shown), (true, 0));
    expect(alphas(), isEmpty);
    other.release();
    lease.shown = 1.2;
    await tester.pump();
    expect((source.isHidden, source.shown), (false, 1));
    expect(alphas(), isEmpty);
    expect(tester.renderObject(box), isNot(paintsNothing));
    lease
      ..shown = 0.4
      ..release();
    expect(source.shown, 1);
    lease.shown = 0.2;
    await tester.pump();
    expect(source.shown, 1);
    expect(alphas(), isEmpty);
  });

  testWidgets('a MotionSourceBox and its box describe the source and '
      'whether it is leased', (tester) async {
    final source = MotionSource(debugLabel: 'card');
    expect(described(MotionSourceBox(source: source)), [
      'source: MotionSource(card)',
    ]);
    expect(
      described(
        MotionSourceBox(
          source: source,
          borderRadius: const BorderRadius.all(Radius.circular(4)),
        ),
      ),
      [
        'source: MotionSource(card)',
        'borderRadius: BorderRadius.circular(4.0)',
      ],
    );
    await tester.pumpWidget(_boxes(source, first: true, second: false));
    final box = tester.renderObject(find.byType(MotionSourceBox));
    expect(described(box), isNot(contains('leased')));
    final lease = source.lease();
    expect(described(box), contains('leased'));
    lease.shown = 0.4;
    expect(described(box), contains('shown: 0.4'));
    lease.release();
    expect(described(box), isNot(contains(startsWith('shown'))));
  });
}
