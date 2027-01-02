// Plays the script of every demo at the frame rate of its recording and holds
// it to motion: nothing it draws jumps from one frame to the next. It draws
// flat glass, whose bodies GlassContinuityProbe reads as it reads any fill;
// what a painter of the demo's own draws in many strokes is for the eye, on
// the recorder's sheets.
//
// A demo that cuts on purpose, as one that swaps its page or marks what is
// chosen at once, says so in [_cuts].
//
// One demo: --name 'switch/basic'. What it draws around a jump:
// --dart-define=CONTINUITY_TRACE=240-250.

import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/registry.g.dart';
import 'package:glass_docs_demos/src/record/stage_demo.dart';

import '../record/registry.g.dart';
import 'src/takes.dart';

const _fps = 60;
const _step = Duration(microseconds: 1000000 ~/ _fps);

final List<int> _trace = [
  for (final frame in const String.fromEnvironment(
    'CONTINUITY_TRACE',
  ).split('-'))
    ?int.tryParse(frame),
];

// A draw of a painter that the demo brings. The probe tells its strokes apart
// by where they lie alone, and takes one for its neighbour.
const _painted = 'RenderCustomPaint|_RenderInk';

/// What a demo changes at once on purpose, as a pattern of what jumps: what of
/// it does, and what draws it (`vanishes: "Places" (RenderParagraph < …`).
const Map<String, String> _cuts = {
  // Painters of their own, of many strokes. What they draw on: a chart, a plot
  // that starts over, a keyboard, a machine.
  'apps/photo_editor': _painted,
  'blocks/scrub_chart': '$_painted|RenderMotionNumericText',
  'blocks/year_chart': _painted,
  'custom_renderer/ink':
      '$_painted|GlassSliderThumb|GlassSwitch|RenderFlatGlass',
  'laws/activity': _painted,
  'laws/compose': _painted,
  'laws/menu': _painted,
  'laws/sheet': _painted,
  'laws/sidebar': _painted,
  'laws/sky_switch': _painted,
  'laws/stops': _painted,
  'looks/hold_button': _painted,
  'looks/leaf_dots': _painted,
  'looks/moon_day': _painted,
  'looks/sprout_refresh': _painted,
  'looks/water_tube': _painted,
  'motion_follow/band': _painted,
  'motion_follow/ruler': _painted,
  'motion_haptics/timer': _painted,
  'motion_overview/interrupted': _painted,
  'moves/pads': _painted,
  'own_control/knob': _painted,
  'own_control/turn': _painted,
  'page_control/raw': _painted,
  'raw/deck': _painted,
  'raw/languages': _painted,
  'raw/listening': _painted,
  'raw/paper': _painted,
  'raw/transit': '$_painted|_FixedExtentScrollable|RawGlassButton',
  'safe_area_bar/keyboard': '$_painted|_Bubble|RenderParagraph',
  'safe_area_bar/note': '$_painted|GlassListRowBody',
  'slider/raw': _painted,
  'springs/presets': _painted,
  'text_and_symbols/tickets': '$_painted|RenderMotionNumericText',
  'tooltip/parts': '$_painted|_TipPlace',
  'tooltip/raw': '$_painted|_TipPlace',
  'tooltip/regions': '$_painted|_TipPlace|GlassTooltipPanel',
  // A finger's row of words that run anew as their column or their size
  // changes: a line ends elsewhere.
  'slider/ticks': 'Ferns unroll',
  'split_view/parts': 'Snow on the pass',
  'split_view/resize': 'Snow on the pass|GlassListRow',
  'text_field/composer':
      'GlassSurface|RawGlassTextField|RenderEditable|GlassButton',
  'typography/dynamic_type': 'RenderParagraph',
  // What it says are times this machine took: with a figure less in them its
  // lines run anew, on a platter of another size.
  'frame_report/overlay': 'LiquidGlassReportOverlay',
  // Another page, list or look stands there at once, which is what the demo
  // is about.
  'blocks/assistant': 'Turn#|GlassButton|RenderParagraph',
  'blocks/command_palette': '_SingleChildViewport',
  'clock/code_field': '_DigitBox',
  'existing_app/one_page': '_CupertinoBackGestureDetector',
  'first_app/tabs':
      'GlassListRow|_RowStack|_SectionLabel|_LiftShadow|_ScrollAway|_BarItem',
  'first_app/theme': '_IslandHost|GlassListRow|_RowStack|_SectionLabel|_LiftShadow|_ScrollAway|_BarItem|GlassSwitch|_BarIslands|_SliverCardFill|GlassBarTitle',
  'guide_accessibility/settings': 'GlassSurface|GlassButton',
  'home/app': '^vanishes: "Places" .*_CrampedTitleDrops',
  'list/layouts': 'GlassListRow|_RowStack|_SectionLabel|_LiftShadow|_SliverRow|GlassListSection',
  'motion_layout/appear': '_Train',
  'moves/knob': '_SectionLabel',
  'moves/notes': 'GlassListRow',
  'navigation_bar/search': 'GlassListRow',
  'navigation_bar/titles':
      'RenderImage|GlassListRow|_SectionLabel|_LiftShadow|GlassBarTitleNode',
  // The button's icon gives its place to the leaves as it is let go of.
  'looks/breathing_leaves': '$_painted|^vanishes: .*GlassButtonLabel',
  // The card says the words of its button itself, whole from the start, where a
  // finger had dimmed them.
  'motion_presentations/card': '^opacity: "Lake path"',
  'progress/timer': 'Sending to Ines|Dinner on Friday',
  'scope/settings': '.',
  'search_field/toolbar': '_ScrollAway',
  'section_index/basic': 'GlassListRow|_SectionLabel',
  'section_index/style': 'GlassListRow|_SectionLabel',
  'split_view/pages':
      'GlassBarTitleNode|_BarIslands|RenderImage|RenderParagraph',
  'split_view/window':
      'GlassBarTitleNode|_BarIslands|_BarItem|RenderImage|RenderParagraph',
  'tab_bar/held': '_ScrollAway',
  'tab_bar/notebook': '_Note',
  'tab_bar/search': '^vanishes: "[^"]+, [^"]+" .*_InVerticalScroll',
  'testing_accessibility/settings': '.',
  'toolbar/search': 'GlassListRow|_ScrollAway',
  // What is chosen, held or lit is marked at once.
  'apps/greenhouse': '_IslandContent',
  'bar_items/basic': '_ItemBox',
  'blocks/shelf': '_ItemBox|_Stretched',
  'blocks/token_field': 'GlassButton|GlassListRow',
  'button/loading': 'GlassButton',
  'list/raw': 'RawGlassListRow',
  'looks/draining_toast': 'GlassButtonLabel',
  'looks/drop_search': '_IslandContent',
  'looks/leaf_menu': '_LeafRow',
  'looks/seed_packets': '_Packet|RawGlassReorderHandle',
  'menu/faces': '^(appears|vanishes): fill .*_ZonesHost',
  'menu/style': 'GlassMenuHighlight',
  'motion_gestures/stages': 'RenderDecoratedBox',
  'motion_keyboard/player': '_Cap',
  'motion_keyboard/scenes': '_Cap|RenderDecoratedBox',
  'page_control/timer': 'GlassPageControlIndicators',
  'section_index/raw': '_SectionsScope',
  'segmented_control/momentary': 'GlassSelectorLens',
  'switch/on_off_labels': 'GlassSwitchLabels',
  'tab_scaffold/binder':
      '^(appears|vanishes|red|green|blue): fill .*_SlotPlace|_Page',
  'tab_scaffold/groups': '^opacity: .*GlassTabSidebarRow',
  'traits/appearance': 'GlassSelectorLens',
  // Digits that roll and rows of a wheel, which the probe takes for one
  // another.
  'apps/weather': 'RenderMotionNumericText',
  'blocks/price_range': 'RenderMotionNumericText',
  'motion_gestures/dial': 'RenderMotionNumericText',
  'picker/controller': '_FixedExtentScrollable',
  'picker/frame': '_FixedExtentScrollable',
  'picker/raw': '_FixedExtentScrollable',
  'scroll_indicator/style': 'GlassListRow',
  // Glass that a shader draws all the same, as the demo asks for it.
  'guide_theme/brand': 'GlassSwitchThumb',
  // Bars, sheets and pages that take over from one another: the glass of a
  // lifted button goes on at its resting size as what grows out of it, and a
  // large title is back with its bar.
  'page_route/bar_zoom': '_BarIslands|_BarItem',
  'sheet/zoom_button': 'GlassSheetBackground',
  'blocks/draft': '_BarIslands|_BarItem|GlassBarTitle|RawGlassTextField|_SectionLabel|_LiftShadow|RenderEditable|_CapsuleLook',
  'first_app/sheet': '_IslandHost|_BarIslands|_BarItem|GlassBarTitle|_SectionLabel|RawGlassTextField|_LiftShadow|GlassListRow|_RowStack',
  'blocks/poured_page': 'GlassPlaceStyle|GlassSourceScope',
  'blocks/board': '_Pose',
  'navigation_bar/island': '_BarIslands|_IslandContent',
  'tab_bar/accessory': '_Accessory',
  // Items that are there or not, and windows that change their class.
  'apps/camera': '$_painted|_ShutterFace',
  'apps/chat': '_RowActionsScope|_Reaction|GlassButton|RenderDecoratedBox|RenderImage|_Bubble',
  'apps/reader': 'GlassSlider|RenderMotionNumericText|_IslandContent|_SegmentLabel|GlassSelector|_Paragraph|RenderParagraph',
  'apps/timer': '$_painted|RenderMotionNumericText|_IslandContent',
  'alert/text_field': 'GlassAlertActionButton',
  'pop_up_button/groups': 'GlassMenuRow|GlassMenuCheckmark|_MenuElement',
  'tab_scaffold/basic': 'RenderImage|_ScrollAway|_BarIslands|_BarItem',
  'tab_scaffold/own_panel': 'RenderImage|_ScrollAway',
  'refresh/basic': 'GlassListRow|_LiftShadow',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadFonts();
    drawOnlyWhatIsRead();
  });

  test('every demo that cuts has a script', () {
    expect(_cuts.keys.toSet().difference(scripts.keys.toSet()), isEmpty);
  });

  for (final MapEntry(key: id, value: script) in scripts.entries) {
    if (script.seconds == 0) continue;
    testWidgets('$id moves without a jump', (tester) async {
      final cut = switch (_cuts[id]) {
        final pattern? => RegExp(pattern),
        null => null,
      };
      try {
        final player = await stageDemo(
          tester,
          demo: demos[id]!,
          script: script,
          brightness: Brightness.light,
          fps: _fps,
          density: 1,
          renderer: const FlatGlassRenderer(),
        );
        final probe = GlassContinuityProbe(tester)
          ..cuts = ((jump) =>
              jump.widget.contains('TouchDots') ||
              (cut?.hasMatch('${jump.value}: ${jump.widget}') ?? false))
          ..sample();
        for (var frame = 0; frame <= script.seconds * _fps; frame++) {
          final before = {
            for (final mark in player.touches.marks) mark: mark.at,
          };
          await player.play(frame);
          var driven = 0.0;
          for (final mark in player.touches.marks) {
            if (before[mark] case final at?) {
              driven = math.max(driven, (mark.at - at).distance);
            }
          }
          await tester.pump(_step);
          probe.sample(step: _step, driven: driven);
          if (_trace case [final from, final to]
              when probe.frame >= from && probe.frame <= to) {
            debugPrint('---- ${probe.frame}\n${probe.drawn.join('\n')}');
          }
        }
        expect(probe.takeJumps(), isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 6));
      } finally {
        debugDisableShadows = true;
      }
    });
  }
}
