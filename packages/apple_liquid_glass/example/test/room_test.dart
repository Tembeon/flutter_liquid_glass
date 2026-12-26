import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_example/app.dart';
import 'package:apple_liquid_glass_example/components/bench.dart';
import 'package:apple_liquid_glass_example/components/button_page.dart';
import 'package:apple_liquid_glass_example/components/components_page.dart';
import 'package:apple_liquid_glass_example/components/mini_window.dart';
import 'package:apple_liquid_glass_example/components/navigation_bar_page.dart';
import 'package:apple_liquid_glass_example/components/page_control_page.dart';
import 'package:apple_liquid_glass_example/components/stepper_page.dart';
import 'package:apple_liquid_glass_example/components/surface_page.dart';
import 'package:apple_liquid_glass_example/glass/glass_page.dart';
import 'package:apple_liquid_glass_example/greenhouse/greenhouse_card.dart';
import 'package:apple_liquid_glass_example/greenhouse/greenhouse_page.dart';
import 'package:apple_liquid_glass_example/greenhouse/leaf_gauge.dart';
import 'package:apple_liquid_glass_example/greenhouse/pour_button.dart';
import 'package:apple_liquid_glass_example/home.dart';
import 'package:apple_liquid_glass_example/moments/island_page.dart';
import 'package:apple_liquid_glass_example/motion/motion_page.dart';
import 'package:apple_liquid_glass_example/motion/own_control.dart';
import 'package:apple_liquid_glass_example/scenes/lava_page.dart';
import 'package:apple_liquid_glass_example/scenes/lens_page.dart';
import 'package:apple_liquid_glass_example/scenes/pads_page.dart';
import 'package:apple_liquid_glass_example/settings.dart';
import 'package:apple_liquid_glass_example/settings_sheet.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// The gallery's pages in the windows and at the text sizes that leave them
// the least room: what they say is read whole.

final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);

const _smallest = GlassTestWindow(
  '320 x 568',
  size: Size(320, 568),
  padding: EdgeInsets.only(top: 20),
);

// The largest text size, where body text is 53 points for 17.
const double _largest = 53 / 17;

Future<void> _open(
  WidgetTester tester,
  Widget home, {
  GlassTestWindow window = GlassTestWindows.iPhone,
  double textScale = 1,
}) async {
  window.apply(tester);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    GalleryApp(
      settings: const GallerySettings(renderer: GalleryRenderer.flat),
      home: home,
    ),
  );
  for (var i = 0; i < 60; i++) {
    await tester.pump(glassPumpStep);
  }
}

// Checks that [text] is drawn whole on one line inside [box].
void _onOneLineIn(WidgetTester tester, String text, Rect box) {
  final found = find.text(text);
  final paragraph = tester.renderObject<RenderParagraph>(found);
  expect(
    paragraph.size.height,
    lessThanOrEqualTo(paragraph.getMaxIntrinsicHeight(double.infinity) + 1),
    reason: '"$text" stands on one line',
  );
  final drawn = tester.getRect(found);
  expect(drawn.left, greaterThanOrEqualTo(box.left), reason: text);
  expect(drawn.right, lessThanOrEqualTo(box.right), reason: text);
  expect(drawn.top, greaterThanOrEqualTo(box.top), reason: text);
  expect(drawn.bottom, lessThanOrEqualTo(box.bottom), reason: text);
}

// Where a page's large title [text] stands, whose bar holds it inline too.
Rect _largeTitle(WidgetTester tester, String text) => find
    .text(text)
    .evaluate()
    .map(
      (element) => tester.getRect(find.byElementPredicate((e) => e == element)),
    )
    .reduce((a, b) => a.height > b.height ? a : b);

void main() {
  testWidgets("a bench's panel beside the stage keeps out of the safe area at "
      'its own side alone, its heading on one line', (tester) async {
    for (final textScale in [1.0, _largest]) {
      await _open(
        tester,
        const ButtonPage(),
        window: GlassTestWindows.iPhoneLandscape,
        textScale: textScale,
      );
      final panel = tester.getRect(find.byKey(BenchPage.panelKey));
      _onOneLineIn(tester, 'Customize', panel);
      expect(
        tester.getRect(find.text('Customize')).left,
        moreOrLessEquals(panel.left + 20),
      );
      await tester.pumpWidget(const SizedBox());
    }
  }, variant: _ios);

  testWidgets("a bench's sheet opens below the stage on the smallest phone", (
    tester,
  ) async {
    await _open(tester, const PageControlPage(), window: _smallest);
    final bench = tester.widget<BenchPage>(
      find.byWidgetPredicate((widget) => widget is BenchPage),
    );
    final stage = tester.element(find.byKey(BenchPage.stageKey));
    expect(
      tester.getRect(find.byType(GlassSheetBackground)).top,
      greaterThanOrEqualTo(
        MediaQuery.paddingOf(stage).top + bench.stageHeight - 0.5,
      ),
    );
  }, variant: _ios);

  testWidgets('the labels on glass of one size are drawn whole at the largest '
      'text size', (tester) async {
    await _open(tester, const SurfacePage(), textScale: _largest);
    _onOneLineIn(
      tester,
      'Glass',
      tester.getRect(
        find
            .ancestor(
              of: find.text('Glass'),
              matching: find.byType(GlassSurface),
            )
            .first,
      ),
    );
    await _open(tester, const GlassGalleryPage(), textScale: _largest);
    for (final name in ['Clear', 'Regular']) {
      await tester.scrollUntilVisible(
        find.text(name),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      _onOneLineIn(
        tester,
        name,
        tester.getRect(
          find
              .ancestor(
                of: find.text(name),
                matching: find.byType(GlassSurface),
              )
              .first,
        ),
      );
    }
    await _open(tester, const MotionPage(), textScale: _largest);
    _onOneLineIn(
      tester,
      'Tap me',
      tester.getRect(
        find
            .ancestor(
              of: find.text('Tap me'),
              matching: find.byType(GlassSurface),
            )
            .first,
      ),
    );
  }, variant: _ios);

  testWidgets(
    'the count beside the stepper has room at the largest text size',
    (
      tester,
    ) async {
      await _open(tester, const StepperPage(), textScale: _largest);
      final count = find.descendant(
        of: find.byKey(BenchPage.stageKey),
        matching: find.byType(MotionNumericText),
      );
      // A digit of the test's font is as wide as the text is high.
      expect(tester.getSize(count).width, greaterThanOrEqualTo(34 * _largest));
    },
    variant: _ios,
  );

  testWidgets("the Greenhouse card's text is whole at every text size", (
    tester,
  ) async {
    for (final textScale in [1.0, 23 / 17, _largest]) {
      await _open(
        tester,
        const GlassPageScaffold(
          child: SingleChildScrollView(child: GreenhouseCard()),
        ),
        window: _smallest,
        textScale: textScale,
      );
      final card = tester.getRect(find.byType(GreenhouseCard));
      _onOneLineIn(tester, 'Greenhouse', card);
      final line = tester.renderObject<RenderParagraph>(
        find.text('The whole package on one screen'),
      );
      expect(
        line.size.height,
        greaterThanOrEqualTo(line.getMaxIntrinsicHeight(line.size.width)),
        reason: 'at $textScale',
      );
      expect(
        tester
            .getRect(find.text('The whole package on one screen'))
            .overlaps(tester.getRect(find.byType(GlassButton))),
        isFalse,
      );
      await tester.pumpWidget(const SizedBox());
    }
  }, variant: _ios);

  testWidgets("the catalog's introduction lines up with its title and its "
      'card', (tester) async {
    await _open(tester, const GalleryHome());
    final intro = tester.getRect(find.textContaining('Open one to try it'));
    final card = tester.getRect(find.byType(GreenhouseCard));
    expect(intro.left, card.left);
    expect(
      _largeTitle(tester, 'Components').left,
      moreOrLessEquals(card.left, epsilon: 0.5),
    );
  }, variant: _ios);

  testWidgets('the settings sheet across a phone on its side keeps its title '
      'in the safe area, and its cards stand on a grouped background', (
    tester,
  ) async {
    await _open(
      tester,
      const GalleryHome(),
      window: GlassTestWindows.iPhoneLandscape,
    );
    unawaited(showGallerySettings(tester.element(find.byType(ComponentsPage))));
    await tester.settleMotion();
    expect(
      tester.getRect(find.text('Settings').last).left,
      greaterThanOrEqualTo(GlassTestWindows.iPhoneLandscape.padding.left),
    );
    final background = tester.widget<GlassSheetBackground>(
      find.byType(GlassSheetBackground),
    );
    int drawn(Color color) => GlassDynamicColor.resolve(
      color,
      tester.element(find.byType(GlassSheetBackground)),
    ).toARGB32();
    expect(
      drawn(background.details.style.backgroundColor!),
      drawn(GlassColors.systemGroupedBackground),
    );
  }, variant: _ios);

  testWidgets("the watering button's drop grows with its text", (tester) async {
    double share() {
      final button = find.byType(PourButton);
      Finder inside(Finder what) => find.descendant(of: button, matching: what);
      return tester.getRect(inside(find.byType(Icon))).height /
          tester.getRect(inside(find.text('Hold to water'))).height;
    }

    await _open(tester, const GreenhousePage());
    final usual = share();
    await _open(tester, const GreenhousePage(), textScale: _largest);
    expect(share(), moreOrLessEquals(usual, epsilon: 0.1));
  }, variant: _ios);

  testWidgets("the leaf holds its reading in every window and at every text "
      'size', (tester) async {
    for (final (window, textScale) in [
      (GlassTestWindows.iPhone, 1.0),
      (GlassTestWindows.iPhone, _largest),
      (GlassTestWindows.iPhoneLandscape, 1.0),
    ]) {
      await _open(
        tester,
        const GreenhousePage(),
        window: window,
        textScale: textScale,
      );
      final leaf = tester.getRect(find.byType(LeafGauge));
      final outline = leafPath(leaf.size).shift(leaf.topLeft);
      for (final text in ['38%', 'South bed']) {
        final drawn = tester.getRect(find.text(text));
        for (final side in [drawn.centerLeft, drawn.centerRight]) {
          expect(
            outline.contains(side),
            isTrue,
            reason: '"$text" in $window at $textScale',
          );
        }
        expect(drawn.height, greaterThan(9), reason: '"$text" in $window');
      }
      await tester.pumpWidget(const SizedBox());
    }
  }, variant: _ios);

  testWidgets('a page in miniature stands clear of a sidebar over the bench, '
      'its own bars at its own sides', (tester) async {
    const GlassTestWindow(
      'a desktop window',
      size: Size(900, 700),
      devicePixelRatio: 1,
    ).apply(tester);
    await tester.pumpWidget(
      const GalleryApp(
        settings: GallerySettings(
          renderer: GalleryRenderer.flat,
          tabLayout: GalleryTabLayout.desktop,
        ),
      ),
    );
    await tester.settleMotion();
    GlassTabStack.of(tester.element(find.byType(ComponentsPage))).push(
      const GlassPage<void>(title: 'Bars', child: NavigationBarPage()),
    );
    await tester.settleMotion();
    final page = tester.element(find.byType(NavigationBarPage));
    final sidebar = MediaQuery.paddingOf(page).left;
    expect(sidebar, greaterThan(200));
    final mini = tester.getRect(find.byType(MiniWindow));
    expect(mini.left, greaterThanOrEqualTo(sidebar));
    final title = _largeTitle(tester, 'Journal');
    expect(title.left, inInclusiveRange(mini.left, mini.left + 40));
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('the scenes keep their controls in the safe area of a phone on '
      'its side, and whole on the smallest phone', (tester) async {
    const window = GlassTestWindows.iPhoneLandscape;
    for (final page in const [LavaPage(), PadsPage(), LensPage()]) {
      await _open(tester, page, window: window);
      final controls = tester.getRect(
        find.byWidgetPredicate((widget) => widget is GlassSegmentedControl),
      );
      expect(
        controls.right,
        lessThanOrEqualTo(window.size.width - window.padding.right),
        reason: '$page',
      );
      for (final button in find.byType(GlassButton).evaluate()) {
        expect(
          tester.getRect(find.byWidget(button.widget)).left,
          greaterThanOrEqualTo(window.padding.left),
          reason: '$page',
        );
      }
      await tester.pumpWidget(const SizedBox());
      await _open(tester, page, window: _smallest);
      expect(tester.takeException(), isNull, reason: '$page');
      await tester.pumpWidget(const SizedBox());
    }
  }, variant: _ios);

  testWidgets("the settings' glass slider has a length to drag at the largest "
      'text size', (tester) async {
    await _open(
      tester,
      const GalleryHome(),
      window: _smallest,
      textScale: _largest,
    );
    unawaited(
      showGallerySettings(tester.element(find.byType(ComponentsPage))),
    );
    await tester.settleMotion();
    final slider = find.byType(GlassSlider, skipOffstage: false);
    await tester.scrollUntilVisible(
      slider,
      200,
      scrollable: find
          .descendant(
            of: find.byType(RawGlassSheet),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(tester.getSize(slider).width, greaterThan(120));
  }, variant: _ios);

  testWidgets("the settings' glass slider has a length to drag on half of a "
      'folded phone', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      const GalleryApp(
        settings: GallerySettings(
          renderer: GalleryRenderer.flat,
          pose: GalleryPose.halfOpen,
        ),
      ),
    );
    await tester.settleMotion();
    unawaited(
      showGallerySettings(tester.element(find.byType(ComponentsPage))),
    );
    await tester.settleMotion();
    // The words beside it overflowed the row.
    expect(
      tester.getSize(find.byType(GlassSlider, skipOffstage: false)).width,
      greaterThan(80),
    );
  }, variant: _ios);

  testWidgets("the care log's rows stand on a grouped background", (
    tester,
  ) async {
    await _open(tester, const GreenhousePage());
    await tester.tap(find.bySemanticsLabel('Care log'));
    await tester.settleMotion();
    final page = tester.widget<GlassPageScaffold>(
      find.ancestor(
        of: find.text('Cut the tulips'),
        matching: find.byType(GlassPageScaffold),
      ),
    );
    expect(page.backgroundColor, GlassColors.systemGroupedBackground);
  }, variant: _ios);
  testWidgets("the buttons of the motion page's own control stand in one line, "
      'from where the row above them starts', (tester) async {
    final recording = KnobRecording(KnobMotion());
    await _open(
      tester,
      ListView(children: [OwnControlSection(recording: recording)]),
    );
    Rect glassOf(String label) => tester.getRect(
      find.ancestor(of: find.text(label), matching: find.byType(GlassButton)),
    );
    final (pressed, reset) = (glassOf('Pressed 0'), glassOf('Reset'));
    expect(reset.top, moreOrLessEquals(pressed.top, epsilon: 0.5));
    expect(reset.bottom, moreOrLessEquals(pressed.bottom, epsilon: 0.5));
    expect(
      pressed.left,
      moreOrLessEquals(tester.getRect(find.text('Night')).left, epsilon: 0.5),
    );
  });

  testWidgets("a bench's panel stands beside the stage only where both have "
      'room', (tester) async {
    for (final (size, beside) in const [
      (Size(329, 497), false),
      (Size(568, 320), true),
    ]) {
      await _open(
        tester,
        const ButtonPage(),
        window: GlassTestWindow('$size', size: size),
      );
      expect(tester.takeException(), isNull, reason: '$size');
      expect(
        tester.getRect(find.byKey(BenchPage.panelKey)).left,
        beside ? 568 - 340 : 0,
        reason: '$size',
      );
      await tester.pumpWidget(const SizedBox());
    }
  }, variant: _ios);

  testWidgets('the two surfaces keep to a stage narrower than they are', (
    tester,
  ) async {
    for (final size in const [Size(320, 568), Size(568, 320)]) {
      await _open(
        tester,
        const SurfacePage(),
        window: GlassTestWindow('$size', size: size),
      );
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.pumpWidget(const SizedBox());
    }
  }, variant: _ios);

  testWidgets("the greenhouse's controls keep to any window", (tester) async {
    for (final size in const [
      Size(672, 393),
      Size(568, 320),
      Size(480, 280),
      Size(320, 300),
      Size(320, 568),
    ]) {
      await _open(
        tester,
        const GreenhousePage(),
        window: GlassTestWindow(
          '$size',
          size: size,
          padding: const EdgeInsets.only(top: 24, bottom: 20),
        ),
      );
      expect(tester.takeException(), isNull, reason: '$size');
      final water = tester.getRect(find.byType(PourButton));
      expect(water.bottom, lessThanOrEqualTo(size.height), reason: '$size');
      expect(water.right, lessThanOrEqualTo(size.width), reason: '$size');
      await tester.pumpWidget(const SizedBox());
    }
  }, variant: _ios);

  testWidgets("the greenhouse's card keeps to the column a wide sidebar "
      'leaves', (tester) async {
    await _open(
      tester,
      const Center(child: SizedBox(width: 84, child: GreenhouseCard())),
    );
    expect(tester.takeException(), isNull);
  }, variant: _ios);

  testWidgets('the street stands still under a keyboard, which it has no text '
      'for', (tester) async {
    await _open(
      tester,
      const IslandPage(),
      window: GlassTestWindows.iPhoneLandscape,
    );
    final timer = find.byType(GlassButton).first;
    final stood = tester.getRect(timer);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 201 * tester.view.devicePixelRatio,
    );
    await tester.pumpMotionFrames(60);
    expect(tester.takeException(), isNull);
    expect(tester.getRect(timer), stood);
  }, variant: _ios);
}
