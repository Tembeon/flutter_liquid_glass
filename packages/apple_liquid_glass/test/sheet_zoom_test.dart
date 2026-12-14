import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _card = Key('card');
const _sheet = Key('content');
const _cardRect = Rect.fromLTWH(121, 300, 160, 100);

// Each case runs on flat glass and on the liquid renderer.
GlassRenderer _renderer = const FlatGlassRenderer();

Widget _app(
  MotionSource link,
  void Function(BuildContext context) onPresent, {
  bool reduceMotion = false,
}) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
    child: GlassScope(renderer: _renderer, child: child!),
  ),
  home: Builder(
    builder: (context) => ColoredBox(
      color: const Color(0xFFF2F2F7),
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: _cardRect,
            child: GestureDetector(
              onTap: () => onPresent(context),
              child: GlassZoomSource(
                source: link,
                borderRadius: 16,
                child: const SizedBox(
                  key: _card,
                  child: ColoredBox(color: Color(0xFF3478F6)),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(402, 874) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  tester.view.viewPadding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
}

Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void _show(BuildContext context, MotionSource? link) => showGlassSheet<void>(
  context,
  source: link,
  detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
  builder: (context) => const ColoredBox(
    key: _sheet,
    color: Color(0xFFFFFFFF),
    child: SizedBox.expand(),
  ),
);

// The sheet's content and the source's look drawn over it.
Rect _drawn(WidgetTester tester) => tester.getRect(find.byKey(_sheet));
Finder get _look => find.byKey(_card).last;

void main() {
  for (final renderer in const [FlatGlassRenderer(), LiquidGlassRenderer()]) {
    group('${renderer.runtimeType}', () {
      setUp(() => _renderer = renderer);
      _cases();
    });
  }
}

void _cases() {
  setUp(MotionClock.debugReset);

  Future<Rect> rest(WidgetTester tester) async {
    await tester.pumpWidget(_app(MotionSource(), (c) => _show(c, null)));
    await tester.tap(find.byKey(_card));
    await _frames(tester, 90);
    final rect = _drawn(tester);
    Navigator.of(tester.element(find.byKey(_sheet))).pop();
    await _frames(tester, 90);
    await tester.pumpWidget(const SizedBox());
    MotionClock.debugReset();
    return rect;
  }

  testWidgets('the sheet grows out of its source into its detent, the '
      'source hidden meanwhile and its look over the sheet at the start', (
    tester,
  ) async {
    _phone(tester);
    final resting = await rest(tester);
    final link = MotionSource();
    await tester.pumpWidget(_app(link, (c) => _show(c, link)));
    await tester.tap(find.byKey(_card));
    await tester.pump();
    final first = _drawn(tester);
    expect(first.left, moreOrLessEquals(_cardRect.left, epsilon: 0.5));
    expect(first.top, moreOrLessEquals(_cardRect.top, epsilon: 0.5));
    expect(first.width, moreOrLessEquals(_cardRect.width, epsilon: 0.5));
    expect(link.isHidden, isTrue);
    final look = tester.getRect(_look);
    expect(look.topLeft, offsetMoreOrLessEquals(_cardRect.topLeft));
    expect(look.width, moreOrLessEquals(_cardRect.width, epsilon: 0.5));
    expect(tester.renderObject(_look), paints..rect());
    await _frames(tester, 8);
    final growing = _drawn(tester);
    expect(growing.width, greaterThan(_cardRect.width + 1));
    expect(growing.width, lessThan(resting.width));
    await _frames(tester, 90);
    expect(_drawn(tester), rectMoreOrLessEquals(resting, epsilon: 0.01));
    expect(tester.renderObject(_look), paintsNothing);
    expect(link.isHidden, isTrue);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('dismissed, it zooms back into its source, which shows again', (
    tester,
  ) async {
    _phone(tester);
    final resting = await rest(tester);
    final link = MotionSource();
    await tester.pumpWidget(_app(link, (c) => _show(c, link)));
    await tester.tap(find.byKey(_card));
    await _frames(tester, 90);
    Navigator.of(tester.element(find.byKey(_sheet))).pop();
    await _frames(tester, 6);
    final shrinking = _drawn(tester);
    expect(shrinking.width, lessThan(resting.width - 20));
    expect(shrinking.width, greaterThan(_cardRect.width));
    expect(link.isHidden, isTrue);
    await _frames(tester, 90);
    expect(find.byKey(_sheet), findsNothing);
    expect(link.isHidden, isFalse);
    expect(tester.getRect(find.byKey(_card)), _cardRect);
  });

  testWidgets('a drag that dismisses it zooms it into its source from where '
      'the finger let go', (tester) async {
    _phone(tester);
    final link = MotionSource();
    await tester.pumpWidget(_app(link, (c) => _show(c, link)));
    await tester.tap(find.byKey(_card));
    await _frames(tester, 90);
    final resting = _drawn(tester);
    final gesture = await tester.startGesture(
      resting.topCenter + const Offset(0, 20),
    );
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final dragged = _drawn(tester);
    expect(dragged.top, greaterThan(resting.top + 100));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 16));
    final released = _drawn(tester);
    expect((released.top - dragged.top).abs(), lessThan(40));
    await _frames(tester, 5);
    final shrinking = _drawn(tester);
    expect(shrinking.width, lessThan(dragged.width - 20));
    expect(shrinking.width, greaterThan(_cardRect.width));
    expect(link.isHidden, isTrue);
    await _frames(tester, 90);
    expect(find.byKey(_sheet), findsNothing);
    expect(link.isHidden, isFalse);
  });

  testWidgets('under Reduce Motion it slides in and out, the source showing', (
    tester,
  ) async {
    _phone(tester);
    final resting = await rest(tester);
    final link = MotionSource();
    await tester.pumpWidget(
      _app(link, (c) => _show(c, link), reduceMotion: true),
    );
    await tester.tap(find.byKey(_card));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(_drawn(tester).width, resting.width);
    expect(link.isHidden, isFalse);
    expect(tester.renderObject(_look), paintsNothing);
    await _frames(tester, 90);
    expect(_drawn(tester), rectMoreOrLessEquals(resting, epsilon: 0.01));
    Navigator.of(tester.element(find.byKey(_sheet))).pop();
    await _frames(tester, 4);
    expect(_drawn(tester).width, resting.width);
    await _frames(tester, 90);
    expect(find.byKey(_sheet), findsNothing);
  });
}
