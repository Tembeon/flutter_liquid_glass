import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// The parts of the widgets that an app draws in place of iOS's: each builder
// is taken from the widget's own style, then the theme's, then left out, and is
// given the stock part.

Widget _mark(String name, [Widget? child]) => KeyedSubtree(
  key: ValueKey(name),
  child: child ?? const SizedBox.expand(),
);

Finder _marked(String name) => find.byKey(ValueKey(name));

/// A widget with a part to build, by its name.
typedef _Part = ({
  GlassStyle<Object> Function(Widget Function(Widget stock) build) style,
  Widget Function(GlassStyle<Object>? own) widget,

  /// What the stock part is found by, inside what the app builds around it.
  Finder stock,
});

final _day = DateTime(2026, 11, 14, 9, 41);

final Map<String, _Part> _parts = {
  "a compact date picker's label": (
    style: (build) => GlassDatePickerStyle(
      labelBuilder: (context, details) => build(details.child),
    ),
    widget: (own) => GlassCompactDatePicker(
      value: _day,
      onChanged: (_) {},
      style: own as GlassDatePickerStyle?,
    ),
    stock: find.text('Nov 14, 2026'),
  ),
  "a picker's band": (
    style: (build) => GlassPickerStyle(
      bandBuilder: (context, details) => build(details.child),
    ),
    widget: (own) => GlassPicker(
      style: own as GlassPickerStyle?,
      columns: [
        GlassPickerColumn(
          titles: const ['Small', 'Large'],
          value: 0,
          onChanged: (_) {},
        ),
      ],
    ),
    stock: find.byType(DecoratedBox),
  ),
  "a time picker's band": (
    style: (build) => GlassPickerStyle(
      bandBuilder: (context, details) => build(details.child),
    ),
    widget: (own) => GlassTimePicker(
      value: _day,
      onChanged: (_) {},
      style: own == null
          ? null
          : GlassDatePickerStyle(wheels: own as GlassPickerStyle),
    ),
    stock: find.byType(DecoratedBox),
  ),
  "a column divider's grabber": (
    style: (build) => GlassColumnDividerStyle(
      builder: (context, details) => build(details.child),
    ),
    widget: (own) => _divider(own as GlassColumnDividerStyle?),
    stock: find.byWidgetPredicate(
      (widget) => widget is SizedBox && widget.width == 5,
    ),
  ),
};

Widget _divider(GlassColumnDividerStyle? style, {VoidCallback? onStart}) =>
    SizedBox(
      width: GlassColumnDivider.width,
      height: 200,
      child: GlassColumnDivider(
        range: AdjustRange.open,
        value: '320',
        increasedValue: '340',
        decreasedValue: '300',
        onDragStart: onStart ?? () {},
        onDragUpdate: (_) {},
        onDragEnd: () {},
        onStep: (_) {},
        onReset: () {},
        style: style,
      ),
    );

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  GlassStyle<Object>? theme,
  TextDirection direction = TextDirection.ltr,
  double textScale = 1,
}) => tester.pumpWidget(
  GlassTestApp(
    theme: GlassThemeData(styles: [?theme]),
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Directionality(
        textDirection: direction,
        child: Center(child: child),
      ),
    ),
  ),
);

void main() {
  for (final MapEntry(key: name, value: (:style, :widget, :stock))
      in _parts.entries) {
    testWidgets("$name is its style's to build, then the theme's, around the "
        'stock part', (tester) async {
      final themed = style((stock) => _mark('theme', stock));
      final own = style((stock) => _mark('own', stock));
      await _pump(tester, widget(null));
      expect(_marked('theme'), findsNothing);
      await _pump(tester, widget(null), theme: themed);
      await tester.settleMotion();
      expect(
        find.descendant(of: _marked('theme'), matching: stock),
        findsWidgets,
      );
      await _pump(tester, widget(own), theme: themed);
      expect(_marked('theme'), findsNothing);
      expect(
        find.descendant(of: _marked('own'), matching: stock),
        findsWidgets,
      );
    });

    testWidgets('$name of the app holds at the largest text, right to left', (
      tester,
    ) async {
      final own = style((stock) => _mark('own', stock));
      await _pump(
        tester,
        widget(own),
        direction: TextDirection.rtl,
        textScale: 3.1,
      );
      expect(_marked('own'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets("a compact picker's built label opens it, and hears that it is "
      'open and pressed', (tester) async {
    final semantics = tester.ensureSemantics();
    final heard = <bool, GlassDatePickerLabelDetails>{};
    await _pump(
      tester,
      GlassCompactDatePicker(
        value: _day,
        mode: GlassDatePickerMode.dateAndTime,
        onChanged: (_) {},
        style: GlassDatePickerStyle(
          labelBuilder: (context, details) {
            heard[details.isTime] = details;
            return SizedBox(
              width: 80,
              height: 30,
              child: _mark(details.isTime ? 'time' : 'date'),
            );
          },
        ),
      ),
    );
    expect(heard[false]!.text, 'Nov 14, 2026');
    expect(heard[false]!.value, _day);
    expect(heard[true]!.text, contains('9:41'));
    expect(tester.getSize(_marked('date')), const Size(80, 30));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Nov 14, 2026')),
      isSemantics(isButton: true, hasTapAction: true),
    );
    final finger = await tester.startGesture(tester.getCenter(_marked('date')));
    await tester.pump(glassPumpStep);
    expect(heard[false]!.statesListenable.value, {WidgetState.pressed});
    await finger.up();
    await tester.settleMotion();
    expect(find.byType(GlassDatePicker), findsOneWidget);
    expect(heard[false]!.isOpen, isTrue);
    expect(heard[true]!.isOpen, isFalse);
    semantics.dispose();
  });

  testWidgets("a picker's band is built behind the wheels, as wide as they "
      'are and a row tall', (tester) async {
    await _pump(
      tester,
      SizedBox(
        width: 320,
        child: GlassPicker(
          style: GlassPickerStyle(bandBuilder: (_, _) => _mark('band')),
          columns: const [
            GlassPickerColumn(titles: ['A', 'B'], value: 0),
          ],
        ),
      ),
    );
    final picker = tester.getRect(find.byType(GlassPicker));
    final band = tester.getRect(_marked('band'));
    expect(band.width, 320 - 2 * 9);
    expect(band.center, picker.center);
    expect(band.height, moreOrLessEquals(34, epsilon: 1));
  });

  testWidgets('a built divider is dragged, and hears a mouse over it', (
    tester,
  ) async {
    late ValueListenable<Set<WidgetState>> states;
    var drags = 0;
    await _pump(
      tester,
      _divider(
        GlassColumnDividerStyle(
          builder: (context, details) {
            states = details.statesListenable;
            return _mark('line');
          },
        ),
        onStart: () => drags++,
      ),
    );
    expect(tester.getSize(_marked('line')), const Size(16, 200));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(_marked('line')));
    await tester.pump(glassPumpStep);
    expect(states.value, contains(WidgetState.hovered));
    await mouse.removePointer();
    await tester.drag(_marked('line'), const Offset(40, 0));
    expect(drags, 1);
  });

  testWidgets("a section index's titles and ground are its style's to build, "
      "then the theme's, and it is picked as before", (tester) async {
    final picked = <int>[];
    GlassSectionIndexStyle style(String name) => GlassSectionIndexStyle(
      titleBuilder: (context, details) => SizedBox(
        key: ValueKey('$name ${details.title} ${details.index}'),
        width: 8,
        height: 8,
      ),
      backgroundBuilder: (context, details) => _mark(
        details.states.contains(WidgetState.pressed)
            ? '$name pressed'
            : '$name ground',
      ),
    );
    Widget index([GlassSectionIndexStyle? own]) => GlassSectionIndex(
      titles: const ['A', 'B', 'C'],
      onSelected: picked.add,
      style: own,
      child: const CustomScrollView(),
    );
    final themed = style('theme');
    await _pump(tester, index(), theme: themed);
    expect(_marked('theme B 1'), findsOneWidget);
    expect(_marked('theme ground'), findsOneWidget);
    expect(find.text('B'), findsNothing);
    final own = style('own');
    await _pump(tester, index(own), theme: themed);
    expect(_marked('own B 1'), findsOneWidget);
    expect(_marked('own ground'), findsOneWidget);
    final finger = await tester.startGesture(
      tester.getCenter(_marked('own B 1')),
    );
    await tester.pump(glassPumpStep);
    expect(_marked('own pressed'), findsOneWidget);
    expect(picked, [1]);
    await finger.up();
    await tester.pump(glassPumpStep);
    expect(_marked('own ground'), findsOneWidget);
  });

  testWidgets("a compact picker's overlay is tinted by its style, then the "
      "theme's", (tester) async {
    Future<Color?> tint({GlassDatePickerStyle? theme, Color? own}) async {
      await _pump(
        tester,
        GlassCompactDatePicker(
          value: _day,
          onChanged: (_) {},
          style: own == null
              ? null
              : GlassDatePickerStyle(backgroundColor: own),
        ),
        theme: theme,
      );
      await tester.settleMotion();
      await tester.tap(find.byType(GlassCompactDatePicker));
      await tester.settleMotion();
      final glass = tester.widget<GlassSurface>(
        find.byWidgetPredicate(
          (widget) => widget is GlassSurface && widget.role == GlassRole.panel,
        ),
      );
      await tester.tapAt(const Offset(790, 590));
      await tester.settleMotion();
      return glass.glass.tint;
    }

    const themed = GlassDatePickerStyle(backgroundColor: Color(0x33112233));
    const own = Color(0x33445566);
    expect(await tint(), isNull);
    expect(await tint(theme: themed), isSameColorAs(const Color(0x33112233)));
    expect(await tint(theme: themed, own: own), isSameColorAs(own));
  });
}
