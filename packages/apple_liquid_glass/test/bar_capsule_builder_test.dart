// The capsules of the bars drawn by an app: each stands, moves and fades as the
// glass in its place does, in whatever the system has them do.
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart' show GlassBody;
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';
import 'support/duo_poses.dart';

class const _Plate(
  final GlassBarCapsuleDetails details, {
  final String name = 'plate',
}) extends StatelessWidget {
  this;

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

int _built = 0;

Widget _plate(BuildContext context, GlassBarCapsuleDetails details) {
  _built++;
  return _Plate(details);
}

GlassThemeData _theme({required bool drawn, double? radius}) {
  final builder = drawn ? _plate : null;
  return GlassThemeData(
    styles: [
      GlassNavigationBarStyle(
        capsuleBuilder: builder,
        metrics: radius == null
            ? null
            : GlassBarMetrics.navigation.copyWith(capsuleCornerRadius: radius),
      ),
      GlassToolbarStyle(
        capsuleBuilder: builder,
        metrics: radius == null
            ? null
            : GlassBarMetrics.toolbar.copyWith(capsuleCornerRadius: radius),
      ),
    ],
  );
}

class const _Look({
  final GlassTestWindow window = GlassTestWindows.iPhone,
  final DuoPose? pose,
  final GlassRenderer renderer = const FlatGlassRenderer(),
  final TextDirection direction = TextDirection.ltr,
  final GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
}) {
  this;

  Widget app(Widget home, GlassThemeData theme) => WidgetsApp(
    color: const Color(0xFFFFFFFF),
    debugShowCheckedModeBanner: false,
    pageRouteBuilder: <T>(settings, builder) =>
        GlassPageRoute<T>(builder: builder, settings: settings),
    builder: (context, child) {
      final scope = GlassScope(
        renderer: renderer,
        theme: theme,
        child: GlassTraitsOverride(data: traits, child: child!),
      );
      return Directionality(
        textDirection: direction,
        child: pose == null
            ? scope
            : GlassScope(
                renderer: renderer,
                theme: theme,
                child: GlassEnvironmentOverride(
                  barColumn: pose!.column,
                  child: GlassTraitsOverride(data: traits, child: child),
                ),
              ),
      );
    },
    home: home,
  );
}

// What the bars draw under their items now, from the top and from the left:
// the glass, or the plates in its place.
List<String> _bodies(WidgetTester tester, {required bool drawn}) {
  final bars = find.byType(GlassBarView);
  final found = find.descendant(
    of: bars,
    matching: drawn ? find.byType(_Plate) : find.byType(GlassSurface),
  );
  final bodies = <(Rect, double)>[];
  for (final element in found.evaluate()) {
    final frame = switch (element.widget) {
      _Plate(:final details) => details.frame.value,
      GlassSurface(:final frame?) => frame.value,
      _ => null,
    };
    final box = element.renderObject! as RenderBox;
    final rect = frame?.rect;
    if (frame == null || rect == null || rect.isEmpty || frame.opacity <= 0) {
      continue;
    }
    bodies.add((
      MatrixUtils.transformRect(box.getTransformTo(null), rect),
      frame.opacity,
    ));
  }
  bodies.sort((a, b) {
    final top = a.$1.top.compareTo(b.$1.top);
    return top != 0 ? top : a.$1.left.compareTo(b.$1.left);
  });
  String say(double value) => value.toStringAsFixed(2);
  return [
    for (final (rect, opacity) in bodies)
      [
        rect.left,
        rect.top,
        rect.width,
        rect.height,
        opacity,
      ].map(say).join(' '),
  ];
}

Widget _page(
  String title, {
  List<GlassBarEntry> trailing = const [],
  List<GlassBarEntry>? items,
}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(title: Text(title), trailing: trailing),
  toolbar: items == null ? null : GlassToolbar(items: items),
  child: const SizedBox.expand(),
);

NavigatorState _navigator(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator).first);

// Runs [act] over the glass and over the plates, and holds the plates to what
// the glass does in each frame it names.
Future<void> _heldToGlass(
  WidgetTester tester,
  _Look look,
  Future<void> Function(void Function() frame) act, {
  required Widget Function() home,
  int atLeast = 30,
}) async {
  look.window.apply(tester);
  final ways = <List<List<String>>>[];
  for (final drawn in [false, true]) {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(look.app(home(), _theme(drawn: drawn)));
    await tester.settleMotion();
    final frames = [_bodies(tester, drawn: drawn)];
    await act(() => frames.add(_bodies(tester, drawn: drawn)));
    ways.add(frames);
  }
  final [glass, plates] = ways;
  expect(glass.length, greaterThan(atLeast));
  expect(glass.expand((frame) => frame).toSet().length, greaterThan(atLeast));
  for (var i = 0; i < glass.length; i++) {
    expect(plates[i], glass[i], reason: 'frame $i');
  }
}

Future<void> _pump(WidgetTester tester, int frames, VoidCallback frame) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(glassPumpStep);
    frame();
  }
}

// A push that merges, splits and swaps capsules, a swipe back that is let go
// short of its way, and one that takes the page off.
Future<void> _pushAndSwipe(WidgetTester tester, VoidCallback frame) async {
  _navigator(tester)
      .push(
        GlassPageRoute<void>(
          builder: (_) => _page(
            'B',
            trailing: [
              barIcon('a', key: const ValueKey('a')),
              barIcon('b', key: const ValueKey('b')),
              const GlassBarSpacer(),
              barIcon('c', key: const ValueKey('c')),
            ],
            items: [
              barIcon('d', key: const ValueKey('d')),
              barIcon('e', key: const ValueKey('e')),
              const GlassBarSpacer.flexible(),
              GlassBarItem.prominent(
                icon: const SizedBox.square(dimension: 22),
                onPressed: () {},
              ),
            ],
          ),
        ),
      )
      .ignore();
  await _pump(tester, 40, frame);
  await tester.settleMotion();
  for (final progress in [0.3, 0.8]) {
    final finger = await tester.startGlassPageBackSwipe(progress);
    frame();
    await _pump(tester, 4, frame);
    await finger.up();
    await _pump(tester, 40, frame);
    await tester.settleMotion();
    frame();
  }
}

Widget _first() => _page(
  'A',
  trailing: [
    barIcon('a', key: const ValueKey('a')),
    const GlassBarSpacer(),
    barIcon('b', key: const ValueKey('b')),
    barIcon('c', key: const ValueKey('c')),
  ],
  items: [
    barIcon('d', key: const ValueKey('d')),
    const GlassBarSpacer.flexible(),
    barIcon('e', key: const ValueKey('e')),
  ],
);

void main() {
  for (final (name, look) in [
    ('light', const _Look()),
    (
      'in dark',
      const _Look(traits: GlassTraitsOverrideData(brightness: Brightness.dark)),
    ),
    ('right to left', const _Look(direction: TextDirection.rtl)),
    (
      'with Reduce Motion',
      const _Look(traits: GlassTraitsOverrideData(reduceMotion: true)),
    ),
    ('on fake glass', const _Look(renderer: FakeGlassRenderer())),
    ("in iPhone Duo's column", _Look(window: duoCover.window, pose: duoCover)),
  ]) {
    testWidgets('the capsules an app draws go where the glass does over a push '
        'and two swipes back $name', (tester) async {
      await _heldToGlass(
        tester,
        look,
        (frame) => _pushAndSwipe(tester, frame),
        home: _first,
      );
    });
  }

  for (final direction in TextDirection.values) {
    testWidgets(
      "the search field's capsule and the close button's an app draws "
      'go where the glass does ${direction.name}',
      (tester) async {
        final search = GlassSearchController();
        addTearDown(search.dispose);
        await _heldToGlass(
          tester,
          _Look(direction: direction),
          (frame) async {
            search.openView();
            for (var i = 1; i <= 16; i++) {
              tester.view.viewInsets = FakeViewPadding(bottom: i * 21.0 * 3);
              await _pump(tester, 1, frame);
            }
            await _pump(tester, 24, frame);
            search.closeView();
            for (var i = 15; i >= 0; i--) {
              tester.view.viewInsets = FakeViewPadding(bottom: i * 21.0 * 3);
              await _pump(tester, 1, frame);
            }
            await _pump(tester, 24, frame);
            await tester.settleMotion();
            frame();
          },
          home: () => _page(
            'A',
            items: [
              barIcon('a'),
              GlassBarItem.search(controller: search),
              barIcon('b'),
            ],
          ),
        );
      },
    );
  }

  testWidgets('a capsule an app draws goes into the menu of the overflow and '
      'out of it as the glass does', (tester) async {
    await _heldToGlass(
      tester,
      const _Look(),
      (frame) async {
        for (final width in [500.0, 320.0, 402.0]) {
          tester.view.physicalSize = Size(width, 874) * 3;
          await _pump(tester, 40, frame);
        }
      },
      atLeast: 10,
      home: () => _page(
        'A title of some length',
        trailing: [
          for (final name in ['a', 'b', 'c', 'd', 'e', 'f']) ...[
            barIcon(name, key: ValueKey(name)),
            const GlassBarSpacer(),
          ],
        ],
      ),
    );
  });

  testWidgets('a bar builds the capsules it draws as they come and change, not '
      'as they move', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const _Look().app(_first(), _theme(drawn: true)));
    await tester.settleMotion();
    _navigator(tester)
        .push(GlassPageRoute<void>(builder: (_) => _first()))
        .ignore();
    await tester.settleMotion();
    final finger = await tester.startGlassPageBackSwipe(0.3);
    await tester.pump(glassPumpStep);
    _built = 0;
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(6, 0));
      await tester.pump(glassPumpStep);
    }
    expect(_built, 0);
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets('a capsule tells its builder the corners of the metrics, the '
      'glass it stands for and what it holds', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final search = GlassSearchController();
    addTearDown(search.dispose);
    await tester.pumpWidget(
      const _Look().app(
        _page(
          'A',
          trailing: [
            barIcon('a'),
            GlassBarItem.prominent(
              icon: const SizedBox.square(dimension: 22),
              onPressed: () {},
            ),
          ],
          items: [GlassBarItem.search(controller: search)],
        ),
        _theme(drawn: true, radius: 10),
      ),
    );
    await tester.settleMotion();
    final plates = tester
        .widgetList<_Plate>(find.byType(_Plate))
        .map((plate) => plate.details)
        .toList();
    expect(plates, hasLength(3));
    for (final details in plates) {
      final edge = GlassBody.of(
        details.frame.value,
        const Size(402, 874),
      ).edgeInBox;
      final rect = edge.getBounds();
      expect(edge.contains(rect.topLeft + const Offset(1, 1)), isFalse);
      expect(edge.contains(rect.topLeft + const Offset(4, 4)), isTrue);
    }
    final [plain, prominent] = [
      for (final details in plates)
        if (!details.isSearchField) details,
    ]..sort((a, b) => a.isProminent ? 1 : -1);
    expect(plain.isProminent, isFalse);
    expect(plain.glass.tint, isNull);
    expect(prominent.isProminent, isTrue);
    expect(prominent.glass.tint, isNotNull);
    expect(plates.where((details) => details.isSearchField), hasLength(1));
  });

  testWidgets('bars at rest draw with the builder their theme changes to, and '
      'with glass again', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Widget named(BuildContext context, GlassBarCapsuleDetails details) =>
        _Plate(details, name: 'other');
    Future<void> wear(GlassBarCapsuleBuilder? builder) async {
      await tester.pumpWidget(
        const _Look().app(
          _first(),
          GlassThemeData(
            styles: [
              GlassNavigationBarStyle(capsuleBuilder: builder),
              GlassToolbarStyle(capsuleBuilder: builder),
            ],
          ),
        ),
      );
      await tester.settleMotion();
    }

    List<String> names() => [
      for (final plate in tester.widgetList<_Plate>(find.byType(_Plate)))
        plate.name,
    ];
    await wear(_plate);
    final glass = _bodies(tester, drawn: true);
    expect(names(), everyElement('plate'));
    expect(names(), hasLength(4));
    await wear(named);
    expect(names(), everyElement('other'));
    expect(names(), hasLength(4));
    await wear(null);
    expect(names(), isEmpty);
    expect(_bodies(tester, drawn: false), glass);
  });

  testWidgets(
    'a menu grows out of the capsule an app draws and leaves it where '
    'it stood',
    (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        const _Look().app(
          _page(
            'A',
            trailing: [
              const GlassBarItem(
                icon: SizedBox.square(dimension: 22),
                semanticLabel: 'More',
                menuChildren: [GlassMenuItem(title: 'One')],
              ),
            ],
          ),
          _theme(drawn: true, radius: 10),
        ),
      );
      await tester.settleMotion();
      final atRest = _bodies(tester, drawn: true);
      Iterable<Rect> inMenu() sync* {
        final inBar = find
            .descendant(
              of: find.byType(GlassContainer),
              matching: find.byType(_Plate),
            )
            .evaluate()
            .toSet();
        for (final element in find.byType(_Plate).evaluate()) {
          if (inBar.contains(element)) continue;
          final box = element.renderObject! as RenderBox;
          final frame = (element.widget as _Plate).details.frame.value;
          yield MatrixUtils.transformRect(
            box.getTransformTo(null),
            GlassBody.of(frame, box.size).edgeInBox.getBounds(),
          );
        }
      }

      final capsule = tester.getRect(find.byType(GlassMenuAnchor));
      await tester.tap(find.bySemanticsLabel('More'));
      for (var i = 0; i < 20 && inMenu().isEmpty; i++) {
        expect(_bodies(tester, drawn: true), hasLength(1), reason: '$i');
        await tester.pump(glassPumpStep);
      }
      final first = inMenu().single;
      expect(first.center.dx, moreOrLessEquals(capsule.center.dx, epsilon: 8));
      expect(first.width, moreOrLessEquals(44, epsilon: 4));
      await tester.settleMotion();
      expect(find.text('One'), findsOneWidget);
      await tester.tapAt(const Offset(60, 700));
      await tester.settleMotion();
      expect(find.text('One'), findsNothing);
      expect(inMenu(), isEmpty);
      expect(_bodies(tester, drawn: true), atRest);
    },
  );

  testWidgets('a page zooms out of the capsule an app draws and back into it', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final source = MotionSource();
    await tester.pumpWidget(
      const _Look().app(
        _page(
          'A',
          trailing: [
            GlassBarItem(
              icon: const SizedBox.square(dimension: 22),
              onPressed: () {},
              zoomSource: source,
            ),
          ],
        ),
        _theme(drawn: true, radius: 10),
      ),
    );
    await tester.settleMotion();
    final atRest = _bodies(tester, drawn: true);
    final plates = find.byType(_Plate);
    expect(plates, findsOneWidget);
    _navigator(tester)
        .push(
          GlassPageRoute<void>(
            source: source,
            builder: (_) => const GlassPageScaffold(child: SizedBox.expand()),
          ),
        )
        .ignore();
    await tester.pump();
    await tester.pump(glassPumpStep);
    expect(
      [
        for (final plate in tester.widgetList<_Plate>(plates))
          plate.details.frame.value.opacity,
      ],
      contains(greaterThan(0)),
    );
    await tester.settleMotion();
    _navigator(tester).pop();
    await tester.settleMotion();
    expect(_bodies(tester, drawn: true), atRest);
  });
}
