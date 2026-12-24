import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _native = Color(0x33000000);
const _scheme = Color(0x66201040);
const _themed = Color(0x80104020);
const _own = Color(0x40402010);

/// The color that lies over the page now, the fade included: the dim's fill
/// under the opacity that fades it.
Color _dim(WidgetTester tester) {
  final fades = find.byWidgetPredicate(
    (widget) =>
        widget is MotionTransition &&
        widget.opacity != null &&
        widget.child is! Row,
  );
  for (final element in fades.evaluate()) {
    final fills = find.descendant(
      of: find.byElementPredicate((e) => identical(e, element)),
      matching: find.byType(ColoredBox),
    );
    if (fills.evaluate().isEmpty) continue;
    final box = tester.widget<ColoredBox>(fills.first);
    if (tester.getSize(fills.first) != const Size(800, 600)) continue;
    final opacity = (element.widget as MotionTransition).opacity!.value;
    return box.color.withValues(alpha: box.color.a * opacity);
  }
  return const Color(0x00000000);
}

Matcher _is(Color color) => isSameColorAs(color, threshold: 0.003);

late BuildContext _page;

Future<void> _pump(
  WidgetTester tester, {
  GlassThemeData theme = const GlassThemeData(),
  Brightness brightness = Brightness.light,
  Widget? child,
}) => tester.pumpWidget(
  GlassTestApp(
    theme: theme,
    traits: GlassTraitsOverrideData(brightness: brightness),
    home: Builder(
      builder: (context) {
        _page = context;
        return Center(child: child ?? const SizedBox.expand());
      },
    ),
  ),
);

GlassThemeData _schemeTheme([List<GlassStyle<Object>> styles = const []]) =>
    GlassThemeData(
      colorScheme: const GlassColorScheme(dimming: _scheme),
      styles: styles,
    );

/// Shows a presentation with a dimming color of its own, or none, and the
/// style a theme keeps for it.
typedef _Shown = ({
  Future<void> Function(WidgetTester tester, Color? own) show,
  GlassStyle<Object> themed,
});

final Map<String, _Shown> _shown = {
  'a sheet': (
    show: (tester, own) async => unawaited(
      showGlassSheet<void>(
        context: _page,
        style: own == null ? null : GlassSheetStyle(dimmingColor: own),
        builder: (_) => const SizedBox.expand(),
      ),
    ),
    themed: const GlassSheetStyle(dimmingColor: _themed),
  ),
  'an alert': (
    show: (tester, own) async => unawaited(
      showGlassAlert<bool>(
        context: _page,
        title: const Text('Delete?'),
        actions: const [GlassAlertCancel(child: Text('OK'))],
        style: own == null ? null : GlassAlertStyle(dimmingColor: own),
      ),
    ),
    themed: const GlassAlertStyle(dimmingColor: _themed),
  ),
};

void main() {
  for (final MapEntry(key: name, value: (:show, :themed)) in _shown.entries) {
    testWidgets('$name dims the page in its own color, then the one of the '
        "theme's style, then the theme's scheme, then iOS's black", (
      tester,
    ) async {
      for (final (theme, own, color) in [
        (const GlassThemeData(), null, _native),
        (_schemeTheme(), null, _scheme),
        (_schemeTheme([themed]), null, _themed),
        (_schemeTheme([themed]), _own, _own),
      ]) {
        await _pump(tester, theme: theme);
        await tester.settleMotion();
        await show(tester, own);
        await tester.settleMotion();
        expect(_dim(tester), _is(color));
        Navigator.of(_page, rootNavigator: true).pop();
        await tester.settleMotion();
      }
    });

    testWidgets("$name's dim follows a color that changes while it is up", (
      tester,
    ) async {
      const color = GlassDynamicColor.withBrightness(
        color: Color(0x66FF0000),
        darkColor: Color(0x9900FF00),
      );
      const theme = GlassThemeData(
        colorScheme: GlassColorScheme(dimming: color),
      );
      await _pump(tester, theme: theme);
      await show(tester, null);
      await tester.settleMotion();
      expect(_dim(tester), _is(const Color(0x66FF0000)));
      await _pump(tester, theme: theme, brightness: Brightness.dark);
      await tester.settleMotion();
      expect(_dim(tester), _is(const Color(0x9900FF00)));
    });
  }

  testWidgets("a context menu dims the page in its style's color, a button's "
      "menu dims nothing whatever the theme's", (tester) async {
    Future<Color> opened(GlassThemeData theme, GlassMenuStyle? style) async {
      await _pump(
        tester,
        theme: theme,
        child: GlassContextMenu(
          key: UniqueKey(),
          style: style,
          menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
          child: const SizedBox.square(
            dimension: 100,
            child: ColoredBox(color: Color(0xFF808080)),
          ),
        ),
      );
      await tester.settleMotion();
      await tester.openGlassContextMenu(find.byType(GlassContextMenu));
      await tester.settleMotion();
      expect(find.text('Copy'), findsOneWidget);
      final dim = _dim(tester);
      await tester.tapAt(const Offset(4, 4));
      await tester.settleMotion();
      return dim;
    }

    const themed = GlassMenuStyle(dimmingColor: _themed);
    expect(await opened(const GlassThemeData(), null), _is(_native));
    expect(await opened(_schemeTheme(), null), _is(_scheme));
    expect(await opened(_schemeTheme([themed]), null), _is(_themed));
    expect(
      await opened(
        _schemeTheme([themed]),
        const GlassMenuStyle(dimmingColor: _own),
      ),
      _is(_own),
    );

    await _pump(
      tester,
      theme: _schemeTheme(),
      child: GlassMenuAnchor(
        menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
        builder: (context, controller, child) =>
            GlassButton(onPressed: controller.open, child: const Text('Menu')),
      ),
    );
    await tester.tap(find.text('Menu'));
    await tester.settleMotion();
    expect(find.text('Copy'), findsOneWidget);
    expect(_dim(tester).a, 0);
  });

  testWidgets('a popover dims nothing until its style says so', (tester) async {
    Future<void> show([Color? own]) async {
      unawaited(
        showGlassPopover<void>(
          context: _page,
          anchor: const GlassAnchor.rect(Rect.fromLTWH(380, 280, 40, 40)),
          adaptation: GlassPopoverAdaptation.none,
          style: own == null ? null : GlassPopoverStyle(dimmingColor: own),
          builder: (_) => const SizedBox(width: 80, height: 60),
        ),
      );
      await tester.settleMotion();
    }

    await _pump(tester, theme: _schemeTheme());
    await tester.settleMotion();
    await show();
    expect(_dim(tester).a, 0);
    Navigator.of(_page, rootNavigator: true).pop();
    await tester.settleMotion();
    await show(_own);
    expect(_dim(tester), _is(_own));
  });

  testWidgets('a transparent dimming shows the page as it is, which still '
      'takes no touches', (tester) async {
    var taps = 0;
    await _pump(
      tester,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => taps++,
        child: const SizedBox.expand(),
      ),
    );
    unawaited(
      showGlassAlert<bool>(
        context: _page,
        title: const Text('Delete?'),
        actions: const [GlassAlertCancel(child: Text('OK'))],
        style: const GlassAlertStyle(dimmingColor: Color(0x00000000)),
      ),
    );
    await tester.settleMotion();
    expect(_dim(tester).a, 0);
    await tester.tapAt(const Offset(4, 4));
    expect(taps, 0);
  });
}
