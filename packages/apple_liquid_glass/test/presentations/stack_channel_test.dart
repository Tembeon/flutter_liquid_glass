import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);
const _contentKey = Key('content');

Widget _app({
  required void Function(BuildContext context) onPresent,
  bool reduceMotion = false,
}) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => GlassTestScope(
    traits: GlassTraitsOverrideData(reduceMotion: reduceMotion),
    child: child!,
  ),
  home: Builder(
    builder: (context) => ColoredBox(
      color: const Color(0xFFF2F2F7),
      child: Column(
        children: [
          const SizedBox(height: 80),
          GestureDetector(
            onTap: () => onPresent(context),
            child: const Text('present'),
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

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 90; i++) {
    await tester.pump(_frame);
  }
}

// Shows a sheet from the home page and returns its content's context.
Future<BuildContext> _lower(
  WidgetTester tester, {
  List<GlassSheetDetent> detents = const [GlassSheetDetent.large],
  bool reduceMotion = false,
  WidgetBuilder? builder,
}) async {
  late BuildContext lower;
  await tester.pumpWidget(
    _app(
      reduceMotion: reduceMotion,
      onPresent: (context) => unawaited(
        showGlassSheet<void>(
          context,
          detents: detents,
          builder: (context) {
            lower = context;
            return builder?.call(context) ??
                const SizedBox.expand(key: _contentKey, child: Text('sheet'));
          },
        ),
      ),
    ),
  );
  await tester.tap(find.text('present'));
  await _settle(tester);
  return lower;
}

Rect _sheet(WidgetTester tester) => tester.getRect(find.byKey(_contentKey));

RenderObject _box(WidgetTester tester, Finder content) {
  var node = tester.renderObject(content);
  while (node.runtimeType.toString() != '_RenderSheetBox') {
    node = node.parent!;
  }
  return node;
}

PaintPattern _covers(double alpha) => paints
  ..something((method, arguments) {
    if (method != #drawRect) return false;
    final color = (arguments[1] as Paint).color;
    return color.r == 0 && (color.a - alpha).abs() < 1e-6;
  });

final _dims = find.byWidgetPredicate(
  (widget) => widget is ColoredBox && widget.color == const Color(0xFF000000),
);

// An app's own presentation that rides one progress in.
final class _Lift() extends PresentedProgress {
  this : super(openAnimation: Spring.snappy);
}

// What an app's docked presentation publishes to the host it stacks on.
final class _AppPresence(final _Lift motion, [final double deep = 0])
    implements GlassStackedPresence {
  late final MotionSelection<Object?> _moved = motion.select(
    (m) => (m.progress, m.presence),
  );

  @override
  double get entry => motion.progress.clamp(0.0, 1.0);

  @override
  double get dock => 1;

  @override
  double get recede => entry * dock;

  @override
  double get dimming => entry;

  @override
  PresenceStatus get presence => motion.presence;

  @override
  double get stackedDimming => deep;

  @override
  void addListener(VoidCallback listener) => _moved.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _moved.removeListener(listener);
}

// An app's host: records the dimming of what stacks on it.
final class _AppHost([final double docked = 0]) implements GlassStackHost {
  @override
  double get dock => docked;

  GlassStackedPresence? stacked;
  final List<double> dimmings = [];

  void _heard() => dimmings.add(stacked!.dimming);

  @override
  void stack(GlassStackedPresence presence) {
    stacked?.removeListener(_heard);
    stacked = presence..addListener(_heard);
  }

  @override
  void unstack(GlassStackedPresence presence) {
    if (!identical(presence, stacked)) return;
    presence.removeListener(_heard);
    stacked = null;
  }
}

class const _AppLayer({
  required final _Lift motion,
  required final GlassStackHost? on,
  required final WidgetBuilder builder,
  final double deep = 0,
  final GlassStackHost? host,
  final GlassInterfaceLevel? level = GlassInterfaceLevel.elevated,
}) extends StatefulWidget {
  @override
  State<_AppLayer> createState() => _AppLayerState();
}

class _AppLayerState() extends State<_AppLayer> {
  late final _AppPresence _presence = _AppPresence(widget.motion, widget.deep);

  @override
  void initState() {
    super.initState();
    widget.on?.stack(_presence);
  }

  @override
  void dispose() {
    widget.on?.unstack(_presence);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassPresentationBoundary(
    level: widget.level,
    stackHost: widget.host,
    child: Builder(builder: widget.builder),
  );
}

// Shows an app's own presentation from [from]; it stacks on the host there
// when [stacks].
void _showApp(
  BuildContext from, {
  bool stacks = true,
  double deep = 0,
  GlassStackHost? host,
  GlassInterfaceLevel? level = GlassInterfaceLevel.elevated,
  WidgetBuilder? builder,
}) {
  final on = stacks ? GlassPresentationBoundary.stackHostOf(from) : null;
  unawaited(
    showPresentation<void>(
      from,
      PresentationRoute(
        presentation: Presentation<void, _Lift>(
          motion: (_) => _Lift(),
          builder: (context, motion) => _AppLayer(
            motion: motion,
            on: on,
            deep: deep,
            host: host,
            level: level,
            builder:
                builder ??
                (context) => const SizedBox(
                  key: Key('app'),
                  width: 100,
                  height: 100,
                ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('a medium sheet over a medium one hides it once it lands, and '
      'shows it again in the first frame it leaves', (tester) async {
    _phone(tester);
    final lower = await _lower(
      tester,
      detents: const [GlassSheetDetent.medium],
    );
    expect(_box(tester, find.byKey(_contentKey)), isNot(paintsNothing));
    unawaited(
      showGlassSheet<void>(
        lower,
        detents: const [GlassSheetDetent.medium],
        builder: (context) => const SizedBox.expand(key: Key('upper')),
      ),
    );
    await _settle(tester);
    expect(_box(tester, find.byKey(_contentKey)), paintsNothing);

    Navigator.of(lower).pop();
    await tester.pump(_frame);
    expect(_box(tester, find.byKey(_contentKey)), isNot(paintsNothing));
  });

  testWidgets('under Reduce Motion a docked sheet keeps its place while a '
      'sheet stacks on it, and still takes the cover', (tester) async {
    _phone(tester);
    final lower = await _lower(tester, reduceMotion: true);
    unawaited(
      showGlassSheet<void>(
        lower,
        builder: (context) => const SizedBox.expand(key: Key('upper')),
      ),
    );
    for (var i = 0; i < 90; i++) {
      await tester.pump(_frame);
      final sheet = _sheet(tester);
      expect(sheet.width, moreOrLessEquals(402, epsilon: 1e-6), reason: '$i');
      expect(sheet.top, moreOrLessEquals(62, epsilon: 1e-6), reason: '$i');
    }
    expect(_box(tester, find.byKey(_contentKey)), _covers(0.12));
  });

  testWidgets("an app's own presentation that stacks its presence on a "
      'docked sheet presses it back and covers it as a sheet does', (
    tester,
  ) async {
    _phone(tester);
    final lower = await _lower(tester);
    _showApp(lower);
    await _settle(tester);
    expect(find.byKey(const Key('app')), findsOneWidget);
    expect(_sheet(tester).width, moreOrLessEquals(402 - 32, epsilon: 0.5));
    expect(_box(tester, find.byKey(_contentKey)), _covers(0.12));

    Navigator.of(lower).pop();
    await _settle(tester);
    expect(_sheet(tester).width, moreOrLessEquals(402, epsilon: 0.5));
    expect(_box(tester, find.byKey(_contentKey)), isNot(_covers(0.12)));
  });

  testWidgets("what is stacked on an app's presentation deepens the cover of "
      'the sheet below it to 0.16', (tester) async {
    _phone(tester);
    final lower = await _lower(tester);
    _showApp(lower, deep: 1);
    await _settle(tester);
    expect(_box(tester, find.byKey(_contentKey)), _covers(0.16));
  });

  testWidgets("a sheet shown from inside an app's host docked at 1 rests a "
      'band below the window top; at 0 it rests at the top', (tester) async {
    _phone(tester);
    for (final (dock, top) in const [(1.0, 72.0), (0.0, 62.0)]) {
      await tester.pumpWidget(const SizedBox());
      late BuildContext inside;
      await tester.pumpWidget(
        _app(
          onPresent: (context) => _showApp(
            context,
            stacks: false,
            host: _AppHost(dock),
            builder: (context) {
              inside = context;
              return const SizedBox(key: Key('app'), width: 100, height: 100);
            },
          ),
        ),
      );
      await tester.tap(find.text('present'));
      await _settle(tester);
      unawaited(
        showGlassSheet<void>(
          inside,
          builder: (context) => const SizedBox.expand(key: _contentKey),
        ),
      );
      await _settle(tester);
      expect(_sheet(tester).top, moreOrLessEquals(top, epsilon: 0.5));
    }
  });

  testWidgets("a sheet shown from inside an app's host adds no page dim; the "
      'host hears its dimming come in', (tester) async {
    _phone(tester);
    final host = _AppHost();
    late BuildContext inside;
    await tester.pumpWidget(
      _app(
        onPresent: (context) => _showApp(
          context,
          stacks: false,
          host: host,
          builder: (context) {
            inside = context;
            return const SizedBox(key: Key('app'), width: 100, height: 100);
          },
        ),
      ),
    );
    await tester.tap(find.text('present'));
    await _settle(tester);
    expect(_dims, findsNothing);
    unawaited(
      showGlassSheet<void>(
        inside,
        builder: (context) => const SizedBox.expand(key: _contentKey),
      ),
    );
    await _settle(tester);
    expect(_dims, findsNothing, reason: 'the host covers instead');
    expect(host.stacked, isNotNull);
    expect(host.dimmings.first, lessThan(0.5));
    expect(host.dimmings.last, moreOrLessEquals(1, epsilon: 1e-3));

    Navigator.of(inside).pop();
    await _settle(tester);
    expect(host.stacked, isNull);
  });

  testWidgets("an app's presentation shown from a form sheet's card leaves "
      'the card drawn and uncovered (declared: no dim under it)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(834, 1210) * 2;
    tester.view.devicePixelRatio = 2;
    tester.view.padding = const FakeViewPadding(top: 32 * 2, bottom: 20 * 2);
    tester.view.display.size = const Size(834, 1210) * 2;
    tester.view.display.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.display.reset);
    late BuildContext card;
    await tester.pumpWidget(
      _app(
        onPresent: (context) => unawaited(
          showGlassSheet<void>(
            context,
            sizing: GlassSheetSizing.form,
            builder: (context) {
              card = context;
              return const SizedBox.expand(key: _contentKey);
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('present'));
    await _settle(tester);
    _showApp(card);
    await _settle(tester);
    expect(find.byKey(const Key('app')), findsOneWidget);
    expect(
      tester.layers.whereType<ClipRSuperellipseLayer>().where(
        (layer) => layer.clipRSuperellipse!.width == 580,
      ),
      hasLength(1),
      reason: 'the card still paints under the presentation',
    );
    expect(_box(tester, find.byKey(_contentKey)), isNot(_covers(0.12)));
  });

  testWidgets('a sheet shown from a menu open in a docked sheet stacks on '
      'that sheet', (tester) async {
    _phone(tester);
    late BuildContext row;
    await _lower(
      tester,
      builder: (context) => SizedBox.expand(
        key: _contentKey,
        child: Align(
          alignment: Alignment.topCenter,
          child: GlassMenuAnchor(
            menuChildren: [
              GlassMenuWidget(
                height: 44,
                builder: (context) {
                  row = context;
                  return const SizedBox(height: 44, child: Text('row'));
                },
              ),
            ],
            builder: (context, controller, child) => GlassButton(
              onPressed: controller.open,
              child: const Text('More'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('More'));
    await _settle(tester);
    unawaited(
      showGlassSheet<void>(
        row,
        builder: (context) => const SizedBox.expand(key: Key('upper')),
      ),
    );
    await _settle(tester);
    expect(_sheet(tester).width, moreOrLessEquals(402 - 32, epsilon: 0.5));
  });

  testWidgets("a presentation of the app's that keeps the level of where it "
      'was shown keeps its stack too: a sheet shown from inside it stacks on '
      'the sheet below', (tester) async {
    _phone(tester);
    final lower = await _lower(tester);
    late BuildContext inside;
    _showApp(
      lower,
      stacks: false,
      level: null,
      builder: (context) {
        inside = context;
        return const SizedBox(key: Key('app'), width: 100, height: 100);
      },
    );
    await _settle(tester);
    expect(_sheet(tester).width, moreOrLessEquals(402, epsilon: 0.5));
    unawaited(
      showGlassSheet<void>(
        inside,
        builder: (context) => const SizedBox.expand(key: Key('upper')),
      ),
    );
    await _settle(tester);
    expect(_sheet(tester).width, moreOrLessEquals(402 - 32, epsilon: 0.5));
    expect(_dims, findsOneWidget, reason: 'the stacked sheet adds no dim');
  });

  testWidgets('a tint adjustment in a sheet keeps its stack: a sheet shown '
      'from inside it stacks on that sheet', (tester) async {
    _phone(tester);
    late BuildContext inside;
    await _lower(
      tester,
      builder: (context) => SizedBox.expand(
        key: _contentKey,
        child: GlassTintAdjustment(
          mode: GlassTintAdjustmentMode.normal,
          child: Builder(
            builder: (context) {
              inside = context;
              return const Text('tinted');
            },
          ),
        ),
      ),
    );
    unawaited(
      showGlassSheet<void>(
        inside,
        builder: (context) => const SizedBox.expand(key: Key('upper')),
      ),
    );
    await _settle(tester);
    expect(_sheet(tester).width, moreOrLessEquals(402 - 32, epsilon: 0.5));
  });

  testWidgets('a sheet shown from a full screen stacks on nothing and dims '
      'the page as a first sheet', (tester) async {
    _phone(tester);
    final lower = await _lower(tester);
    late BuildContext inside;
    unawaited(
      showGlassFullScreen<void>(
        lower,
        builder: (context) {
          inside = context;
          return const SizedBox.expand(key: Key('full'));
        },
      ),
    );
    await _settle(tester);
    final before = _dims.evaluate().length;
    unawaited(
      showGlassSheet<void>(
        inside,
        builder: (context) => const SizedBox.expand(key: Key('upper')),
      ),
    );
    await _settle(tester);
    expect(_dims.evaluate().length, before + 1);
  });
}
