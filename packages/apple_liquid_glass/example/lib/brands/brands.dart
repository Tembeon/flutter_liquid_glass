import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/brands/brand.dart';
import 'package:apple_liquid_glass_example/brands/flat_selector.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

/// Five made-up brands, far from each other and from iOS.
final brands = [bank, play, desk, atelier, builds];

GlassDynamicColor _pair(int light, int dark) =>
    GlassDynamicColor.withBrightness(
      color: Color(light),
      darkColor: Color(dark),
    );

// The styles that square what iOS rounds.
List<GlassStyle<Object>> _corners(double radius) => [
  GlassSheetStyle(cornerRadius: radius),
  GlassAlertStyle(metrics: GlassAlertMetrics(cornerRadius: radius)),
  GlassToastStyle(metrics: GlassToastMetrics(cornerRadius: radius)),
];

/// A calm bank: one green, warm paper, square corners.
final bank = Brand(
  name: 'Harbour',
  about: 'A calm bank',
  layout: GlassListLayout.grouped,
  theme: GlassThemeData.fromSeed(
    seedColor: const Color(0xFF0E5C4F),
    neutralColor: const Color(0xFFB08D57),
    fontFamily: 'Instrument Sans',
    colorScheme: GlassColorScheme(destructive: _pair(0xFF9A3412, 0xFFFFB59B)),
    textTheme: const GlassTextTheme(
      base: TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
      extraLargeTitle: TextStyle(
        fontWeight: FontWeight.w400,
        fontSize: 46,
        letterSpacing: -1.5,
      ),
      headline: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
    ),
    styles: [
      ..._corners(3),
      GlassButton.styleFrom(
        shape: const LiquidRoundedRectangle(radius: 3),
        controlSize: GlassControlSize.large,
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
      GlassListSection.styleFrom(
        backgroundColor: _pair(0xFFFFFFFF, 0xFF24211C),
        separatorColor: _pair(0xFFE6E0D4, 0xFF3A352D),
        titleTextStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 16,
        ),
      ),
      const GlassNavigationBarStyle(
        largeTitleTextStyle: TextStyle(
          fontWeight: FontWeight.w400,
          fontSize: 32,
          letterSpacing: -0.8,
        ),
      ),
      GlassSegmentedControl.styleFrom(
        builder: (context, details) => FlatSelector(
          details: details,
          radius: 3,
          color: _pair(0xFFE9E4D8, 0xFF24211C),
          markColor: _pair(0xFFFFFFFF, 0xFF4A443A),
        ),
      ),
      GlassTabBarStyle(
        builder: (context, details) => FlatSelector(
          details: details,
          radius: 3,
          color: _pair(0xFFFFFFFF, 0xFF24211C),
          borderColor: _pair(0xFFE6E0D4, 0xFF3A352D),
          markColor: _pair(0xFFE3EFEA, 0xFF1F3B35),
        ),
      ),
      GlassSwitch.styleFrom(activeTrackColor: _pair(0xFF0E5C4F, 0xFF3F9A88)),
      GlassTextField.styleFrom(
        borderStyle: GlassTextFieldBorderStyle.roundedRect,
      ),
    ],
    variants: _danger(_pair(0xFF9A3412, 0xFFFFB59B)),
  ),
  tabs: const [
    (CupertinoIcons.creditcard, 'Money'),
    (CupertinoIcons.arrow_right_arrow_left, 'Payments'),
    (CupertinoIcons.slider_horizontal_3, 'Settings'),
  ],
  title: 'Good morning',
  figure: '12 480.20',
  figureNote: 'Everyday account',
  spans: const ['Week', 'Month', 'Year'],
  action: 'Transfer',
  otherAction: 'Pay a bill',
  items: const [
    (
      icon: CupertinoIcons.cart,
      title: 'Corner grocer',
      note: 'Card, 08:12',
      value: '−23.40',
    ),
    (
      icon: CupertinoIcons.arrow_down_left,
      title: 'Salary',
      note: 'Standing order',
      value: '+3 200.00',
    ),
    (
      icon: CupertinoIcons.house,
      title: 'Rent',
      note: 'Monthly',
      value: '−980.00',
    ),
    (
      icon: CupertinoIcons.tram_fill,
      title: 'City transport',
      note: 'Card, yesterday',
      value: '−2.80',
    ),
    (
      icon: CupertinoIcons.book,
      title: 'Paper and ink',
      note: 'Card, Monday',
      value: '−14.00',
    ),
    (
      icon: CupertinoIcons.bolt,
      title: 'Electricity',
      note: 'Direct debit',
      value: '−61.75',
    ),
  ],
);

/// A learning app for children: thick, bright and large.
final play = Brand(
  name: 'Hoppla',
  about: 'Learning for children',
  theme: GlassThemeData.fromSeed(
    seedColor: const Color(0xFF5B3FD6),
    fontFamily: 'Bricolage Grotesque',
    colorScheme: GlassColorScheme(
      background: _pair(0xFFFFE28A, 0xFF24124F),
      destructive: _pair(0xFFB3200F, 0xFFFFB3A6),
      label: _pair(0xFF2E1A66, 0xFFFFFFFF),
      secondaryLabel: _pair(0xFF5A4591, 0xFFD6CBFA),
    ),
    textTheme: const GlassTextTheme(
      extraLargeTitle: TextStyle(fontSize: 60, letterSpacing: -2),
      extraLargeTitle2: TextStyle(fontSize: 60, letterSpacing: -2),
      headline: TextStyle(fontWeight: FontWeight.w700, fontSize: 22),
      body: TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
      subheadline: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      footnote: TextStyle(fontWeight: FontWeight.w700),
    ),
    styles: [
      GlassButton.styleFrom(
        shape: const LiquidRoundedSuperellipse(radius: 26),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 22),
      ),
      GlassListSection.styleFrom(
        backgroundColor: _pair(0xFFFFFFFF, 0xFF3B2478),
        separatorColor: _pair(0xFFFFE28A, 0xFF24124F),
        minRowHeight: 84,
        separatorIndent: 0,
        separatorEndIndent: 0,
      ),
      const GlassNavigationBarStyle(
        largeTitleTextStyle: TextStyle(fontSize: 42, letterSpacing: -1),
      ),
      GlassSegmentedControl.styleFrom(
        backgroundColor: _pair(0xFFFFFFFF, 0xFF3B2478),
        thumbColor: _pair(0xFF5B3FD6, 0xFFFFC933),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        selectedTextStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 17,
        ),
        metrics: GlassSegmentedControlMetrics.ios.copyWith(
          height: 52,
          inset: 5,
        ),
      ).merge(
        GlassSegmentedControlStyle(
          foregroundColor: WidgetStateMapper<Color?>({
            WidgetState.selected: _pair(0xFFFFFFFF, 0xFF2E1A66),
          }),
        ),
      ),
      GlassSwitch.styleFrom(activeTrackColor: _pair(0xFF0E8A57, 0xFF35D491)),
      GlassSlider.styleFrom(activeTrackColor: _pair(0xFF0E8A57, 0xFF35D491)),
      GlassTextField.styleFrom(
        borderStyle: GlassTextFieldBorderStyle.filled,
        backgroundColor: _pair(0xFFFFFFFF, 0xFF3B2478),
      ),
    ],
    variants: _danger(_pair(0xFFB3200F, 0xFFFFB3A6)),
  ),
  tabs: const [
    (CupertinoIcons.play_circle_fill, 'Play'),
    (CupertinoIcons.gamecontroller_fill, 'Games'),
    (CupertinoIcons.lock_fill, 'Grown-ups'),
  ],
  title: 'Hi, Mika!',
  figure: '7 stars',
  figureNote: 'You found today',
  spans: const ['Easy', 'Just right', 'Hard'],
  action: 'Play on',
  otherAction: 'My zoo',
  items: const [
    (
      icon: CupertinoIcons.paw,
      title: 'Count the cats',
      note: 'Numbers to 10',
      value: '3',
    ),
    (
      icon: CupertinoIcons.music_note_2,
      title: 'Loud and quiet',
      note: 'Sounds',
      value: '5',
    ),
    (
      icon: CupertinoIcons.paintbrush_fill,
      title: 'Mix a green',
      note: 'Colors',
      value: '2',
    ),
    (
      icon: CupertinoIcons.rocket_fill,
      title: 'To the moon',
      note: 'Shapes',
      value: '4',
    ),
    (
      icon: CupertinoIcons.ant_fill,
      title: 'Ant parade',
      note: 'Patterns',
      value: '1',
    ),
    (
      icon: CupertinoIcons.snow,
      title: 'Dress for snow',
      note: 'Weather',
      value: '3',
    ),
  ],
);

/// A trading desk: dense rows, amber on black, figures of one width.
final desk = Brand(
  name: 'Tick',
  about: 'A trading desk',
  layout: GlassListLayout.grouped,
  theme: GlassThemeData.fromSeed(
    seedColor: const Color(0xFFFFB020),
    neutralColor: const Color(0xFF6B7A72),
    fontFamily: 'Red Hat Mono',
    colorScheme: GlassColorScheme(
      background: _pair(0xFFF1F3F0, 0xFF090B0A),
      destructive: _pair(0xFFB3261E, 0xFFFF8A7A),
    ),
    textTheme: const GlassTextTheme(
      extraLargeTitle: TextStyle(fontWeight: FontWeight.w700, fontSize: 34),
      extraLargeTitle2: TextStyle(fontWeight: FontWeight.w700, fontSize: 26),
      headline: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
      body: TextStyle(fontSize: 14),
      subheadline: TextStyle(fontSize: 11),
      footnote: TextStyle(fontSize: 11),
    ),
    styles: [
      ..._corners(2),
      GlassButton.styleFrom(
        shape: const LiquidRoundedRectangle(radius: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
      GlassListSection.styleFrom(
        backgroundColor: _pair(0xFFFFFFFF, 0xFF111412),
        separatorColor: _pair(0xFFDDE1DC, 0xFF232825),
        minRowHeight: 32,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
        separatorIndent: 0,
        separatorEndIndent: 0,
        sectionSpacing: 14,
      ),
      const GlassNavigationBarStyle(
        largeTitleTextStyle: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 24,
        ),
        titleTextStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
      GlassSegmentedControl.styleFrom(
        textStyle: const TextStyle(fontSize: 13),
        selectedTextStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
        builder: (context, details) => FlatSelector(
          details: details,
          radius: 2,
          borderColor: _pair(0xFFC9CEC8, 0xFF2D332F),
          markColor: _pair(0xFFFFD98A, 0xFF4A3508),
        ),
      ),
      GlassTabBarStyle(
        builder: (context, details) => FlatSelector(
          details: details,
          radius: 2,
          color: _pair(0xFFFFFFFF, 0xFF111412),
          borderColor: _pair(0xFFC9CEC8, 0xFF2D332F),
          markColor: _pair(0xFFFFEBC2, 0xFF332406),
        ),
      ),
      GlassSwitch.styleFrom(activeTrackColor: _pair(0xFF8A5A00, 0xFFC98500)),
      GlassTextField.styleFrom(borderStyle: GlassTextFieldBorderStyle.bezel),
    ],
    variants: _danger(_pair(0xFFB3261E, 0xFFFF8A7A)),
  ),
  tabs: const [
    (CupertinoIcons.chart_bar_alt_fill, 'Book'),
    (CupertinoIcons.eye, 'Watch'),
    (CupertinoIcons.keyboard, 'Desk'),
  ],
  title: 'ORE front month',
  figure: '18 204.25',
  figureNote: '+0.42%  VOL 1.2M',
  spans: const ['1m', '1h', '1d'],
  action: 'Buy 2',
  otherAction: 'Sell 2',
  items: const [
    (
      icon: CupertinoIcons.arrow_up_right,
      title: 'ALUM',
      note: 'V  88.1K',
      value: '2 318.50',
    ),
    (
      icon: CupertinoIcons.arrow_down_right,
      title: 'BRNT',
      note: 'V 412.0K',
      value: '82.14',
    ),
    (
      icon: CupertinoIcons.arrow_up_right,
      title: 'COCO',
      note: 'V   9.7K',
      value: '7 911.00',
    ),
    (
      icon: CupertinoIcons.arrow_up_right,
      title: 'EURX',
      note: 'V   1.9M',
      value: '1.08',
    ),
    (
      icon: CupertinoIcons.arrow_down_right,
      title: 'GOLD',
      note: 'V 201.0K',
      value: '2 361.80',
    ),
    (
      icon: CupertinoIcons.arrow_up_right,
      title: 'WHEA',
      note: 'V  55.3K',
      value: '612.25',
    ),
  ],
);

/// A fashion house: serif, black on white, one large picture.
final atelier = Brand(
  name: 'Maison Ode',
  about: 'A fashion house',
  layout: GlassListLayout.plain,
  picture: const AssetImage('assets/backdrops/dunes.webp'),
  theme: GlassThemeData(
    primaryColor: _pair(0xFF000000, 0xFFFFFFFF),
    primaryContrastingColor: _pair(0xFFFFFFFF, 0xFF000000),
    fontFamily: 'Crimson Pro',
    colorScheme: GlassColorScheme(
      label: _pair(0xFF000000, 0xFFFFFFFF),
      secondaryLabel: _pair(0xFF5F5F5F, 0xFFB0B0B0),
      background: _pair(0xFFFFFFFF, 0xFF000000),
      destructive: _pair(0xFF8E1B1B, 0xFFFF9A9A),
    ),
    textTheme: const GlassTextTheme(
      extraLargeTitle: TextStyle(
        fontFamily: 'Gloock',
        fontWeight: FontWeight.w400,
        fontSize: 56,
      ),
      extraLargeTitle2: TextStyle(
        fontFamily: 'Gloock',
        fontWeight: FontWeight.w400,
        fontSize: 56,
      ),
      headline: TextStyle(fontWeight: FontWeight.w400, fontSize: 21),
      body: TextStyle(fontSize: 20),
      subheadline: TextStyle(fontSize: 17, fontStyle: FontStyle.italic),
      footnote: TextStyle(fontSize: 15),
    ),
    styles: [
      ..._corners(0),
      GlassButton.styleFrom(
        shape: const LiquidRoundedRectangle(radius: 0),
        controlSize: GlassControlSize.large,
      ),
      GlassListSection.styleFrom(
        separatorColor: _pair(0xFFD0D0D0, 0xFF3A3A3A),
        headerTextStyle: const TextStyle(fontStyle: FontStyle.italic),
        minRowHeight: 72,
      ),
      const GlassNavigationBarStyle(
        largeTitleTextStyle: TextStyle(
          fontFamily: 'Gloock',
          fontWeight: FontWeight.w400,
          fontSize: 40,
        ),
        titleTextStyle: TextStyle(fontWeight: FontWeight.w400),
      ),
      GlassSegmentedControl.styleFrom(
        textStyle: const TextStyle(fontSize: 17),
        selectedTextStyle: const TextStyle(
          fontWeight: FontWeight.w400,
          fontSize: 17,
        ),
        metrics: GlassSegmentedControlMetrics.ios.copyWith(height: 40),
        builder: (context, details) => FlatSelector(
          details: details,
          markColor: _pair(0xFF000000, 0xFFFFFFFF),
          underlines: true,
        ),
      ),
      GlassTabBarStyle(
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 13, fontWeight: FontWeight.w400),
        ),
        builder: (context, details) => FlatSelector(
          details: details,
          color: _pair(0xFFFFFFFF, 0xFF000000),
          borderColor: _pair(0xFF000000, 0xFFFFFFFF),
          markColor: _pair(0xFFEDEDED, 0xFF2A2A2A),
        ),
      ),
      GlassSwitch.styleFrom(
        activeTrackColor: _pair(0xFF000000, 0xFF8A8A8A),
      ),
      const GlassBadgeStyle(
        backgroundColor: GlassDynamicColor.withBrightness(
          color: Color(0xFF000000),
          darkColor: Color(0xFFFFFFFF),
        ),
        indicatorSize: 10,
      ),
      GlassTextField.styleFrom(borderStyle: GlassTextFieldBorderStyle.line),
    ],
    variants: _danger(_pair(0xFF8E1B1B, 0xFFFF9A9A)),
  ),
  tabs: const [
    (CupertinoIcons.sparkles, 'Edition'),
    (CupertinoIcons.bag, 'Pieces'),
    (CupertinoIcons.person, 'Fitting'),
  ],
  title: 'The dune coat',
  figure: 'Spring',
  figureNote: 'Edition nine',
  spans: const ['Coats', 'Linen', 'Shoes'],
  action: 'Reserve',
  otherAction: 'Look closer',
  items: const [
    (
      icon: CupertinoIcons.circle,
      title: 'Dune coat',
      note: 'Undyed wool',
      value: '1 240',
    ),
    (
      icon: CupertinoIcons.circle_fill,
      title: 'Night shirt',
      note: 'Black linen',
      value: '280',
    ),
    (
      icon: CupertinoIcons.circle_lefthalf_fill,
      title: 'Tide trousers',
      note: 'Heavy cotton',
      value: '360',
    ),
    (
      icon: CupertinoIcons.circle,
      title: 'Salt scarf',
      note: 'Raw silk',
      value: '190',
    ),
    (
      icon: CupertinoIcons.circle_fill,
      title: 'Pier boots',
      note: 'Calf leather',
      value: '690',
    ),
    (
      icon: CupertinoIcons.circle,
      title: 'Fog knit',
      note: 'Mohair',
      value: '420',
    ),
  ],
);

/// A developer tool in the spirit of Material: tonal surfaces, no lines.
final builds = Brand(
  name: 'Railyard',
  about: 'A build server',
  theme: GlassThemeData.fromSeed(
    seedColor: const Color(0xFF5B4BB7),
    fontFamily: 'Outfit',
    colorScheme: GlassColorScheme(destructive: _pair(0xFFB3261E, 0xFFF2B8B5)),
    textTheme: const GlassTextTheme(
      extraLargeTitle: TextStyle(fontWeight: FontWeight.w400, fontSize: 48),
      extraLargeTitle2: TextStyle(fontWeight: FontWeight.w400, fontSize: 40),
      headline: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      body: TextStyle(fontSize: 17),
    ),
    styles: [
      GlassButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
      GlassListSection.styleFrom(
        backgroundColor: _pair(0xFFEFEAFA, 0xFF25222F),
        separatorColor: const Color(0x00000000),
        minRowHeight: 68,
      ),
      const GlassNavigationBarStyle(
        largeTitleTextStyle: TextStyle(fontWeight: FontWeight.w400),
      ),
      GlassSegmentedControl.styleFrom(
        backgroundColor: _pair(0xFFEFEAFA, 0xFF25222F),
        thumbColor: _pair(0xFFD9D0FF, 0xFF43378C),
        metrics: GlassSegmentedControlMetrics.ios.copyWith(height: 40),
      ),
      GlassTabBar.styleFrom(
        thumbColor: _pair(0xFFD9D0FF, 0xFF43378C),
        selectedForegroundColor: _pair(0xFF2A1F63, 0xFFE9E3FF),
      ),
      GlassSwitch.styleFrom(activeTrackColor: _pair(0xFF5B4BB7, 0xFF8C7CF0)),
      GlassTextField.styleFrom(
        borderStyle: GlassTextFieldBorderStyle.filled,
        backgroundColor: _pair(0xFFE5DFF3, 0xFF322E3E),
      ),
    ],
    variants: _danger(_pair(0xFFB3261E, 0xFFF2B8B5)),
  ),
  tabs: const [
    (CupertinoIcons.cube_box, 'Builds'),
    (CupertinoIcons.list_bullet, 'Runs'),
    (CupertinoIcons.gear, 'Pipeline'),
  ],
  title: 'All green',
  figure: '214 passed',
  figureNote: 'Run 3108, 6 minutes ago',
  spans: const ['All', 'Mine', 'Failed'],
  action: 'Deploy',
  otherAction: 'Open log',
  items: const [
    (
      icon: CupertinoIcons.check_mark_circled,
      title: 'Fix the clock',
      note: 'a91f03c on main',
      value: '6 min',
    ),
    (
      icon: CupertinoIcons.xmark_circle,
      title: 'Faster cache',
      note: '77be210 on cache',
      value: '1 h',
    ),
    (
      icon: CupertinoIcons.check_mark_circled,
      title: 'Drop old hooks',
      note: '0c5d9e2 on main',
      value: '3 h',
    ),
    (
      icon: CupertinoIcons.clock,
      title: 'Nightly',
      note: 'scheduled',
      value: '9 h',
    ),
    (
      icon: CupertinoIcons.check_mark_circled,
      title: 'Read the lock',
      note: '5ab7710 on lock',
      value: '1 d',
    ),
    (
      icon: CupertinoIcons.check_mark_circled,
      title: 'Bump shaders',
      note: 'e2f0a41 on main',
      value: '2 d',
    ),
  ],
);

Map<Object, List<GlassStyle<Object>>> _danger(Color color) => {
  BrandLook.danger: [
    GlassButton.styleFrom(
      backgroundColor: color,
      foregroundColor: _pair(0xFFFFFFFF, 0xFF000000),
    ),
  ],
};
