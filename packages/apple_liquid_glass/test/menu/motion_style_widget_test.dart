import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_fusion.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_outline_math.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_tuning.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../motion_laws/support/onset.dart';
import 'menu_stage.dart';

const Size _screen = Size(402, 874);
const EdgeInsets _safe = EdgeInsets.only(top: 62, bottom: 34);

// Far slower than either measured eject spring, critically damped.
const _slow = Spring.response(1.2, dampingRatio: 1);

Future<MenuStage> _anchor(
  WidgetTester tester, {
  GlassMenuStyle? style,
  GlassMenuStyle? theme,
}) async {
  final s = MenuStage(tester);
  final anchor = GlassMenuAnchor(
    controller: s.controller,
    style: style,
    menuChildren: [s.item('Copy'), s.item('Share'), s.item('Delete')],
    builder: (context, controller, child) => RawGlassButton(
      onPressed: controller.open,
      builder: (context, details) => details.label,
      child: child!,
    ),
    child: const SizedBox(width: 120, height: 44, child: Text('Face')),
  );
  await s.show(
    Center(
      child: theme == null
          ? anchor
          : GlassTheme(
              data: GlassThemeData(styles: [theme]),
              child: anchor,
            ),
    ),
  );
  return s;
}

Future<MenuStage> _context(WidgetTester tester, {GlassMenuStyle? style}) async {
  final s = MenuStage(tester);
  await s.show(
    Center(
      child: GlassContextMenu(
        controller: s.controller,
        style: style,
        menuChildren: [s.item('Copy'), s.item('Share'), s.item('Delete')],
        child: const SizedBox(width: 200, height: 80, child: Text('Card')),
      ),
    ),
  );
  return s;
}

MenuMotion _buttonMenu(MenuTuning tuning) => MenuMotionInternal.create(
  tuning: tuning,
  source: MenuSource(const Rect.fromLTWH(151, 300, 100, 44)),
  bounds: _screen,
  padding: _safe,
  itemCount: 4,
);

void main() {
  // A tap lifts at 1.05 and the menu opens the tap delay after it.
  final opensAt = 1.05 + MenuTuning.standard.tapOpenDelay;

  testWidgets('a menu whose style sets a slower open spring opens on it', (
    tester,
  ) async {
    Future<List<double>> open(GlassMenuStyle? style) async {
      final s = await _anchor(tester, style: style);
      await s.tap(1, tester.getCenter(find.text('Face')));
      final progress = <double>[];
      for (var k = 1; k <= 12; k++) {
        await s.runTo(opensAt + k * 0.05);
        progress.add(menuLayerMotion(tester)!.progress);
      }
      return progress;
    }

    final measured = await open(null);
    final slow = await open(
      const GlassMenuStyle(motion: GlassMenuMotionStyle(open: _slow)),
    );
    expect(menuLayerMotion(tester)!.tuning.openSpring, _slow);
    for (var k = 1; k <= 12; k++) {
      expect(
        slow[k - 1],
        closeTo(criticalStep(1.2, k * 0.05), 1e-6),
        reason: 'the morph runs on the style spring, ${k * 50} ms in',
      );
    }
    expect(measured[9], greaterThan(0.97));
    expect(slow[9], lessThan(0.75));
  });

  for (final radius in [0.0, 8.0, 90.0]) {
    testWidgets('a menu rests on corners of $radius, and its glass turns into '
        'them from the button and back', (tester) async {
      final s = await _anchor(
        tester,
        style: GlassMenuStyle(metrics: GlassMenuMetrics(cornerRadius: radius)),
      );
      await s.tap(1, tester.getCenter(find.text('Face')));
      var last = opensAt;
      var before = double.nan;
      // The corners never jump, and the outline has a place in every frame.
      void sample(double t) {
        final motion = menuLayerMotion(tester);
        if (motion == null) return;
        final blob = motion.menuBlob;
        expect(blob.radius.isFinite, isTrue, reason: 'at $t');
        expect(
          blob.radius,
          inInclusiveRange(0, blob.rect.shortestSide / 2 + 1e-6),
          reason: 'at $t',
        );
        if (before.isFinite) {
          expect((blob.radius - before).abs(), lessThan(20), reason: 'at $t');
        }
        before = blob.radius;
        last = t;
      }

      for (var k = 1; k <= 90; k++) {
        await s.runTo(opensAt + k / 60);
        sample(opensAt + k / 60);
      }
      final open = menuLayerMotion(tester)!.menuBlob;
      expect(
        open.radius,
        closeTo(math.min(radius, open.rect.shortestSide / 2), 0.05),
      );
      s.controller.close();
      final closes = last;
      for (var k = 1; k <= 90; k++) {
        await s.runTo(closes + k / 60);
        sample(closes + k / 60);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the corners of the metrics reach a context menu, at the largest '
      'text too', (tester) async {
    const metrics = GlassMenuMetrics(cornerRadius: 4);
    expect(metrics.scaled(titleSize: 53, availableWidth: 402).cornerRadius, 4);
    final s = await _context(
      tester,
      style: const GlassMenuStyle(metrics: metrics),
    );
    s.controller.open();
    await s.runTo(3);
    expect(menuLayerMotion(tester)!.menuBlob.radius, closeTo(4, 0.05));
  });

  testWidgets('a menu whose theme changes its open spring between two openings '
      'opens on the new one', (tester) async {
    final s = MenuStage(tester);
    final theme = ValueNotifier(const GlassThemeData());
    addTearDown(theme.dispose);
    await s.show(
      ValueListenableBuilder(
        valueListenable: theme,
        builder: (context, theme, child) =>
            GlassTheme(data: theme, child: child!),
        child: Center(
          child: GlassMenuAnchor(
            controller: s.controller,
            menuChildren: [s.item('Copy')],
            child: const SizedBox(width: 120, height: 44),
          ),
        ),
      ),
    );
    await s.runTo(1);
    s.controller.open();
    await s.runTo(3);
    s.controller.close();
    await s.runTo(6);
    expect(menuLayerMotion(tester), isNull);

    theme.value = const GlassThemeData(
      styles: [GlassMenuStyle(motion: GlassMenuMotionStyle(open: _slow))],
    );
    await s.runTo(7);
    s.controller.open();
    await s.runTo(7.5);
    final motion = menuLayerMotion(tester)!;
    expect(motion.tuning.openSpring, _slow);
    expect(motion.progress, closeTo(criticalStep(1.2, 0.5), 0.02));
    await s.runTo(12);
    s.controller.close();
    await s.runTo(16);
    expect(menuLayerMotion(tester), isNull);
  });

  testWidgets('a context menu applies the same override over its own morph', (
    tester,
  ) async {
    Future<(List<double>, MenuTuning)> open(GlassMenuStyle? style) async {
      final s = await _context(tester, style: style);
      final finger = await s.down(1, tester.getCenter(find.text('Card')));
      await s.runTo(1 + ContextHoldMotion.openAfter + 0.05);
      expect(s.isOpen, isTrue);
      final progress = <double>[];
      for (var k = 1; k <= 8; k++) {
        await s.runTo(1 + ContextHoldMotion.openAfter + 0.05 + k * 0.05);
        progress.add(menuLayerMotion(tester)!.progress);
      }
      final tuning = menuLayerMotion(tester)!.tuning;
      await s.up(finger, s.clock.now + 0.01);
      return (progress, tuning);
    }

    final (measured, context) = await open(null);
    final (slow, tuning) = await open(
      const GlassMenuStyle(motion: GlassMenuMotionStyle(open: _slow)),
    );
    expect(context.openSpring, MenuTuning.context.openSpring);
    expect(tuning.openSpring, _slow);
    expect(tuning.morph, same(MenuTuning.context.morph));
    expect(tuning.dim, same(MenuTuning.context.dim));
    expect(tuning.reduced, same(MenuTuning.context.reduced));
    for (var k = 0; k < 8; k++) {
      expect(slow[k], lessThan(measured[k] - 0.05), reason: 'frame $k');
    }
  });

  testWidgets("a theme's open spring and an instance's hold delay both apply", (
    tester,
  ) async {
    final s = await _anchor(
      tester,
      theme: const GlassMenuStyle(motion: GlassMenuMotionStyle(open: _slow)),
      style: const GlassMenuStyle(
        motion: GlassMenuMotionStyle(holdDelay: Duration(milliseconds: 500)),
      ),
    );
    final finger = await s.down(1, tester.getCenter(find.text('Face')));
    await s.runTo(1 + MenuTuning.standard.holdDuration + 0.02);
    expect(s.isOpen, isFalse, reason: 'the measured hold no longer opens it');
    await s.runTo(1.5 - 1e-3);
    expect(s.isOpen, isFalse);
    await s.runTo(1.5 + 1e-3);
    expect(s.isOpen, isTrue);
    final tuning = menuLayerMotion(tester)!.tuning;
    expect(tuning.openSpring, _slow);
    expect(tuning.holdDuration, 0.5);
    await s.up(finger, 2);
    await s.runTo(3);
  });

  group('the tuning a style lays over the measured law', () {
    test('keeps the law it lays over, and its submenu spring moves every '
        'card', () {
      const card = Spring.response(0.7, dampingRatio: 0.9);
      const pill = Spring.response(0.3);
      final kept = MenuTuning.context.copyWith();
      expect(kept.morph, same(MenuTuning.context.morph));
      expect(kept.dim, same(MenuTuning.context.dim));
      expect(kept.reduced, same(MenuTuning.context.reduced));
      expect(kept.openSpring, MenuTuning.context.openSpring);
      expect(kept.closeSpring, MenuTuning.context.closeSpring);
      final tuned = MenuTuning.standard.copyWith(
        close: _slow,
        holdDuration: 0.4,
        submenu: card,
        highlight: pill,
      );
      expect(tuned.openSpring, MenuTuning.standard.openSpring);
      expect(tuned.closeSpring, _slow);
      expect(tuned.holdDuration, 0.4);
      expect(
        [tuned.submenuSpring, tuned.deeperSubmenuSpring, tuned.backSpring],
        [card, card, card],
      );
      expect(tuned.highlightSpring, pill);
      expect(tuned.growSpring, MenuTuning.standard.growSpring);
      expect(tuned.submenuDelay, MenuTuning.standard.submenuDelay);
    });

    test('leaves a menu that fades in place under Reduce Motion on its own '
        'springs', () {
      final measured = _buttonMenu(MenuTuning.standard)
        ..traits = const MotionTraits(reduceMotion: true);
      final tuned = _buttonMenu(
        MenuTuning.standard.copyWith(open: _slow, close: _slow),
      )..traits = const MotionTraits(reduceMotion: true);
      for (final motion in [measured, tuned]) {
        motion.open(0, sourceScale: 1);
      }
      for (var t = 0.0; t < 0.6; t += 1 / 60) {
        measured.advance(t);
        tuned.advance(t);
        expect(tuned.progress, measured.progress, reason: 'open at $t');
      }
      for (final motion in [measured, tuned]) {
        motion.close(0.6);
      }
      for (var t = 0.6; t < 1.2; t += 1 / 60) {
        measured.advance(t);
        tuned.advance(t);
        expect(tuned.progress, measured.progress, reason: 'close at $t');
      }
    });
  });

  test('under Reduce Motion a context menu keeps its morph on the measured '
      'springs', () {
    MenuMotion context(MenuTuning tuning) {
      final held = Rect.fromCenter(
        center: const Offset(201, 300),
        width: 282,
        height: 160,
      );
      return MenuMotionInternal.create(
        tuning: tuning,
        source: MenuSource(held),
        bounds: _screen,
        padding: _safe,
        layout: ({required bool reversed}) =>
            MenuLayout.uniform(4, rowHeight: 42, inset: 10, reversed: reversed),
        attachment: MenuAttachment(
          held: held,
          preview: Rect.fromCenter(
            center: held.center,
            width: held.width * 1.1,
            height: held.height * 1.1,
          ),
        ),
      )..traits = const MotionTraits(reduceMotion: true);
    }

    final measured = context(MenuTuning.context);
    final tuned = context(
      MenuTuning.context.copyWith(open: _slow, close: _slow),
    );
    for (final motion in [measured, tuned]) {
      motion.open(0, sourceScale: 1);
    }
    for (var t = 0.0; t < 0.15; t += 1 / 60) {
      measured.advance(t);
      tuned.advance(t);
      expect(tuned.progress, measured.progress, reason: 'open at $t');
    }
    expect(measured.progress, lessThan(0.999), reason: 'the morph runs');
    for (final motion in [measured, tuned]) {
      motion.close(0.15);
    }
    for (var t = 0.15; t < 0.8; t += 1 / 60) {
      measured.advance(t);
      tuned.advance(t);
      expect(tuned.progress, measured.progress, reason: 'close at $t');
    }
  });

  test('the fusion called on two plain shapes is the menu silhouette of the '
      'same pair', () {
    final motion = MenuMotion(
      source: MenuSource(
        Rect.fromCenter(
          center: const Offset(201, 796),
          width: 48,
          height: 48,
        ),
      ),
      itemCount: 10,
      bounds: _screen,
      padding: _safe,
    );
    motion.open(0, sourceScale: 1);
    var fused = 0;
    var plain = 0;
    RRect plainOf(RRect shape) => RRect.fromLTRBR(
      shape.left,
      shape.top,
      shape.right,
      shape.bottom,
      shape.tlRadius,
    );
    for (var t = 0.0; t < 1.2; t += 1 / 30) {
      motion.advance(t);
      final menu = plainOf(motion.rootBlob.rrect);
      final button = plainOf(motion.buttonBlob.rrect);
      final radius = motion.fusionRadius;
      final shapes = MenuFusion().silhouette(menu, button, radius).path;
      final drawn = motion.silhouette!.path;
      final expected = motion.fused
          ? MenuFusion().outline(menu, button, radius)!.path
          : unionOutline([menu, button]).path;
      expect(shapes.getBounds(), drawn.getBounds(), reason: 'at $t');
      final box = drawn.getBounds().inflate(2);
      for (var x = box.left; x <= box.right; x += box.width / 24) {
        for (var y = box.top; y <= box.bottom; y += box.height / 48) {
          final at = Offset(x, y);
          expect(shapes.contains(at), drawn.contains(at), reason: '$at');
          expect(shapes.contains(at), expected.contains(at), reason: '$at');
        }
      }
      if (motion.fused) {
        fused++;
      } else {
        plain++;
      }
    }
    expect(fused, greaterThan(3));
    expect(plain, greaterThan(3));
  });
}
