// A page that an item of a menu opens in a navigator of its own, as each tab
// has one: the menu shows on the window, over that navigator, and goes under
// the page that comes all the same, as it does where the app has one navigator.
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
  cover,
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
  // Beside another, which the page slides in across.
  column,
  // Away from the corner the window's overlay begins in, and drawn smaller.
  inset,
}

const _column = 260.0;

Widget _page(BuildContext _) => const ColoredBox(
  color: Color(0xFF00C800),
  child: Align(alignment: Alignment(-0.8, -0.4), child: Text('Opened')),
);

Route<void> _route(_Way way, MotionSource source) => switch (way) {
  _Way.zoom => GlassPageRoute<void>(source: source, builder: _page),
  _Way.cover => glassFullScreenRoute<void>(builder: _page),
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
        _ => Align(alignment: const Alignment(-0.7, -0.3), child: _holder()),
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
    _Place.column => Row(
      textDirection: TextDirection.ltr,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: _column, child: app),
        const Expanded(child: ColoredBox(color: Color(0xFFFFFFFF))),
      ],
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

  // The app at 30 frames a second from the tap on the item until the page
  // stands.
  Future<List<Uint32List>> frames() async {
    await open();
    await tester.tap(find.text('Open'));
    final frames = <Uint32List>[];
    for (var frame = 0; frame < 24; frame++) {
      await tester.pump(const Duration(microseconds: 33333));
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
  Future<void> expectUnderPage(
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
    // One fade over another is not one fade of both: a quarter of the way
    // from the one color to the other at most.
    final fades = reduced || way == _Way.material || way == _Way.scaled;
    expect(
      _differences(
        above,
        own,
        levels: fades ? 72 : 8,
        // Beside the look a zoom begins with, its page fades in. The bar of the
        // tabs is above the page and below the menu.
        inPage:
            !way.isOver && (!fades && way == _Way.zoom || place == _Place.tab),
      ),
      isEmpty,
    );
  }

  for (final holder in _Holder.values) {
    for (final way in switch (holder) {
      _Holder.copy => _Way.values.where(
        (way) => way != _Way.none && way != _Way.own && !way.isOver,
      ),
      _Holder.button || _Holder.title => const [_Way.push],
      // What it shows stays where it was.
      _Holder.item => const <_Way>[],
      _ => const [_Way.push, _Way.zoom],
    }) {
      testWidgets(
        'what the menu of a ${holder.name} shows goes under a page that comes '
        'by ${way.name}',
        (tester) => expectUnderPage(tester, holder: holder, way: way),
      );
    }
  }

  for (final (variant, direction, brightness, reduced) in [
    ('right to left', TextDirection.rtl, Brightness.light, false),
    ('in dark', TextDirection.ltr, Brightness.dark, false),
    ('under Reduce Motion', TextDirection.ltr, Brightness.light, true),
  ]) {
    for (final way in const [_Way.push, _Way.zoom]) {
      testWidgets(
        'it goes under a page that comes by ${way.name} $variant',
        (tester) => expectUnderPage(
          tester,
          holder: _Holder.copy,
          way: way,
          direction: direction,
          brightness: brightness,
          reduced: reduced,
        ),
      );
    }
  }

  for (final way in const [_Way.push, _Way.zoom]) {
    testWidgets(
      'it goes under a page that comes by ${way.name} in a tab',
      (tester) => expectUnderPage(
        tester,
        holder: _Holder.copy,
        way: way,
        place: _Place.tab,
      ),
    );
  }

  for (final holder in _Holder.values) {
    for (final way in switch (holder) {
      _Holder.copy => _Way.values.where((way) => way.isOver),
      _ => const [_Way.sheet],
    }) {
      testWidgets(
        'what the menu of a ${holder.name} shows goes under what comes over '
        'its page by ${way.name}',
        (tester) => expectUnderPage(tester, holder: holder, way: way),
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
      (tester) => expectUnderPage(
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
      'comes', (tester) async {
    await expectUnderPage(tester, holder: _Holder.item, way: _Way.push);
  });

  testWidgets('beside the navigator the page comes in, nothing goes under it', (
    tester,
  ) async {
    final [still, comes] = [
      for (final way in const [_Way.none, _Way.push])
        await _Stage(
          tester,
          holder: _Holder.copy,
          way: way,
          above: true,
          place: _Place.column,
          dims: true,
        ).frames(),
    ];
    // Where the dim shows alone: the menu goes along with its page.
    const below = 700;
    for (final (frame, picture) in comes.indexed) {
      expect(
        [
          for (final (at, pixel) in picture.indexed)
            if (at % _window.width >= _column && at ~/ _window.width > below)
              if (_apart(pixel, still[frame][at]) > 1) at,
        ],
        isEmpty,
        reason: 'frame $frame',
      );
    }
    expect(comes.last, contains(_green));
    expect(still.last, isNot(contains(_green)));
  });

  for (final (variant, brightness) in [
    ('', Brightness.light),
    (' in dark', Brightness.dark),
  ]) {
    // By place, how bright a picture of a page that comes is with the dim over
    // it, next to what it has by the picture without one: as where the menu
    // closes alone, or all of it.
    Future<void> expectDim(
      WidgetTester tester, {
      required _Way way,
      required Iterable<Offset> dimmed,
      Iterable<Offset> lit = const [],
    }) async {
      Future<List<Uint32List>> frames(_Way way, {required bool dims}) => _Stage(
        tester,
        holder: _Holder.copy,
        way: way,
        above: true,
        brightness: brightness,
        place: _Place.tab,
        dims: dims,
      ).frames();
      final alone = await frames(_Way.none, dims: true);
      final aloneLit = await frames(_Way.none, dims: false);
      final comes = await frames(way, dims: true);
      final comesLit = await frames(way, dims: false);
      int light(List<Uint32List> frames, int frame, Offset place) {
        final at = place.dy.toInt() * _window.width.toInt() + place.dx.toInt();
        final pixel = frames[frame][at];
        return (pixel & 0xFF) + (pixel >> 8 & 0xFF) + (pixel >> 16 & 0xFF);
      }

      final first = dimmed.first;
      expect(light(alone, 0, first), lessThan(light(aloneLit, 0, first)));
      for (var frame = 0; frame < comes.length; frame++) {
        final wrong = <({Offset place, int drawn, double due})>[];
        for (final place in dimmed.followedBy(lit)) {
          final ground = light(aloneLit, frame, place);
          if (ground == 0) continue;
          final whole = light(comesLit, frame, place);
          final share = lit.contains(place)
              ? 1.0
              : light(alone, frame, place) / ground;
          final due = whole * share;
          final drawn = light(comes, frame, place);
          // Each channel of the pictures is rounded to whole levels.
          if ((drawn - due).abs() > 6 + 3 * whole / ground) {
            wrong.add((place: place, drawn: drawn, due: due));
          }
        }
        expect(wrong, isEmpty, reason: 'frame $frame');
      }
    }

    testWidgets('the dim of the menu goes evenly over a page that slides in in '
        'a tab, over its bar and beside both$variant', (tester) async {
      await expectDim(
        tester,
        way: _Way.push,
        // Above the menu, below it, and through the bar.
        dimmed: [
          for (final y in const [90.0, 640.0, 700.0, 800.0, 830.0])
            for (var x = 4.0; x < _window.width; x += 6) Offset(x, y),
        ],
      );
    });

    testWidgets('the dim of the menu goes by itself beside a page that grows '
        'out of the held widget, and leaves the page alone$variant', (
      tester,
    ) async {
      await expectDim(
        tester,
        way: _Way.zoom,
        dimmed: [
          for (var x = 4.0; x < 330; x += 6) Offset(x, 14),
        ],
        lit: [
          for (var x = 40.0; x < 200; x += 8) Offset(x, 300),
        ],
      );
    });
  }

  testWidgets('it goes by degrees under a page drawn by its own motion', (
    tester,
  ) async {
    final frames = await _Stage(
      tester,
      holder: _Holder.copy,
      way: _Way.own,
      above: true,
    ).frames();
    // A pixel of what the menu holds.
    final held = [for (final picture in frames) picture[402 * 370 + 180]];
    for (var frame = 1; frame < held.length; frame++) {
      expect(_apart(held[frame - 1], held[frame]), lessThan(100));
    }
    expect(held.last, _green);
  });
}
