import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Half a second of even way in, a fifth out.
const _even = TimingCurve.linear(duration: 0.5);
const _quick = TimingCurve.linear(duration: 0.2);

/// From the trailing side and above, clear all the way.
const _drop = ContentTransition.pose(
  insert: MotionPose(offset: Offset(40, -200)),
);
const _sink = ContentTransition.pose(insert: MotionPose(offset: Offset(0, 90)));

const _motion = GlassPresentationMotionStyle(
  open: _even,
  close: _quick,
  transition: _drop,
);

late BuildContext _page;

Future<void> _pump(
  WidgetTester tester, {
  GlassStyle<Object>? theme,
  TextDirection direction = TextDirection.ltr,
  bool reduceMotion = false,
}) => tester.pumpWidget(
  MediaQuery(
    data: MediaQueryData.fromView(
      tester.view,
    ).copyWith(disableAnimations: reduceMotion),
    child: GlassTestApp(
      key: UniqueKey(),
      theme: GlassThemeData(styles: [?theme]),
      home: Directionality(
        textDirection: direction,
        child: GlassToaster(
          child: Builder(
            builder: (context) {
              _page = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    ),
  ),
);

typedef _Shown = ({
  void Function(GlassPresentationMotionStyle? motion) show,
  GlassStyle<Object> Function(GlassPresentationMotionStyle motion) style,
});

final Map<String, _Shown> _shown = {
  'an alert': (
    show: (motion) => unawaited(
      showGlassAlert<bool>(
        context: _page,
        title: const Text('Body'),
        actions: const [GlassAlertCancel(child: Text('OK'))],
        style: motion == null ? null : GlassAlertStyle(motion: motion),
      ),
    ),
    style: (motion) => GlassAlertStyle(motion: motion),
  ),
  'a popover': (
    show: (motion) => unawaited(
      showGlassPopover<void>(
        context: _page,
        anchor: const GlassAnchor.rect(Rect.fromLTWH(380, 380, 40, 40)),
        adaptation: GlassPopoverAdaptation.none,
        style: motion == null ? null : GlassPopoverStyle(motion: motion),
        builder: (_) => const Padding(
          padding: EdgeInsets.all(30),
          child: Text('Body'),
        ),
      ),
    ),
    style: (motion) => GlassPopoverStyle(motion: motion),
  ),
};

final _body = find.text('Body');

Offset _at(WidgetTester tester) => tester.getCenter(_body);

Future<void> _run(WidgetTester tester, double seconds) async {
  final step = glassPumpStep.inMicroseconds / Duration.microsecondsPerSecond;
  for (var i = 0; i < (seconds / step).round(); i++) {
    await tester.pump(glassPumpStep);
  }
}

void _dismiss() => Navigator.of(_page, rootNavigator: true).pop();

Matcher _near(Offset offset) => offsetMoreOrLessEquals(offset, epsilon: 16);

void main() {
  for (final MapEntry(key: name, value: (:show, :style)) in _shown.entries) {
    testWidgets('$name comes in by its transition on its open animation, and '
        'leaves the same way on its close animation', (tester) async {
      await _pump(tester);
      show(_motion);
      await tester.pump();
      await tester.pump(glassPumpStep);
      final start = _at(tester);
      await _run(tester, 0.2);
      final half = _at(tester);
      await tester.settleMotion();
      final rest = _at(tester);
      expect(start - rest, _near(const Offset(40, -200)));
      expect(half - rest, _near(const Offset(20, -100)));

      _dismiss();
      await _run(tester, 0.1);
      expect(
        _at(tester) - rest,
        offsetMoreOrLessEquals(const Offset(20, -100), epsilon: 24),
      );
      await _run(tester, 0.2);
      expect(_body, findsNothing);
    });

    testWidgets("$name's transition goes with the reading direction", (
      tester,
    ) async {
      await _pump(tester, direction: TextDirection.rtl);
      show(_motion);
      await tester.pump();
      await tester.pump(glassPumpStep);
      final start = _at(tester);
      await tester.settleMotion();
      expect(start - _at(tester), _near(const Offset(-40, -200)));
    });

    testWidgets('under Reduce Motion $name fades in its place', (tester) async {
      await _pump(tester, reduceMotion: true);
      show(_motion);
      await tester.pump();
      await tester.pump(glassPumpStep);
      final start = _at(tester);
      final fade = tester
          .widgetList<MotionTransition>(
            find.ancestor(of: _body, matching: find.byType(MotionTransition)),
          )
          .map((transition) => transition.opacity?.value ?? 1)
          .reduce((a, b) => a * b);
      expect(fade, lessThan(0.5));
      await tester.settleMotion();
      expect(_at(tester), start);
    });

    testWidgets("$name's motion is its own, then the theme's, field by field", (
      tester,
    ) async {
      Future<Offset> came(
        GlassPresentationMotionStyle? theme,
        GlassPresentationMotionStyle? own,
      ) async {
        await _pump(tester, theme: theme == null ? null : style(theme));
        show(own);
        await tester.pump();
        await _run(tester, 0.05);
        final start = _at(tester);
        await tester.settleMotion();
        final by = start - _at(tester);
        _dismiss();
        await tester.settleMotion();
        return by;
      }

      final native = await came(null, null);
      expect(native.dx.abs(), lessThan(16));
      expect(await came(_motion, null), _near(const Offset(36, -180)));
      expect(
        await came(_motion, const GlassPresentationMotionStyle(open: _quick)),
        _near(const Offset(30, -150)),
      );
      expect(
        await came(
          _motion,
          const GlassPresentationMotionStyle(transition: _sink),
        ),
        _near(const Offset(0, 81)),
      );
    });
  }

  testWidgets("toasts come and go by the theme's motion, and make room on its "
      'open animation', (tester) async {
    await _pump(tester, theme: const GlassToastStyle(motion: _motion));
    late GlassToastEntry entry;
    void show(String text) => entry = showGlassToast(
      context: _page,
      toast: GlassToast(title: Text(text)),
      duration: null,
    );

    show('Body');
    await tester.pump();
    await _run(tester, 0.2);
    final half = _at(tester);
    await tester.settleMotion();
    final rest = _at(tester);
    expect(
      half - rest,
      offsetMoreOrLessEquals(const Offset(24, -120), epsilon: 24),
    );
    final first = entry;

    show('Newer');
    await tester.pump();
    await _run(tester, 0.2);
    final made = _at(tester).dy - rest.dy;
    await tester.settleMotion();
    final room = _at(tester).dy - rest.dy;
    expect(made / room, inExclusiveRange(0.3, 0.6));

    final standing = _at(tester);
    first.dismiss();
    await tester.pump();
    await _run(tester, 0.1);
    expect(
      _at(tester) - standing,
      offsetMoreOrLessEquals(const Offset(20, -100), epsilon: 26),
    );
    await _run(tester, 0.2);
    expect(_body, findsNothing);
  });

  testWidgets('under Reduce Motion a toast with a motion of its own fades in '
      'its place', (tester) async {
    await _pump(
      tester,
      theme: const GlassToastStyle(motion: _motion),
      reduceMotion: true,
    );
    showGlassToast(
      context: _page,
      toast: const GlassToast(title: Text('Body')),
      duration: null,
    );
    await tester.pump();
    await tester.pump(glassPumpStep);
    final start = _at(tester);
    await tester.settleMotion();
    expect(_at(tester), start);
  });
}
