import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/backdrop.dart';
import 'package:apple_liquid_glass_example/components/component_page.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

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

class const PageControlPage({super.key}) extends StatefulWidget {
  @override
  State<PageControlPage> createState() => _PageControlPageState();
}

class _PageControlPageState() extends State<PageControlPage> {
  final _pages = PageController();
  final _stories = PageController();
  final _storyTimer = GlassPageControlTimer(
    duration: 2.5,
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
