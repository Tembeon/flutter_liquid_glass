import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/tab_bar.dart' show dragContentUp;

const _names = ['Today', 'Garden', 'Journal'];

// The glyphs stand at the middle of the bar.
final _metrics = GlassTabBarMetrics.compact.copyWith(glyphCenter: 31);

// What a bar of an app's own shows of its frames, drawn without any glass.
class const _Box(
  final ValueListenable<GlassFrame> frame, {
  super.key,
  final Widget child = const SizedBox.expand(),
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => child;

  Rect inBox(WidgetTester tester) {
    final box = tester.getRect(find.byWidget(this));
    return frame.value.rect?.shift(box.topLeft) ?? box;
  }
}

class const _Player() extends StatefulWidget {
  @override
  State<_Player> createState() => _PlayerState();
}

class _PlayerState() extends State<_Player> {
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

class const _App({
  required final _Log log,
  final GlassTabBarMinimizeBehavior behavior =
      GlassTabBarMinimizeBehavior.onScrollDown,
  final bool circle = false,
  final bool player = false,
  final TextDirection direction = TextDirection.ltr,
}) extends StatefulWidget {
  @override
  State<_App> createState() => _AppState();
}

final class _Log() {
  final selected = <int>[];
  final reselected = <int>[];
  final groups = <bool>[];
  final expanded = <bool>[];
  final items = <int, GlassSelectorItemDetails>{};
  final copies = <int, GlassSelectorItemDetails>{};
  GlassSelectorDetails? bar;
  GlassTabBarTrailingDetails? trailing;
  GlassTabBarAccessoryDetails? accessory;
  int builds = 0;
}

class _AppState() extends State<_App> {
  var _tab = 0;

  Widget _bar(BuildContext context) {
    final log = widget.log;
    return RawGlassTabBar(
      itemCount: _names.length,
      selectedIndex: _tab,
      onChanged: (index) {
        log.selected.add(index);
        setState(() => _tab = index);
      },
      onReselected: log.reselected.add,
      itemLabels: _names,
      metrics: _metrics,
      minimizeBehavior: widget.behavior,
      scroll: GlassContentScroll.maybeFollowedOf(context),
      statusBarTaps: GlassContentScroll.maybeStatusBarTapsOf(context),
      itemBuilder: (context, item) {
        log.builds++;
        (item.isCopy ? log.copies : log.items)[item.index] = item;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: SizedBox.square(
            key: ValueKey((_names[item.index], copy: item.isCopy)),
            dimension: 24,
          ),
        );
      },
      builder: (context, details) {
        log
          ..builds += 1
          ..bar = details;
        return _Box(
          details.body,
          key: const Key('bar'),
          child: details.items(),
        );
      },
      trailingBuilder: widget.circle
          ? (context, details) {
              log
                ..builds += 1
                ..trailing = details;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => log.expanded.add(details.expand()),
                child: const SizedBox.expand(key: Key('circle')),
              );
            }
          : null,
      accessory: widget.player ? const _Player() : null,
      accessoryBuilder: widget.player
          ? (context, details) {
              log
                ..builds += 1
                ..accessory = details;
              return _Box(
                details.frame,
                key: const Key('accessory'),
                child: details.child,
              );
            }
          : null,
      groupBuilder: (context, details) {
        log.groups.add(details.hasTrailing);
        return details.child;
      },
    );
  }

  @override
  Widget build(BuildContext context) => GlassTestApp(
    home: Directionality(
      textDirection: widget.direction,
      child: GlassFloatingTabBar.custom(
        height: RawGlassTabBar.heightOf(_metrics, accessory: widget.player),
        bar: Builder(builder: _bar),
        child: GlassContentScroll(
          child: ListView(
            children: [
              for (var r = 0; r < 60; r++)
                SizedBox(key: ValueKey(r), height: 50),
            ],
          ),
        ),
      ),
    ),
  );
}

Finder _tab(String name, {bool copy = false}) =>
    find.byKey(ValueKey((name, copy: copy)), skipOffstage: !copy);

Rect _rectOf(WidgetTester tester, String key) =>
    tester.widget<_Box>(find.byKey(Key(key))).inBox(tester);

Future<void> _pump(
  WidgetTester tester,
  _App app, {
  Size size = const Size(402, 874),
}) async {
  tester.view
    ..devicePixelRatio = 3
    ..physicalSize = size * 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
}

void main() {
  late _Log log;
  setUp(() => log = _Log());

  testWidgets('a bar of an app minimizes into its circle and a tap on it '
      'expands it, selecting nothing', (tester) async {
    await _pump(tester, _App(log: log));
    final bar = _rectOf(tester, 'bar');
    expect(bar.height, 62);

    await tester.tapAt(
      tester.getCenter(_tab('Garden')),
    );
    await tester.settleMotion();
    expect(log.selected, [1]);

    await dragContentUp(tester, 300);
    final circle = _rectOf(tester, 'bar');
    expect(circle.size, const Size.square(48));
    expect(log.items[1]!.minimized.value, 1);
    expect(log.copies[1]!.minimized.value, 1);
    expect(log.bar!.minimized.value, 1);
    expect(log.bar!.lens.value.drawnOpacity, 0);
    expect(
      tester.getCenter(_tab('Garden', copy: true)),
      offsetMoreOrLessEquals(circle.center),
    );

    await tester.tapAt(circle.center);
    await tester.settleMotion();
    expect(_rectOf(tester, 'bar'), bar);
    expect(log.items[1]!.minimized.value, 0);
    expect(log.selected, [1]);
    expect(log.reselected, isEmpty);
  });

  testWidgets('its frames build none of it again', (tester) async {
    await _pump(tester, _App(log: log, circle: true, player: true));
    await tester.settleMotion();
    final gesture = await tester.startGesture(const Offset(201, 400));
    await gesture.moveBy(const Offset(0, -200));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -200));
    await tester.pump();
    log.builds = 0;
    final places = <Rect>{};
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      places.add(_rectOf(tester, 'bar'));
    }
    expect(places.length, greaterThan(5));
    expect(log.builds, 0);
    await gesture.up();
    await tester.settleMotion();
  });

  testWidgets('the circle beside it shrinks with it, and expands it', (
    tester,
  ) async {
    await _pump(tester, _App(log: log, circle: true));
    final circle = find.byKey(const Key('circle'));
    final bar = _rectOf(tester, 'bar');
    expect(tester.getRect(circle), const Rect.fromLTRB(319, 791, 381, 853));
    expect(bar.left, 21);
    expect(bar.right, lessThanOrEqualTo(311));
    await tester.tapAt(tester.getCenter(circle));
    expect(log.expanded, [false]);

    await dragContentUp(tester, 300);
    expect(log.trailing!.minimized.value, 1);
    expect(tester.getSize(circle), const Size.square(48));
    expect(
      tester.getRect(circle).center.dy,
      _rectOf(tester, 'bar').center.dy,
    );
    await tester.tapAt(tester.getCenter(circle));
    await tester.settleMotion();
    expect(log.expanded, [false, true]);
    expect(_rectOf(tester, 'bar'), bar);
  });

  testWidgets('a circle that comes and goes leaves the tabs their state, and '
      'the group hears of it until it has gone', (tester) async {
    const still = GlassTabBarMinimizeBehavior.never;
    await _pump(tester, _App(log: log, behavior: still));
    final tabs = tester.state(find.byType(RawGlassSelector));
    expect(log.groups.last, isFalse);

    await _pump(tester, _App(log: log, behavior: still, circle: true));
    final circle = find.byKey(const Key('circle'));
    final entering = tester.getTopLeft(circle);
    await tester.settleMotion();
    expect(tester.getTopLeft(circle).dx, lessThan(entering.dx));
    expect(tester.state(find.byType(RawGlassSelector)), same(tabs));
    expect(log.groups.last, isTrue);

    await _pump(tester, _App(log: log, behavior: still));
    expect(circle, findsOneWidget);
    expect(log.groups.last, isTrue);
    await tester.settleMotion();
    expect(circle, findsNothing);
    expect(log.groups.last, isFalse);
    expect(tester.state(find.byType(RawGlassSelector)), same(tabs));
  });

  testWidgets('an accessory goes beside the circle, its content ahead of its '
      'glass, and keeps its state', (tester) async {
    await _pump(tester, _App(log: log, player: true));
    final state = tester.state(find.byType(_Player));
    final above = _rectOf(tester, 'accessory');
    final bar = _rectOf(tester, 'bar');
    expect(above.bottom, lessThan(bar.top));
    expect(above.width, 360);
    final details = log.accessory!;
    expect(details.place.value, details.frame.value.rect);
    expect(details.placement.value, GlassTabAccessoryPlacement.expanded);

    final gesture = await tester.startGesture(const Offset(201, 400));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, -30));
      await tester.pump(const Duration(milliseconds: 8));
    }
    expect(details.placement.value, GlassTabAccessoryPlacement.inline);
    final heads = details.place.value;
    expect(details.frame.value.rect, isNot(heads));
    await gesture.up();
    await tester.settleMotion();
    expect(details.frame.value.rect, rectMoreOrLessEquals(heads));
    final circle = _rectOf(tester, 'bar');
    final beside = _rectOf(tester, 'accessory');
    expect(beside.left, closeTo(circle.right + 14, 0.01));
    expect(beside.center.dy, closeTo(circle.center.dy, 0.01));
    expect(tester.state(find.byType(_Player)), same(state));
  });

  testWidgets('an accessory taken away with its builder fades out', (
    tester,
  ) async {
    await _pump(tester, _App(log: log, player: true));
    final details = log.accessory!;
    await _pump(tester, _App(log: log));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const Key('accessory')), findsOneWidget);
    expect(details.frame.value.opacity, inExclusiveRange(0, 1));
    await tester.settleMotion();
    expect(find.byKey(const Key('accessory')), findsNothing);
  });

  testWidgets('a tap on the status bar expands it', (tester) async {
    await _pump(tester, _App(log: log));
    await dragContentUp(tester, 1200);
    expect(_rectOf(tester, 'bar').width, 48);
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.statusBar.name,
      SystemChannels.statusBar.codec.encodeMethodCall(
        const MethodCall('handleScrollToTop'),
      ),
      (_) {},
    );
    await tester.settleMotion();
    expect(_rectOf(tester, 'bar').width, greaterThan(100));
  });

  testWidgets('read from right to left it minimizes at its right, the circle '
      'at its left', (tester) async {
    await _pump(
      tester,
      _App(log: log, circle: true, direction: TextDirection.rtl),
    );
    expect(tester.getRect(find.byKey(const Key('circle'))).left, 21);
    await dragContentUp(tester, 300);
    final circle = _rectOf(tester, 'bar');
    expect(circle.right, greaterThan(360));
    await tester.tapAt(circle.center);
    await tester.settleMotion();
    expect(_rectOf(tester, 'bar').width, greaterThan(200));
  });

  testWidgets('the keyboard finds its tabs', (tester) async {
    await _pump(tester, _App(log: log));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.settleMotion();
    expect(log.selected, [1]);
  });

  test('an accessory needs a builder that draws it', () {
    expect(
      () => RawGlassTabBar(
        itemCount: 0,
        selectedIndex: null,
        onChanged: null,
        itemBuilder: (context, item) => const SizedBox(),
        builder: (context, details) => details.items(),
        accessory: const SizedBox(),
      ),
      throwsAssertionError,
    );
  });
}
