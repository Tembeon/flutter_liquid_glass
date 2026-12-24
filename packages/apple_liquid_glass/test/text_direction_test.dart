import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);

/// Where the handles draw their dots, by x, against the line at [y].
Map<double, String> _dots(WidgetTester tester, double y) {
  final dots = <double, String>{};
  final painted = find.byWidgetPredicate(
    (widget) =>
        widget is CustomPaint && '${widget.painter.runtimeType}' == '_Lollipop',
  );
  for (final element in painted.evaluate()) {
    final box = element.renderObject! as RenderCustomPaint;
    Offset? dot;
    expect(
      box,
      paints..everything((method, arguments) {
        if (method == #drawCircle) dot = arguments[0] as Offset;
        return true;
      }),
    );
    final at = box.localToGlobal(dot!);
    dots[at.dx] = at.dy < y ? 'above' : 'below';
  }
  return dots;
}

void main() {
  for (final (direction, text) in [
    (TextDirection.ltr, 'Hello wide world'),
    (TextDirection.rtl, 'مرحبا أيها العالم'),
  ]) {
    testWidgets('the handle at the start of a selection has its dot above the '
        'line and the one at its end below, ${direction.name}', (tester) async {
      final controller = TextEditingController(text: text);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Directionality(
            textDirection: direction,
            child: Center(
              child: SizedBox(
                width: 300,
                child: GlassTextField(controller: controller),
              ),
            ),
          ),
        ),
      );
      final field = tester.getRect(find.byType(EditableText));
      final word =
          (direction == TextDirection.ltr
              ? field.centerLeft
              : field.centerRight) +
          Offset(direction == TextDirection.ltr ? 120 : -120, 0);
      await tester.tapAt(word);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(word);
      await tester.settleMotion();
      expect(controller.selection.isCollapsed, isFalse);
      final render = tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable;
      double at(int offset) => render
          .localToGlobal(
            render.getLocalRectForCaret(TextPosition(offset: offset)).center,
          )
          .dx;
      final start = at(controller.selection.start);
      final end = at(controller.selection.end);
      expect(start < end, direction == TextDirection.ltr);
      final dots = _dots(tester, field.center.dy);
      String nearest(double x) => dots.entries
          .reduce((a, b) => (a.key - x).abs() < (b.key - x).abs() ? a : b)
          .value;
      expect(dots, hasLength(2));
      expect(nearest(start), 'above');
      expect(nearest(end), 'below');
    }, variant: _ios);
  }
}
