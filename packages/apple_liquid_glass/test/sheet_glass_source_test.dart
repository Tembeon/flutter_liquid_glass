import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/motions/sheet_motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A 44 point glass button in a bottom toolbar of an iPhone 17 Pro.
const _button = Rect.fromLTWH(320, 790, 44, 44);
const _label = Key('label');
const _labelColor = Color(0xFF34C759);
const _sheet = Key('content');

// Each case runs on flat glass and on the liquid renderer.
GlassRenderer _renderer = const FlatGlassRenderer();

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(402, 874) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  tester.view.viewPadding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
}

Widget _app(
  Widget Function(BuildContext context) source, {
  Rect at = _button,
}) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => GlassScope(renderer: _renderer, child: child!),
  home: Builder(
    builder: (context) => ColoredBox(
      color: const Color(0xFFF2F2F7),
      child: Stack(
        children: [Positioned.fromRect(rect: at, child: source(context))],
      ),
    ),
  ),
);

void _show(
  BuildContext context,
  MotionSource link, {
  GlassSheetStyle? style,
  WidgetBuilder? content,
}) => showGlassSheet<void>(
  context,
  source: link,
  style: style,
  detents: const [GlassSheetDetent.medium],
  builder: (context) =>
      SizedBox.expand(key: _sheet, child: content?.call(context)),
);

Widget _glassButton(
  BuildContext context,
  MotionSource link, {
  GlassSheetStyle? style,
  WidgetBuilder? content,
}) => GlassZoomSource(
  source: link,
  child: GlassButton(
    onPressed: () => _show(context, link, style: style, content: content),
    child: const ColoredBox(
      key: _label,
      color: _labelColor,
      child: SizedBox(width: 20, height: 20),
    ),
  ),
);

SheetMotion _motion(WidgetTester tester) =>
    tester.widget<RawGlassSheet>(find.byType(RawGlassSheet)).motion;

// Whether the sheet's own glass and the glass of the liquid zoom show:
// whether any of their panels shows under every visibility above it.
({bool own, bool liquid}) _glass(WidgetTester tester) {
  bool shown(Element surface) {
    var visible = true;
    surface.visitAncestorElements((element) {
      if (element.widget case final MotionVisibility visibility) {
        visible = visible && visibility.visible.value;
      }
      return true;
    });
    return visible;
  }

  final liquid = find
      .descendant(
        of: find.byKey(const ValueKey('liquid')),
        matching: find.byType(GlassSurface),
      )
      .evaluate()
      .toSet();
  final sheet = find
      .descendant(
        of: find.byType(RawGlassSheet),
        matching: find.byType(GlassSurface),
      )
      .evaluate()
      .where(
        (e) =>
            !liquid.contains(e) &&
            (e.widget as GlassSurface).role == GlassRole.panel,
      );
  expect(liquid, isNotEmpty);
  expect(sheet, isNotEmpty);
  return (own: sheet.any(shown), liquid: liquid.any(shown));
}

Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(glassPumpStep);
  }
}

void main() {
  for (final renderer in const [FlatGlassRenderer(), LiquidGlassRenderer()]) {
    group('${renderer.runtimeType}', () {
      setUp(() => _renderer = renderer);
      _cases();
    });
  }
}

void _cases() {
  testWidgets('a glass button as a zoom source lifts under a finger as it '
      'does anywhere else', (tester) async {
    _phone(tester);
    ValueListenable<GlassFrame>? body;
    await tester.pumpWidget(
      _app(
        (context) => GlassZoomSource(
          source: MotionSource(),
          child: RawGlassButton(
            onPressed: () {},
            builder: (context, details) {
              body = details.body;
              return GlassSurface.live(
                frame: details.body,
                child: details.label,
              );
            },
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(_button.center);
    await _frames(tester, 12);
    expect(body!.value.scaleX, greaterThan(1.01));
    await gesture.up();
    await _frames(tester, 60);
  });

  testWidgets("a sheet shown from a glass button grows its glass out of the "
      "button's: the drop starts as the button's capsule, its label drawn on "
      'it, and only one glass shows at a time', (tester) async {
    _phone(tester);
    final link = MotionSource();
    await tester.pumpWidget(_app((context) => _glassButton(context, link)));
    await tester.tapAt(_button.center);
    await tester.pump();
    final liquid = _motion(tester).liquid!;
    expect(
      liquid.drop,
      RRect.fromRectAndRadius(_button, const Radius.circular(22)),
    );
    expect(liquid.source, _button);
    expect(link.isHidden, isTrue);
    expect(_glass(tester), (own: false, liquid: true));
    final content = find.byKey(const ValueKey('source content'));
    expect(tester.renderObject(content), paints..rect(color: _labelColor));
    await _frames(tester, 90);
    expect(_motion(tester).liquid, isNull);
    expect(_glass(tester), (own: true, liquid: false));
    expect(tester.renderObject(content), paintsNothing);
    expect(
      tester.renderObject(find.byKey(const ValueKey('liquid'))),
      paintsNothing,
    );
    expect(tester.binding.hasScheduledFrame, isFalse);

    Navigator.of(tester.element(find.byKey(_sheet))).pop();
    await tester.pump();
    expect(_motion(tester).liquid, isNotNull);
    expect(_glass(tester), (own: false, liquid: true));
    await _frames(tester, 120);
    expect(find.byKey(_sheet), findsNothing);
    expect(link.isHidden, isFalse);
  });

  testWidgets('a sheet dismissed from a build of its content shrinks back '
      "into the button's glass", (tester) async {
    _phone(tester);
    final link = MotionSource();
    final close = ValueNotifier(false);
    addTearDown(close.dispose);
    await tester.pumpWidget(
      _app(
        (context) => _glassButton(
          context,
          link,
          content: (context) => ValueListenableBuilder(
            valueListenable: close,
            builder: (context, closing, child) {
              if (closing) {
                PresentationHandle.of(
                  context,
                ).dismiss(DismissTrigger.programmatic);
              }
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    await tester.tapAt(_button.center);
    await _frames(tester, 90);
    expect(_motion(tester).liquid, isNull);
    close.value = true;
    await tester.pump();
    expect(_motion(tester).liquid, isNotNull);
    await _frames(tester, 120);
    expect(find.byKey(_sheet), findsNothing);
    expect(link.isHidden, isFalse);
  });

  testWidgets('a glass button on a larger source, as on a card, leaves the '
      'source a card', (tester) async {
    _phone(tester);
    final link = MotionSource();
    await tester.pumpWidget(
      _app(
        at: const Rect.fromLTWH(121, 300, 160, 100),
        (context) => GlassZoomSource(
          source: link,
          borderRadius: 16,
          child: Stack(
            children: [
              const Positioned.fill(
                child: ColoredBox(color: Color(0xFF3478F6)),
              ),
              Positioned(
                right: 8,
                top: 8,
                width: 44,
                height: 44,
                child: GlassButton(
                  onPressed: () => _show(context, link),
                  child: const SizedBox(key: _label, width: 20, height: 20),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tapAt(const Offset(281 - 8 - 22, 300 + 8 + 22));
    await tester.pump();
    expect(_motion(tester).liquid, isNull);
    expect(_motion(tester).zoom, isNotNull);
    expect(find.byKey(const ValueKey('liquid')), findsNothing);
    await _frames(tester, 90);
  });

  testWidgets('a flat source, a plain button and a sheet of a background of '
      "the app's own zoom as a card", (tester) async {
    _phone(tester);
    Future<void> expectCard(Widget Function(BuildContext) source) async {
      await tester.pumpWidget(_app(source));
      await tester.tapAt(_button.center);
      await tester.pump();
      expect(_motion(tester).liquid, isNull);
      expect(_motion(tester).zoom, isNotNull);
      if (find.byKey(const ValueKey('liquid')).evaluate().isNotEmpty) {
        expect(_glass(tester), (own: true, liquid: false));
      }
      await _frames(tester, 90);
      Navigator.of(tester.element(find.byKey(_sheet))).pop();
      await _frames(tester, 120);
      await tester.pumpWidget(const SizedBox());
      MotionClock.debugReset();
    }

    final link = MotionSource();
    await expectCard(
      (context) => GlassZoomSource(
        source: link,
        child: GestureDetector(
          onTap: () => _show(context, link),
          child: const ColoredBox(
            key: _label,
            color: Color(0xFF3478F6),
          ),
        ),
      ),
    );
    await expectCard(
      (context) => GlassZoomSource(
        source: link,
        child: GlassButton.plain(
          onPressed: () => _show(context, link),
          child: const SizedBox(key: _label, width: 20, height: 20),
        ),
      ),
    );
    await expectCard(
      (context) => _glassButton(
        context,
        link,
        style: GlassSheetStyle(
          backgroundBuilder: (context, details) =>
              const ColoredBox(color: Color(0xFFFFFFFF)),
        ),
      ),
    );
  });
}
