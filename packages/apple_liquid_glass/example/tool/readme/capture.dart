// The README's pictures of the example app: the gallery's Greenhouse on two
// phones, one by day and one by night, each played by its own script, and
// the controls at each level of customization, played by one. The package's
// tool/readme/render.dart runs it; run that instead of this file.

import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_example/backdrop.dart';
import 'package:apple_liquid_glass_example/greenhouse/greenhouse_page.dart';
import 'package:apple_liquid_glass_example/greenhouse/pour_button.dart';
import 'package:apple_liquid_glass_example/looks/mode_selector.dart';
import 'package:apple_liquid_glass_example/settings.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';

import '../../../tool/readme/recorder.dart';
import 'levels.dart';

const _font = 'ReadmeSans';
const _phone = Size(390, 800);
const _pad = 20.0;
const _gap = 20.0;

Target _icon(IconData icon) =>
    (cell) => firstIn(cell, find.byIcon(icon));

Finder _label(Finder cell, String label) => firstIn(
  cell,
  find.byWidgetPredicate(
    (widget) => widget is GlassButton && widget.semanticLabel == label,
  ),
);

Finder _grabber(Finder cell) => firstIn(
  cell,
  find.byWidgetPredicate(
    (widget) =>
        widget is InputRegion && widget.semantics?.label == 'Sheet grabber',
  ),
);

void main() {
  setUpAll(() async {
    debugLiquidGlassReadsCopies = true;
    await loadReadmeFont(_font, 'Inter.ttf');
    final icons = await rootBundle.load(
      'packages/cupertino_icons/assets/CupertinoIcons.ttf',
    );
    await ui.loadFontFromList(
      Uint8List.sublistView(icons),
      fontFamily: 'packages/cupertino_icons/CupertinoIcons',
    );
  });

  recordScene(
    name: 'greenhouse',
    canvas: const _Canvas(child: _Phones()),
    width: _phone.width * 2 + _pad * 2 + _gap,
    seconds: 9.4,
    ratio: 1.25,
    before: _turnOneToNight,
    scripts: [
      [
        const Drag(0.4, 1.5, type<PourButton>),
        Tap(2.5, _icon(CupertinoIcons.sun_max_fill)),
        Drag(
          3.3,
          4.2,
          type<GlassSlider>,
          at: (rect) => rect.centerLeft + Offset(rect.width * 0.66, 0),
          by: const Offset(-80, 0),
        ),
        const Tap(4.8, type<GlassSwitch>),
        Tap(5.9, _icon(CupertinoIcons.thermometer)),
        for (final start in [6.7, 7.0, 7.3, 7.6])
          Tap(
            start,
            type<GlassStepper>,
            at: (rect) => rect.centerRight - Offset(rect.width / 4, 0),
          ),
        Tap(8.5, text('Heat')),
      ],
      [
        Tap(0.6, _icon(CupertinoIcons.wind)),
        const Drag(
          1.3,
          2.2,
          type<ModeSelector>,
          by: Offset(84, 0),
        ),
        Tap(2.9, (cell) => _label(cell, 'More')),
        Tap(3.9, text('Move to')),
        Tap(4.9, text('Balcony')),
        Tap(6.1, (cell) => _label(cell, 'Care log')),
        const Drag(
          8,
          8.35,
          _grabber,
          by: Offset(0, 420),
          lift: 0.05,
          curve: Curves.easeIn,
        ),
      ],
    ],
  );

  recordScene(
    name: 'levels',
    canvas: const _Canvas(child: _Levels()),
    width: LevelColumn.size.width * Level.values.length + _pad * 4,
    seconds: 7.2,
    ratio: 1.25,
    before: (tester) => _loadPhoto(tester, Wallpaper.aurora),
    scripts: List.filled(Level.values.length, [
      Drag(
        0.4,
        1.7,
        _control(Control.slider),
        at: (rect) => rect.centerLeft + Offset(rect.width * 0.36, 0),
        by: const Offset(84, 0),
      ),
      Tap(2.3, _control(Control.switcher)),
      Drag(
        3.4,
        4.5,
        _control(Control.segmented),
        at: (rect) => rect.centerLeft + Offset(rect.width / 4, 0),
        by: const Offset(88, 0),
      ),
      Drag(
        5.1,
        6.3,
        _control(Control.button),
        by: const Offset(10, 4),
      ),
    ]),
  );
}

Target _control(Control control) =>
    (cell) => firstIn(cell, find.byKey(ValueKey(control)));

Future<void> _loadPhoto(WidgetTester tester, Wallpaper wallpaper) async {
  final context = tester.element(find.byKey(canvasKey));
  await tester.runAsync(() => precacheImage(wallpaper.image, context));
  await settle(tester, 2);
}

Future<void> _turnOneToNight(WidgetTester tester) async {
  await _loadPhoto(tester, Wallpaper.bloom);
  final night = find.byKey(cellKey(1));
  for (final target in [
    _icon(CupertinoIcons.sun_max_fill)(night),
    type<GlassSwitch>(night),
    text('Light')(night),
  ]) {
    await tester.tap(target);
    await settle(tester, 90);
  }
}

class const _Canvas({required final Widget child}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const Color(0xFFFFFFFF),
    debugShowCheckedModeBanner: false,
    builder: (context, _) => GlassScope(
      renderer: const LiquidGlassRenderer(),
      theme: const GlassThemeData(fontFamily: _font),
      traits: const GlassTraitsOverrideData(brightness: Brightness.light),
      child: ColoredBox(
        color: const Color(0xFFF2F2F7),
        child: Align(
          alignment: Alignment.topLeft,
          child: Padding(
            key: canvasKey,
            padding: const EdgeInsets.all(_pad),
            child: child,
          ),
        ),
      ),
    ),
  );
}

class const _Phones() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: _gap,
    children: [
      for (final i in const [0, 1]) _Phone(key: cellKey(i)),
    ],
  );
}

class const _Levels() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTraitsOverride(
    data: const GlassTraitsOverrideData(brightness: Brightness.dark),
    child: LevelGround(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _pad, vertical: 24),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, level) in Level.values.indexed)
              LevelColumn(level, key: cellKey(index)),
          ],
        ),
      ),
    ),
  );
}

class const _Phone({super.key}) extends StatefulWidget {
  @override
  State<_Phone> createState() => _PhoneState();
}

class _PhoneState() extends State<_Phone> {
  static const _corners = BorderRadius.all(Radius.circular(44));
  static const _insets = EdgeInsets.only(top: 18, bottom: 14);

  final _settings = ValueNotifier(const GallerySettings());

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
    size: _phone,
    child: ClipRSuperellipse(
      borderRadius: _corners,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(
          size: _phone,
          padding: _insets,
          viewPadding: _insets,
        ),
        child: GlassEnvironmentOverride(
          formFactor: GlassFormFactor.phone,
          horizontalSizeClass: GlassSizeClass.compact,
          verticalSizeClass: GlassSizeClass.regular,
          child: GallerySettingsScope(
            notifier: _settings,
            child: GlassToaster(
              child: PresentationContext(
                child: Navigator(
                  onGenerateRoute: (settings) => PageRouteBuilder<void>(
                    settings: settings,
                    pageBuilder: (context, _, _) => const GreenhousePage(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
