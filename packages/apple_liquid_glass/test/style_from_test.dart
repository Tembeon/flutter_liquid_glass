import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// What each `styleFrom` takes is held by `parts_test.dart`; here it arrives
/// in the style.
void main() {
  const a = Color(0xFF102030);
  const b = Color(0xFF405060);
  Widget box(BuildContext context, Object details) => const SizedBox();

  test('a look drawn by the app goes through styleFrom with the plain values '
      'beside it', () {
    final button = GlassButton.styleFrom(foregroundColor: a, builder: box);
    expect(button.builder, box);
    expect(button.foregroundColor!.resolve({}), a);
    expect(GlassSearchField.styleFrom(builder: box).builder, box);
    expect(GlassTextField.styleFrom(builder: box).builder, box);
    expect(GlassBarItem.styleFrom(builder: box).builder, box);
    expect(GlassToolbar.styleFrom(itemBuilder: box).itemStyle!.builder, box);
    expect(
      GlassNavigationBar.styleFrom(itemBuilder: box).itemStyle!.builder,
      box,
    );
    final tabs = GlassTabBar.styleFrom(
      focusColor: a,
      hoverColor: b,
      builder: box,
    );
    expect(
      tabs,
      const GlassTabBarStyle(focusColor: a, hoverColor: b).merge(
        GlassTabBarStyle(builder: box),
      ),
    );
  });

  test('a column divider has one, and a text field takes its padding', () {
    final divider = GlassColumnDivider.styleFrom(
      grabberColor: a,
      grabberSize: const Size(3, 40),
    );
    expect(divider.grabberColor!.resolve({WidgetState.hovered}), a);
    expect(divider.grabberSize, const Size(3, 40));
    expect(GlassColumnDivider.styleFrom(), const GlassColumnDividerStyle());
    expect(
      GlassTextField.styleFrom(padding: const EdgeInsets.all(16)).padding,
      const EdgeInsets.all(16),
    );
  });

  test('a text view and a section index have one too', () {
    const text = TextStyle(fontSize: 15);
    final view = GlassTextView.styleFrom(
      foregroundColor: a,
      disabledForegroundColor: b,
      textStyle: text,
      placeholderColor: a,
      cursorColor: b,
      padding: const EdgeInsets.all(16),
      focusColor: a,
    );
    expect(view.foregroundColor!.resolve({WidgetState.focused}), a);
    expect(view.foregroundColor!.resolve({WidgetState.disabled}), b);
    expect(view.textStyle!.resolve({WidgetState.focused}), text);
    expect(view.placeholderColor!.resolve({}), a);
    expect(view.cursorColor!.resolve({}), b);
    expect(view.padding, const EdgeInsets.all(16));
    expect(view.focusColor, a);
    expect(GlassTextView.styleFrom(), const GlassTextViewStyle());

    Color? fill(GlassSectionIndexStyle style, Set<WidgetState> states) =>
        style.backgroundColor!.resolve(states);
    final plain = GlassSectionIndex.styleFrom(backgroundColor: a);
    expect(fill(plain, {}), a);
    expect(fill(plain, {WidgetState.pressed}), a);
    final tracking = GlassSectionIndex.styleFrom(pressedBackgroundColor: b);
    expect(fill(tracking, {}), isNull);
    expect(fill(tracking, {WidgetState.pressed}), b);
    expect(GlassSectionIndex.styleFrom(), const GlassSectionIndexStyle());
  });
}
