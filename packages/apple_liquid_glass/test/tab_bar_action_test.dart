import 'dart:async';
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _red = Color(0xFFD70015);
const _yellow = Color(0xFFFFE600);
const _white = Color(0xFFFFFFFF);
const _black = Color(0xFF000000);
const _iconKey = Key('icon');

// What an action's icon and, in a sidebar, its title are drawn in.
Color? _iconColor(WidgetTester tester) =>
    IconTheme.of(tester.element(find.byKey(_iconKey))).color;

Color? _titleColor(WidgetTester tester) =>
    tester.renderObject<RenderParagraph>(find.text('Send')).text.style?.color;

Future<Color> _pixel(WidgetTester tester, Offset at) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('shot')),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = (await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    ))!;
    final i = (at.dy.round() * image.width + at.dx.round()) * 4;
    image.dispose();
    return Color.fromARGB(
      data.getUint8(i + 3),
      data.getUint8(i),
      data.getUint8(i + 1),
      data.getUint8(i + 2),
    );
  }))!;
}

const _icon = SizedBox.square(key: _iconKey, dimension: 24);

GlassTabBarAction _prominent({
  Color? tint = _red,
  VoidCallback? onPressed = _nothing,
  MotionSource? zoomSource,
}) => GlassTabBarAction.prominent(
  icon: _icon,
  semanticLabel: 'Send',
  tint: tint,
  zoomSource: zoomSource,
  onPressed: onPressed,
);

GlassTabBarAction _plain({VoidCallback? onPressed = _nothing}) =>
    GlassTabBarAction(
      icon: _icon,
      semanticLabel: 'Send',
      onPressed: onPressed,
    );

void _nothing() {}

Future<void> _pump(
  WidgetTester tester,
  GlassTestWindow window,
  GlassTabBarAction action, {
  Brightness brightness = Brightness.light,
  TextDirection direction = TextDirection.ltr,
  GlassTabSidebarStyle? sidebarStyle,
  GlassTabSidebarRowBuilder? sidebarRowBuilder,
}) async {
  window.apply(tester);
  await tester.pumpWidget(
    RepaintBoundary(
      key: const Key('shot'),
      child: GlassTestApp(
        traits: GlassTraitsOverrideData(brightness: brightness),
        textDirection: direction,
        home: GlassTabScaffold(
          action: action,
          sidebarStyle: sidebarStyle,
          sidebarRowBuilder: sidebarRowBuilder,
          tabs: [
            for (final id in ['One', 'Two'])
              GlassTab(
                id: id,
                icon: const SizedBox.square(dimension: 24),
                label: Text(id),
                builder: (context) => ColoredBox(
                  color: brightness == Brightness.light ? _white : _black,
                ),
              ),
          ],
        ),
      ),
    ),
  );
  await tester.settleMotion();
}

Matcher _near(Color color, [double tolerance = 0.03]) => predicate<Color>(
  (drawn) =>
      (drawn.r - color.r).abs() < tolerance &&
      (drawn.g - color.g).abs() < tolerance &&
      (drawn.b - color.b).abs() < tolerance,
  'is near $color',
);

void main() {
  group("a scaffold's prominent action stands on its tint, its content in the "
      'color that reads on it', () {
    for (final (name, window) in [
      ('in the circle beside the tabs', GlassTestWindows.iPhone),
      ('in the row of the sidebar', GlassTestWindows.iPadFull),
    ]) {
      for (final brightness in Brightness.values) {
        for (final direction in TextDirection.values) {
          testWidgets('$name, ${brightness.name} ${direction.name}', (
            tester,
          ) async {
            for (final (tint, content) in [(_red, _white), (_yellow, _black)]) {
              await _pump(
                tester,
                window,
                _prominent(tint: tint),
                brightness: brightness,
                direction: direction,
              );
              final icon = tester.getCenter(find.byKey(_iconKey));
              expect(await _pixel(tester, icon), _near(tint));
              expect(_iconColor(tester), content);
              if (window == GlassTestWindows.iPadFull) {
                expect(_titleColor(tester), content);
                final row = tester.getRect(
                  find.ancestor(
                    of: find.byKey(_iconKey),
                    matching: find.byType(GlassTabSidebarRow),
                  ),
                );
                for (final x in [row.left + 8, row.right - 8]) {
                  expect(
                    await _pixel(tester, Offset(x, row.center.dy)),
                    _near(tint),
                  );
                }
              }
            }
          });
        }
      }
    }
  });

  testWidgets('without a tint a prominent action takes the primary color', (
    tester,
  ) async {
    for (final window in [GlassTestWindows.iPhone, GlassTestWindows.iPadFull]) {
      await _pump(tester, window, _prominent(tint: null));
      final icon = find.byKey(_iconKey);
      expect(
        await _pixel(tester, tester.getCenter(icon)),
        _near(GlassTheme.tintOf(tester.element(icon))),
      );
    }
  });

  testWidgets('a prominent action keeps its tint in the rail, where its row is '
      'a circle', (tester) async {
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('shot'),
        child: GlassTestApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: GlassTabLayout.defaultRailWidth,
              child: GlassTabSidebar(
                destinations: const [
                  GlassTabDestination(
                    icon: SizedBox.square(dimension: 24),
                    label: Text('One'),
                  ),
                ],
                selectedIndex: 0,
                onDestinationSelected: (_) {},
                action: _prominent(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final row = tester.getRect(
      find.ancestor(
        of: find.byKey(_iconKey),
        matching: find.byType(GlassTabSidebarRow),
      ),
    );
    expect(row.size, const Size.square(44));
    expect(await _pixel(tester, row.center), _near(_red));
    expect(
      await _pixel(tester, row.topLeft + const Offset(1, 1)),
      isNot(_near(_red)),
    );
  });

  testWidgets('a disabled action dims its content in the circle and in the '
      'row alike, a prominent one on gray', (tester) async {
    for (final window in [GlassTestWindows.iPhone, GlassTestWindows.iPadFull]) {
      for (final (action, fill) in [
        (_plain(onPressed: null), null),
        (_prominent(onPressed: null), GlassColors.systemGray4),
      ]) {
        await _pump(tester, window, action);
        final icon = find.byKey(_iconKey);
        final context = tester.element(icon);
        final dimmed = GlassTheme.colorsOf(context).tertiaryLabel;
        expect(_iconColor(tester), dimmed);
        if (window == GlassTestWindows.iPadFull) {
          expect(_titleColor(tester), dimmed);
        }
        if (fill != null) {
          expect(
            await _pixel(tester, tester.getCenter(icon)),
            _near(GlassDynamicColor.resolve(fill, context)),
          );
        }
      }
    }
  });

  testWidgets("a press shows on a prominent action's pill", (tester) async {
    await _pump(tester, GlassTestWindows.iPadFull, _prominent());
    final center = tester.getCenter(find.byKey(_iconKey));
    final rest = await _pixel(tester, center);
    final finger = await tester.startGesture(center);
    await tester.settleMotion();
    final pressed = await _pixel(tester, center);
    expect(
      pressed,
      _near(Color.alphaBlend(_white.withValues(alpha: 0.25), rest)),
    );
    await finger.up();
    await tester.settleMotion();
    expect(await _pixel(tester, center), rest);
  });

  testWidgets("the sidebar's colors leave a prominent action's row readable, "
      "and a row's own style colors it", (tester) async {
    const gray = Color(0xFF808080);
    final sidebarStyle = GlassTabSidebar.styleFrom(
      foregroundColor: gray,
      iconColor: gray,
    );
    await _pump(
      tester,
      GlassTestWindows.iPadFull,
      _prominent(),
      sidebarStyle: sidebarStyle,
    );
    expect(_iconColor(tester), _white);
    expect(_titleColor(tester), _white);

    await _pump(
      tester,
      GlassTestWindows.iPadFull,
      _prominent(),
      sidebarStyle: sidebarStyle,
      sidebarRowBuilder: (context, details) => GlassTabSidebarRow(
        details: details,
        style: details.action == null
            ? null
            : GlassTabSidebar.styleFrom(
                foregroundColor: _yellow,
                iconColor: _yellow,
              ),
      ),
    );
    expect(_iconColor(tester), _yellow);
    expect(_titleColor(tester), _yellow);
  });

  testWidgets('a row builder gets the action of the row, and null for a tab', (
    tester,
  ) async {
    final action = _prominent();
    final seen = <int?, GlassTabBarAction?>{};
    await _pump(
      tester,
      GlassTestWindows.iPadFull,
      action,
      sidebarRowBuilder: (context, details) {
        seen[details.index] = details.action;
        return GlassTabSidebarRow(details: details);
      },
    );
    expect(seen, {0: null, 1: null, null: action});
  });

  for (final (name, window, direction) in [
    ('the circle', GlassTestWindows.iPhone, TextDirection.ltr),
    ('the circle', GlassTestWindows.iPhone, TextDirection.rtl),
    ('the row of the sidebar', GlassTestWindows.iPadFull, TextDirection.ltr),
    ('the row of the sidebar', GlassTestWindows.iPadFull, TextDirection.rtl),
  ]) {
    testWidgets('a sheet and a page grow out of $name, ${direction.name}, '
        'which waits for them, and go back into it', (tester) async {
      final source = MotionSource();
      const opened = Key('opened');
      const content = ColoredBox(key: opened, color: _white);
      for (final page in [false, true]) {
        await _pump(
          tester,
          window,
          _prominent(
            zoomSource: source,
            onPressed: () {
              final context = tester.element(find.byType(GlassTabScaffold));
              if (page) {
                Navigator.of(context).push(
                  GlassPageRoute<void>(
                    source: source,
                    builder: (_) => content,
                  ),
                );
              } else {
                unawaited(
                  showGlassSheet<void>(
                    context: context,
                    source: source,
                    builder: (_) => const SizedBox.expand(child: content),
                  ),
                );
              }
            },
          ),
          direction: direction,
        );
        final body = tester.getRect(
          window == GlassTestWindows.iPadFull
              ? find.byType(GlassTabSidebarRow).last
              : find.byType(RawGlassButton).last,
        );
        expect(source.geometry!.rect, body);
        expect(
          source.geometry!.borderRadius,
          BorderRadius.circular(body.height / 2),
        );
        final icon = tester.getCenter(find.byKey(_iconKey));
        expect(await _pixel(tester, icon), _near(_red));

        await tester.tapAt(icon);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        expect(source.isHidden, isTrue);
        expect(
          await _pixel(tester, body.topCenter + const Offset(0, 8)),
          _near(_red, 0.25),
        );
        final first = tester.getRect(find.byKey(opened));
        await tester.settleMotion();
        final there = tester.getRect(find.byKey(opened));
        // As its content lies in it, which may stand out at a side there.
        bool isBy(Rect rect) =>
            (rect.center - body.center).distance <
            (there.center - body.center).distance / 3;
        expect(isBy(first), isTrue, reason: '$first out of $body');

        Navigator.of(tester.element(find.byKey(opened))).pop();
        await tester.pump();
        var last = there;
        while (find.byKey(opened).evaluate().isNotEmpty) {
          last = tester.getRect(find.byKey(opened));
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(isBy(last), isTrue, reason: '$last into $body');
        await tester.settleMotion();
        expect(source.isHidden, isFalse);
        expect(await _pixel(tester, icon), _near(_red));
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets('an action keeps its button, its focus and its press as its '
      'source comes and goes', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    for (final window in [GlassTestWindows.iPhone, GlassTestWindows.iPadFull]) {
      GlassTabBarAction action(MotionSource? source) => GlassTabBarAction(
        icon: _icon,
        semanticLabel: 'Send',
        zoomSource: source,
        focusNode: focus,
        onPressed: _nothing,
      );
      await _pump(tester, window, action(null));
      State state() => tester.state(
        find.ancestor(
          of: find.byKey(_iconKey),
          matching: find.byType(RawGlassButton),
        ),
      );
      final before = state();
      focus.requestFocus();
      await tester.pump();
      for (final source in [MotionSource(), null]) {
        await _pump(tester, window, action(source));
        expect(state(), same(before), reason: '$window $source');
        expect(focus.hasPrimaryFocus, isTrue);
      }
      await tester.pumpWidget(const SizedBox());
    }
  });
}
