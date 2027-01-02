import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_example/app.dart';
import 'package:apple_liquid_glass_example/brands/brand_app.dart';
import 'package:apple_liquid_glass_example/brands/brands.dart';
import 'package:apple_liquid_glass_example/brands/brands_page.dart';
import 'package:apple_liquid_glass_example/components/components_page.dart';
import 'package:apple_liquid_glass_example/glass/glass_page.dart';
import 'package:apple_liquid_glass_example/greenhouse/greenhouse_page.dart';
import 'package:apple_liquid_glass_example/home.dart';
import 'package:apple_liquid_glass_example/moments/moments_section.dart';
import 'package:apple_liquid_glass_example/motion/motion_page.dart';
import 'package:apple_liquid_glass_example/scenes/lava_page.dart';
import 'package:apple_liquid_glass_example/scenes/lens_page.dart';
import 'package:apple_liquid_glass_example/scenes/pads_page.dart';
import 'package:apple_liquid_glass_example/settings.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A page of the gallery to walk.
class const WalkedPage(
  final String name,
  final Widget Function() build, {

  /// Whether it is the app's first screen, with nothing to go back to.
  final bool isHome = false,
});

/// Every page of the gallery, as its catalog, its tabs and its brands open it.
final walkedPages = <WalkedPage>[
  for (final (_, _, title, _, page) in MomentsSection.pages)
    WalkedPage(title, page),
  const WalkedPage('Lava', LavaPage.new),
  const WalkedPage('Pads', PadsPage.new),
  const WalkedPage('Lens', LensPage.new),
  const WalkedPage('Greenhouse', GreenhousePage.new),
  const WalkedPage('Motion', MotionPage.new),
  const WalkedPage('Glass', GlassGalleryPage.new),
  const WalkedPage('Brands', BrandsPage.new),
  for (final brand in brands)
    WalkedPage(
      'Brand ${brand.name}',
      () => GlassTheme(
        data: brand.theme,
        child: BrandApp(brand: brand, onClose: () {}),
      ),
    ),
  for (final (_, _, title, _, page) in ComponentsPage.all)
    WalkedPage('$title bench', page),
  const WalkedPage('Home', GalleryHome.new, isHome: true),
];

const _trace = String.fromEnvironment('GALLERY_TRACE');
const _renderer = String.fromEnvironment(
  'GALLERY_RENDERER',
  defaultValue: 'flat',
);

/// Uses [page] for [steps] as a hand does, by the [seed], and returns what
/// jumped or was thrown, each with what had been done before it.
///
/// The seed also says whether it is dark, runs from right to left, and moves
/// under Reduce Motion.
Future<List<String>> walkPage(
  WidgetTester tester,
  WalkedPage page,
  int seed, {
  required int steps,
}) async {
  final walk = _Walk(tester, page, seed);
  await walk.start();
  for (var i = 0; i < steps; i++) {
    await walk.act();
  }
  return await walk.end();
}

class _Walk(final WidgetTester tester, final WalkedPage page, int seed) {
  final random = math.Random(seed);
  final bool dark = seed.isOdd;
  final bool rtl = (seed ~/ 2).isOdd;
  final bool reduced = seed ~/ 4 % 3 == 2;
  final List<(int, String)> log = [];
  final List<String> found = [];
  final navigator = GlobalKey<NavigatorState>();
  late final probe = GlassContinuityProbe(tester)..cuts = _cuts;
  int uncut = -1;

  Duration _now() =>
      Duration(microseconds: tester.binding.clock.now().microsecondsSinceEpoch);

  // Until when what a knob of a bench, a setting or a tab changes is new.
  int _changed = -1;
  int _tabbed = -1;
  int _flicked = -1;
  int _hurried = -1;
  int _scrolled = -1;

  // What the gallery changes at once on purpose.
  bool _cuts(GlassJump jump) {
    final GlassJump(widget: item, value: what, :frame) = jump;
    const sides = {'left', 'top', 'right', 'bottom'};
    // A knob gives the component on the stage another look, as an app's code
    // would, and itself another state. What stands around it in the panel
    // stays.
    return frame < _changed &&
            (!sides.contains(what) || !item.contains('_Panel')) ||
        frame < _tabbed ||
        // A swipe let go of at speed goes on at over four times that
        // (`NavigationPopMotion.settleVelocity`), which takes the page out in a
        // frame or two.
        frame < _flicked &&
            const {'left', 'right', 'vanishes'}.contains(what) ||
        // A scroll view let go of past its end goes on at the speed of the
        // finger before it turns, as Flutter's `BouncingScrollPhysics` has it.
        // What stood at its edge is out of it in a frame.
        frame < _scrolled &&
            const {'top', 'bottom', 'vanishes'}.contains(what) ||
        // The rings of the pads are many draws of one painter: one that comes
        // as the oldest goes takes its place in the row of them.
        page.name == 'Pads' &&
            item.startsWith('stroke (RenderCustomPaint') &&
            !item.contains('Button') ||
        // The player's title goes down before it goes across, so it never lies
        // on the picture: each part of its way is as fast as the finger that
        // threw it.
        (page.name == 'Player' || item.contains('_Player')) &&
            item.startsWith('"') &&
            const {'left', 'right'}.contains(what) ||
        // What a finger moves by more than 20 points a frame fades as fast, and
        // so grow and shrink the emoji it passes over.
        frame < _hurried &&
            (const {'opacity', 'radius'}.contains(what) ||
                item.contains('_Emoji')) ||
        // The edge a scroll fades under is the probe's own to leave alone; in
        // glass it goes by another name.
        item.contains('_RenderEdge') ||
        // In glass a thumb goes over into a lens, and what an island held into
        // an image of it: no canvas draws the one, and the other was no image.
        _renderer != 'flat' &&
            (item.contains('_LiquidLens') ||
                item.contains('_LeavingContentImage')) ||
        // The halo of a bulb is a gradient, of which the probe reads no alpha.
        page.name == 'Switch bench' &&
            item.startsWith('fill (RenderCustomPaint') &&
            const {'appears', 'vanishes'}.contains(what) ||
        // The new row is drawn from the frame its button lets go of the glass,
        // where the button stood, in its size and color.
        page.name == 'Add a row' &&
            what == 'appears' &&
            item.startsWith('fill') &&
            item.contains('_Row[') ||
        // The wheels in the cards take the value that the one on the stage
        // comes to rest on, "jumping to it".
        page.name == 'Picker bench' &&
            item.contains('_FixedExtentScrollable') &&
            !item.contains('_Followable') ||
        // Its own switch turns Reduce Motion on, under which the bar's title
        // "switches at once" (`PartPresence`).
        page.name == 'Motion' && item.contains('GlassBarTitleNode') ||
        // Under Reduce Motion a selection goes to its slot at once.
        reduced && item.contains('_SelectorRow') ||
        // A wheel lights the row in its band, however fast it turns, and brings
        // rows over its rim.
        item.contains('_FixedExtentScrollable') &&
            const {'opacity', 'radius', 'appears'}.contains(what) ||
        // The back button's chevron takes the color of what comes under it in
        // one frame, as the text of a bar does.
        item.contains('StandardComponentType.backButton') &&
            const {'red', 'green', 'blue'}.contains(what) ||
        // The digits of a number are draws of one painter: as the page slides,
        // the one that rolls in is nearest to where the one before it was.
        item.contains('RenderMotionNumericText') && what == 'opacity' ||
        // A spinner that was out of sight goes on from the spoke that the time
        // has come to.
        item.contains('GlassActivityIndicator') && what == 'opacity' ||
        // The highlight of a menu "stands there at once" on the row a finger
        // comes to, and is gone as it leaves the rows (`MenuLayerHighlight`).
        item.contains('GlassMenuHighlight') &&
            const {'appears', 'vanishes'}.contains(what) ||
        // The wheels in the header of a calendar give it another month as they
        // turn, and "a calendar marks the day that is picked at once".
        item.contains('_ScopedRepaintBoundary < _PageClip');
  }

  void _tell(String what) => log.add((probe.frame, what));

  Future<void> start() async {
    MotionClock.debugReset();
    MotionClock.debugEngineNow = _now;
    MotionClock.debugPointerClockOffset = () => Duration.zero;
    addTearDown(() {
      MotionClock.debugEngineNow = null;
      MotionClock.debugPointerClockOffset = null;
    });
    tester.view
      ..physicalSize = const Size(402, 874) * 3
      ..devicePixelRatio = 3
      ..padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
    addTearDown(tester.view.reset);
    tester.platformDispatcher
      ..platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light
      ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: reduced,
        reduceMotion: reduced,
      );
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    if (_renderer != 'flat') await tester.runAsync(precacheGlass);
    final settings = ValueNotifier(
      GallerySettings(renderer: GalleryRenderer.values.byName(_renderer)),
    );
    addTearDown(settings.dispose);
    final direction = rtl ? TextDirection.rtl : TextDirection.ltr;
    await tester.pumpWidget(
      GalleryApp(
        notifier: settings,
        home: Directionality(
          textDirection: direction,
          child: Navigator(
            key: navigator,
            onGenerateRoute: (_) => GlassPageRoute<void>(
              builder: (_) => page.isHome
                  ? page.build()
                  : const ColoredBox(color: Color(0xFF808080)),
            ),
          ),
        ),
      ),
    );
    await _frames(2);
    if (!page.isHome) _open();
    await _frames(70);
  }

  void _open() {
    _tell('opens');
    navigator.currentState!
        .push(GlassPageRoute<void>(builder: (_) => page.build()))
        .ignore();
  }

  bool get _isOpen =>
      page.isHome || (navigator.currentState?.canPop() ?? false);

  Future<void> _frame([double driven = 0]) async {
    await tester.pump(glassPumpStep);
    if (tester.takeException() case final error?
        // The toys of the surface's bench open in the gallery's own tabs.
        when !'$error'.contains('GlassTabStack.of found no tab')) {
      found.add('frame ${probe.frame}: threw $error\n${_told(probe.frame)}');
    }
    probe.sample(cut: probe.frame < uncut, driven: driven);
    if (_trace.split('-') case [final from, final to]
        when probe.frame >= int.parse(from) && probe.frame <= int.parse(to)) {
      debugPrint('---- ${probe.frame}\n${probe.drawn.join('\n')}');
    }
  }

  Future<void> _frames(int count) async {
    for (var i = 0; i < count; i++) {
      await _frame();
    }
  }

  String _told(int frame) => [
    for (final (at, what) in log)
      if (at <= frame && at > frame - 90) '    after $at: $what',
  ].join('\n');

  Future<List<String>> end() async {
    await _frames(40);
    for (final jump in probe.takeJumps()) {
      found.add('$jump\n${_told(jump.frame)}');
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    final look = [
      if (dark) 'dark' else 'light',
      if (rtl) 'rtl',
      if (reduced) 'reduced',
    ].join(', ');
    return [for (final what in found) '$look: $what'];
  }

  Future<void> act() async {
    if (!_isOpen) {
      // No hand opens it again in the frames it goes in.
      await _frames(12 + random.nextInt(40));
      _open();
      await _frames(20 + random.nextInt(50));
    }
    switch (random.nextInt(12)) {
      case 0 || 1 || 2:
        await _tap();
      case 3:
        // In quick succession, the same or another.
        for (var i = 0; i < 2 + random.nextInt(3); i++) {
          await _tap();
          await _frames(random.nextInt(8));
        }
      case 4 || 5:
        await _press();
      case 6 || 7 || 8:
        await _dragThing();
      case 9 || 10:
        await _scroll();
      case _:
        await _back();
    }
    await _frames(switch (random.nextInt(4)) {
      0 => random.nextInt(4),
      1 => 60,
      _ => random.nextInt(30),
    });
  }

  // What of the page a finger may go to, with what it is.
  (Offset, String)? _thing() {
    final window =
        Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
    final things = <(Offset, String)>[];
    for (final element in find.byWidgetPredicate(_takesTouches).evaluate()) {
      final box = element.renderObject;
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      final at = rect.intersect(window);
      // The page's own ground is what a scroll takes.
      if (at.width < 8 || at.height < 8 || rect.height > 600) continue;
      final result = tester.hitTestOnBinding(at.center);
      if (!result.path.any((entry) => entry.target == box)) continue;
      if (_nameOf(element) case final name when !_leftAlone(name)) {
        things.add((_within(at), name));
      }
    }
    return things.isEmpty ? null : things[random.nextInt(things.length)];
  }

  Offset _within(Rect rect) =>
      rect.center +
      Offset(
        (random.nextDouble() - 0.5) * rect.width * 0.6,
        (random.nextDouble() - 0.5) * rect.height * 0.6,
      );

  static bool _takesTouches(Widget widget) =>
      widget is InputRegion ||
      widget is RawGestureDetector ||
      widget is EditableText;

  // The switch to a renderer whose glass no canvas draws, which the probe does
  // not see.
  static bool _leftAlone(String name) =>
      const {'Draw in glass', 'Liquid', 'Fake'}.any(name.contains);

  static String _nameOf(Element element) {
    final names = <String>[];
    void visit(Element at) {
      if (names.length > 2) return;
      if (at.widget case Text(:final data?)) names.add(data);
      at.visitChildren(visit);
    }

    visit(element);
    var count = 0;
    var where = '';
    element.visitAncestorElements((at) {
      if ('${at.widget.runtimeType}'.contains('TabBar')) where = ' in the tabs';
      return where.isEmpty;
    });
    element.visitAncestorElements((at) {
      final widget = at.widget;
      if (widget is Semantics && widget.properties.label != null) {
        names.add(widget.properties.label!);
      }
      final type = '${widget.runtimeType}';
      if (widget is GlassButton && widget.semanticLabel != null) {
        names.add(widget.semanticLabel!);
      }
      if (type.startsWith('Glass') && count < 2) {
        count++;
        names.add(type);
      }
      return names.length < 6 && ++count < 30;
    });
    return '${names.join(' < ')}$where';
  }

  // With the time a finger's first touch has, by which a press starts.
  Future<TestGesture> _touch(Offset at) async {
    final finger = await tester.createGesture();
    await finger.down(at, timeStamp: _now());
    return finger;
  }

  // What lies at [name] of a page is used: its panel changes the component, its
  // tabs the page.
  void _uses(String name, Offset at) {
    if (page.name.endsWith('bench') &&
            (at.dy > 240 || name.contains('Built as')) ||
        // The material and its tint, on the pages that show them.
        name.startsWith(RegExp('(Clear glass|Regular glass|Tint|No tint)'))) {
      _changed = probe.frame + 6;
    }
    if (name.contains(' in the tabs')) {
      // The search's page comes in place of the tab's once the bar has made
      // room for its field.
      _tabbed = probe.frame + (name.startsWith('Search') ? 24 : 6);
    }
  }

  Future<void> _tap() async {
    final thing = _thing();
    if (thing == null) return;
    final (at, name) = thing;
    _tell('taps $name at $at');
    _uses(name, at);
    final finger = await _touch(at);
    await _frames(1 + random.nextInt(6));
    await finger.up(timeStamp: _now());
    _scrolled = probe.frame + 3;
    _uses(name, at);
  }

  Future<void> _press() async {
    final thing = _thing();
    if (thing == null) return;
    final (at, name) = thing;
    _tell('holds $name at $at');
    _uses(name, at);
    final finger = await _touch(at);
    await _rest(finger, random.nextInt(3) == 0 ? 90 : 8 + random.nextInt(50));
    if (random.nextInt(3) == 0) {
      await _go(finger, _anywhere() - at, 10 + random.nextInt(40));
    }
    _tell('lets go');
    await finger.up(timeStamp: _now());
    _scrolled = probe.frame + 3;
    _uses(name, at);
  }

  Future<void> _go(TestGesture finger, Offset by, int count) async {
    _tell('goes by $by in $count');
    if (by.distance / count > 20) _hurried = probe.frame + count + 2;
    for (var i = 0; i < count; i++) {
      if (_changed > probe.frame) _changed = probe.frame + 6;
      await finger.moveBy(by / count.toDouble(), timeStamp: _now());
      await _frame(by.distance / count);
    }
  }

  // No finger that rests is still: it lets go at the speed it trembles at.
  Future<void> _rest(TestGesture finger, int count) async {
    for (var i = 0; i < count; i++) {
      await finger.moveBy(Offset(i.isEven ? 0.3 : -0.3, 0), timeStamp: _now());
      await _frame();
    }
  }

  Offset _anywhere() => Offset(
    20 + random.nextDouble() * 360,
    80 + random.nextDouble() * 740,
  );

  Future<void> _dragThing() async {
    final thing = _thing();
    if (thing == null) return;
    final (at, name) = thing;
    _tell('drags $name at $at');
    _uses(name, at);
    final finger = await _touch(at);
    await _rest(finger, random.nextInt(3) == 0 ? 30 : random.nextInt(4));
    // At every speed, along it, across it and back.
    for (var i = 0; i < 1 + random.nextInt(3); i++) {
      final far = 20 + random.nextDouble() * 260;
      final by = switch (random.nextInt(4)) {
        0 => Offset(random.nextBool() ? far : -far, 0),
        1 => Offset(0, random.nextBool() ? far : -far),
        2 => Offset(random.nextDouble() * 30 - 15, random.nextDouble() * -300),
        _ => _anywhere() - at,
      };
      _uses(name, at);
      await _go(finger, by, const [4, 8, 16, 40, 90][random.nextInt(5)]);
      if (random.nextInt(3) == 0) await _rest(finger, random.nextInt(20));
    }
    _tell('lets go');
    await finger.up(timeStamp: _now());
    _scrolled = probe.frame + 3;
    if (_hurried > probe.frame) _flicked = probe.frame + 5;
    _uses(name, at);
  }

  Future<void> _scroll() async {
    final at = Offset(
      30 + random.nextDouble() * 340,
      300 + random.nextDouble() * 400,
    );
    _tell('scrolls at $at');
    final finger = await _touch(at);
    await _go(
      finger,
      Offset(0, random.nextDouble() * 500 - 300),
      5 + random.nextInt(25),
    );
    await finger.up(timeStamp: _now());
    _scrolled = probe.frame + 3;
  }

  Future<void> _back() async {
    if (page.isHome) return await _scroll();
    final at = Offset(rtl ? 399 : 3, 400);
    _tell('goes back by the edge');
    final finger = await _touch(at);
    final far = random.nextInt(3) == 0 ? 90.0 : 300.0;
    await _go(finger, Offset(rtl ? -far : far, 0), 8 + random.nextInt(30));
    if (random.nextInt(3) == 0) {
      await _rest(finger, 12);
    }
    _tell('lets go');
    _flicked = probe.frame + 5;
    await finger.up(timeStamp: _now());
  }
}
