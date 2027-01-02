import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'presentations/support.dart' show macWindow;

const _child = Key('child');
const _panel = Key('panel');

Widget _bare(Widget child, {Alignment at = const Alignment(0, -0.5)}) =>
    WidgetsApp(
      color: const Color(0xFF000000),
      builder: (context, _) => Overlay.wrap(
        child: Align(alignment: at, child: child),
      ),
    );

const Widget _button = SizedBox(
  key: _child,
  width: 44,
  height: 44,
  child: ColoredBox(color: Color(0xFF3478F6)),
);

// Draws a mark over the middle of what it points at.
class _Tail(final ValueListenable<Rect> anchor, final List<Rect> painted)
    extends CustomPainter {
  this : super(repaint: anchor.inFrame);

  @override
  void paint(Canvas canvas, Size size) => painted.add(anchor.value);

  @override
  bool shouldRepaint(_Tail oldDelegate) => anchor != oldDelegate.anchor;
}

Widget _bubble(List<Rect> painted, {double width = 120, Widget? child}) =>
    RawGlassTooltip(
      message: 'New letter',
      gap: 10,
      margin: 8,
      builder: (context, details) => CustomPaint(
        key: _panel,
        painter: _Tail(details.anchor, painted),
        size: Size(width, 30),
      ),
      child: child ?? _button,
    );

void main() {
  for (final (name, at) in const [
    ('below the child', Alignment(0, -0.5)),
    ('above the child, where no room is left below it', Alignment(0, 0.98)),
    ('held back by the edge of the screen', Alignment(-1, -0.5)),
  ]) {
    testWidgets('a panel $name is told where the child lies in its box', (
      tester,
    ) async {
      macWindow.apply(tester);
      final painted = <Rect>[];
      await tester.pumpWidget(_bare(_bubble(painted), at: at));
      await tester.showGlassTooltip(find.byKey(_child));

      final panel = tester.getRect(find.byKey(_panel));
      final child = tester.getRect(find.byKey(_child));
      expect(painted.last, rectMoreOrLessEquals(child.shift(-panel.topLeft)));
      expect(
        at.y > 0 ? child.top - panel.bottom : panel.top - child.bottom,
        moreOrLessEquals(10),
      );
    });
  }

  testWidgets('a panel the edge holds back points at a child that moves, in '
      'the frame that moved it', (tester) async {
    macWindow.apply(tester);
    final painted = <Rect>[];
    final left = ValueNotifier<double>(8);
    addTearDown(left.dispose);
    await tester.pumpWidget(
      _bare(
        ValueListenableBuilder(
          valueListenable: left,
          builder: (context, left, child) => Padding(
            padding: EdgeInsets.only(left: left),
            child: child,
          ),
          child: _bubble(painted),
        ),
        at: const Alignment(-1, -0.5),
      ),
    );
    await tester.showGlassTooltip(find.byKey(_child));
    final before = painted.last;

    left.value = 20;
    await tester.pump();
    expect(painted.last, before.translate(12, 0));
  });

  testWidgets('a region of the child is what the panel points at', (
    tester,
  ) async {
    macWindow.apply(tester);
    final painted = <Rect>[];
    await tester.pumpWidget(
      _bare(
        RawGlassTooltip(
          configurationAt: (_) => const GlassTooltipConfiguration(
            'Bold',
            rect: Rect.fromLTWH(4, 0, 10, 44),
          ),
          builder: (context, details) => CustomPaint(
            key: _panel,
            painter: _Tail(details.anchor, painted),
            size: const Size(60, 20),
            child: Text(details.message),
          ),
          child: _button,
        ),
      ),
    );
    await tester.showGlassTooltip(find.byKey(_child));
    expect(find.text('Bold'), findsOneWidget);
    final panel = tester.getRect(find.byKey(_panel));
    final child = tester.getRect(find.byKey(_child));
    expect(
      painted.last,
      rectMoreOrLessEquals(
        Rect.fromLTWH(child.left + 4, child.top, 10, 44).shift(-panel.topLeft),
      ),
    );
  });

  testWidgets('a tooltip with a message names its child, one without names '
      'nothing, and the child keeps its state from one to the other', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    Widget tooltip(String? message) => _bare(
      RawGlassTooltip(
        message: message,
        configurationAt: (_) => const GlassTooltipConfiguration('Part'),
        builder: (context, details) => Text(details.message),
        child: const _Stateful(),
      ),
    );
    await tester.pumpWidget(tooltip('New letter'));
    final named = find.semantics.byPredicate(
      (node) => node.tooltip == 'New letter',
    );
    expect(named, findsOne);
    final state = tester.state(find.byType(_Stateful));

    await tester.pumpWidget(tooltip(null));
    expect(named, findsNothing);
    expect(tester.state(find.byType(_Stateful)), same(state));
    semantics.dispose();
  });

  testWidgets("a builder of the theme puts something around each tooltip's own "
      'panel', (tester) async {
    macWindow.apply(tester);
    Widget tooltip(GlassTooltipStyle? style) => _bare(
      GlassTestScope(
        theme: GlassThemeData(
          styles: [
            GlassTooltipStyle(
              builder: (context, details) => Padding(
                key: _panel,
                padding: const EdgeInsets.all(5),
                child: GlassTooltipPanel(details: details),
              ),
            ),
          ],
        ),
        child: GlassTooltip(
          message: 'New letter',
          style: style,
          child: _button,
        ),
      ),
    );
    GlassSurface surface() => tester.widget(
      find.descendant(
        of: find.byKey(_panel),
        matching: find.byType(GlassSurface),
      ),
    );
    await tester.pumpWidget(tooltip(null));
    await tester.showGlassTooltip(find.byKey(_child));
    expect(surface().glass.tint, isNull);

    const red = Color(0xFFFF0000);
    await tester.pumpWidget(
      tooltip(const GlassTooltipStyle(backgroundColor: red)),
    );
    expect(surface().glass.tint, red);
  });
}

class const _Stateful() extends StatefulWidget {
  @override
  State<_Stateful> createState() => _StatefulState();
}

class _StatefulState() extends State<_Stateful> {
  @override
  Widget build(BuildContext context) => _button;
}
