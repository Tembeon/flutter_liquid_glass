// What an item of a menu opens in a navigator of its own, as each tab has one,
// while the menu shows on the window, over that navigator. A page that is
// pushed comes under what the menu shows, which fades out above it, and a
// sheet, an alert or a page that is presented comes over the menu, as it does
// where the app has one navigator.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/animation.dart'
    show PresentedProgress, Spring;
import 'package:apple_liquid_glass/motion/presentation.dart'
    show Presentation, PresentationContext, PresentationPageRoute;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

const _boundary = Key('boundary');
const _window = Size(402, 874);

/// What opens the page.
enum _Holder() {
  copy,
  preview,
  accessory,
  row,
  button,
  // The title of the page, which is drawn in it.
  title,
  // An item of the bar over all pages, which stays above the page that comes.
  item,
}

/// How the page comes.
enum _Way() {
  push,
  zoom,
  material,
  scaled,
  // Drawn by its own motion, of which nothing tells.
  own,
  // In the place of the page the menu shows from.
  replacing,
  // And another over it before it stands.
  twice,
  // And goes back before it stands.
  back,
  // From below, as the page the menu shows from is popped.
  uncovered,
  // It does not come.
  none,
  // Presented over the page.
  cover,
  dialog,
  // Routes that leave the page to be seen, each with its dim and its glass.
  sheet,
  alert,
  popover,
  translucent,
  // A sheet that comes once the menu closes already, and one that goes back
  // before the menu is gone.
  late,
  brief;

  /// Whether what comes is over the page of the menu, which stays.
  bool get isOver => index > none.index;
}

/// Where the navigator stands that the page comes in.
enum _Place() {
  window,
  tab,
  // Away from the corner the window's overlay begins in, and drawn smaller.
  inset,
}

Widget _page(BuildContext _) => const ColoredBox(
  color: Color(0xFF00C800),
  child: Align(alignment: Alignment(-0.8, -0.4), child: Text('Opened')),
);

Route<void> _route(_Way way, MotionSource source) => switch (way) {
  _Way.zoom => GlassPageRoute<void>(source: source, builder: _page),
  _Way.cover => glassFullScreenRoute<void>(builder: _page),
  _Way.dialog => MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: _page,
  ),
  _Way.material => MaterialPageRoute<void>(builder: _page),
  _Way.scaled => GlassPageRoute<void>(
    style: const GlassPageStyle(
      motion: GlassPresentationMotionStyle(
        transition: ContentTransition.scale(),
      ),
    ),
    builder: _page,
  ),
  _Way.own => _GrowingRoute(),
  _ => GlassPageRoute<void>(builder: _page),
};

final class _Growth({super.clock}) extends PresentedProgress {
  this : super(openAnimation: Spring.smooth);
}

class _GrowingRoute() extends PresentationPageRoute<void> {
  @override
  late final presentation = Presentation<void, _Growth>(
    motion: (environment) => _Growth(clock: environment.clock),
    builder: (context, motion) => ClipOval(
      clipper: _Grown(motion.select((growth) => growth.progress)),
      child: _page(context),
    ),
  );
}

class _Grown(final ValueListenable<double> grown) extends CustomClipper<Rect> {
  this : super(reclip: grown);

  @override
  Rect getClip(Size size) => Rect.fromCircle(
    center: size.center(Offset.zero),
    radius: grown.value * size.longestSide,
  );

  @override
  bool shouldReclip(_Grown old) => false;
}

final class _Stage(
  final WidgetTester tester, {
  required final _Holder holder,
  required final _Way way,
  // Whether the menu shows above the navigator of its page, not on it.
  required final bool above,
  final TextDirection direction = TextDirection.ltr,
  final Brightness brightness = Brightness.light,
  final bool reduced = false,
  final _Place place = _Place.window,
  // Whether the page dims under the menu.
  final bool dims = false,
  // Where the held widget stands: a page slides in from the right soon over one
  // at 0.7.
  final double x = -0.7,
}) {
  final navigator = GlobalKey<NavigatorState>();
  final source = MotionSource(debugLabel: 'held');

  late final _entries = [
    GlassMenuItem(
      title: 'Open',
      onPressed: _go,
    ),
    GlassMenuItem(title: 'Share', onPressed: () {}),
  ];

  void _go() {
    final state = navigator.currentState!;
    final context = state.context;
    switch (way) {
      case _Way.none || _Way.late:
        break;
      case _Way.sheet || _Way.brief:
        _showSheet();
      case _Way.alert:
        showGlassAlert<int>(
          context: context,
          level: PresentationLevel.page,
          title: const SizedBox(
            width: 100,
            height: 40,
            child: ColoredBox(color: Color(0xFF00C800)),
          ),
          actions: const [GlassAlertAction(value: 1, child: Text('Yes'))],
        ).ignore();
      case _Way.popover:
        showGlassPopover<void>(
          context: context,
          level: PresentationLevel.page,
          anchor: GlassAnchor.source(source),
          adaptation: GlassPopoverAdaptation.none,
          builder: (context) =>
              SizedBox(width: 200, height: 200, child: _page(context)),
        ).ignore();
      case _Way.translucent:
        state
            .push(
              PageRouteBuilder<void>(
                opaque: false,
                pageBuilder: (context, _, _) =>
                    Align(heightFactor: 0.6, child: _page(context)),
              ),
            )
            .ignore();
      case _Way.uncovered:
        state.pop();
      case _Way.replacing:
        state.pushReplacement(_route(way, source)).ignore();
      case _:
        state.push(_route(way, source)).ignore();
    }
  }

  // What happens once [frame] has shown, to the page that comes on its way or
  // while the menu still closes.
  void _goOn(int frame) {
    final state = navigator.currentState!;
    switch ((way, frame)) {
      case (_Way.twice, 5):
        state.push(_route(way, source)).ignore();
      case (_Way.back, 5) || (_Way.brief, 2):
        state.pop();
      case (_Way.late, 1):
        _showSheet();
      case _:
    }
  }

  void _showSheet() => showGlassSheet<void>(
    context: navigator.currentState!.context,
    level: PresentationLevel.page,
    builder: _page,
  ).ignore();

  Widget _holder() {
    final held = GlassZoomSource(
      source: source,
      child: const SizedBox(
        width: 180,
        height: 120,
        child: ColoredBox(
          color: Color(0xFFC800C8),
          child: Center(child: Text('Held')),
        ),
      ),
    );
    return switch (holder) {
      _Holder.button => GlassMenuAnchor(
        menuChildren: _entries,
        builder: (_, controller, _) => GlassButton(
          onPressed: controller.open,
          child: const Text('Held'),
        ),
      ),
      _Holder.row => GlassListSection(
        children: [
          GlassContextMenu(
            menuChildren: _entries,
            child: GlassZoomSource(
              source: source,
              child: const GlassListRow(title: Text('Held')),
            ),
          ),
          const GlassListRow(title: Text('Other')),
        ],
      ),
      _ => GlassContextMenu(
        menuChildren: _entries,
        previewBuilder: holder == _Holder.preview
            ? (_) => const SizedBox(
                width: 300,
                height: 200,
                child: ColoredBox(color: Color(0xFFC80064)),
              )
            : null,
        accessoryBuilder: holder == _Holder.accessory
            ? (_) => const SizedBox(
                width: 200,
                height: 40,
                child: ColoredBox(color: Color(0xFF6400C8)),
              )
            : null,
        child: held,
      ),
    };
  }

  Route<void> _home() => GlassPageRoute<void>(
    builder: (_) => ColoredBox(
      color: brightness == Brightness.dark
          ? const Color(0xFF101010)
          : const Color(0xFFF2F2F7),
      child: switch (holder) {
        _Holder.title || _Holder.item => GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Held'),
            titleMenu: holder == _Holder.title ? _entries : null,
            trailing: [
              if (holder == _Holder.item)
                GlassBarItem(
                  icon: const SizedBox.square(dimension: 20),
                  semanticLabel: 'More',
                  menuChildren: _entries,
                ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
        _ => Align(alignment: Alignment(x, -0.3), child: _holder()),
      },
    ),
  );

  Widget _navigator() => Navigator(
    key: navigator,
    onGenerateInitialRoutes: (_, _) => [
      if (way == _Way.uncovered) GlassPageRoute<void>(builder: _page),
      _home(),
    ],
  );

  Widget _placed(Widget app) => switch (place) {
    _Place.window => app,
    _Place.tab => GlassTabScaffold(
      tabs: [
        for (final name in ['One', 'Two'])
          GlassTab(
            id: name,
            icon: const SizedBox.square(dimension: 24),
            label: Text(name),
            builder: (_) => name == 'One' ? app : const SizedBox(),
          ),
      ],
    ),
    _Place.inset => Padding(
      padding: const EdgeInsetsDirectional.only(start: 40, top: 60),
      child: Transform.scale(scale: 0.95, child: app),
    ),
  };

  Future<void> open() async {
    GlassTestWindows.iPhone.apply(tester);
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final app = Directionality(
      textDirection: direction,
      child: MotionTraitsOverride(
        reduceMotion: reduced,
        prefersCrossFade: reduced,
        child: ColoredBox(color: const Color(0xFF000000), child: _navigator()),
      ),
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: _boundary,
        child: GlassTestApp(
          theme: dims
              ? const GlassThemeData()
              : const GlassThemeData(
                  styles: [GlassMenuStyle(dimmingColor: Color(0x00000000))],
                ),
          home: _placed(above ? app : PresentationContext(child: app)),
        ),
      ),
    );
    await tester.settleMotion();
    final held = find.text('Held');
    await switch (holder) {
      _Holder.button || _Holder.title => tester.tap(held.last),
      _Holder.item => tester.tap(find.bySemanticsLabel('More')),
      _ => tester.longPress(held),
    };
    await tester.settleMotion();
    expect(find.text('Open'), findsOneWidget);
  }

  Future<Uint32List> _picture() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_boundary),
    );
    return (await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData();
      image.dispose();
      return data!.buffer.asUint32List();
    }))!;
  }

  // The app from the tap on the item, at 30 frames a second until the page
  // stands.
  Future<List<Uint32List>> frames({int rate = 30, int count = 24}) async {
    await open();
    await tester.tap(find.text('Open'));
    final frames = <Uint32List>[];
    for (var frame = 0; frame < count; frame++) {
      await tester.pump(Duration(microseconds: 1000000 ~/ rate));
      frames.add(await _picture());
      _goOn(frame);
    }
    await tester.settleMotion();
    await tester.pumpWidget(const SizedBox());
    return frames;
  }
}

int _apart(int a, int b) {
  var most = 0;
  for (var channel = 0; channel < 24; channel += 8) {
    final gap = ((a >> channel) & 0xFF) - ((b >> channel) & 0xFF);
    most = math.max(most, gap.abs());
  }
  return most;
}

// The green of the page, as the pictures hold it.
const _green = 0xFF00C800;

/// Where [frames] differ by more than [levels] from those of the menu on the
/// page's own overlay, by frame: anywhere, or in the page alone.
///
/// A single pixel is the edge of the page, whose samples two shapes share.
List<({int frame, int pixels, Rect within})> _differences(
  List<Uint32List> frames,
  List<Uint32List> own, {
  required int levels,
  required bool inPage,
}) {
  final width = _window.width.toInt();
  return [
    for (final (frame, picture) in frames.indexed)
      if (_blocks([
            for (final (at, pixel) in picture.indexed)
              (!inPage || _apart(own[frame][at], _green) <= 2) &&
                  _apart(pixel, own[frame][at]) > levels,
          ], width)
          case final blocks when blocks.isNotEmpty)
        (
          frame: frame,
          pixels: blocks.length,
          within: blocks.reduce((a, b) => a.expandToInclude(b)),
        ),
  ];
}

/// The squares of two by two pixels that differ as a whole.
List<Rect> _blocks(List<bool> differ, int width) => [
  for (var at = 0; at < differ.length - width - 1; at++)
    if (differ[at] && differ[at + 1])
      if (differ[at + width] && differ[at + width + 1])
        Rect.fromLTWH(at % width + 0, at ~/ width + 0, 2, 2),
];

void main() {
  // The same app, but for the overlay its menu shows on.
  Future<void> expectUnder(
    WidgetTester tester, {
    required _Holder holder,
    required _Way way,
    TextDirection direction = TextDirection.ltr,
    Brightness brightness = Brightness.light,
    bool reduced = false,
    _Place place = _Place.window,
  }) async {
    final [own, above] = [
      for (final above in [false, true])
        await _Stage(
          tester,
          holder: holder,
          way: way,
          above: above,
          direction: direction,
          brightness: brightness,
          reduced: reduced,
          place: place,
          dims: way.isOver,
        ).frames(),
    ];
    expect(
      own.any((picture) => picture.any((pixel) => pixel == _green)),
      isTrue,
    );
    expect(
      _differences(
        above,
        own,
        // One fade over another is not one fade of both: a quarter of the way
        // from the one color to the other at most.
        levels: reduced ? 72 : 8,
        // The bar of the tabs is above the page and below the menu.
        inPage: !way.isOver && place == _Place.tab,
      ),
      isEmpty,
    );
  }

  // How far what the menu shows hides the green of a page that comes, by frame
  // of 60 a second from the tap on the item: 1 where nothing is left of the
  // page that an app shows whose page covers the menu, and 0 where all is, or
  // where none shows yet.
  Future<List<double>> hides(
    WidgetTester tester, {
    required _Way way,
    _Holder holder = _Holder.copy,
    TextDirection direction = TextDirection.ltr,
    Brightness brightness = Brightness.light,
    bool reduced = false,
    _Place place = _Place.window,
  }) async {
    final [own, above] = [
      for (final above in [false, true])
        await _Stage(
          tester,
          holder: holder,
          way: way,
          above: above,
          direction: direction,
          brightness: brightness,
          reduced: reduced,
          place: place,
          x: direction == TextDirection.ltr ? 0.7 : -0.7,
        ).frames(rate: 60),
    ];
    final width = _window.width.toInt();
    // The bar of the tabs lies over the page, and the one menu over the bar.
    final pixels = (place == _Place.tab ? 760 : 873) * width - 1;
    int green(int pixel) => pixel >> 8 & 0xFF;
    return [
      for (final (frame, page) in own.indexed)
        [
          for (var at = 0; at < pixels; at++)
            // A single pixel is an edge, whose samples two shapes share.
            if (page[at] == _green && page[at + width + 1] == _green)
              1 -
                  math.max(
                        green(above[frame][at]),
                        green(above[frame][at + width + 1]),
                      ) /
                      green(_green),
          0.0,
        ].reduce(math.max),
    ];
  }

  // The frame after the tap in which a page has first moved.
  const first = 1;

  // About 0.13 s after a page has first moved, as on iOS 27.3.
  void expectGone(List<double> hidden) {
    expect(hidden.skip(first + 8), everyElement(lessThan(0.08)));
    expect(hidden.skip(first + 12), everyElement(lessThan(0.01)));
  }

  for (final holder in _Holder.values) {
    // What the menu of the bar shows stays where it was.
    if (holder == _Holder.item) continue;
    testWidgets('what the menu of a ${holder.name} shows fades out above a '
        'page that is pushed', (tester) async {
      final hidden = await hides(tester, holder: holder, way: _Way.push);
      expect(hidden.take(first + 6).reduce(math.max), greaterThan(0.08));
      expectGone(hidden);
    });
  }

  for (final (variant, direction, brightness, place) in [
    ('', TextDirection.ltr, Brightness.light, _Place.tab),
    (' right to left', TextDirection.rtl, Brightness.light, _Place.window),
    (' in dark', TextDirection.ltr, Brightness.dark, _Place.tab),
  ]) {
    testWidgets(
      'what a context menu shows fades above a page that is pushed as '
      'on iOS$variant',
      (tester) async {
        final hidden = await hides(
          tester,
          way: _Way.push,
          direction: direction,
          brightness: brightness,
          place: place,
        );
        // By the milliseconds after the page has first moved, as measured.
        for (final (ms, due) in const [
          (33, 0.55),
          (50, 0.39),
          (67, 0.275),
          (83, 0.185),
          (100, 0.12),
          (117, 0.07),
        ]) {
          final frame = first + (ms * 60 / 1000).round();
          // The page is under the copy from the third frame on.
          expect(hidden[frame], closeTo(due, 0.06), reason: '$ms ms: $hidden');
        }
        expectGone(hidden);
      },
    );
  }

  for (final way in const [
    _Way.zoom,
    _Way.material,
    _Way.scaled,
    _Way.own,
    _Way.replacing,
    _Way.twice,
  ]) {
    testWidgets(
      'nothing of the menu is left above a page that comes by ${way.name}',
      (tester) async => expectGone(await hides(tester, way: way)),
    );
  }

  // By milliseconds after the page has first moved, how dark the menu's dim is
  // of what it is in full, as measured on iOS 27.3.
  const dimmed = [
    (17, 0.825),
    (33, 0.77),
    (50, 0.625),
    (67, 0.475),
    (83, 0.44),
    (100, 0.35),
    (117, 0.25),
    (133, 0.165),
    (150, 0.09),
    (183, 0.0),
  ];

  for (final way in const [_Way.push, _Way.zoom]) {
    for (final (variant, brightness, full) in [
      ('', Brightness.light, 0.2),
      (' in dark', Brightness.dark, 0.48),
    ]) {
      testWidgets('the dim of the menu goes evenly over a page that comes by '
          '${way.name} in a tab, over its bar and beside both, as on '
          'iOS$variant', (tester) async {
        final [lit, dark] = [
          for (final dims in [false, true])
            await _Stage(
              tester,
              holder: _Holder.copy,
              way: way,
              above: true,
              brightness: brightness,
              place: _Place.tab,
              dims: dims,
            ).frames(rate: 60),
        ];
        final width = _window.width.toInt();
        final places = [
          // Beside the lifted copy and the menu, above them and below, and
          // through the bar.
          for (final y in const [90, 300, 640, 700, 800, 830])
            for (var x = 4; x < width; x += 6)
              if (y != 300 || x > 290) y * width + x,
        ];
        int light(int pixel) =>
            (pixel & 0xFF) + (pixel >> 8 & 0xFF) + (pixel >> 16 & 0xFF);
        for (var frame = 0; frame < lit.length; frame++) {
          final dims = [
            for (final at in places)
              if (light(lit[frame][at]) case final whole when whole > 150)
                1 - light(dark[frame][at]) / whole,
          ];
          expect(
            dims.reduce(math.max) - dims.reduce(math.min),
            lessThan(0.04),
            reason: 'frame $frame',
          );
          for (final (ms, due) in dimmed) {
            if (first + (ms * 60 / 1000).round() != frame) continue;
            expect(dims.first / full, closeTo(due, 0.13), reason: '$ms ms');
          }
        }
      });
    }
  }

  for (final (variant, direction, brightness, place) in [
    ('', TextDirection.ltr, Brightness.light, _Place.window),
    (' in a tab', TextDirection.ltr, Brightness.light, _Place.tab),
    (' right to left', TextDirection.rtl, Brightness.light, _Place.window),
    (' in dark', TextDirection.ltr, Brightness.dark, _Place.window),
  ]) {
    for (final way in const [_Way.push, _Way.zoom]) {
      testWidgets(
        'under Reduce Motion nothing of the menu is left above a page '
        'that comes by ${way.name}$variant',
        (tester) async {
          expectGone(
            await hides(
              tester,
              way: way,
              direction: direction,
              brightness: brightness,
              reduced: true,
              place: place,
            ),
          );
        },
      );
    }
  }

  for (final holder in _Holder.values) {
    for (final way in switch (holder) {
      _Holder.copy => _Way.values.where((way) => way.isOver),
      _ => const [_Way.sheet],
    }) {
      testWidgets(
        'what the menu of a ${holder.name} shows goes under what comes over '
        'its page by ${way.name}',
        (tester) => expectUnder(tester, holder: holder, way: way),
      );
    }
  }

  for (final (variant, direction, brightness, reduced) in [
    ('right to left', TextDirection.rtl, Brightness.light, false),
    ('in dark', TextDirection.ltr, Brightness.dark, false),
    ('under Reduce Motion', TextDirection.ltr, Brightness.light, true),
  ]) {
    testWidgets(
      'it goes under a sheet in a tab $variant',
      (tester) => expectUnder(
        tester,
        holder: _Holder.copy,
        way: _Way.sheet,
        place: _Place.tab,
        direction: direction,
        brightness: brightness,
        reduced: reduced,
      ),
    );
  }

  testWidgets('it stays in its place as it goes under, wherever the navigator '
      'stands', (tester) async {
    final [alone, under] = [
      for (final way in const [_Way.none, _Way.sheet])
        await _Stage(
          tester,
          holder: _Holder.copy,
          way: way,
          above: true,
          place: _Place.inset,
        ).frames(),
    ];
    Rect held(Uint32List picture) => _blocks([
      for (final pixel in picture)
        (pixel & 0xFF) > 100 &&
            (pixel >> 8 & 0xFF) < 40 &&
            (pixel >> 16 & 0xFF) > 100,
    ], _window.width.toInt()).reduce((a, b) => a.expandToInclude(b));

    for (var frame = 0; frame < 3; frame++) {
      expect(held(under[frame]), held(alone[frame]), reason: 'frame $frame');
    }
  });

  testWidgets('the menu of a bar over all pages stays above the page that '
      'comes, and as it is', (tester) async {
    await expectUnder(tester, holder: _Holder.item, way: _Way.push);
  });

  testWidgets('a page that is popped takes what the menu lifted along, over '
      'the one it uncovers', (tester) async {
    await expectUnder(tester, holder: _Holder.copy, way: _Way.uncovered);
  });
}
