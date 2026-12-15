import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass_example/backdrop.dart';
import 'package:apple_liquid_glass_example/components/component_page.dart';
import 'package:apple_liquid_glass_example/components/controls.dart';
import 'package:apple_liquid_glass_example/scenes/lava_page.dart';
import 'package:apple_liquid_glass_example/scenes/lens_page.dart';
import 'package:apple_liquid_glass_example/scenes/pads_page.dart';
import 'package:apple_liquid_glass_example/widgets.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

enum _Outline() {
  capsule,
  squircle,
  rounded,
  oval,
}

enum _Law(final GlassContainerVariant variant) {
  standard(GlassContainerVariant.standard),
  toolbar(GlassContainerVariant.toolbar),
  bouncy(
    GlassContainerVariant(
      spring: Spring.response(
        0.8,
        dampingRatio: 0.45,
        reduced: Spring.response(0.8),
      ),
      minHold: 0.2,
      maxHold: 0.4,
      holdFactor: 0.8,
      debugLabel: 'bouncy',
    ),
  ),
}

class const SurfacePage({super.key}) extends StatefulWidget {
  /// Pages built from surfaces alone, with no control of the package.
  static const toys = <(IconData, Color, String, String, Widget Function())>[
    (
      CupertinoIcons.flame_fill,
      Color(0xFFFF375F),
      'Lava',
      'GlassSurface.live in one GlassGroup',
      LavaPage.new,
    ),
    (
      CupertinoIcons.square_grid_3x2_fill,
      Color(0xFF5E5CE6),
      'Pads',
      'Lift, glow and tint on a spring a finger',
      PadsPage.new,
    ),
    (
      CupertinoIcons.search,
      GlassColors.systemGray,
      'Lens',
      'What glass does to the page under it',
      LensPage.new,
    ),
  ];

  @override
  State<SurfacePage> createState() => _SurfacePageState();
}

class _SurfacePageState() extends State<SurfacePage> {
  var _clear = false;
  var _outline = _Outline.squircle;
  var _brand = Brand.system;
  var _fuses = true;
  var _gap = 34.0;

  Glass get _glass {
    final tint = _brand.color?.withValues(alpha: 0.55);
    return _clear ? Glass.clear(tint: tint) : Glass.regular(tint: tint);
  }

  @override
  Widget build(BuildContext context) => ComponentPage(
    name: 'GlassSurface',
    summary:
        'A piece of the material under any widget: what every control of '
        'the package is made of. Surfaces in one GlassGroup fuse when '
        'they come close, and a live one reads its frame from a motion '
        'with no rebuild.',
    backdrop: Wallpaper.coast,
    stageHeight: 210,
    stage: GlassGroup(
      merge: _fuses ? const GlassMerge.spacing(30) : const GlassMerge.none(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlassSurface(
            shape: switch (_outline) {
              _Outline.capsule => LiquidRoundedSuperellipse.capsule,
              _Outline.squircle => const LiquidRoundedSuperellipse(
                radius: 34,
              ),
              _Outline.rounded => const LiquidRoundedRectangle(
                radius: 22,
              ),
              _Outline.oval => const LiquidOval(),
            },
            glass: _glass,
            child: const SizedBox(
              width: 150,
              height: 96,
              child: Center(
                child: PhotoText('Glass', size: 20, weight: FontWeight.w600),
              ),
            ),
          ),
          SizedBox(width: _gap),
          GlassSurface(
            shape: const LiquidOval(),
            glass: _glass,
            child: const SizedBox.square(
              dimension: 64,
              child: Icon(
                CupertinoIcons.drop_fill,
                color: Color(0xFFFFFFFF),
                size: 24,
              ),
            ),
          ),
        ],
      ),
    ),
    knobs: [
      ChoiceKnob<bool>(
        'Glass',
        value: _clear,
        options: const {false: 'Regular', true: 'Clear'},
        onChanged: (clear) => setState(() => _clear = clear),
      ),
      ChoiceKnob<_Outline>(
        'Shape',
        value: _outline,
        options: const {
          _Outline.capsule: 'Capsule',
          _Outline.squircle: 'Squircle',
          _Outline.rounded: 'Rounded',
          _Outline.oval: 'Oval',
        },
        onChanged: (outline) => setState(() => _outline = outline),
      ),
      ChoiceKnob<Brand>(
        'Tint',
        value: _brand,
        options: Brand.names,
        onChanged: (brand) => setState(() => _brand = brand),
      ),
      ToggleKnob(
        'The two fuse',
        value: _fuses,
        onChanged: (on) => setState(() => _fuses = on),
      ),
      AmountKnob(
        'Gap',
        value: _gap,
        max: 60,
        shows: (gap) => '${gap.round()}',
        onChanged: (gap) => setState(() => _gap = gap),
      ),
    ],
    ideas: [
      Idea(
        'Built from surfaces alone',
        'Three toys with no control of the package in them: drops with '
            'physics that fuse, pads that take every finger at once, and '
            'a lens to drag over a page.',
        flush: true,
        child: GlassListSection(
          children: [
            for (final (icon, color, title, note, page) in SurfacePage.toys)
              GlassListRow(
                leading: SettingsIcon(icon: icon, color: color),
                title: Text(title),
                subtitle: Text(note),
                accessories: const [GlassListAccessory.disclosureIndicator()],
                onPressed: () => GlassTabStack.of(
                  context,
                ).push(GlassPage(title: title, child: page())),
              ),
          ],
        ),
      ),
    ],
  );
}

class const IslandPage({super.key}) extends StatefulWidget {
  @override
  State<IslandPage> createState() => _IslandPageState();
}

class _IslandPageState() extends State<IslandPage> {
  static const _white = Color(0xFFFFFFFF);

  // Where the islands of the stage go: each new spot stands 14 points from
  // the one before it and farther from every other.
  static const _spots = [
    (Offset.zero, CupertinoIcons.pencil),
    (Offset(62, 0), CupertinoIcons.share),
    (Offset(124, 0), CupertinoIcons.trash),
    (Offset(124, 62), CupertinoIcons.heart_fill),
    (Offset(186, 62), CupertinoIcons.star_fill),
    (Offset(248, 62), CupertinoIcons.bookmark_fill),
  ];

  var _transition = GlassIslandTransition.matched;
  var _spacing = 24.0;
  var _law = _Law.standard;
  final _pressed = GlassIslandController();
  late final _pad = [FollowInteraction(_pressed.press)];
  var _grown = 3;
  var _across = false;
  var _between = false;
  var _beside = false;
  var _overThird = false;
  var _ends = true;
  var _tint = Brand.coral;
  var _tinted = true;
  var _thirdClear = false;
  var _outer = true;
  var _fourth = false;

  GlassIsland _island(
    Object id, {
    required Widget child,
    Size size = const Size.square(48),
    Glass glass = const Glass.regular(),
    Object? union,
    GlassIslandController? controller,
    Key? key,
  }) => GlassIsland(
    key: key ?? ValueKey(id),
    id: id,
    union: union,
    glass: glass,
    transition: _transition,
    controller: controller,
    child: SizedBox.fromSize(
      size: size,
      child: Center(child: child),
    ),
  );

  Widget _glyph(IconData icon) => Icon(icon, color: _white, size: 22);

  Widget _container(Widget child) => GlassContainer(
    spacing: _spacing.roundToDouble(),
    variant: _law.variant,
    child: child,
  );

  Widget _idea(
    String title,
    String note, {
    required Wallpaper backdrop,
    required Widget child,
    List<Widget> knobs = const [],
  }) => Idea(
    title,
    note,
    flush: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Stage(backdrop: backdrop, height: 104, child: child),
        ),
        if (knobs.isNotEmpty) GlassListSection(children: knobs),
      ],
    ),
  );

  Widget _growth() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _container(
        SizedBox(
          width: 296,
          height: 110,
          child: Stack(
            children: [
              for (final (index, (spot, icon)) in _spots.take(_grown).indexed)
                Positioned(
                  key: ValueKey(index),
                  left: spot.dx,
                  top: spot.dy,
                  child: _island((#grown, index), child: _glyph(icon)),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          GlassButton(
            onPressed: _grown < _spots.length
                ? () => setState(() => _grown++)
                : null,
            child: const Text('Add'),
          ),
          GlassButton(
            onPressed: _grown > 1 ? () => setState(() => _grown--) : null,
            child: const Text('Remove'),
          ),
        ],
      ),
      const SizedBox(height: 10),
      const PhotoText('A new island grows out of the nearest one', size: 13),
    ],
  );

  Widget _flight() => _idea(
    'One id, two places',
    'The glass flies and reshapes; the content stays put.',
    backdrop: Wallpaper.dunes,
    child: _container(
      SizedBox(
        width: 290,
        height: 112,
        child: Stack(
          children: [
            if (_across)
              Positioned(
                right: 0,
                bottom: 0,
                child: _island(
                  #like,
                  key: const ValueKey(#liked),
                  size: const Size(120, 48),
                  child: const PhotoText('Liked'),
                ),
              )
            else
              Positioned(
                left: 0,
                top: 0,
                child: _island(
                  #like,
                  key: const ValueKey(#like),
                  child: _glyph(CupertinoIcons.heart),
                ),
              ),
          ],
        ),
      ),
    ),
    knobs: [
      ToggleKnob(
        'Move it across',
        value: _across,
        onChanged: (on) => setState(() => _across = on),
      ),
    ],
  );

  Widget _tie() => _idea(
    'Equal gaps',
    'From spacing 16, the new island takes the leading one.',
    backdrop: Wallpaper.alpine,
    child: _container(
      Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          _island(#leading, child: _glyph(CupertinoIcons.sunrise_fill)),
          SizedBox.square(
            dimension: 48,
            child: _between
                ? _island(#between, child: _glyph(CupertinoIcons.sun_max_fill))
                : null,
          ),
          _island(#trailing, child: _glyph(CupertinoIcons.moon_fill)),
        ],
      ),
    ),
    knobs: [
      ToggleKnob(
        'Insert between the two',
        value: _between,
        onChanged: (on) => setState(() => _between = on),
      ),
    ],
  );

  Widget _areas() => _idea(
    'A neighbour too small',
    'From spacing 22, it skips a drop under a third of it.',
    backdrop: Wallpaper.city,
    child: _container(
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 52,
            height: 56,
            child: Align(
              alignment: Alignment.centerRight,
              child: _island(
                #small,
                size: Size.square(_overThird ? 52 : 36),
                child: _glyph(CupertinoIcons.drop_fill),
              ),
            ),
          ),
          const SizedBox(width: 14),
          SizedBox(
            width: 128,
            height: 56,
            child: _beside
                ? _island(
                    #wide,
                    size: const Size(128, 56),
                    child: const PhotoText('New'),
                  )
                : null,
          ),
          const SizedBox(width: 22),
          _island(
            #big,
            size: const Size(76, 56),
            child: const PhotoText('Big'),
          ),
        ],
      ),
    ),
    knobs: [
      ToggleKnob(
        'Insert beside the drop',
        value: _beside,
        onChanged: (on) => setState(() => _beside = on),
      ),
      ToggleKnob(
        'A drop over a third',
        value: _overThird,
        onChanged: (on) => setState(() => _overThird = on),
      ),
    ],
  );

  Widget _pair() => _idea(
    'Two leave at once',
    'Both ends leave in one change, into the middle one.',
    backdrop: Wallpaper.bloom,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _container(
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 14,
            children: [
              SizedBox.square(
                dimension: 48,
                child: _ends
                    ? _island(
                        #previous,
                        child: _glyph(CupertinoIcons.backward_fill),
                      )
                    : null,
              ),
              _island(
                #play,
                size: const Size(96, 48),
                child: _glyph(CupertinoIcons.play_fill),
              ),
              SizedBox.square(
                dimension: 48,
                child: _ends
                    ? _island(#next, child: _glyph(CupertinoIcons.forward_fill))
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        GlassButton(
          onPressed: () => setState(() => _ends = !_ends),
          child: Text(_ends ? 'Remove two' : 'Bring them back'),
        ),
      ],
    ),
  );

  Widget _tints() => _idea(
    'Tint',
    'It ramps in and out, and mixes into the next color.',
    backdrop: Wallpaper.aurora,
    child: _container(
      Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 14,
        children: [
          _island(#bell, child: _glyph(CupertinoIcons.bell_fill)),
          SizedBox(
            width: 120,
            height: 48,
            child: _tinted
                ? _island(
                    #tinted,
                    size: const Size(120, 48),
                    glass: Glass.regular(
                      tint: _tint.color?.withValues(alpha: 0.7),
                    ),
                    child: const PhotoText('Tinted'),
                  )
                : null,
          ),
        ],
      ),
    ),
    knobs: [
      ChoiceKnob<Brand>(
        'Color of the tint',
        value: _tint,
        options: {...Brand.names, Brand.system: 'None'},
        onChanged: (tint) => setState(() => _tint = tint),
      ),
      ToggleKnob(
        'The tinted island',
        value: _tinted,
        onChanged: (on) => setState(() => _tinted = on),
      ),
    ],
  );

  Widget _kinds() {
    Widget capsule(Object id, {required bool clear}) => _island(
      id,
      size: const Size(64, 44),
      glass: clear ? const Glass.clear() : const Glass.regular(),
      child: PhotoText(clear ? 'Clear' : 'Regular', size: 13),
    );
    Widget place(Widget? island) =>
        SizedBox(width: 64, height: 44, child: island);
    return _idea(
      'Clear and regular',
      'Watch where the two meet as the third turns clear.',
      backdrop: Wallpaper.coast,
      child: _container(
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            place(_outer ? capsule(#clearEnd, clear: true) : null),
            capsule(#clear, clear: true),
            capsule(#turns, clear: _thirdClear),
            place(_outer ? capsule(#regularEnd, clear: false) : null),
          ],
        ),
      ),
      knobs: [
        ToggleKnob(
          'Turn the third one clear',
          value: _thirdClear,
          onChanged: (on) => setState(() => _thirdClear = on),
        ),
        ToggleKnob(
          'The outer two',
          value: _outer,
          onChanged: (on) => setState(() => _outer = on),
        ),
      ],
    );
  }

  Widget _union() => _idea(
    'A union',
    'One body for all its members, resized with no morph.',
    backdrop: Wallpaper.dunes,
    child: _container(
      Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 20,
        children: [
          for (final (index, icon) in const [
            CupertinoIcons.bold,
            CupertinoIcons.italic,
            CupertinoIcons.underline,
            CupertinoIcons.strikethrough,
          ].indexed)
            _island(
              (#format, index),
              union: index < 3 || _fourth ? #format : null,
              child: _glyph(icon),
            ),
        ],
      ),
    ),
    knobs: [
      ToggleKnob(
        'A fourth member',
        value: _fourth,
        onChanged: (on) => setState(() => _fourth = on),
      ),
    ],
  );

  Widget _fromOutside() => _idea(
    'A press from a region of your own',
    'The island takes no touch itself: its controller lifts it from the '
        'plain region beside it.',
    backdrop: Wallpaper.alpine,
    child: _container(
      Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 24,
        children: [
          _island(
            #pressed,
            size: const Size(72, 56),
            controller: _pressed,
            child: _glyph(CupertinoIcons.hand_draw_fill),
          ),
          InputRegion(
            interactions: _pad,
            child: DecoratedBox(
              key: const ValueKey(#pad),
              decoration: BoxDecoration(
                border: Border.all(color: _white.withValues(alpha: 0.7)),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const SizedBox(
                width: 168,
                height: 64,
                child: Center(child: PhotoText('Hold here', size: 13)),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ComponentPage(
    name: 'GlassIsland',
    summary:
        'Glass that morphs by id in a GlassContainer. The knobs below hold '
        'for every container on this page; Bouncy is a container variant '
        "of the app's own, a slower spring that overshoots and a longer hold.",
    backdrop: Wallpaper.coast,
    stageHeight: 250,
    stage: _growth(),
    knobs: [
      ChoiceKnob<_Law>(
        'How islands join and leave',
        value: _law,
        options: const {
          _Law.standard: 'Standard',
          _Law.toolbar: 'Toolbar',
          _Law.bouncy: 'Bouncy',
        },
        onChanged: (law) => setState(() => _law = law),
      ),
      ChoiceKnob<GlassIslandTransition>(
        'An island that comes or goes alone',
        value: _transition,
        options: const {
          GlassIslandTransition.matched: 'Matched',
          GlassIslandTransition.materialize: 'Materialize',
          GlassIslandTransition.identity: 'Cut',
        },
        onChanged: (transition) => setState(() => _transition = transition),
      ),
      AmountKnob(
        'Spacing',
        value: _spacing,
        max: 40,
        onChanged: (spacing) => setState(() => _spacing = spacing),
      ),
    ],
    yours: [_fromOutside()],
    laws: [
      _flight(),
      _tie(),
      _areas(),
      _pair(),
      _tints(),
      _kinds(),
      _union(),
    ],
  );
}
