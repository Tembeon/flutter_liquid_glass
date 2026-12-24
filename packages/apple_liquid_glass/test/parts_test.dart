import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/api_listing.dart';

/// What an app can change of each widget, read from the API listing: a widget
/// that draws a look of its own takes a style, a part that an app draws itself
/// is told what it stands for, and the site's page for "can I change this" says
/// all of it.
///
/// A widget added without a style fails here until it takes one or says why it
/// has none.
void main() {
  final listing = readApiListing(
    File('test/api/public_api.txt').readAsStringSync(),
  );
  final declared = [
    for (final declaration in listing)
      if (!declaration.byReference && !declaration.reExported) declaration,
  ];
  final styles = {
    for (final declaration in declared)
      if (declaration.superclass == 'GlassStyle')
        declaration.name!: declaration,
  };

  test('the listing is read', () {
    expect(styles, hasLength(greaterThan(25)));
    expect(
      _parameters(styles['GlassPopoverStyle']!).map((p) => p.name),
      containsAll(['textStyle', 'backgroundBuilder']),
    );
  });

  test('a widget takes a style of the theme, or says why it has none', () {
    final without = {
      for (final declaration in declared)
        if (declaration.kind == 'class' &&
            (declaration.superclass?.endsWith('Widget') ?? false) &&
            declaration.library == _widgets &&
            !_parameters(declaration).any(
              (parameter) => styles.containsKey(parameter.type),
            ))
          declaration.name!,
    };
    expect(without.difference(_unstyled.keys.toSet()), isEmpty);
    expect(
      _unstyled.keys.toSet().difference(without),
      isEmpty,
      reason: 'takes a style now, or has gone',
    );
  });

  test('every style a theme keeps is taken by a widget or a presentation', () {
    final library = [
      for (final file in Directory('lib/src').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          file.readAsStringSync(),
    ].join();
    for (final style in styles.keys) {
      expect(
        RegExp('$style\\? style\\b').hasMatch(library),
        isTrue,
        reason: '$style is no `style` of anything',
      );
    }
  });

  test('a builder of a style is given details', () {
    final typedefs = {
      for (final declaration in listing)
        if (declaration.kind == 'typedef')
          declaration.name!: declaration.header,
    };
    for (final MapEntry(key: name, value: style) in styles.entries) {
      for (final parameter in _parameters(style)) {
        if (!parameter.type.contains('(BuildContext') &&
            !(typedefs[parameter.type]?.contains('(BuildContext') ?? false)) {
          continue;
        }
        final signature = typedefs[parameter.type] ?? parameter.type;
        expect(
          signature,
          contains('Details'),
          reason: '$name.${parameter.name}',
        );
      }
    }
  });

  test("the site's page names every style and every builder in one", () {
    final page = File(
      '../../website/src/content/docs/guide/customization.mdx',
    ).readAsStringSync();
    final rows = page
        .split('\n')
        .where((line) => line.startsWith('|'))
        .toList();
    final missing = <String>[];
    for (final MapEntry(key: name, value: style) in styles.entries) {
      if (_elsewhere.containsKey(name)) continue;
      final row = rows.where((row) => row.contains('`$name`')).join();
      if (row.isEmpty) {
        missing.add(name);
        continue;
      }
      for (final parameter in _parameters(style)) {
        if (parameter.type.contains('(BuildContext') &&
            !row.contains('${parameter.name}`')) {
          missing.add('$name.${parameter.name}');
        }
      }
    }
    expect(missing, isEmpty);
  });
}

const _widgets = 'package:apple_liquid_glass/apple_liquid_glass.dart';

/// Styles the table of the page does not list, and why.
const _elsewhere = {
  'GlassPageStyle': 'has no look, only a motion: the page of page routes',
};

/// The public widgets without a style, and why an app needs none.
final _unstyled = {
  // Parts of a stock look, which a builder keeps or leaves out: they take the
  // details and plain values.
  ..._parts,
  // Surroundings and layouts, which draw nothing of their own.
  ..._drawNothing,
  'GlassClearButton': 'a glyph and its disc, colored by its own parameters',
  'GlassCloseIcon': 'a glyph in the color of the icon theme',
  'GlassSearchIcon': 'a glyph in the color of the icon theme',
  'GlassBackChevron': 'a glyph in the color of the bar',
  'GlassMenuCheckmark': 'a mark, colored by its own parameter',
  'GlassListRowMark': 'a mark, colored by its own parameter',
  'GlassEditMenu': "the platform's own menu",
  'GlassFloatingTabBar': "wears its tab bar's style",
  'GlassToastAction': 'its child is the button of the app',
  'GlassToaster': "wears the theme's GlassToastStyle, which its toasts share",
  'GlassPageScaffold': 'one color, backgroundColor, else the scheme background',
  // Glass itself: a shape, a kind of glass and a tint each.
  'GlassBackdropFill': _glass,
  'GlassGroup': _glass,
  'GlassIsland': _glass,
  'GlassLoupe': _glass,
  'GlassMagnifier': _glass,
  'GlassSurface': _glass,
  'GlassTextLoupe': _glass,
  'GlassVibrantFill': _glass,
  'GlassHighlightPaint': 'takes its colors itself',
  'GlassWheelFrame': 'takes its band and its fade itself',
  'GlassDefaultTextStyle': 'takes a TextStyle over the theme of its role',
};

const _glass = 'a material, which says its shape and its glass itself';

final _parts = {
  for (final name in [
    'GlassActivityIndicatorSpokes',
    'GlassAlertFields',
    'GlassButtonFill',
    'GlassButtonLabel',
    'GlassDatePickerArrowChevron',
    'GlassDatePickerDayCell',
    'GlassDatePickerTitleLabel',
    'GlassListBackground',
    'GlassListRowBody',
    'GlassPageControlIndicators',
    'GlassPopoverBackground',
    'GlassProgressBar',
    'GlassSelectorBody',
    'GlassSelectorLens',
    'GlassSliderThumb',
    'GlassSliderTrack',
    'GlassStepperPlatter',
    'GlassStepperSign',
    'GlassSwitchLabels',
    'GlassSwitchThumb',
    'GlassSwitchTrack',
  ])
    name: 'a part of a stock look',
};

final _drawNothing = {
  for (final name in [
    'GlassArrangement',
    'GlassClip',
    'GlassContainer',
    'GlassContentScroll',
    'GlassEnvironmentOverride',
    'GlassKeyboardBar',
    'GlassListEditing',
    'GlassListSelection',
    'GlassMaterialScope',
    'GlassPageView',
    'GlassPane',
    'GlassPinnedSection',
    'GlassSafeAreaBar',
    'GlassScope',
    'GlassSectionIndexTarget',
    'GlassTheme',
    'GlassTintAdjustment',
    'GlassTraitsOverride',
    'GlassZoomSource',
    'MotionDragLayout',
    'MotionDragSource',
    'MotionDropTarget',
    'MotionHapticScope',
    'MotionIdle',
    'MotionLayout',
    'MotionPosed',
    'MotionReaction',
    'MotionScrollPosed',
    'MotionSize',
    'MotionSpringLoading',
    'MotionSourceBox',
    'MotionSpringLoading',
    'MotionTraitsOverride',
    'MotionTransition',
    'MotionValueBuilder',
    'SliverMotionDragList',
    'VisibleTickerMode',
  ])
    name: 'draws nothing of its own',
};

typedef _Parameter = ({String type, String name});

/// The parameters of the constructors and static methods of [declaration], a
/// nullable type without its question mark.
List<_Parameter> _parameters(ListedDeclaration declaration) => [
  for (final member in declaration.members)
    for (final part in _split(member.map((line) => line.trim()).join(' ')))
      if (RegExp(
            r'^(?:required )?(.+?)\?? (\w+)(?: = \.\.\.)?$',
          ).firstMatch(part)
          case final match?)
        (type: match[1]!, name: match[2]!),
];

/// What stands between the commas of the signature [text], its nested
/// functions and type arguments whole.
Iterable<String> _split(String text) sync* {
  final open = text.indexOf('(');
  if (open < 0) return;
  final inside = text
      .substring(open + 1, text.lastIndexOf(')'))
      .replaceFirst(RegExp(r'(?<=^|, )\{'), '')
      .replaceFirst(RegExp(r',? ?\}$'), '');
  var depth = 0;
  var from = 0;
  for (var i = 0; i < inside.length; i++) {
    switch (inside[i]) {
      case '(' || '[' || '{' || '<':
        depth++;
      case ')' || ']' || '}' || '>':
        depth--;
      case ',' when depth == 0:
        yield inside.substring(from, i).trim();
        from = i + 1;
    }
  }
  yield inside.substring(from).trim();
}
