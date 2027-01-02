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

  test('a style is named after what wears it', () {
    final names = {for (final declaration in declared) declaration.declares};
    expect(
      {
        for (final style in styles.keys)
          if (!names.contains(style.replaceFirst(RegExp(r'Style$'), ''))) style,
      },
      // The look a family of widgets shares, and of what a function shows.
      {
        'GlassListStyle',
        'GlassMenuStyle',
        'GlassPopoverStyle',
        'GlassRefreshControlStyle',
      },
    );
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

  test('the builder of a style names the stock parts it may keep', () {
    final said = StringBuffer();
    final builder = RegExp(
      r'((?:^ *///.*\n)+)^ *final Glass\w+Builder\? \w+,',
      multiLine: true,
    );
    for (final file in Directory('lib/src/widgets').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      for (final match in builder.allMatches(file.readAsStringSync())) {
        said.write(match[1]);
      }
    }
    expect(
      {
        for (final part in _parts.keys)
          if (!RegExp('\\b$part\\b').hasMatch('$said')) part,
      },
      // The ground of a page of lists, which no builder draws.
      {'GlassListBackground'},
    );
  });

  // Each style by the `styleFrom` that builds it.
  final fromPlain = <String, (String, List<_Parameter>)>{
    for (final declaration in declared)
      for (final member in declaration.members)
        if (RegExp(r'^  static (\w+) styleFrom\(').firstMatch(member.first)
            case final match?)
          match[1]!: (declaration.name!, _parametersOf(member)),
  };

  test('a styleFrom takes every part of its style, the parts of a style in it '
      'too', () {
    expect(fromPlain, hasLength(greaterThan(10)));
    final missing = <String>[];
    for (final MapEntry(key: style, value: (widget, plain))
        in fromPlain.entries) {
      final names = {for (final parameter in plain) parameter.name};
      for (final part in _constructorOf(declared, style)) {
        if (names.contains(part.name)) continue;
        // `itemStyle` is spread as `itemTextStyle` or as `textStyle`.
        final prefix = part.name.replaceFirst(RegExp(r'Style$'), '');
        final inner = part.type.endsWith('Style') && part.name != 'textStyle'
            ? _constructorOf(declared, part.type)
            : const <_Parameter>[];
        if (inner.isEmpty) missing.add('$widget.styleFrom(${part.name})');
        for (final (type: _, :name) in inner) {
          final whole = '$prefix${name[0].toUpperCase()}${name.substring(1)}';
          if (!names.contains(name) && !names.contains(whole)) {
            missing.add('$widget.styleFrom($whole)');
          }
        }
      }
    }
    expect(missing, isEmpty);
  });

  test('a style with a value for each state has a styleFrom', () {
    expect(
      {
        for (final style in styles.keys)
          if (_constructorOf(declared, style).any(
                (part) => part.type.startsWith('WidgetStateProperty'),
              ) &&
              !fromPlain.containsKey(style))
            style,
      },
      isEmpty,
    );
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
  'GlassLargeContentViewer':
      "iOS's card for the accessibility sizes, one look over every control",
  'GlassFloatingTabBar': "wears its tab bar's style",
  'GlassTabBarAccessory': 'the strip its details place, of one kind of glass',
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
  'MotionNumericText': 'text in the TextStyle it takes',
  'MotionText': 'text in the TextStyle it takes',
};

const _glass = 'a material, which says its shape and its glass itself';

final _parts = {
  for (final name in [
    'GlassActivityIndicatorSpokes',
    'GlassAlertFields',
    'GlassBarBackground',
    'GlassBarCapsule',
    'GlassButtonFill',
    'GlassButtonLabel',
    'GlassDatePickerArrowChevron',
    'GlassDatePickerDayCell',
    'GlassDatePickerTitleLabel',
    'GlassListBackground',
    'GlassListRowBody',
    'GlassPageControlIndicators',
    'GlassPopUpButtonChevrons',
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
    'GlassZoomTarget',
    'Matched',
    'MotionContentTransition',
    'MotionDragLayout',
    'MotionDragSource',
    'MotionDriven',
    'MotionDropTarget',
    'MotionHapticScope',
    'MotionIdle',
    'MotionItemSize',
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
    'MotionVisibility',
    'SliverMotionDragList',
    'SliverMotionList',
    'VisibleTickerMode',
  ])
    name: 'draws nothing of its own',
};

typedef _Parameter = ({String type, String name});

/// The parameters of the constructors and static methods of [declaration], a
/// nullable type without its question mark.
List<_Parameter> _parameters(ListedDeclaration declaration) => [
  for (final member in declaration.members) ..._parametersOf(member),
];

/// The parameters of one [member], a constructor or a method.
List<_Parameter> _parametersOf(List<String> member) => [
  for (final part in _split(member.map((line) => line.trim()).join(' ')))
    if (RegExp(
          r'^(?:required )?(.+?)\?? (\w+)(?: = \.\.\.)?$',
        ).firstMatch(part)
        case final match?)
      (type: match[1]!, name: match[2]!),
];

/// The parameters of the unnamed constructor of the class [name].
List<_Parameter> _constructorOf(List<ListedDeclaration> declared, String name) {
  for (final declaration in declared) {
    if (declaration.kind != 'class' || declaration.name != name) continue;
    for (final member in declaration.members) {
      if (member.first.startsWith('  const $name(')) {
        return _parametersOf(member);
      }
    }
  }
  return const [];
}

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
