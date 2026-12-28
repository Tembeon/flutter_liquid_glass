// A navigator's toolbar on a push under Reduce Motion, as the page slides,
// and under Prefer Cross-Fade Transitions, as it cross-fades: [compose]
// becomes [archive] | [reply] [compose].
import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';

// The centers of the pushed page's capsules, left to right, on the 402 pt
// screen.
const _archive = 52.0;
const _reply = 290.0;
const _compose = 350.0;

// A 48 point capsule at [cx] in the toolbar's own space.
Rect _capsule(double cx) =>
    Rect.fromCenter(center: Offset(cx, 24), width: 48, height: 48);

GlassBarItem _item(String name) =>
    barIcon(name, key: ValueKey(name), keyGlyph: false);

Widget _page(List<GlassBarEntry> items) => GlassPageScaffold(
  toolbar: GlassToolbar(items: items),
  child: const ColoredBox(color: Color(0xFFFFFFFF)),
);

/// Pushes the second page over the first under [traits], up to the frame of
/// the call.
Future<void> _push(WidgetTester tester, MotionTraits traits) async {
  GlassTestWindows.iPhone.apply(tester);
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MotionTraitsOverride(
      reduceMotion: traits.reduceMotion,
      prefersCrossFade: traits.prefersCrossFade,
      child: WidgetsApp(
        navigatorKey: navigator,
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(padding: const EdgeInsets.only(top: 62, bottom: 34)),
          child: GlassTestScope(child: child!),
        ),
        home: _page([const GlassBarSpacer.flexible(), _item('compose')]),
      ),
    ),
  );
  await tester.pump();
  unawaited(
    navigator.currentState!.push(
      GlassPageRoute<void>(
        builder: (_) => _page([
          _item('archive'),
          const GlassBarSpacer.flexible(),
          _item('reply'),
          const GlassBarSpacer(),
          _item('compose'),
        ]),
      ),
    ),
  );
  await tester.pump();
}

final _toolbar = find.byWidgetPredicate(
  (widget) => widget is GlassBarView && widget.kind == GlassBarKind.toolbar,
);

/// The toolbar's capsules that show, each the union of its items' islands,
/// in the toolbar's own space: the ones it fuses and, apart from them, the
/// ones that fuse with none.
({List<GlassFrame> fused, List<GlassFrame> apart}) _capsules(
  WidgetTester tester,
) {
  final probe = tester.probeGlassContainer(
    find.descendant(of: _toolbar, matching: find.byType(GlassContainer)),
  );
  expect(probe.islands, isEmpty, reason: 'every capsule is a union');
  final shown = [
    for (final body in [...probe.unions, ...probe.leaving])
      if (body.isShown) body.frame,
  ];
  return (
    fused: [
      for (final frame in shown)
        if (!frame.apart) frame,
    ],
    apart: [
      for (final frame in shown)
        if (frame.apart) frame,
    ],
  );
}

List<GlassFrame> _fused(WidgetTester tester) => _capsules(tester).fused;

List<GlassFrame> _apart(WidgetTester tester) => _capsules(tester).apart;

/// How each item of the toolbar that shows is drawn: its own layer, and the
/// layer it shares with the items that fade and blur alike, not the ones of
/// the islands under them. The alpha is null where nothing fades the item,
/// the blur is in the item's own size.
List<({int? alpha, double blur, double scale})> _glyphs(WidgetTester tester) {
  final islands = {
    for (final box in tester.renderObjectList(
      find.descendant(
        of: find.descendant(
          of: _toolbar,
          matching: find.byType(GlassContainer),
        ),
        matching: find.byWidgetPredicate((_) => true),
      ),
    ))
      box.debugLayer,
  };
  bool drawsItems(Layer layer) =>
      layer is MotionTransitionLayer && !islands.contains(layer);
  bool shared(MotionTransitionLayer layer) {
    if (layer.firstChild == null) return false;
    for (var c = layer.firstChild; c != null; c = c.nextSibling) {
      if (!drawsItems(c)) return false;
    }
    return true;
  }

  final out = <({int? alpha, double blur, double scale})>[];
  void visit(Layer layer) {
    if (layer is MotionTransitionLayer && drawsItems(layer) && !shared(layer)) {
      final scale = layer.total.getMaxScaleOnAxis();
      final over = layer.parent;
      if (over is MotionTransitionLayer && drawsItems(over) && shared(over)) {
        final alpha = layer.alpha == null && over.alpha == null
            ? null
            : ((layer.alpha ?? 255) * (over.alpha ?? 255) / 255).round();
        final blur = over.blur / scale;
        out.add((
          alpha: alpha,
          blur: math.sqrt(layer.blur * layer.blur + blur * blur),
          scale: scale,
        ));
      } else {
        out.add((alpha: layer.alpha, blur: layer.blur, scale: scale));
      }
    }
    if (layer is ContainerLayer) {
      for (var c = layer.firstChild; c != null; c = c.nextSibling) {
        visit(c);
      }
    }
  }

  final boundary = tester.renderObject(
    find.descendant(of: _toolbar, matching: find.byType(RepaintBoundary)).first,
  );
  visit(boundary.debugLayer!);
  return out;
}

/// Fails unless every item and capsule that shows is drawn sharp and at
/// full size.
void _expectPlain(WidgetTester tester, String reason) {
  for (final capsule in [..._fused(tester), ..._apart(tester)]) {
    expect(capsule.blur, 0, reason: reason);
    expect((capsule.scaleX, capsule.scaleY), (1, 1), reason: reason);
  }
  for (final glyph in _glyphs(tester)) {
    expect(glyph.blur, 0, reason: reason);
    expect(glyph.scale, 1, reason: reason);
  }
}

void _expectResting(WidgetTester tester) {
  expect(_apart(tester), isEmpty);
  expect(
    [for (final c in _fused(tester)) c.rect],
    unorderedEquals([
      _capsule(_archive),
      _capsule(_reply),
      _capsule(_compose),
    ]),
  );
  final glyphs = _glyphs(tester);
  expect(glyphs, hasLength(3));
  for (final glyph in glyphs) {
    expect(glyph.alpha, isNull);
  }
}

void main() {
  testWidgets('on a push under Reduce Motion a group born beside one that '
      'stays slides out of it among the fused capsules at full size and '
      'opaque, a little past its place and back, one on an empty side fades in '
      'apart where it stands, and nothing swells or blurs', (tester) async {
    await _push(
      tester,
      const MotionTraits(reduceMotion: true, prefersCrossFade: false),
    );
    expect(
      [for (final c in _fused(tester)) c.rect],
      [_capsule(_compose), _capsule(_compose)],
      reason: 'the newborn starts where its survivor stands',
    );
    expect(_apart(tester), isEmpty);

    var born = _compose;
    var faded = 0.0;
    var past = 0.0;
    for (var i = 1; i <= 36; i++) {
      await tester.pump(glassPumpStep);
      final reason = 'frame $i';
      final fused = _fused(tester)
        ..sort((a, b) => a.rect!.center.dx.compareTo(b.rect!.center.dx));
      if (faded == 1 || fused.length == 3) {
        final whole = fused.removeAt(0);
        expect(whole.rect, _capsule(_archive), reason: reason);
        expect(whole.opacity, 1, reason: reason);
        expect(_apart(tester), isEmpty, reason: reason);
        faded = 1;
      }
      expect(fused, hasLength(2), reason: reason);
      expect(fused.last.rect, _capsule(_compose), reason: reason);
      final newborn = fused.first;
      expect(newborn.opacity, 1, reason: reason);
      expect(newborn.rect!.size, const Size(48, 48), reason: reason);
      final at = newborn.rect!.center.dx;
      if (past == 0) expect(at, lessThanOrEqualTo(born), reason: reason);
      past = math.max(past, _reply - at);
      born = at;
      for (final c in _apart(tester)) {
        expect(c.rect, _capsule(_archive), reason: reason);
        expect(c.opacity, inInclusiveRange(faded, 1), reason: reason);
        faded = c.opacity;
      }
      _expectPlain(tester, reason);
      if (i == 10) {
        expect(born, inExclusiveRange(_reply, _compose));
        expect(faded, inExclusiveRange(0, 1));
        expect(_glyphs(tester), hasLength(3));
      }
    }
    expect(faded, 1);
    expect(past / (_compose - _reply), inInclusiveRange(0.02, 0.03));
    await tester.pumpAndSettle();
    _expectResting(tester);
  });

  testWidgets('on a push under Prefer Cross-Fade every capsule fades apart '
      'where it stands and nothing moves, swells or blurs, while the one both '
      'pages have stays as it is', (tester) async {
    await _push(tester, const MotionTraits(reduceMotion: true));
    void expectCompose(String reason) {
      final stays = _fused(tester).single;
      expect(stays.rect, _capsule(_compose), reason: reason);
      expect(stays.opacity, 1, reason: reason);
      final glyphs = _glyphs(tester);
      expect(
        glyphs.where((glyph) => glyph.alpha == null),
        hasLength(1),
        reason: reason,
      );
    }

    expect(_apart(tester), isEmpty);
    expectCompose('as the push starts');

    for (var i = 1; i <= 20; i++) {
      await tester.pump(glassPumpStep);
      final reason = 'frame $i';
      expectCompose(reason);
      final apart = _apart(tester);
      expect(
        [for (final c in apart) c.rect],
        unorderedEquals([_capsule(_archive), _capsule(_reply)]),
        reason: reason,
      );
      expect(
        apart.first.opacity,
        inExclusiveRange(0, 1),
        reason: reason,
      );
      expect(apart.last.opacity, apart.first.opacity, reason: reason);
      expect(_glyphs(tester), hasLength(3), reason: reason);
      _expectPlain(tester, reason);
    }
    await tester.pumpAndSettle();
    _expectResting(tester);
  });
}
