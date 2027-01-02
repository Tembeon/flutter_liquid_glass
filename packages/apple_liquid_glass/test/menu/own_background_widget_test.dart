import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart' show GlassBody;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _paper = Color(0xFFF4ECD8);
const _brand = Color(0xFF2050D0);

// What the background builder of one test was given, the menu's and that of
// its submenu's card.
final _backgrounds = <bool, ValueListenable<GlassFrame>>{};
var _builds = 0;

Widget _paperOf(BuildContext context, GlassMenuBackgroundDetails details) {
  _builds++;
  _backgrounds[details.isSubmenu] = details.frame;
  return CustomPaint(
    key: ValueKey('paper ${details.isSubmenu}'),
    painter: _Paper(details.frame),
  );
}

class _Paper(final ValueListenable<GlassFrame> frame) extends CustomPainter {
  this : super(repaint: frame);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    GlassBody.of(frame.value, size).edgeInBox,
    Paint()
      ..color = _paper.withValues(alpha: frame.value.opacity.clamp(0.0, 1.0)),
  );

  @override
  bool shouldRepaint(_Paper old) => old.frame != frame;
}

final _headers = <GlassMenuSubmenuHeaderDetails>[];

Widget _headerOf(BuildContext context, GlassMenuSubmenuHeaderDetails details) {
  _headers.add(details);
  return Text('back from ${details.entry.title}');
}

const _style = GlassMenuStyle(backgroundBuilder: _paperOf);

Widget _menu({
  GlassMenuStyle style = _style,
  Color? tint,
  bool glass = true,
}) => GlassMenuAnchor(
  style: style,
  menuChildren: const [
    GlassMenuItem(title: 'Copy'),
    GlassSubmenu(
      title: 'Sort By',
      children: [
        GlassMenuItem(title: 'Name'),
        GlassMenuItem(title: 'Date'),
      ],
    ),
  ],
  builder: (context, controller, _) => glass
      ? GlassButton(
          key: const Key('button'),
          style: GlassButton.styleFrom(backgroundColor: tint),
          onPressed: controller.open,
          child: const Text('More'),
        )
      : GlassButton.plain(
          key: const Key('button'),
          onPressed: controller.open,
          child: const Text('More'),
        ),
);

Widget _app(
  Widget home, {
  bool? reduced,
  GlassThemeData theme = const GlassThemeData(),
}) => GlassTestApp(
  theme: theme,
  traits: GlassTraitsOverrideData(reduceMotion: reduced),
  home: Align(alignment: const Alignment(0, -0.6), child: home),
);

// The bodies of glass the open menu draws now, by how present they are.
List<GlassFrame> _glassOf(WidgetTester tester) => [
  for (final surface in tester.widgetList<GlassSurface>(
    find.byWidgetPredicate(
      (widget) => widget is GlassSurface && widget.role == GlassRole.panel,
    ),
  ))
    ?surface.frame?.value,
];

void main() {
  setUp(() {
    MotionClock.debugReset();
    _backgrounds.clear();
    _headers.clear();
    _builds = 0;
  });

  for (final reduced in [false, true]) {
    final how = reduced ? ' under Reduce Motion' : '';
    testWidgets("the glass of a control gives way to a menu's own background "
        'and comes back$how', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_app(_menu(tint: _brand), reduced: reduced));
      await tester.tap(find.byKey(const Key('button')));
      for (var i = 0; i < 30 && _backgrounds.isEmpty; i++) {
        await tester.pumpMotionFrames(1);
      }
      final button = _glassOf(tester).single;
      expect(button.opacity, greaterThan(0.85));
      expect(button.tint, isNotNull, reason: "the control's own tint");
      final paper = _backgrounds[false]!;
      expect(paper.value.opacity, lessThan(0.15));
      expect(paper.value.tint, isNull);

      await tester.settleMotion();
      expect(_glassOf(tester).single.opacity, 0);
      expect(_backgrounds[false]!.value.opacity, 1);
      expect(_builds, 1, reason: 'the menu builds it once, not as it moves');

      await tester.tapAt(const Offset(20, 800));
      var least = 1.0;
      var most = 0.0;
      for (var i = 0; i < 200; i++) {
        await tester.pumpMotionFrames(1);
        final glass = _glassOf(tester);
        if (glass.isEmpty) break;
        least = _backgrounds[false]!.value.opacity;
        most = glass.single.opacity;
      }
      expect(least, lessThan(0.05), reason: 'the paper as the menu ends');
      expect(most, greaterThan(0.95), reason: "the control's glass by then");
    });
  }

  testWidgets('a control without glass is drawn whole, and no glass comes with '
      "a menu's own background", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(_app(_menu(glass: false)));
    await tester.tap(find.byKey(const Key('button')));
    for (var i = 0; i < 40; i++) {
      await tester.pumpMotionFrames(1);
      expect(_glassOf(tester), isEmpty);
    }
    expect(_backgrounds[false]!.value.opacity, 1);
  });

  testWidgets("a submenu's card lies on a background of its own, which takes "
      'no touches', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(_app(_menu()));
    await tester.tap(find.byKey(const Key('button')));
    await tester.settleMotion();
    await tester.tap(find.text('Sort By'));
    for (var i = 0; i < 30 && !_backgrounds.containsKey(true); i++) {
      await tester.pumpMotionFrames(1);
    }
    expect(_backgrounds[true]!.value.opacity, lessThan(1));
    final built = _builds;
    await tester.pumpMotionFrames(40);
    expect(_builds, built, reason: 'none while the card grows');
    await tester.settleMotion();
    expect(_backgrounds[true]!.value.opacity, 1);
    expect(
      tester.getRect(find.byKey(const ValueKey('paper true'))),
      isNot(tester.getRect(find.byKey(const ValueKey('paper false')))),
    );
    await tester.tap(find.text('Name'));
    await tester.settleMotion();
    expect(find.text('Name'), findsNothing, reason: 'the row was chosen');
  });

  testWidgets("a builder draws the header of a submenu's card, which stays the "
      'way back', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        _menu(style: const GlassMenuStyle(submenuHeaderBuilder: _headerOf)),
      ),
    );
    await tester.tap(find.byKey(const Key('button')));
    await tester.settleMotion();
    await tester.tap(find.text('Sort By'));
    final ways = <double>[];
    for (var i = 0; i < 60; i++) {
      await tester.pumpMotionFrames(1);
      if (_headers.isNotEmpty) ways.add(_headers.last.frame.value.chevronTurn);
    }
    await tester.settleMotion();
    expect(ways.first, lessThan(0.5));
    expect(_headers.last.frame.value.chevronTurn, 1);
    expect(_headers.last.frame.value.boldness, 1);
    expect(
      _headers.last.frame.value.titleStart,
      _headers.last.element.titleStart,
    );
    expect(
      _headers,
      hasLength(1),
      reason: 'the menu builds it once, not as the card grows',
    );
    expect(find.byType(GlassMenuSubmenuHeader), findsNothing);
    expect(find.bySemanticsLabel('back from Sort By'), findsNothing);
    expect(
      tester.getSize(find.text('back from Sort By')),
      _headers.last.element.rect.size,
    );
    await tester.tap(find.text('back from Sort By'));
    await tester.settleMotion();
    expect(find.text('back from Sort By'), findsNothing);
    expect(find.text('Copy'), findsOneWidget);
    handle.dispose();
  });

  testWidgets("a theme's new header builder draws the open card's", (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    Widget themed(GlassMenuSubmenuHeaderBuilder? builder) => _app(
      _menu(style: const GlassMenuStyle()),
      theme: GlassThemeData(
        styles: [GlassMenuStyle(submenuHeaderBuilder: builder)],
      ),
    );
    await tester.pumpWidget(themed(null));
    await tester.tap(find.byKey(const Key('button')));
    await tester.settleMotion();
    await tester.tap(find.text('Sort By'));
    await tester.settleMotion();
    expect(find.byType(GlassMenuSubmenuHeader), findsOneWidget);
    await tester.pumpWidget(themed(_headerOf));
    await tester.settleMotion();
    expect(find.byType(GlassMenuSubmenuHeader), findsNothing);
    expect(find.text('back from Sort By'), findsOneWidget);
    await tester.pumpWidget(themed(null));
    await tester.settleMotion();
    expect(find.byType(GlassMenuSubmenuHeader), findsOneWidget);
  });
}
