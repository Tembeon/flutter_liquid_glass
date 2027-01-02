import 'dart:io';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

typedef _Style = GlassStyle<Object>;

/// How a subject comes to show a field.
enum _At() {
  rest,
  hover,
  focus,
  press,
  tapped,
  typed,
  typedClearFocused,
  swiped,
  swipedHover,
  swipedFocus,
  open,
  titleOpen,
  highlighted,
  pulled,
  disabled,
}

/// One widget in a form that shows the fields of its style, and the fields
/// it shows in each state.
final class const _Subject<S extends GlassStyle<Object>>(
  final Widget Function(Probe probe, S? style, {required bool enabled}) build,
  final Map<_At, Map<String, _Style Function(Color, double)>> fields, {
  final Kind kind = Kind.pressable,
  final double? width,
  final double? height,
  final Finder? part,
  final Size? window,
}) {
  Type get style => S;

  Entry entry(_Style? own) => Entry(
    '$S',
    covers: const [],
    kind: kind,
    width: width,
    height: height,
    part: part,
    build: (probe, {required enabled}) =>
        build(probe, own as S?, enabled: enabled),
  );
}

WidgetStatePropertyAll<T?> _all<T>(T value) =>
    WidgetStatePropertyAll<T?>(value);
TextStyle _text(double size) => TextStyle(fontSize: size, letterSpacing: 2);
Widget _box(Color color) =>
    ColoredBox(color: color, child: const SizedBox(width: 20, height: 20));
const _icon = Icon(IconData(0x41));
void _ignore([Object? _]) {}

final _divider = find.byWidgetPredicate(
  (w) => w is InputRegion && w.mouseCursor == SystemMouseCursors.resizeColumn,
);
final _date = DateTime(2026, 10, 3, 9, 41);

final List<_Subject<_Style>> _subjects = [
  _Subject<GlassButtonStyle>(
    (probe, style, {required enabled}) => GlassButton(
      style: style,
      onPressed: enabled ? _ignore : null,
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [_icon, Text('Save')],
      ),
    ),
    {
      for (final at in [_At.rest, _At.disabled])
        at: {
          'backgroundColor': (c, n) =>
              GlassButtonStyle(backgroundColor: _all(c)),
          'foregroundColor': (c, n) =>
              GlassButtonStyle(foregroundColor: _all(c)),
          'iconColor': (c, n) => GlassButtonStyle(iconColor: _all(c)),
          'textStyle': (c, n) => GlassButtonStyle(textStyle: _all(_text(n))),
          'controlSize': (c, n) => GlassButtonStyle(
            controlSize: n < 25
                ? GlassControlSize.small
                : GlassControlSize.large,
          ),
          'padding': (c, n) =>
              GlassButtonStyle(padding: _all(EdgeInsets.all(n))),
          'minimumSize': (c, n) =>
              GlassButtonStyle(minimumSize: _all(Size(100 + n * 3, n * 3))),
          'iconSize': (c, n) => GlassButtonStyle(iconSize: _all(n)),
          'shape': (c, n) =>
              GlassButtonStyle(shape: LiquidRoundedRectangle(radius: n / 6)),
          'builder': (c, n) => GlassButtonStyle(builder: (_, _) => _box(c)),
        },
      _At.focus: {'focusColor': (c, n) => GlassButtonStyle(focusColor: c)},
      _At.hover: {'hoverColor': (c, n) => GlassButtonStyle(hoverColor: c)},
    },
  ),
  _Subject<GlassSwitchStyle>(
    (probe, style, {required enabled}) => Held<bool>(
      probe: probe,
      initial: false,
      builder: (context, value, set) => GlassSwitch(
        value: value,
        onChanged: enabled ? set : null,
        style: style,
      ),
    ),
    kind: Kind.toggle,
    {
      for (final at in [_At.rest, _At.disabled])
        at: {
          'thumbColor': (c, n) => GlassSwitchStyle(thumbColor: _all(c)),
          'inactiveTrackColor': (c, n) =>
              GlassSwitchStyle(inactiveTrackColor: _all(c)),
          'metrics': (c, n) => GlassSwitchStyle(
            metrics: GlassSwitchMetrics(
              trackSize: Size(60 + n, n + 10),
              inset: 4,
              thumbSize: Size(n, n),
              liftedThumbSize: Size(n * 2, n * 2),
            ),
          ),
          'builder': (c, n) => GlassSwitchStyle(builder: (_, _) => _box(c)),
        },
      _At.tapped: {
        'activeTrackColor': (c, n) =>
            GlassSwitchStyle(activeTrackColor: _all(c)),
      },
      _At.focus: {'focusColor': (c, n) => GlassSwitchStyle(focusColor: c)},
      _At.hover: {'hoverColor': (c, n) => GlassSwitchStyle(hoverColor: c)},
    },
  ),
  _Subject<GlassSliderStyle>(
    (probe, style, {required enabled}) => GlassSlider(
      value: .5,
      ticks: 5,
      onChanged: enabled ? _ignore : null,
      style: style,
    ),
    width: 300,
    kind: Kind.value,
    {
      for (final at in [_At.rest, _At.disabled])
        at: {
          'thumbColor': (c, n) => GlassSliderStyle(thumbColor: _all(c)),
          'activeTrackColor': (c, n) =>
              GlassSliderStyle(activeTrackColor: _all(c)),
          'inactiveTrackColor': (c, n) =>
              GlassSliderStyle(inactiveTrackColor: _all(c)),
          'tickColor': (c, n) => GlassSliderStyle(tickColor: _all(c)),
          'metrics': (c, n) => GlassSliderStyle(
            metrics: GlassSliderMetrics(
              height: 60,
              trackHeight: n / 2,
              thumblessTrackHeight: 8,
              pressedThumblessTrackHeight: 12,
              thumbSize: Size(n * 1.5, n),
              liftedThumbSize: Size(n * 2, n * 1.5),
              tickSize: 6,
              tickOffset: 10,
            ),
          ),
          'builder': (c, n) => GlassSliderStyle(builder: (_, _) => _box(c)),
        },
      _At.focus: {'focusColor': (c, n) => GlassSliderStyle(focusColor: c)},
      _At.hover: {'hoverColor': (c, n) => GlassSliderStyle(hoverColor: c)},
    },
  ),
  _Subject<GlassStepperStyle>(
    (probe, style, {required enabled}) => GlassStepper(
      value: 5,
      max: 10,
      onChanged: enabled ? _ignore : null,
      style: style,
    ),
    kind: Kind.value,
    {
      for (final at in [_At.rest, _At.disabled])
        at: {
          'backgroundColor': (c, n) =>
              GlassStepperStyle(backgroundColor: _all(c)),
          'foregroundColor': (c, n) =>
              GlassStepperStyle(foregroundColor: _all(c)),
          'dividerColor': (c, n) => GlassStepperStyle(dividerColor: c),
          'metrics': (c, n) => GlassStepperStyle(
            metrics: GlassStepperMetrics(
              size: Size(n * 6, n * 2),
              dividerHeight: n,
              signLength: n / 2,
              signThickness: 3,
              iconSize: n,
            ),
          ),
          'builder': (c, n) => GlassStepperStyle(builder: (_, _) => _box(c)),
        },
      _At.focus: {'focusColor': (c, n) => GlassStepperStyle(focusColor: c)},
      _At.hover: {'hoverColor': (c, n) => GlassStepperStyle(hoverColor: c)},
    },
  ),
  _Subject<GlassPageControlStyle>(
    (probe, style, {required enabled}) => GlassPageControl(
      count: 5,
      page: 2,
      onChanged: enabled ? _ignore : null,
      style: style,
    ),
    kind: Kind.value,
    {
      for (final at in [_At.rest, _At.disabled])
        at: {
          'pageIndicatorColor': (c, n) =>
              GlassPageControlStyle(pageIndicatorColor: _all(c)),
          'currentPageIndicatorColor': (c, n) =>
              GlassPageControlStyle(currentPageIndicatorColor: _all(c)),
          'builder': (c, n) =>
              GlassPageControlStyle(builder: (_, _) => _box(c)),
        },
      _At.press: {
        'platterColor': (c, n) => GlassPageControlStyle(platterColor: _all(c)),
        'platterIndicatorColor': (c, n) =>
            GlassPageControlStyle(platterIndicatorColor: _all(c)),
      },
      _At.focus: {'focusColor': (c, n) => GlassPageControlStyle(focusColor: c)},
      _At.hover: {'hoverColor': (c, n) => GlassPageControlStyle(hoverColor: c)},
    },
  ),
  _Subject<GlassSectionIndexStyle>(
    (probe, style, {required enabled}) => GlassSectionIndex(
      titles: const ['A', 'B', 'C'],
      style: style,
      onSelected: _ignore,
      child: const SizedBox(width: 200, height: 160),
    ),
    kind: Kind.value,
    part: find.byType(InputRegion).last,
    {
      _At.rest: {
        'foregroundColor': (c, n) => GlassSectionIndexStyle(foregroundColor: c),
        'backgroundColor': (c, n) =>
            GlassSectionIndexStyle(backgroundColor: _all(c)),
        'textStyle': (c, n) => GlassSectionIndexStyle(textStyle: _text(n / 2)),
        'titleBuilder': (c, n) =>
            GlassSectionIndexStyle(titleBuilder: (_, _) => _box(c)),
        'backgroundBuilder': (c, n) =>
            GlassSectionIndexStyle(backgroundBuilder: (_, _) => _box(c)),
      },
      _At.focus: {
        'focusColor': (c, n) => GlassSectionIndexStyle(focusColor: c),
      },
      _At.hover: {
        'hoverColor': (c, n) => GlassSectionIndexStyle(hoverColor: c),
      },
    },
  ),
  _Subject<GlassSegmentedControlStyle>(
    (probe, style, {required enabled}) => GlassSegmentedControl<int>(
      value: 1,
      onChanged: enabled ? _ignore : null,
      style: style,
      segments: const [
        GlassSegment(value: 0, label: Text('Day')),
        GlassSegment(value: 1, label: Text('Week')),
      ],
    ),
    width: 300,
    kind: Kind.selection,
    {
      for (final at in [_At.rest, _At.disabled])
        at: {
          'backgroundColor': (c, n) =>
              GlassSegmentedControlStyle(backgroundColor: _all(c)),
          'thumbColor': (c, n) =>
              GlassSegmentedControlStyle(thumbColor: _all(c)),
          'foregroundColor': (c, n) =>
              GlassSegmentedControlStyle(foregroundColor: _all(c)),
          'textStyle': (c, n) =>
              GlassSegmentedControlStyle(textStyle: _all(_text(n))),
          'metrics': (c, n) => GlassSegmentedControlStyle(
            metrics: GlassSegmentedControlMetrics(
              height: n * 2,
              inset: 5,
              padding: 9,
            ),
          ),
          'builder': (c, n) =>
              GlassSegmentedControlStyle(builder: (_, _) => _box(c)),
        },
      _At.focus: {
        'focusColor': (c, n) => GlassSegmentedControlStyle(focusColor: c),
      },
      _At.hover: {
        'hoverColor': (c, n) => GlassSegmentedControlStyle(hoverColor: c),
      },
    },
  ),
  _Subject<GlassTabBarStyle>(
    (probe, style, {required enabled}) => GlassTabBar(
      selectedIndex: 1,
      onDestinationSelected: enabled ? _ignore : null,
      style: style,
      destinations: const [
        GlassTabDestination(icon: _icon, label: Text('Home')),
        GlassTabDestination(icon: _icon, label: Text('Library')),
      ],
    ),
    width: 402,
    kind: Kind.selection,
    {
      for (final at in [_At.rest, _At.disabled])
        at: {
          'brightness': (c, n) => GlassTabBarStyle(
            brightness: n < 25 ? Brightness.dark : Brightness.light,
          ),
          'backgroundColor': (c, n) =>
              GlassTabBarStyle(backgroundColor: _all(c)),
          'thumbColor': (c, n) => GlassTabBarStyle(thumbColor: _all(c)),
          'foregroundColor': (c, n) =>
              GlassTabBarStyle(foregroundColor: _all(c)),
          'textStyle': (c, n) => GlassTabBarStyle(textStyle: _all(_text(n))),
          'metrics': (c, n) => GlassTabBarStyle(
            metrics: n < 25
                ? GlassTabBarMetrics.wide
                : GlassTabBarMetrics.wide.copyWith(height: n * 2),
          ),
          'builder': (c, n) => GlassTabBarStyle(builder: (_, _) => _box(c)),
          'itemBuilder': (c, n) =>
              GlassTabBarStyle(itemBuilder: (_, _) => _box(c)),
        },
      _At.focus: {'focusColor': (c, n) => GlassTabBarStyle(focusColor: c)},
      _At.hover: {'hoverColor': (c, n) => GlassTabBarStyle(hoverColor: c)},
    },
  ),
  _Subject<GlassTabSidebarStyle>(
    (probe, style, {required enabled}) => GlassTabSidebar(
      selectedIndex: 1,
      onDestinationSelected: enabled ? _ignore : null,
      style: style,
      destinations: const [
        GlassTabDestination(icon: _icon, label: Text('Home')),
        GlassTabDestination(icon: _icon, label: Text('Library')),
      ],
    ),
    width: 280,
    height: 400,
    kind: Kind.selection,
    part: find.text('Home'),
    {
      for (final at in [_At.rest, _At.disabled])
        at: {
          'backgroundColor': (c, n) => GlassTabSidebarStyle(backgroundColor: c),
          'indicatorColor': (c, n) => GlassTabSidebarStyle(indicatorColor: c),
          'foregroundColor': (c, n) =>
              GlassTabSidebarStyle(foregroundColor: _all(c)),
          'iconColor': (c, n) => GlassTabSidebarStyle(iconColor: _all(c)),
          'textStyle': (c, n) =>
              GlassTabSidebarStyle(textStyle: _all(_text(n))),
          'iconSize': (c, n) => GlassTabSidebarStyle(iconSize: n),
          'rowHeight': (c, n) => GlassTabSidebarStyle(rowHeight: n * 2.5),
          'padding': (c, n) =>
              GlassTabSidebarStyle(padding: EdgeInsetsDirectional.all(n)),
        },
      _At.hover: {
        'overlayColor': (c, n) => GlassTabSidebarStyle(overlayColor: _all(c)),
      },
    },
  ),
  _Subject<GlassTabSidebarStyle>(
    (probe, style, {required enabled}) => GlassTabSidebar(
      selectedIndex: 1,
      quietSelection: true,
      onDestinationSelected: _ignore,
      style: style,
      destinations: const [
        GlassTabDestination(icon: _icon, label: Text('Home')),
        GlassTabDestination(icon: _icon, label: Text('Library')),
      ],
    ),
    width: 280,
    height: 400,
    {
      _At.rest: {
        'quietIndicatorColor': (c, n) =>
            GlassTabSidebarStyle(quietIndicatorColor: c),
      },
    },
  ),
  _Subject<GlassTabSidebarStyle>(
    (probe, style, {required enabled}) => GlassTabSidebar(
      selectedIndex: 0,
      onDestinationSelected: _ignore,
      style: style,
      panel: GlassTabSidebarPanel.flush,
      destinations: const [
        GlassTabDestination(icon: _icon, label: Text('Home')),
      ],
    ),
    width: 280,
    height: 400,
    {
      _At.rest: {
        'separatorColor': (c, n) => GlassTabSidebarStyle(separatorColor: c),
      },
    },
  ),
  _Subject<GlassTabSidebarStyle>(
    (probe, style, {required enabled}) => GlassTabSidebar(
      selectedIndex: 0,
      onDestinationSelected: _ignore,
      onCollapsedGroupsChanged: _ignore,
      style: style,
      destinations: const [
        GlassTabDestination(icon: _icon, label: Text('Home')),
        GlassTabDestination(
          icon: _icon,
          label: Text('Books'),
          group: GlassTabGroup(id: 'library', label: Text('Library')),
        ),
      ],
    ),
    width: 280,
    height: 400,
    {
      _At.rest: {
        'groupTextStyle': (c, n) =>
            GlassTabSidebarStyle(groupTextStyle: _text(n)),
        'groupSpacing': (c, n) => GlassTabSidebarStyle(groupSpacing: n),
      },
    },
  ),
  _Subject<GlassSearchFieldStyle>(
    (probe, style, {required enabled}) =>
        GlassSearchField(style: style, enabled: enabled),
    width: 340,
    kind: Kind.textInput,
    {
      for (final at in [_At.rest, _At.disabled])
        at: {
          'backgroundColor': (c, n) =>
              GlassSearchFieldStyle(backgroundColor: _all(c)),
          'placeholderColor': (c, n) =>
              GlassSearchFieldStyle(placeholderColor: _all(c)),
          'iconColor': (c, n) => GlassSearchFieldStyle(iconColor: _all(c)),
          'textStyle': (c, n) =>
              GlassSearchFieldStyle(textStyle: _all(_text(n))),
          'builder': (c, n) =>
              GlassSearchFieldStyle(builder: (_, _) => _box(c)),
        },
      _At.typed: {
        'foregroundColor': (c, n) =>
            GlassSearchFieldStyle(foregroundColor: _all(c)),
        'cursorColor': (c, n) => GlassSearchFieldStyle(cursorColor: _all(c)),
      },
      _At.hover: {'hoverColor': (c, n) => GlassSearchFieldStyle(hoverColor: c)},
    },
  ),
  _Subject<GlassSearchFieldStyle>(
    (probe, style, {required enabled}) => GlassSearchField(style: style),
    width: 340,
    kind: Kind.textInput,
    {
      _At.typedClearFocused: {
        'focusColor': (c, n) => GlassSearchFieldStyle(focusColor: c),
      },
    },
  ),
  _Subject<GlassTextFieldStyle>(
    (probe, style, {required enabled}) => GlassTextField(
      labelText: 'Label',
      placeholder: 'Name',
      errorText: 'Wrong',
      enabled: enabled,
      style: style,
    ),
    width: 340,
    kind: Kind.textInput,
    {
      for (final at in [_At.rest, _At.disabled])
        at: {
          'backgroundColor': (c, n) =>
              GlassTextFieldStyle(backgroundColor: _all(c)),
          'borderColor': (c, n) => GlassTextFieldStyle(
            borderStyle: GlassTextFieldBorderStyle.line,
            borderColor: _all(c),
          ),
          'placeholderColor': (c, n) =>
              GlassTextFieldStyle(placeholderColor: _all(c)),
          'textStyle': (c, n) => GlassTextFieldStyle(textStyle: _all(_text(n))),
          'errorColor': (c, n) => GlassTextFieldStyle(errorColor: c),
          'borderStyle': (c, n) => GlassTextFieldStyle(
            borderStyle: n < 25
                ? GlassTextFieldBorderStyle.filled
                : GlassTextFieldBorderStyle.line,
          ),
          'padding': (c, n) => GlassTextFieldStyle(padding: EdgeInsets.all(n)),
          'labelTextStyle': (c, n) =>
              GlassTextFieldStyle(labelTextStyle: _text(n)),
          'helperTextStyle': (c, n) =>
              GlassTextFieldStyle(helperTextStyle: _text(n)),
          'builder': (c, n) => GlassTextFieldStyle(builder: (_, _) => _box(c)),
        },
      _At.typed: {
        'foregroundColor': (c, n) =>
            GlassTextFieldStyle(foregroundColor: _all(c)),
        'cursorColor': (c, n) => GlassTextFieldStyle(cursorColor: _all(c)),
      },
      _At.focus: {'focusColor': (c, n) => GlassTextFieldStyle(focusColor: c)},
      _At.hover: {'hoverColor': (c, n) => GlassTextFieldStyle(hoverColor: c)},
    },
  ),
  _Subject<GlassTextViewStyle>(
    (probe, style, {required enabled}) => GlassTextView(
      style: style,
      placeholder: 'Placeholder',
    ),
    width: 340,
    height: 200,
    kind: Kind.textInput,
    {
      _At.rest: {
        'placeholderColor': (c, n) =>
            GlassTextViewStyle(placeholderColor: _all(c)),
      },
      _At.focus: {'focusColor': (c, n) => GlassTextViewStyle(focusColor: c)},
      _At.typed: {
        'foregroundColor': (c, n) =>
            GlassTextViewStyle(foregroundColor: _all(c)),
        'textStyle': (c, n) => GlassTextViewStyle(textStyle: _all(_text(n))),
        'cursorColor': (c, n) => GlassTextViewStyle(cursorColor: _all(c)),
        'padding': (c, n) => GlassTextViewStyle(padding: EdgeInsets.all(n)),
      },
    },
  ),
  _Subject<GlassListStyle>(
    (probe, style, {required enabled}) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final id in [1, 2])
          GlassListSection(
            style: style,
            header: id == 1 ? const Text('Header') : null,
            footer: id == 2 ? const Text('Footer') : null,
            children: [
              GlassListRow(
                title: const Text('General'),
                subtitle: const Text('Sub'),
                detail: const Text('Detail'),
                leading: _icon,
                accessories: const [GlassListAccessory.disclosureIndicator()],
                enabled: enabled,
                onPressed: _ignore,
              ),
              const GlassListRow(title: Text('Other')),
              GlassListRow(
                title: const Text('Erase'),
                destructive: true,
                enabled: enabled,
                onPressed: _ignore,
              ),
            ],
          ),
      ],
    ),
    width: 402,
    part: find.text('General').first,
    {
      for (final at in [_At.rest, _At.disabled])
        at: {
          'backgroundColor': (c, n) => GlassListStyle(backgroundColor: _all(c)),
          'separatorColor': (c, n) => GlassListStyle(separatorColor: _all(c)),
          'foregroundColor': (c, n) => GlassListStyle(foregroundColor: _all(c)),
          'secondaryColor': (c, n) => GlassListStyle(secondaryColor: _all(c)),
          'iconColor': (c, n) => GlassListStyle(iconColor: _all(c)),
          if (at == _At.rest)
            'destructiveColor': (c, n) => GlassListStyle(destructiveColor: c),
          'disclosureColor': (c, n) => GlassListStyle(disclosureColor: _all(c)),
          'titleTextStyle': (c, n) => GlassListStyle(titleTextStyle: _text(n)),
          'subtitleTextStyle': (c, n) =>
              GlassListStyle(subtitleTextStyle: _text(n)),
          'detailTextStyle': (c, n) =>
              GlassListStyle(detailTextStyle: _text(n)),
          'headerTextStyle': (c, n) =>
              GlassListStyle(headerTextStyle: _text(n)),
          'footerTextStyle': (c, n) =>
              GlassListStyle(footerTextStyle: _text(n)),
          'minRowHeight': (c, n) => GlassListStyle(minRowHeight: 60 + n * 2),
          'contentPadding': (c, n) =>
              GlassListStyle(contentPadding: EdgeInsets.all(n)),
          'separatorIndent': (c, n) => GlassListStyle(separatorIndent: 100 + n),
          'separatorEndIndent': (c, n) =>
              GlassListStyle(separatorEndIndent: 100 + n),
          'builder': (c, n) => GlassListStyle(builder: (_, _) => _box(c)),
          'sectionMargin': (c, n) => GlassListStyle(sectionMargin: 9 + n),
          'sectionSpacing': (c, n) => GlassListStyle(sectionSpacing: 40 + n),
        },
      _At.press: {
        'overlayColor': (c, n) => GlassListStyle(overlayColor: _all(c)),
      },
      _At.focus: {'focusColor': (c, n) => GlassListStyle(focusColor: c)},
      _At.hover: {'hoverColor': (c, n) => GlassListStyle(hoverColor: c)},
    },
  ),
  _Subject<GlassSwipeActionsStyle>(
    (probe, style, {required enabled}) => GlassSwipeActions(
      style: style,
      trailingFullSwipe: false,
      trailing: const [
        GlassSwipeAction(
          title: 'Delete',
          destructive: true,
          onPressed: _ignore,
        ),
        GlassSwipeAction(title: 'More', icon: _icon, onPressed: _ignore),
      ],
      child: const SizedBox(
        height: 90,
        width: 402,
        child: Center(child: Text('Message')),
      ),
    ),
    width: 402,
    part: find.text('Message'),
    {
      _At.swiped: {
        'swipedColor': (c, n) => GlassSwipeActionsStyle(swipedColor: c),
        'revealColor': (c, n) => GlassSwipeActionsStyle(revealColor: c),
        'backgroundColor': (c, n) => GlassSwipeActionsStyle(backgroundColor: c),
        'destructiveBackgroundColor': (c, n) =>
            GlassSwipeActionsStyle(destructiveBackgroundColor: c),
        'foregroundColor': (c, n) => GlassSwipeActionsStyle(foregroundColor: c),
        'textStyle': (c, n) => GlassSwipeActionsStyle(textStyle: _text(n)),
        'builder': (c, n) => GlassSwipeActionsStyle(builder: (_, _) => _box(c)),
      },
      _At.swipedHover: {
        'hoverColor': (c, n) => GlassSwipeActionsStyle(hoverColor: c),
      },
      _At.swipedFocus: {
        'focusColor': (c, n) => GlassSwipeActionsStyle(focusColor: c),
      },
    },
  ),
  _Subject<GlassPickerStyle>(
    (probe, style, {required enabled}) => GlassPicker(
      style: style,
      columns: [
        GlassPickerColumn(
          titles: const ['Zero', 'One', 'Two'],
          value: 1,
          onChanged: enabled ? _ignore : null,
        ),
      ],
    ),
    width: 320,
    kind: Kind.value,
    {
      for (final at in [_At.rest, _At.disabled])
        at: {
          'bandColor': (c, n) => GlassPickerStyle(bandColor: c),
          'bandBuilder': (c, n) =>
              GlassPickerStyle(bandBuilder: (_, _) => _box(c)),
          'textStyle': (c, n) =>
              GlassPickerStyle(textStyle: _text(n).copyWith(color: c)),
        },
      _At.focus: {'focusColor': (c, n) => GlassPickerStyle(focusColor: c)},
      _At.hover: {'hoverColor': (c, n) => GlassPickerStyle(hoverColor: c)},
    },
  ),
  _Subject<GlassDatePickerStyle>(
    (probe, style, {required enabled}) => GlassDatePicker(
      value: _date,
      today: DateTime(2026, 10, 20),
      style: style,
      selectableDayPredicate: (day) => day.day != 9,
      onChanged: enabled ? _ignore : null,
    ),
    part: find.text('15'),
    {
      _At.rest: {
        'accentColor': (c, n) => GlassDatePickerStyle(accentColor: c),
        'labelColor': (c, n) => GlassDatePickerStyle(labelColor: c),
        'weekdayColor': (c, n) => GlassDatePickerStyle(weekdayColor: c),
        'todayFillColor': (c, n) => GlassDatePickerStyle(todayFillColor: c),
        'selectedDayTextColor': (c, n) =>
            GlassDatePickerStyle(selectedDayTextColor: c),
        'unavailableDayTextColor': (c, n) =>
            GlassDatePickerStyle(unavailableDayTextColor: c),
        'titleTextStyle': (c, n) =>
            GlassDatePickerStyle(titleTextStyle: _text(n)),
        'weekdayTextStyle': (c, n) =>
            GlassDatePickerStyle(weekdayTextStyle: _text(n)),
        'dayTextStyle': (c, n) => GlassDatePickerStyle(dayTextStyle: _text(n)),
        'selectedDayTextStyle': (c, n) =>
            GlassDatePickerStyle(selectedDayTextStyle: _text(n)),
        'dayBuilder': (c, n) =>
            GlassDatePickerStyle(dayBuilder: (_, _) => _box(c)),
        'titleBuilder': (c, n) =>
            GlassDatePickerStyle(titleBuilder: (_, _) => _box(c)),
        'arrowBuilder': (c, n) =>
            GlassDatePickerStyle(arrowBuilder: (_, _) => _box(c)),
        'weekdayBuilder': (c, n) =>
            GlassDatePickerStyle(weekdayBuilder: (_, _) => _box(c)),
      },
      _At.titleOpen: {
        'wheels': (c, n) =>
            GlassDatePickerStyle(wheels: GlassPickerStyle(bandColor: c)),
        'monthYearBuilder': (c, n) =>
            GlassDatePickerStyle(monthYearBuilder: (_, _) => _box(c)),
      },
      _At.focus: {'focusColor': (c, n) => GlassDatePickerStyle(focusColor: c)},
      _At.hover: {'hoverColor': (c, n) => GlassDatePickerStyle(hoverColor: c)},
    },
  ),
  _Subject<GlassDatePickerStyle>(
    (probe, style, {required enabled}) => GlassCompactDatePicker(
      value: _date,
      today: DateTime(2026, 10, 20),
      style: style,
      onChanged: enabled ? _ignore : null,
    ),
    kind: Kind.opener,
    {
      _At.rest: {
        'labelFillColor': (c, n) => GlassDatePickerStyle(labelFillColor: c),
        'labelColor': (c, n) => GlassDatePickerStyle(labelColor: c),
        'labelTextStyle': (c, n) =>
            GlassDatePickerStyle(labelTextStyle: _text(n)),
        'labelBuilder': (c, n) =>
            GlassDatePickerStyle(labelBuilder: (_, _) => _box(c)),
      },
      _At.focus: {'focusColor': (c, n) => GlassDatePickerStyle(focusColor: c)},
      _At.hover: {'hoverColor': (c, n) => GlassDatePickerStyle(hoverColor: c)},
      _At.disabled: {
        'labelColor': (c, n) => GlassDatePickerStyle(labelColor: c),
        'labelTextStyle': (c, n) =>
            GlassDatePickerStyle(labelTextStyle: _text(n)),
      },
      _At.open: {
        'accentColor': (c, n) => GlassDatePickerStyle(accentColor: c),
        'backgroundColor': (c, n) => GlassDatePickerStyle(backgroundColor: c),
        'dayTextStyle': (c, n) => GlassDatePickerStyle(dayTextStyle: _text(n)),
      },
    },
  ),
  _Subject<GlassNavigationBarStyle>(
    (probe, style, {required enabled}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        style: style,
        title: const Text('Inbox'),
        largeTitle: const Text('Large'),
        leading: [
          GlassBarItem(
            label: const Text('Edit'),
            onPressed: enabled ? _ignore : null,
          ),
        ],
        trailing: [
          GlassBarItem.prominent(
            label: const Text('Done'),
            onPressed: enabled ? _ignore : null,
          ),
        ],
      ),
      child: const SizedBox.expand(),
    ),
    width: 402,
    height: 300,
    part: find.text('Edit'),
    {
      for (final at in [_At.rest, _At.disabled])
        at: {
          'brightness': (c, n) => GlassNavigationBarStyle(
            brightness: n < 25 ? Brightness.dark : Brightness.light,
          ),
          'backgroundColor': (c, n) =>
              GlassNavigationBarStyle(backgroundColor: c),
          'backgroundBuilder': (c, n) =>
              GlassNavigationBarStyle(backgroundBuilder: (_, _) => _box(c)),
          'foregroundColor': (c, n) =>
              GlassNavigationBarStyle(foregroundColor: c),
          'largeTitleTextStyle': (c, n) =>
              GlassNavigationBarStyle(largeTitleTextStyle: _text(n)),
          'itemStyle': (c, n) => GlassNavigationBarStyle(
            itemStyle: GlassBarItemStyle(foregroundColor: _all(c)),
          ),
          if (at != _At.disabled)
            'itemStyle.prominentColor': (c, n) => GlassNavigationBarStyle(
              itemStyle: GlassBarItemStyle(prominentColor: c),
            ),
          'itemStyle.prominentForegroundColor': (c, n) =>
              GlassNavigationBarStyle(
                itemStyle: GlassBarItemStyle(prominentForegroundColor: c),
              ),
          'itemStyle.textStyle': (c, n) => GlassNavigationBarStyle(
            itemStyle: GlassBarItemStyle(textStyle: _text(n)),
          ),
          'metrics': (c, n) => GlassNavigationBarStyle(
            metrics: GlassBarMetrics.navigation.copyWith(
              capsuleHeight: 30 + n / 2,
              buttonHeight: 20 + n / 2,
            ),
          ),
          'glass': (c, n) =>
              GlassNavigationBarStyle(glass: Glass.regular(tint: c)),
          'capsuleBuilder': (c, n) =>
              GlassNavigationBarStyle(capsuleBuilder: (_, _) => _box(c)),
        },
    },
  ),
  _Subject<GlassNavigationBarStyle>(
    (probe, style, {required enabled}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        style: style,
        title: const Text('Inbox'),
      ),
      child: const SizedBox.expand(),
    ),
    width: 402,
    height: 300,
    {
      _At.rest: {
        'titleTextStyle': (c, n) =>
            GlassNavigationBarStyle(titleTextStyle: _text(n)),
      },
    },
  ),
  _Subject<GlassToolbarStyle>(
    (probe, style, {required enabled}) => GlassPageScaffold(
      toolbar: GlassToolbar(
        style: style,
        items: [
          GlassBarItem(
            label: const Text('Edit'),
            onPressed: enabled ? _ignore : null,
          ),
          const GlassBarSpacer.flexible(),
          GlassBarItem.prominent(
            label: const Text('Done'),
            onPressed: enabled ? _ignore : null,
          ),
        ],
      ),
      child: const SizedBox.expand(),
    ),
    width: 402,
    height: 300,
    part: find.text('Edit'),
    {
      for (final at in [_At.rest, _At.disabled])
        at: {
          'brightness': (c, n) => GlassToolbarStyle(
            brightness: n < 25 ? Brightness.dark : Brightness.light,
          ),
          'backgroundColor': (c, n) => GlassToolbarStyle(backgroundColor: c),
          'backgroundBuilder': (c, n) =>
              GlassToolbarStyle(backgroundBuilder: (_, _) => _box(c)),
          'itemStyle': (c, n) => GlassToolbarStyle(
            itemStyle: GlassBarItemStyle(foregroundColor: _all(c)),
          ),
          'metrics': (c, n) => GlassToolbarStyle(
            metrics: GlassBarMetrics.toolbar.copyWith(
              capsuleHeight: 30 + n / 2,
              buttonHeight: 20 + n / 2,
            ),
          ),
          'glass': (c, n) => GlassToolbarStyle(glass: Glass.regular(tint: c)),
          'capsuleBuilder': (c, n) =>
              GlassToolbarStyle(capsuleBuilder: (_, _) => _box(c)),
        },
    },
  ),
  _Subject<GlassSplitViewStyle>(
    (probe, style, {required enabled}) => GlassSplitView(
      style: style,
      mode: GlassSplitViewMode.beside,
      primaryWidth: const GlassWidthRange(
        min: 0,
        preferred: 200,
        max: 400,
      ),
      minSecondaryWidth: 160,
      primary: const GlassPageScaffold(
        navigationBar: GlassNavigationBar(title: Text('List')),
        child: SizedBox.expand(),
      ),
      secondary: const GlassPageScaffold(
        navigationBar: GlassNavigationBar(title: Text('Detail')),
        child: SizedBox.expand(),
      ),
    ),
    window: const Size(1194, 834),
    part: _divider,
    {
      _At.rest: {
        'primaryBackgroundColor': (c, n) =>
            GlassSplitViewStyle(primaryBackgroundColor: c),
        'sidebarButtonStyle': (c, n) => GlassSplitViewStyle(
          sidebarButtonStyle: GlassBarItemStyle(foregroundColor: _all(c)),
        ),
      },
      _At.hover: {
        'dividerStyle': (c, n) => GlassSplitViewStyle(
          dividerStyle: GlassColumnDividerStyle(
            grabberColor: _all(c),
            grabberSize: Size(n / 2, n * 3),
          ),
        ),
      },
    },
  ),
  _Subject<GlassColumnDividerStyle>(
    (probe, style, {required enabled}) => GlassSplitView(
      style: GlassSplitViewStyle(dividerStyle: style),
      mode: GlassSplitViewMode.beside,
      primary: const SizedBox.expand(),
      secondary: const SizedBox.expand(),
    ),
    window: const Size(1194, 834),
    part: _divider,
    {
      _At.hover: {
        'grabberColor': (c, n) =>
            GlassColumnDividerStyle(grabberColor: _all(c)),
        'grabberSize': (c, n) =>
            GlassColumnDividerStyle(grabberSize: Size(n / 2, n * 3)),
        'builder': (c, n) =>
            GlassColumnDividerStyle(builder: (_, _) => _box(c)),
      },
    },
  ),
  _Subject<GlassAlertStyle>(
    (probe, style, {required enabled}) => Opener(
      show: (context) => showGlassAlert(
        context: context,
        style: style,
        title: const Text('Title'),
        message: const Text('Message'),
        actions: const [
          GlassAlertAction(value: 'Cancel', child: Text('Cancel')),
          GlassAlertAction(
            value: 'Delete',
            destructive: true,
            child: Text('Delete'),
          ),
          GlassAlertAction(
            value: 'Main',
            isDefaultAction: true,
            child: Text('Main'),
          ),
        ],
      ),
    ),
    kind: Kind.overlay,
    {
      _At.open: {
        'backgroundColor': (c, n) => GlassAlertStyle(backgroundColor: c),
        'dimmingColor': (c, n) => GlassAlertStyle(dimmingColor: c),
        'titleTextStyle': (c, n) => GlassAlertStyle(titleTextStyle: _text(n)),
        'messageTextStyle': (c, n) =>
            GlassAlertStyle(messageTextStyle: _text(n)),
        'actionTextStyle': (c, n) => GlassAlertStyle(actionTextStyle: _text(n)),
        'actionColor': (c, n) => GlassAlertStyle(actionColor: c),
        'destructiveActionColor': (c, n) =>
            GlassAlertStyle(destructiveActionColor: c),
        'defaultActionColor': (c, n) => GlassAlertStyle(defaultActionColor: c),
        'actionFillColor': (c, n) => GlassAlertStyle(actionFillColor: c),
        'defaultActionFillColor': (c, n) =>
            GlassAlertStyle(defaultActionFillColor: c),
        'metrics': (c, n) => GlassAlertStyle(
          metrics: GlassAlertMetrics(width: 240 + n, cornerRadius: n),
        ),
        'backgroundBuilder': (c, n) =>
            GlassAlertStyle(backgroundBuilder: (_, _) => _box(c)),
        'actionBuilder': (c, n) =>
            GlassAlertStyle(actionBuilder: (_, _) => _box(c)),
        'builder': (c, n) => GlassAlertStyle(builder: (_, _) => _box(c)),
      },
    },
  ),
  _Subject<GlassMenuStyle>(
    (probe, style, {required enabled}) => GlassMenuAnchor(
      style: style,
      menuChildren: const [
        GlassMenuItem(
          title: 'First',
          subtitle: 'Sub',
          icon: _icon,
          onPressed: _ignore,
        ),
        GlassMenuItem(
          title: 'Destroy',
          destructive: true,
          onPressed: _ignore,
        ),
        GlassMenuItem(title: 'Off', enabled: false, onPressed: _ignore),
        GlassMenuDivider(),
        GlassMenuSection(
          title: 'Section',
          children: [GlassMenuItem(title: 'In', onPressed: _ignore)],
        ),
        GlassMenuSection(
          palette: true,
          singleSelection: true,
          children: [
            GlassMenuItem(
              title: 'P1',
              icon: _icon,
              state: GlassMenuItemState.on,
              onPressed: _ignore,
            ),
            GlassMenuItem(title: 'P2', icon: _icon, onPressed: _ignore),
          ],
        ),
      ],
      builder: (context, controller, _) =>
          GlassButton(onPressed: controller.open, child: const Text('More')),
    ),
    kind: Kind.opener,
    {
      _At.open: {
        'backgroundColor': (c, n) => GlassMenuStyle(backgroundColor: c),
        'textStyle': (c, n) =>
            GlassMenuStyle(textStyle: TextStyle(color: c, letterSpacing: 1)),
        'textStyle.size': (c, n) => GlassMenuStyle(textStyle: _text(n)),
        'destructiveColor': (c, n) => GlassMenuStyle(destructiveColor: c),
        'secondaryColor': (c, n) => GlassMenuStyle(secondaryColor: c),
        'disabledColor': (c, n) => GlassMenuStyle(disabledColor: c),
        'separatorColor': (c, n) => GlassMenuStyle(separatorColor: c),
        'paletteSelectionColor': (c, n) =>
            GlassMenuStyle(paletteSelectionColor: c),
        'metrics': (c, n) => GlassMenuStyle(
          metrics: GlassMenuMetrics(rowHeight: 50 + n),
        ),
        'rowBuilder': (c, n) => GlassMenuStyle(rowBuilder: (_, _) => _box(c)),
        'headerBuilder': (c, n) =>
            GlassMenuStyle(headerBuilder: (_, _) => _box(c)),
        'backgroundBuilder': (c, n) =>
            GlassMenuStyle(backgroundBuilder: (_, _) => _box(c)),
      },
      _At.highlighted: {
        'highlightColor': (c, n) => GlassMenuStyle(highlightColor: c),
        'highlightBuilder': (c, n) =>
            GlassMenuStyle(highlightBuilder: (_, _) => _box(c)),
      },
    },
  ),
  _Subject<GlassPopUpButtonStyle>(
    (probe, style, {required enabled}) => GlassPopUpButton<int>(
      value: 1,
      style: style,
      menuChildren: const [
        GlassPopUpItem(value: 1, title: 'First'),
        GlassPopUpItem(value: 2, title: 'Second'),
      ],
      onChanged: enabled ? (_) {} : null,
    ),
    kind: Kind.opener,
    {
      _At.rest: {
        'buttonStyle': (c, n) => GlassPopUpButtonStyle(
          buttonStyle: GlassButtonStyle(backgroundColor: _all(c)),
        ),
        'builder': (c, n) => GlassPopUpButtonStyle(builder: (_, _) => _box(c)),
      },
      _At.open: {
        'menuStyle': (c, n) => GlassPopUpButtonStyle(
          menuStyle: GlassMenuStyle(textStyle: TextStyle(color: c)),
        ),
      },
    },
  ),
  _Subject<GlassSheetStyle>(
    (probe, style, {required enabled}) => Opener(
      show: (context) => showGlassSheet<void>(
        context: context,
        style: style,
        showDragHandle: true,
        builder: (_) => const Center(child: Text('Sheet text')),
      ),
    ),
    kind: Kind.overlay,
    {
      _At.open: {
        'backgroundColor': (c, n) => GlassSheetStyle(backgroundColor: c),
        'dimmingColor': (c, n) => GlassSheetStyle(dimmingColor: c),
        'dragHandleColor': (c, n) => GlassSheetStyle(dragHandleColor: c),
        'textStyle': (c, n) => GlassSheetStyle(textStyle: _text(n)),
        'cornerRadius': (c, n) => GlassSheetStyle(cornerRadius: n * 2),
        'backgroundBuilder': (c, n) =>
            GlassSheetStyle(backgroundBuilder: (_, _) => _box(c)),
        'dragHandleBuilder': (c, n) =>
            GlassSheetStyle(dragHandleBuilder: (_, _) => _box(c)),
      },
    },
  ),
  _Subject<GlassSheetStyle>(
    (probe, style, {required enabled}) => Opener(
      show: (context) => showGlassSheet<void>(
        context: context,
        style: style,
        detents: const [GlassSheetDetent.medium],
        builder: (_) => const Center(child: Text('Sheet text')),
      ),
    ),
    kind: Kind.overlay,
    {
      _At.open: {
        'cornerRadius': (c, n) => GlassSheetStyle(cornerRadius: n * 2),
      },
    },
  ),
  _Subject<GlassSheetStyle>(
    (probe, style, {required enabled}) => Opener(
      show: (context) => showGlassSheet<void>(
        context: context,
        style: style,
        sizing: GlassSheetSizing.form,
        builder: (_) => const Center(child: Text('Sheet text')),
      ),
    ),
    kind: Kind.overlay,
    window: const Size(1194, 834),
    {
      _At.open: {
        'formSize': (c, n) => GlassSheetStyle(formSize: Size(300 + n, 300 + n)),
        'cornerRadius': (c, n) => GlassSheetStyle(cornerRadius: n * 2),
      },
    },
  ),
  for (final window in const [null, Size(1194, 834)])
    _Subject<GlassPopoverStyle>(
      (probe, style, {required enabled}) => Opener(
        show: (context) => showGlassPopover<void>(
          context: context,
          style: style,
          anchor: const GlassAnchor.rect(Rect.fromLTWH(181, 60, 40, 40)),
          // Open, it keeps the side a margin sent it to, so it may stand on
          // one alone.
          permittedArrowDirections: const {GlassPopoverArrowDirection.up},
          builder: (_) => const SizedBox(
            width: 1000,
            height: 200,
            child: Text('Popover text'),
          ),
        ),
      ),
      kind: Kind.overlay,
      window: window,
      {
        _At.open: {
          'textStyle': (c, n) =>
              GlassPopoverStyle(textStyle: _text(n).copyWith(color: c)),
          'backgroundColor': (c, n) => GlassPopoverStyle(backgroundColor: c),
          // Beside its anchor it reads whether it dims once, as it shows:
          // presentations/dimming_test.dart.
          if (window == null)
            'dimmingColor': (c, n) => GlassPopoverStyle(dimmingColor: c),
          // A narrow window shows a sheet, which has its own background.
          if (window != null)
            'backgroundBuilder': (c, n) =>
                GlassPopoverStyle(backgroundBuilder: (_, _) => _box(c)),
          // Too narrow to turn the popover: one that stands on another side
          // stays there, by the law of a popover that is up.
          if (window != null)
            'margin': (c, n) => GlassPopoverStyle(margin: EdgeInsets.all(n)),
        },
      },
    ),
  _Subject<GlassRefreshControlStyle>(
    (probe, style, {required enabled}) => CustomScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        GlassSliverRefreshControl(
          style: style,
          onRefresh: () async {},
          title: const Text('Title'),
        ),
      ],
    ),
    width: 402,
    height: 600,
    {
      _At.pulled: {
        'color': (c, n) => GlassRefreshControlStyle(color: c),
        'titleTextStyle': (c, n) =>
            GlassRefreshControlStyle(titleTextStyle: _text(n / 2)),
        'builder': (c, n) =>
            GlassRefreshControlStyle(builder: (_, _) => _box(c)),
      },
    },
  ),
  _Subject<GlassActivityIndicatorStyle>(
    (probe, style, {required enabled}) => GlassActivityIndicator(
      animating: false,
      hidesWhenStopped: false,
      style: style,
    ),
    kind: Kind.display,
    {
      _At.rest: {
        'color': (c, n) => GlassActivityIndicatorStyle(color: c),
        'builder': (c, n) =>
            GlassActivityIndicatorStyle(builder: (_, _) => _box(c)),
      },
    },
  ),
  _Subject<GlassProgressViewStyle>(
    (probe, style, {required enabled}) =>
        GlassProgressView(value: .5, style: style),
    kind: Kind.display,
    width: 200,
    {
      _At.rest: {
        'progressColor': (c, n) => GlassProgressViewStyle(progressColor: c),
        'trackColor': (c, n) => GlassProgressViewStyle(trackColor: c),
        'builder': (c, n) => GlassProgressViewStyle(builder: (_, _) => _box(c)),
      },
    },
  ),
  _Subject<GlassBadgeStyle>(
    (probe, style, {required enabled}) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlassBadge.count(3, style: style),
        GlassBadge.indicator(style: style),
      ],
    ),
    kind: Kind.display,
    {
      _At.rest: {
        'backgroundColor': (c, n) => GlassBadgeStyle(backgroundColor: c),
        'foregroundColor': (c, n) => GlassBadgeStyle(foregroundColor: c),
        'textStyle': (c, n) => GlassBadgeStyle(textStyle: _text(n)),
        'indicatorSize': (c, n) => GlassBadgeStyle(indicatorSize: n),
        'indicatorOnly': (c, n) => GlassBadgeStyle(indicatorOnly: n < 25),
      },
    },
  ),
  _Subject<GlassToastStyle>(
    (probe, style, {required enabled}) => GlassToast(
      title: const Text('Saved'),
      subtitle: const Text('Sub'),
      icon: _icon,
      style: style,
    ),
    kind: Kind.display,
    {
      _At.rest: {
        'backgroundColor': (c, n) => GlassToastStyle(backgroundColor: c),
        'foregroundColor': (c, n) => GlassToastStyle(foregroundColor: c),
        'subtitleColor': (c, n) => GlassToastStyle(subtitleColor: c),
        'titleTextStyle': (c, n) =>
            GlassToastStyle(titleTextStyle: _text(n).copyWith(color: c)),
        'subtitleTextStyle': (c, n) =>
            GlassToastStyle(subtitleTextStyle: _text(n).copyWith(color: c)),
        'metrics': (c, n) => GlassToastStyle(
          metrics: GlassToastMetrics(
            cornerRadius: n / 5,
            leadingInsetWithIcon: n * 2,
          ),
        ),
        'builder': (c, n) => GlassToastStyle(builder: (_, _) => _box(c)),
      },
    },
  ),
  _Subject<GlassTooltipStyle>(
    (probe, style, {required enabled}) => GlassTooltip(
      message: 'Hint',
      shortcut: const Text('K'),
      style: style,
      child: const SizedBox(width: 80, height: 40, child: Text('Here')),
    ),
    kind: Kind.display,
    {
      _At.hover: {
        'backgroundColor': (c, n) => GlassTooltipStyle(backgroundColor: c),
        'textStyle': (c, n) =>
            GlassTooltipStyle(textStyle: _text(n).copyWith(color: c)),
        'shortcutColor': (c, n) => GlassTooltipStyle(shortcutColor: c),
        'metrics': (c, n) => GlassTooltipStyle(
          metrics: GlassTooltipMetrics(cornerRadius: n / 5, gap: n),
        ),
        'builder': (c, n) => GlassTooltipStyle(builder: (_, _) => _box(c)),
      },
    },
  ),
];

const _pink = Color(0xFFFF00FF);
const _green = Color(0xFF00AA44);

void main() {
  EditableText.debugDeterministicCursor = true;

  test('every field of every style is in the table', () {
    final header = RegExp(r'mixin _\$(\w+) on GlassStyle<');
    final declared = <String, Set<String>>{};
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.style.g.dart')) continue;
      final source = file.readAsStringSync();
      for (final style in header.allMatches(source)) {
        final from = source.indexOf('copyWith({', style.end);
        final to = source.indexOf('})', from);
        declared[style.group(1)!] = {
          for (final match in RegExp(
            r'(\w+)(?=,|$)',
          ).allMatches(source.substring(from + 10, to)))
            match.group(1)!,
        };
      }
    }
    for (final MapEntry(key: style, value: names) in declared.entries) {
      final held = {
        ...?_heldElsewhere[style],
        for (final subject in _subjects)
          if ('${subject.style}' == style)
            for (final shown in subject.fields.values)
              for (final name in shown.keys) name.split('.').first,
      };
      expect(held, names, reason: style);
    }
  });

  for (final (index, subject) in _subjects.indexed) {
    for (final MapEntry(key: at, value: fields) in subject.fields.entries) {
      testWidgets('$index ${subject.style} reaches the pixels: ${at.name}', (
        tester,
      ) async {
        TestGesture? held;
        Future<ValueNotifier<_Style?>> mount(_Style? theme, _Style? own) async {
          final set = ValueNotifier(theme);
          final entry = subject.entry(own);
          await pumpEntry(
            tester,
            entry,
            enabled: at != _At.disabled,
            wrap: (child) => _Themed(set: set, child: child),
          );
          if (subject.window case final window?) {
            tester.view.physicalSize = window * tester.view.devicePixelRatio;
            await tester.pumpMotionFrames(10);
          }
          held = await _drive(tester, entry, at);
          return set;
        }

        Future<void> unmount() async {
          await switch (at) {
            _At.press || _At.pulled => held?.cancel(),
            _ => held?.removePointer(),
          };
          await drainEntry(tester);
        }

        Future<Uint8List> settled() async {
          await tester.pumpMotionFrames(60);
          return await screenshot(tester);
        }

        final set = await mount(null, null);
        final rest = await settled();
        final live = <String, Uint8List>{};
        final wrong = <String>[];
        for (final MapEntry(key: name, value: field) in fields.entries) {
          set.value = field(_pink, 21);
          final shown = live[name] = await settled();
          if (!differs(rest, shown)) {
            wrong.add("$name: a theme's draws nothing");
          }
          set.value = null;
          if (differs(rest, await settled())) {
            wrong.add("$name: stays once the theme's went");
          }
        }
        await unmount();
        for (final MapEntry(key: name, value: field) in fields.entries) {
          if (at == _At.disabled) break;
          await mount(field(_green, 37), field(_pink, 21));
          final own = await settled();
          await unmount();
          if (differs(own, live[name]!)) {
            wrong.add(
              "$name: a widget's own over a theme's "
              'is not what a theme that changes to it draws',
            );
          }
        }
        expect(wrong, isEmpty);
      });
    }
  }
}

/// The fields no picture of a widget at rest shows, and the tests that hold
/// them.
const _heldElsewhere = {
  // menu/motion_style_widget_test.dart, presentations/dimming_test.dart
  // and menu/own_background_widget_test.dart
  'GlassMenuStyle': {'motion', 'dimmingColor', 'submenuHeaderBuilder'},
  // page_transition_test.dart
  'GlassPageStyle': {'motion'},
  // presentations/motion_style_test.dart
  'GlassAlertStyle': {'motion'},
  'GlassPopoverStyle': {'motion'},
  'GlassToastStyle': {'motion'},
  // presentations/sheet_motion_style_test.dart
  'GlassSheetStyle': {'motion'},
  // swipe_actions_style_test.dart
  'GlassSwipeActionsStyle': {'motion'},
  // tooltip_style_test.dart
  'GlassTooltipStyle': {'waitDuration'},
};

class const _Themed({
  required final ValueNotifier<_Style?> set,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: set,
    child: child,
    builder: (context, style, child) => GlassTheme(
      data: GlassThemeData(styles: [?style]),
      child: child!,
    ),
  );
}

Future<TestGesture?> _drive(WidgetTester tester, Entry entry, _At at) async {
  final target = (entry.part ?? subject).first;
  switch (at) {
    case _At.rest || _At.disabled:
      return null;
    case _At.hover:
      return await _mouseOver(tester, target);
    case _At.focus:
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      return null;
    case _At.press:
      return await tester.startGesture(tester.getCenter(target));
    case _At.pulled:
      final finger = await tester.startGesture(tester.getCenter(target));
      await finger.moveBy(const Offset(0, 40));
      await finger.moveBy(const Offset(0, 60));
      return finger;
    case _At.tapped:
      await tester.tap(target);
      return null;
    case _At.typed:
      await tester.tap(target);
      await tester.pumpMotionFrames(30);
      await tester.enterText(find.byType(EditableText), 'abc');
      return null;
    case _At.typedClearFocused:
      await tester.tap(target);
      await tester.enterText(find.byType(EditableText), 'abc');
      await tester.pumpMotionFrames(30);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      return null;
    case _At.swiped:
      await _swipe(tester, target);
      return null;
    case _At.swipedHover:
      await _swipe(tester, target);
      return await _mouseOver(tester, find.text('More'));
    case _At.swipedFocus:
      await _swipe(tester, target);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      return null;
    case _At.titleOpen:
      await tester.tap(find.text('October 2026'));
      return null;
    case _At.open:
      await present(tester, entry, Probe());
      return null;
    case _At.highlighted:
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      return null;
  }
}

Future<TestGesture> _mouseOver(WidgetTester tester, Finder target) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(target));
  return mouse;
}

Future<void> _swipe(WidgetTester tester, Finder target) async {
  await tester.drag(target, const Offset(-300, 0));
  await tester.pumpMotionFrames(60);
}
