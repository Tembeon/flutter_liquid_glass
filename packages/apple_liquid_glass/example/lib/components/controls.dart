import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/backdrop.dart';
import 'package:apple_liquid_glass_example/components/bench.dart';
import 'package:apple_liquid_glass_example/components/component_page.dart';
import 'package:apple_liquid_glass_example/widgets.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

const _white = Color(0xFFFFFFFF);

/// The looks the pages restyle a control in, to show how far a style goes.
enum Brand(final String title, final Color? color) {
  system('System', null),
  mint('Mint', Color(0xFF1FB58F)),
  coral('Coral', Color(0xFFFF6B5E)),
  ink('Ink', Color(0xFF2B2F4A));

  static Map<Brand, String> get names => {
    for (final brand in values) brand: brand.title,
  };
}

enum _ButtonKind() {
  glass,
  prominent,
  clear,
  tinted,
}

class const ButtonPage({super.key}) extends StatefulWidget {
  @override
  State<ButtonPage> createState() => _ButtonPageState();
}

class _ButtonPageState() extends State<ButtonPage> {
  var _kind = _ButtonKind.glass;
  var _icon = false;
  var _enabled = true;
  var _size = GlassControlSize.medium;
  var _loading = false;
  var _rounded = false;
  var _subtitle = false;
  var _autorepeat = false;
  var _poured = 0;
  var _sort = 'Thirst';
  var _room = 'Kitchen';
  final _lit = <int>{1};

  Widget _sortButton() => GlassMenuAnchor(
    menuChildren: [
      GlassMenuSection(
        singleSelection: true,
        children: [
          for (final sort in const ['Thirst', 'Name', 'Room'])
            GlassMenuItem(
              title: sort,
              state: sort == _sort
                  ? GlassMenuItemState.on
                  : GlassMenuItemState.off,
              onPressed: () => setState(() => _sort = sort),
            ),
        ],
      ),
    ],
    builder: (context, controller, child) => GlassButton(
      onPressed: controller.open,
      child: Text('Sort by $_sort'),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final onPressed = _enabled ? () => setState(() => _poured++) : null;
    final subtitle = _subtitle ? Text('$_poured poured') : null;
    final child = _icon
        ? const Icon(CupertinoIcons.drop_fill)
        : const Text('Water now');
    final style = GlassButton.styleFrom(
      controlSize: _size,
      shape: _rounded ? const LiquidRoundedSuperellipse(radius: 10) : null,
    );
    return ComponentPage(
      name: 'GlassButton',
      summary:
          'A capsule of glass that sinks and glows under the finger and '
          'springs back with its momentum.',
      backdrop: Wallpaper.coast,
      stage: switch (_kind) {
        _ButtonKind.glass => GlassButton(
          onPressed: onPressed,
          semanticLabel: 'Water now',
          style: style,
          loading: _loading,
          autorepeat: _autorepeat,
          subtitle: subtitle,
          child: child,
        ),
        _ButtonKind.prominent => GlassButton.prominent(
          onPressed: onPressed,
          semanticLabel: 'Water now',
          style: style,
          loading: _loading,
          autorepeat: _autorepeat,
          subtitle: subtitle,
          child: child,
        ),
        _ButtonKind.clear => GlassButton.clear(
          onPressed: onPressed,
          semanticLabel: 'Water now',
          style: style,
          loading: _loading,
          autorepeat: _autorepeat,
          subtitle: subtitle,
          child: child,
        ),
        _ButtonKind.tinted => GlassButton.prominentClear(
          onPressed: onPressed,
          semanticLabel: 'Water now',
          style: style,
          loading: _loading,
          autorepeat: _autorepeat,
          subtitle: subtitle,
          child: child,
        ),
      },
      knobs: [
        ChoiceKnob<_ButtonKind>(
          'Kind',
          value: _kind,
          options: const {
            _ButtonKind.glass: 'Glass',
            _ButtonKind.prominent: 'Prominent',
            _ButtonKind.clear: 'Clear',
            _ButtonKind.tinted: 'Tinted',
          },
          onChanged: (kind) => setState(() => _kind = kind),
        ),
        ToggleKnob(
          'Icon',
          value: _icon,
          onChanged: (on) => setState(() => _icon = on),
        ),
        ChoiceKnob<GlassControlSize>(
          'Size',
          value: _size,
          options: const {
            GlassControlSize.small: 'Small',
            GlassControlSize.medium: 'Medium',
            GlassControlSize.large: 'Large',
          },
          onChanged: (size) => setState(() => _size = size),
        ),
        ToggleKnob(
          'Loading',
          value: _loading,
          onChanged: (on) => setState(() => _loading = on),
        ),
        ToggleKnob(
          'Corners of 10 points',
          value: _rounded,
          onChanged: (on) => setState(() => _rounded = on),
        ),
        ToggleKnob(
          'Subtitle',
          value: _subtitle,
          onChanged: (on) => setState(() => _subtitle = on),
        ),
        ToggleKnob(
          'Repeats when held',
          value: _autorepeat,
          onChanged: (on) => setState(() => _autorepeat = on),
        ),
        ToggleKnob(
          'Enabled',
          value: _enabled,
          onChanged: (on) => setState(() => _enabled = on),
        ),
      ],
      ideas: [
        Idea(
          'It grows into a menu',
          'In a GlassMenuAnchor a tap opens the menu out of the button, and '
              'the finger can slide straight on to an item.',
          child: Stage(
            backdrop: Wallpaper.dunes,
            height: 96,
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: _sortButton(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                GlassMenuAnchor(
                  menuChildren: [
                    for (final (title, icon) in const [
                      ('Plant', CupertinoIcons.tree),
                      ('Room', CupertinoIcons.house),
                      ('Reminder', CupertinoIcons.bell),
                    ])
                      GlassMenuItem(
                        title: title,
                        icon: Icon(icon),
                        onPressed: () {},
                      ),
                  ],
                  builder: (context, controller, child) =>
                      GlassButton.prominent(
                        onPressed: controller.open,
                        semanticLabel: 'Add',
                        child: const Icon(CupertinoIcons.plus),
                      ),
                ),
              ],
            ),
          ),
        ),
        Idea(
          'Without glass',
          "UIKit's gray, tinted and filled buttons for content: a plain "
              'fill that dims under a press, in the size and the loading '
              'state the knobs set.',
          child: Stage(
            height: 96,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: GlassButton.gray(
                      onPressed: onPressed,
                      style: style,
                      loading: _loading,
                      child: const Text('Gray'),
                    ),
                  ),
                ),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: GlassButton.tinted(
                      onPressed: onPressed,
                      style: style,
                      loading: _loading,
                      child: const Text('Tinted'),
                    ),
                  ),
                ),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: GlassButton.filled(
                      onPressed: onPressed,
                      style: style,
                      loading: _loading,
                      child: const Text('Filled'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Idea(
          'A pop-up button',
          'GlassPopUpButton shows the value chosen and its chevrons, and '
              'opens a menu of the others with it checked.',
          child: Stage(
            backdrop: Wallpaper.coast,
            height: 96,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final gray in const [false, true])
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: GlassPopUpButton<String>(
                        value: _room,
                        menuChildren: const [
                          GlassPopUpItem(value: 'Kitchen', title: 'Kitchen'),
                          GlassPopUpItem(value: 'Bedroom', title: 'Bedroom'),
                          GlassPopUpItem(value: 'Balcony', title: 'Balcony'),
                        ],
                        builder: gray
                            ? (context, details) => GlassButton.gray(
                                onPressed: details.onPressed,
                                child: details.label,
                              )
                            : null,
                        onChanged: _enabled
                            ? (room) => setState(() => _room = room)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Idea(
          'In your colors',
          'GlassButton.styleFrom sets the fill, the label and the padding; '
              'the press, the glow and the spring stay.',
          child: Stage(
            backdrop: Wallpaper.bloom,
            height: 96,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final brand in Brand.values.skip(1))
                  GlassButton(
                    onPressed: () {},
                    style: GlassButton.styleFrom(
                      backgroundColor: brand.color!.withValues(alpha: 0.82),
                      foregroundColor: _white,
                      textStyle: const TextStyle(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    child: Text(brand.title),
                  ),
              ],
            ),
          ),
        ),
        Idea(
          'A look of your own',
          'RawGlassButton gives the press, the glow and the semantics of a '
              'button to anything: here round glass that fills with a color.',
          child: Stage(
            backdrop: Wallpaper.aurora,
            height: 110,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final (index, (name, icon, color)) in const [
                  ('Light', CupertinoIcons.sun_max_fill, 0xFFFFD60A),
                  ('Favorite', CupertinoIcons.heart_fill, 0xFFFF375F),
                  ('Water', CupertinoIcons.drop_fill, 0xFF0A84FF),
                  ('Mute', CupertinoIcons.bell_slash_fill, 0xFFFF9F0A),
                ].indexed)
                  SizedBox.square(
                    dimension: 62,
                    child: RawGlassButton(
                      onPressed: () => setState(() {
                        if (!_lit.remove(index)) _lit.add(index);
                      }),
                      shape: const LiquidOval(),
                      semanticLabel: name,
                      builder: (context, details) => GlassSurface.live(
                        frame: details.body,
                        glass: Glass.clear(
                          tint: _lit.contains(index) ? Color(color) : null,
                        ),
                        child: Center(child: details.label),
                      ),
                      child: Icon(icon, color: _white, size: 26),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class const SwitchPage({super.key}) extends StatefulWidget {
  @override
  State<SwitchPage> createState() => _SwitchPageState();
}

class _SwitchPageState() extends State<SwitchPage> {
  var _on = true;
  var _enabled = true;
  var _brand = Brand.system;
  final _rows = {'Water reminders': true, 'Mist at dawn': false};

  GlassSwitchStyle? _style(Brand brand) => brand.color == null
      ? null
      : GlassSwitch.styleFrom(activeTrackColor: brand.color);

  @override
  Widget build(BuildContext context) => ComponentPage(
    name: 'GlassSwitch',
    summary:
        'A switch whose thumb lifts into a lens of glass while a finger '
        'holds it, and can be dragged across.',
    stage: GlassSwitch(
      value: _on,
      style: _style(_brand),
      semanticLabel: 'Switch',
      onChanged: _enabled ? (on) => setState(() => _on = on) : null,
    ),
    stageHeight: 120,
    knobs: [
      ToggleKnob(
        'Enabled',
        value: _enabled,
        onChanged: (on) => setState(() => _enabled = on),
      ),
      ChoiceKnob<Brand>(
        'Colors',
        value: _brand,
        options: Brand.names,
        onChanged: (brand) => setState(() => _brand = brand),
      ),
    ],
    ideas: [
      Idea(
        'In a list',
        'The trailing end of a row; a tap on the row turns it too.',
        flush: true,
        child: GlassListSection(
          children: [
            for (final MapEntry(key: title, value: on) in _rows.entries)
              GlassListRow(
                leading: SettingsIcon(
                  icon: title.startsWith('Water')
                      ? CupertinoIcons.drop_fill
                      : CupertinoIcons.cloud_fog_fill,
                  color: GlassColors.systemBlue,
                ),
                title: Text(title),
                accessories: [
                  GlassListAccessory.custom(
                    GlassSwitch(
                      value: on,
                      semanticLabel: title,
                      onChanged: (on) => setState(() => _rows[title] = on),
                    ),
                  ),
                ],
                onPressed: () => setState(() => _rows[title] = !on),
              ),
          ],
        ),
      ),
    ],
  );
}

class const SliderPage({super.key}) extends StatefulWidget {
  @override
  State<SliderPage> createState() => _SliderPageState();
}

class _SliderPageState() extends State<SliderPage> {
  var _value = 0.6;
  var _ticks = 0;
  var _neutral = false;
  var _snaps = true;
  var _bounded = false;
  var _labels = false;
  var _thumb = true;

  static const _largeMetrics = GlassSliderMetrics(
    height: 52,
    trackHeight: 12,
    thumblessTrackHeight: 14,
    pressedThumblessTrackHeight: 33.6,
    thumbSize: Size(56, 36),
    liftedThumbSize: Size(86.8, 55.8),
    tickSize: 5,
    tickOffset: 13,
  );

  static const _mint = Color(0xFF2FB47C);
  static const _orange = Color(0xFFFF9500);

  static const _levels = [
    BenchLevel(
      'iOS',
      'GlassSlider as it ships. Under X-ray it is drawn from its public '
          'parts in its own colors, so their outlines show.',
    ),
    BenchLevel(
      'Style',
      'GlassSlider.styleFrom: the fill in a color of your own, the rest stock.',
    ),
    BenchLevel(
      'Parts',
      'GlassSliderStyle.builder: the stock GlassSliderThumb kept, the track '
          'drawn by GlassSliderTrack in colors of its own.',
    ),
    BenchLevel(
      'Raw',
      "RawGlassSlider with a look of its own: a plain bar on UIKit's drag, "
          "glide and stretch. The end labels are GlassSlider's, so the "
          'speakers stay away here.',
    ),
    BenchLevel(
      'Size',
      'RawGlassSlider with GlassSliderMetrics half again as large: the thumb '
          'travels its own track, the stretch grows with the thumb.',
    ),
  ];

  Widget _benchSlider(BuildContext context, BenchLevel level, bool xray) {
    Color resolve(GlassDynamicColor color) =>
        GlassDynamicColor.resolve(color, context);
    final accent = GlassDynamicColor.resolve(
      GlassTheme.primaryColorOf(context) ?? GlassColors.systemBlue,
      context,
    );
    final stockTrack = resolve(GlassSlider.defaultInactiveTrackColor);
    final stockTick = resolve(GlassSlider.defaultTickColor);
    Widget overlay(GlassSliderDetails details) => Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(painter: _SliderXray(details)),
      ),
    );
    GlassSliderBuilder parts({
      required Color inactive,
      required Color active,
      required Color tick,
    }) =>
        (context, details) => Stack(
          children: [
            Positioned.fill(
              child: GlassSliderTrack(
                details: details,
                inactiveColor: inactive,
                activeColor: active,
                tickColor: tick,
              ),
            ),
            if (details.showsThumb)
              Positioned.fill(child: GlassSliderThumb(details: details)),
            if (xray) overlay(details),
          ],
        );
    Widget slider(GlassSliderStyle? style) => GlassSlider(
      value: _value,
      ticks: _ticks,
      neutralValue: _neutral ? 0.5 : null,
      snapsToTicks: _snaps,
      enabledMin: _bounded ? 0.2 : null,
      enabledMax: _bounded ? 0.8 : null,
      showsThumb: _thumb,
      minimumValueLabel: _labels
          ? const Icon(CupertinoIcons.speaker_fill, size: 17)
          : null,
      maximumValueLabel: _labels
          ? const Icon(CupertinoIcons.speaker_3_fill, size: 17)
          : null,
      style: style,
      semanticLabel: 'Slider',
      onChanged: (value) => setState(() => _value = value),
    );
    Widget raw(GlassSliderMetrics metrics, GlassSliderBuilder builder) =>
        RawGlassSlider(
          value: _value,
          ticks: _ticks,
          neutralValue: _neutral ? 0.5 : null,
          snapsToTicks: _snaps,
          enabledMin: _bounded ? 0.2 : null,
          enabledMax: _bounded ? 0.8 : null,
          showsThumb: _thumb,
          metrics: metrics,
          semanticLabel: 'Slider',
          onChanged: (value) => setState(() => _value = value),
          builder: builder,
        );
    return switch (level.name) {
      'Style' => slider(
        xray
            ? GlassSliderStyle(
                builder: parts(
                  inactive: stockTrack,
                  active: _mint,
                  tick: stockTick,
                ),
              )
            : GlassSlider.styleFrom(activeTrackColor: _mint),
      ),
      'Parts' => slider(
        GlassSliderStyle(
          builder: parts(
            inactive: const Color(0x33FF9500),
            active: _orange,
            tick: _orange,
          ),
        ),
      ),
      'Raw' => raw(
        GlassSliderMetrics.ios,
        (context, details) => Stack(
          children: [
            Positioned.fill(
              child: GlassSurface.live(
                frame: details.track,
                role: GlassRole.track,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: _value.clamp(0.0, 1.0),
                    heightFactor: 1,
                    child: const ColoredBox(color: Color(0xCCFFFFFF)),
                  ),
                ),
              ),
            ),
            if (xray) overlay(details),
          ],
        ),
      ),
      'Size' => raw(
        _largeMetrics,
        parts(inactive: stockTrack, active: accent, tick: stockTick),
      ),
      _ => slider(
        xray
            ? GlassSliderStyle(
                builder: parts(
                  inactive: stockTrack,
                  active: accent,
                  tick: stockTick,
                ),
              )
            : null,
      ),
    };
  }

  @override
  Widget build(BuildContext context) => BenchPage(
    name: 'GlassSlider',
    summary:
        'A slider whose thumb is a lens over its track. Pulled past an end, '
        'the track stretches and springs back.',
    stageHeight: 150,
    levels: _levels,
    builder: _benchSlider,
    legend: const [
      (
        Color(0xFF0A84FF),
        'GlassSliderTrack',
        'its colors: Style; the whole track: Parts',
      ),
      (
        Color(0xFF30D158),
        'fill',
        'a frame of the track, drawn by GlassSliderTrack',
      ),
      (
        Color(0xFFFF9F0A),
        'GlassSliderThumb',
        'the lens a finger lifts; kept at Parts',
      ),
      (
        Color(0xFFBF5AF2),
        'ticks',
        'the stops, at GlassSliderMetrics.tickOffset',
      ),
      (
        Color(0xFFFF453A),
        'GlassSliderMetrics',
        'the box, the track and the thumb: Size',
      ),
    ],
    onReset: () => setState(() {
      _value = 0.6;
      _ticks = 0;
      _neutral = false;
      _snaps = true;
      _bounded = false;
      _labels = false;
      _thumb = true;
    }),
    knobs: [
      BenchChoice<int>(
        'Ticks',
        value: _ticks,
        options: const {0: 'None', 3: '3', 5: '5', 9: '9'},
        onChanged: (ticks) => setState(() => _ticks = ticks),
      ),
      BenchToggle(
        'From the middle',
        semanticLabel: 'Fill from the middle',
        icon: CupertinoIcons.arrow_left_right,
        value: _neutral,
        onChanged: (on) => setState(() => _neutral = on),
      ),
      BenchToggle(
        'Snaps to ticks',
        icon: CupertinoIcons.smallcircle_circle,
        value: _snaps,
        onChanged: (on) => setState(() => _snaps = on),
      ),
      BenchToggle(
        '0.2 to 0.8',
        semanticLabel: 'Drag only between 0.2 and 0.8',
        icon: CupertinoIcons.arrow_right_arrow_left,
        value: _bounded,
        onChanged: (on) => setState(() => _bounded = on),
      ),
      BenchToggle(
        'Speakers',
        semanticLabel: 'Speakers at the ends',
        icon: CupertinoIcons.speaker_2_fill,
        value: _labels,
        onChanged: (on) => setState(() => _labels = on),
      ),
      BenchToggle(
        'Thumb',
        icon: CupertinoIcons.circle_fill,
        value: _thumb,
        onChanged: (on) => setState(() => _thumb = on),
      ),
    ],
    notes: [
      const BenchNote(
        'It glides on',
        icon: CupertinoIcons.wind,
        'Let go while moving: the value keeps the release speed for 0.04 s, '
            'then slows with a time constant of 0.083 s (fitted to device '
            'glides).',
      ),
      const BenchNote(
        'It stretches',
        icon: CupertinoIcons.arrow_up_left_arrow_down_right,
        'Pull past an end: the whole track stretches toward the finger and '
            'thins, then springs back when let go.',
      ),
      BenchNote(
        'Detents',
        icon: CupertinoIcons.circle_grid_3x3,
        'With stops, the thumb sits near a stop and moves over only close to '
            "the midpoint, UIKit's detent curve; a release projects its speed "
            '0.099 s ahead to pick the stop.',
        action: 'Five stops',
        onAction: () => setState(() {
          _ticks = 5;
          _snaps = true;
        }),
      ),
    ],
  );
}

class const StepperPage({super.key}) extends StatefulWidget {
  @override
  State<StepperPage> createState() => _StepperPageState();
}

class _StepperPageState() extends State<StepperPage> {
  var _value = 4.0;
  var _step = 1.0;
  var _wraps = false;
  var _autorepeat = true;
  var _chevrons = false;
  var _brand = Brand.system;
  var _days = 7.0;
  var _pots = 3.0;
  var _pot = 1;
  static const _potSizes = ['Small', 'Medium', 'Large', 'Huge'];

  @override
  Widget build(BuildContext context) => ComponentPage(
    name: 'GlassStepper',
    summary:
        'Two halves that count down and up. A held half repeats, faster '
        'the longer it is held; with wraps the count runs on past an end '
        'from the other.',
    stage: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 64,
          child: Text(
            '${_value.round()}',
            style: TextStyle(
              color: GlassDynamicColor.resolve(GlassColors.label, context),
              fontSize: 34,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        GlassStepper(
          value: _value,
          max: 40,
          step: _step,
          wraps: _wraps,
          autorepeat: _autorepeat,
          decrementIcon: _chevrons
              ? const Icon(CupertinoIcons.chevron_down)
              : null,
          incrementIcon: _chevrons
              ? const Icon(CupertinoIcons.chevron_up)
              : null,
          style: _brand.color == null
              ? null
              : GlassStepper.styleFrom(
                  backgroundColor: _brand.color!.withValues(alpha: 0.22),
                  foregroundColor: _brand.color,
                  dividerColor: _brand.color!.withValues(alpha: 0.5),
                ),
          onChanged: (value) => setState(() => _value = value),
        ),
      ],
    ),
    stageHeight: 120,
    knobs: [
      ChoiceKnob<double>(
        'Step',
        value: _step,
        options: {1.0: '1', 2.0: '2', 5.0: '5'},
        onChanged: (step) => setState(() => _step = step),
      ),
      ToggleKnob(
        'Wraps past 0 and 40',
        value: _wraps,
        onChanged: (on) => setState(() => _wraps = on),
      ),
      ToggleKnob(
        'Repeats when held',
        value: _autorepeat,
        onChanged: (on) => setState(() => _autorepeat = on),
      ),
      ToggleKnob(
        'Chevrons for minus and plus',
        value: _chevrons,
        onChanged: (on) => setState(() => _chevrons = on),
      ),
      ChoiceKnob<Brand>(
        'Colors',
        value: _brand,
        options: Brand.names,
        onChanged: (brand) => setState(() => _brand = brand),
      ),
    ],
    ideas: [
      Idea(
        'In a list',
        'A row shows the count as its detail and steps it at its end.',
        flush: true,
        child: GlassListSection(
          children: [
            GlassListRow(
              title: const Text('Days between watering'),
              detail: Text('${_days.round()}'),
              accessories: [
                GlassListAccessory.custom(
                  GlassStepper(
                    value: _days,
                    min: 1,
                    max: 30,
                    onChanged: (value) => setState(() => _days = value),
                  ),
                ),
              ],
            ),
            GlassListRow(
              title: const Text('Pots'),
              detail: Text('${_pots.round()}'),
              accessories: [
                GlassListAccessory.custom(
                  GlassStepper(
                    value: _pots,
                    max: 12,
                    onChanged: (value) => setState(() => _pots = value),
                  ),
                ),
              ],
            ),
            GlassListRow(
              title: const Text('Pot size'),
              detail: Text(_potSizes[_pot]),
              accessories: [
                GlassListAccessory.custom(
                  GlassStepper.custom(
                    semanticLabel: 'Pot size',
                    onDecrement: _pot == 0
                        ? null
                        : () => setState(() => _pot--),
                    onIncrement: _pot == _potSizes.length - 1
                        ? null
                        : () => setState(() => _pot++),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

class const SegmentedPage({super.key}) extends StatefulWidget {
  @override
  State<SegmentedPage> createState() => _SegmentedPageState();
}

class _SegmentedPageState() extends State<SegmentedPage> {
  static const _names = ['Shade', 'Half', 'Sun', 'Hot', 'Any'];
  static const _icons = [
    CupertinoIcons.cloud_fill,
    CupertinoIcons.cloud_sun_fill,
    CupertinoIcons.sun_max_fill,
    CupertinoIcons.flame_fill,
    CupertinoIcons.circle_grid_3x3_fill,
  ];
  static const _more = ['Kitchen', 'Hall', 'Balcony', 'Study'];

  var _count = 3.0;
  var _picked = 0;
  var _usesIcons = false;
  var _proportional = false;
  var _brand = Brand.system;
  final _rooms = ['Bedroom', 'Kitchen'];
  var _room = 'Bedroom';
  var _water = 250;

  @override
  Widget build(BuildContext context) {
    final count = _count.round();
    return ComponentPage(
      name: 'GlassSegmentedControl',
      summary:
          'A lens that slides between segments of text or icons, under a '
          'tap or a finger dragged across.',
      stage: GlassSegmentedControl<int>(
        segments: [
          for (var i = 0; i < count; i++)
            GlassSegment(
              value: i,
              label: _usesIcons ? Icon(_icons[i]) : Text(_names[i]),
              semanticLabel: _names[i],
            ),
        ],
        groupValue: _picked.clamp(0, count - 1),
        proportionalWidth: _proportional,
        style: _brand.color == null
            ? null
            : GlassSegmentedControl.styleFrom(
                backgroundColor: _brand.color!.withValues(alpha: 0.2),
                thumbColor: _brand.color,
                foregroundColor: GlassDynamicColor.resolve(
                  GlassColors.label,
                  context,
                ),
              ),
        onChanged: (picked) => setState(() => _picked = picked),
      ),
      stageHeight: 120,
      knobs: [
        AmountKnob(
          'Segments',
          value: _count,
          min: 2,
          max: 5,
          ticks: 4,
          onChanged: (count) => setState(() => _count = count),
        ),
        ToggleKnob(
          'Icons',
          value: _usesIcons,
          onChanged: (on) => setState(() => _usesIcons = on),
        ),
        ToggleKnob(
          'Widths by content',
          value: _proportional,
          onChanged: (on) => setState(() => _proportional = on),
        ),
        ChoiceKnob<Brand>(
          'Colors',
          value: _brand,
          options: Brand.names,
          onChanged: (brand) => setState(() => _brand = brand),
        ),
      ],
      ideas: [
        Idea(
          'Segments as buttons',
          'GlassSegmentedControl.momentary keeps no selection: a touch acts '
              'at its down and the lens flashes on its segment.',
          child: Stage(
            height: 120,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('$_water ml'),
                const SizedBox(height: 12),
                SizedBox(
                  width: 240,
                  child: GlassSegmentedControl<int>.momentary(
                    segments: const [
                      GlassSegment(value: -50, label: Text('Less')),
                      GlassSegment(value: 0, label: Text('Reset')),
                      GlassSegment(value: 50, label: Text('More')),
                    ],
                    onChanged: (step) => setState(
                      () => _water = step == 0
                          ? 250
                          : (_water + step).clamp(0, 1000),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Idea(
          'Segments that come and go',
          'Inside withSpring a segment added or taken makes the others '
              'move over on the spring.',
          child: Stage(
            height: 96,
            child: Row(
              children: [
                Expanded(
                  child: GlassSegmentedControl<String>(
                    segments: [
                      for (final room in _rooms)
                        GlassSegment(value: room, label: Text(room)),
                    ],
                    groupValue: _room,
                    onChanged: (room) => setState(() => _room = room),
                  ),
                ),
                const SizedBox(width: 10),
                GlassButton(
                  onPressed: _rooms.length > 1
                      ? () => withSpring(
                          Spring.snappy,
                          () => setState(
                            () => _rooms.remove(
                              _rooms.lastWhere((room) => room != _room),
                            ),
                          ),
                        )
                      : null,
                  semanticLabel: 'Take a room',
                  child: const Icon(CupertinoIcons.minus),
                ),
                const SizedBox(width: 6),
                GlassButton(
                  onPressed: _rooms.length < 4
                      ? () => withSpring(
                          Spring.snappy,
                          () => setState(
                            () => _rooms.add(
                              _more.firstWhere(
                                (room) => !_rooms.contains(room),
                              ),
                            ),
                          ),
                        )
                      : null,
                  semanticLabel: 'Add a room',
                  child: const Icon(CupertinoIcons.plus),
                ),
              ],
            ),
          ),
        ),
        Idea(
          'Over a photo',
          'The track is glass too.',
          child: Stage(
            backdrop: Wallpaper.bloom,
            height: 96,
            child: GlassSegmentedControl<int>(
              segments: [
                for (var i = 0; i < 3; i++)
                  GlassSegment(value: i, label: Text(_names[i])),
              ],
              groupValue: _picked.clamp(0, 2),
              onChanged: (picked) => setState(() => _picked = picked),
            ),
          ),
        ),
      ],
    );
  }
}

class const PageControlPage({super.key}) extends StatefulWidget {
  @override
  State<PageControlPage> createState() => _PageControlPageState();
}

class _PageControlPageState() extends State<PageControlPage> {
  final _pages = PageController();
  final _stories = PageController();
  final _storyTimer = GlassPageControlTimer(
    duration: const Duration(milliseconds: 2500),
    resetsToInitialPageAfterEnd: true,
  );
  var _count = 6.0;
  var _page = 0;
  var _story = 0;
  var _background = GlassPageControlBackground.prominent;
  var _hidesSingle = true;
  var _scrubs = true;

  @override
  void dispose() {
    _pages.dispose();
    _stories.dispose();
    _storyTimer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = _count.round();
    return ComponentPage(
      name: 'GlassPageControl',
      summary:
          'Dots that follow a pager as it turns. A finger held on them '
          'lifts a platter and scrubs through the pages.',
      knobs: [
        AmountKnob(
          'Pages',
          value: _count,
          min: 1,
          max: 12,
          ticks: 12,
          onChanged: (count) => setState(() {
            _count = count;
            _page = _page.clamp(0, count.round() - 1);
          }),
        ),
        ChoiceKnob<GlassPageControlBackground>(
          'Background',
          value: _background,
          options: const {
            GlassPageControlBackground.automatic: 'Automatic',
            GlassPageControlBackground.prominent: 'Prominent',
            GlassPageControlBackground.minimal: 'Minimal',
          },
          onChanged: (background) => setState(() => _background = background),
        ),
        ToggleKnob(
          'Hidden with one page',
          value: _hidesSingle,
          onChanged: (on) => setState(() => _hidesSingle = on),
        ),
        ToggleKnob(
          'Scrubs under a finger',
          value: _scrubs,
          onChanged: (on) => setState(() => _scrubs = on),
        ),
        ToggleKnob(
          'Side pager turns by itself',
          value: _storyTimer.isRunning,
          onChanged: (on) => setState(
            on ? _storyTimer.resume : _storyTimer.pause,
          ),
        ),
      ],
      ideas: [
        Idea(
          'Over a pager',
          "Given the pager's position as progress, the dots move with the "
              'page under the finger.',
          child: ClipRSuperellipse(
            borderRadius: BorderRadius.circular(28),
            child: SizedBox(
              height: 220,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PageView(
                    controller: _pages,
                    onPageChanged: (page) => setState(() => _page = page),
                    children: [
                      for (var i = 0; i < count; i++)
                        Image(
                          image: Wallpaper
                              .values[i % Wallpaper.values.length]
                              .image,
                          fit: BoxFit.cover,
                        ),
                    ],
                  ),
                  Align(
                    alignment: const Alignment(0, 0.86),
                    child: AnimatedBuilder(
                      animation: _pages,
                      builder: (context, _) => GlassPageControl(
                        count: count,
                        page: _page,
                        progress: _pages.hasClients ? _pages.page : null,
                        backgroundStyle: _background,
                        hidesForSinglePage: _hidesSingle,
                        allowsContinuousInteraction: _scrubs,
                        onChanged: (page) => _pages.animateToPage(
                          page,
                          duration: const Duration(milliseconds: 450),
                          curve: Curves.easeOutCubic,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Idea(
          'As one widget',
          "GlassPageView puts the pages and their dots together, as SwiftUI's "
              'page style does: the dots follow the pages and turn them.',
          child: ClipRSuperellipse(
            borderRadius: BorderRadius.circular(28),
            child: SizedBox(
              height: 220,
              child: GlassPageView(
                backgroundStyle: _background,
                semanticLabel: 'Wallpapers',
                children: [
                  for (final wallpaper in Wallpaper.values.take(3))
                    Image(image: wallpaper.image, fit: BoxFit.cover),
                ],
              ),
            ),
          ),
        ),
        Idea(
          'Down the side',
          'With direction down the dots stand on end beside a pager that '
              'turns up and down; with a GlassPageControlTimer they fill '
              'and turn the pages by themselves.',
          child: ClipRSuperellipse(
            borderRadius: BorderRadius.circular(28),
            child: SizedBox(
              height: 220,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PageView(
                    controller: _stories,
                    scrollDirection: Axis.vertical,
                    onPageChanged: (page) => setState(() => _story = page),
                    children: [
                      for (final wallpaper in Wallpaper.values.take(4))
                        Image(image: wallpaper.image, fit: BoxFit.cover),
                    ],
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(end: 12),
                      child: GlassPageControl(
                        count: 4,
                        page: _story,
                        direction: AxisDirection.down,
                        timer: _storyTimer,
                        backgroundStyle: _background,
                        onChanged: (page) => _stories.animateToPage(
                          page,
                          duration: const Duration(milliseconds: 450),
                          curve: Curves.easeOutCubic,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// The slider's parts outlined where its motion puts them, named as a
// look's builder knows them.
class _SliderXray(final GlassSliderDetails details) extends CustomPainter {
  this
    : super(
        repaint: Listenable.merge([details.track, details.fill, details.thumb]),
      );

  @override
  void paint(Canvas canvas, Size size) {
    void outline(Rect? rect, Color color, String label) {
      if (rect == null) return;
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawRect(rect, paint);
      final text = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, rect.topLeft.translate(0, -text.height - 1));
    }

    outline(
      Offset.zero & size,
      const Color(0xFFFF453A),
      'metrics.height ${size.height.round()}',
    );
    outline(details.track.value.rect, const Color(0xFF0A84FF), 'track');
    outline(details.fill.value.rect, const Color(0xFF30D158), '');
    outline(details.thumb.value.rect, const Color(0xFFFF9F0A), 'thumb');
    final tick = Paint()..color = const Color(0xFFBF5AF2);
    for (final center in details.ticks) {
      canvas.drawCircle(
        center,
        details.metrics.tickSize,
        tick..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_SliderXray oldDelegate) =>
      !identical(oldDelegate.details, details);
}

class const PickerPage({super.key}) extends StatefulWidget {
  @override
  State<PickerPage> createState() => _PickerPageState();
}

class _PickerPageState() extends State<PickerPage> {
  static const _sizes = ['Tiny', 'Small', 'Medium', 'Large', 'Huge', 'Giant'];
  static final _sixty = [for (var i = 0; i < 60; i++) '$i'];
  static final _hours = [for (var i = 0; i < 24; i++) '$i h'];
  var _size = 2;
  var _hour = 1;
  var _minute = 30;
  var _second = 0;
  var _timer = false;

  @override
  Widget build(BuildContext context) => ComponentPage(
    name: 'GlassPicker',
    summary:
        'Wheels of rows side by side behind one band. A finger turns a '
        'wheel and it comes to rest on a row; the row in the band reads '
        'larger.',
    stage: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GlassPicker(
        columns: _timer
            ? [
                GlassPickerColumn(
                  titles: _hours,
                  value: _hour,
                  onChanged: (value) => setState(() => _hour = value),
                ),
                GlassPickerColumn(
                  titles: _sixty,
                  value: _minute,
                  looping: true,
                  onChanged: (value) => setState(() => _minute = value),
                ),
                GlassPickerColumn(
                  titles: _sixty,
                  value: _second,
                  looping: true,
                  onChanged: (value) => setState(() => _second = value),
                ),
              ]
            : [
                GlassPickerColumn(
                  titles: _sizes,
                  value: _size,
                  onChanged: (value) => setState(() => _size = value),
                ),
              ],
      ),
    ),
    stageHeight: 240,
    knobs: [
      ChoiceKnob<bool>(
        'Wheels',
        value: _timer,
        options: const {false: 'One', true: 'Three'},
        onChanged: (value) => setState(() => _timer = value),
      ),
    ],
  );
}
