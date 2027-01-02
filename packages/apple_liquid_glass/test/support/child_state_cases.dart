import 'api_listing.dart';

/// The libraries whose widgets `child_state_test.dart` holds: the main one and
/// what it leaves to the library of its layer.
const childStateLibraries = {
  'package:apple_liquid_glass/apple_liquid_glass.dart',
  'package:apple_liquid_glass/foundation.dart',
  'package:apple_liquid_glass/liquid.dart',
  'package:apple_liquid_glass/raw.dart',
  'package:apple_liquid_glass/surfaces.dart',
};

/// Writes the cases `child_state_test.dart` holds: for each public widget's
/// constructor and each child, list of children or builder it takes, one
/// change for each other optional parameter, set and unset, from the API
/// listing alone, so a parameter that comes with a new API is held too.
///
/// A value of a parameter comes from [values] by its type, an enum's from
/// the listing. What it finds no value for is in [missing].
final class ChildStateCases(final List<ListedDeclaration> _listing) {
  /// The parameters with no value, as `Widget.parameter: type`.
  final missing = <String>[];

  static const _widgets = {
    'StatelessWidget',
    'StatefulWidget',
    'SingleChildRenderObjectWidget',
    'MultiChildRenderObjectWidget',
  };

  /// The placeholder a value holds the state of a menu, a scroll view or a
  /// source of its own by is made in the test's own library, as `held...`.
  static const Map<String, String> values = {
    'Alignment': 'Alignment.topLeft',
    'AxisDirection': 'AxisDirection.up',
    'AlignmentGeometry': 'Alignment.topLeft',
    'AutovalidateMode': 'AutovalidateMode.always',
    'BorderRadius': 'BorderRadius.zero',
    'BorderRadius? Function(RenderBox)': '(_) => BorderRadius.zero',
    'BorderRadiusGeometry': 'BorderRadius.zero',
    'BoxConstraints': 'const BoxConstraints(maxWidth: 300)',
    'Clip': 'Clip.hardEdge',
    'Color': 'heldColor',
    'ContentInsertionConfiguration': 'heldContent',
    'ContentTransition': 'const ContentTransition.fade()',
    'DateTime': 'DateTime(2026)',
    'Decoration': 'heldDecoration',
    'DiscreteSymbolEffect': 'const BounceSymbolEffect()',
    'Duration': 'const Duration(milliseconds: 40)',
    'EdgeInsets': 'const EdgeInsets.all(3)',
    'EdgeInsetsGeometry': 'const EdgeInsets.all(3)',
    'FocusNode': 'heldFocus',
    'Future<void> Function()': '() async {}',
    'GlassListRowAnimation': 'GlassListRowAnimation.fade',
    'Glass': 'const Glass.clear()',
    'GlassArrangementLayout': 'const GlassArrangementLayout.overlay()',
    'GlassBarColumn': 'GlassBarColumn.none',
    'GlassBarItem': 'heldItem',
    'GlassContainerController': 'heldContainer',
    'GlassContainerVariant': 'GlassContainerVariant.toolbar',
    'GlassFrame': 'const GlassFrame()',
    'GlassIslandController': 'heldIsland',
    'GlassKeyboardReader': 'GlassTestKeyboard()',
    'GlassLens': 'const GlassLens.selection()',
    'GlassListSelectionController<T>': 'heldSelection',
    'GlassMenuController': 'heldMenu',
    'GlassMenuSelection<Object?>': 'const GlassMenuSelection(value: 1)',
    'GlassRefreshController': 'heldRefresh',
    'GlassRenderer': 'const FlatGlassRenderer()',
    'GlassScrollEdgeEffects': 'heldEdges',
    'GlassSearchController': 'heldSearch',
    'GlassSectionIndexMetrics': 'GlassSectionIndexMetrics.insetGrouped',
    'GlassSourceDescription': 'const GlassSourceDescription()',
    'GlassSplitViewController': 'heldSplit',
    'GlassStackHost': 'GlassSheetStackHost()',
    'GlassStepperMetrics': 'const GlassStepperMetrics()',
    'GlassSwipeActionsController': 'heldSwipe',
    'GlassTabBarAction': 'heldAction',
    'GlassTabBarMetrics': 'GlassTabBarMetrics.compact',
    'GlassTabBarSearch': 'GlassTabBarSearch(controller: heldSearch)',
    'GlassTabBarTrailing': 'GlassTabBarSearch(controller: heldSearch)',
    'GlassTabController': 'heldTabs',
    'GlassTabLayoutPolicy':
        'const GlassTabLayoutPolicy.automatic(railWidth: 90)',
    'GlassThemeData': "const GlassThemeData(fontFamily: 'Ahem')",
    'GlassTooltipConfiguration? Function(Offset)':
        "(_) => const GlassTooltipConfiguration('other')",
    'GlassTraitsOverrideData':
        'const GlassTraitsOverrideData(highContrast: true)',
    'GlassVibrancy': 'const GlassVibrancy(light: 1, dark: 1)',
    'GlassWidthRange':
        'const GlassWidthRange(min: 200, preferred: 240, max: 300)',
    'GlassWindowControls': 'const GlassWindowControls(left: 60)',
    'Iterable<String>': "const ['name']",
    'LiquidShape': 'const LiquidOval()',
    'List<GlassAlertAction<T>>': 'const [GlassAlertCancel(child: heldOther)]',
    'List<GlassAlertTextField>': 'const [GlassAlertTextField()]',
    'List<GlassBarEntry>': 'heldItems',
    'List<GlassListAccessory>':
        'const [GlassListAccessory.disclosureIndicator()]',
    'List<GlassMenuEntry>': 'heldEntries',
    'List<GlassMenuEntry> Function(BuildContext, Set<T>)':
        '(_, _) => heldEntries',
    'List<GlassPage<Object?>>':
        "const [GlassPage(title: 'Page', child: heldOther)]",
    'List<GlassSwipeAction>': 'heldActions',
    'List<GlassTab>': 'heldTabList',
    'List<GlassTabDestination>': 'heldDestinations',
    'List<Object>': "const ['a']",
    'List<Object?>': "const ['a']",
    'List<Rect>': 'const [Rect.fromLTWH(0, 0, 10, 10)]',
    'List<String>': "const ['A', 'B']",
    'List<String?>': "const ['a']",
    'List<TextInputFormatter>': '[FilteringTextInputFormatter.digitsOnly]',
    'List<Widget>': 'const [heldOther]',
    'Listenable': 'heldHalf',
    'Map<ShortcutActivator, Intent>': 'const {}',
    'MatchPolicy':
        'const MatchPolicy(animation: RectAnimation.all(Spring.bouncy))',
    'MatchedParticipant': 'heldParticipant',
    'MediaQueryData': 'const MediaQueryData()',
    'MenuSource? Function(RenderBox)': '(_) => null',
    'MotionAnimation': 'Spring.smooth',
    'MotionHapticPlayer': 'const FlutterHapticPlayer()',
    'MotionKeyframes<MotionPose>': 'heldKeyframes',
    'MotionNamespace': 'heldNamespace',
    'MotionPose': 'const MotionPose(opacity: 0.5)',
    'MotionPose Function(MotionScrollPlace)': '(_) => MotionPose.identity',
    'MotionSelection<GlassFrame>': 'MotionSelection(() => const GlassFrame())',
    'MotionSelection<double>': 'MotionSelection(() => 0.5)',
    'MotionSource': 'heldSource',
    'MotionValue<double>': 'MotionValue(0.5)',
    'MouseCursor': 'SystemMouseCursors.click',
    'Object': "'other'",
    'PageController': 'heldPages',
    'Radius': 'const Radius.circular(4)',
    'Rect': 'const Rect.fromLTWH(0, 0, 10, 10)',
    'ScrollController': 'heldScroll',
    'ScrollPhysics': 'const ClampingScrollPhysics()',
    'Set<String>': "const {'a'}",
    'Set<int>': 'const {0}',
    'Set<WidgetState>': 'const {WidgetState.pressed}',
    'ShapeBorder': 'const StadiumBorder()',
    'SingleChildRenderObjectWidget Function()':
        '() => const Padding(padding: EdgeInsets.all(3))',
    'Size': 'const Size(80, 60)',
    'List<Locale>': "const [Locale('ja')]",
    'SpellCheckConfiguration': 'const SpellCheckConfiguration.disabled()',
    'Spring': 'Spring.smooth',
    'String': "'other'",
    'String Function(double)': r"(value) => '$value'",
    'String? Function(String)': '(_) => null',
    'TextEditingController': 'heldText',
    'TextInputType': 'TextInputType.number',
    'TextSelectionControls': 'heldControls',
    'TextStyle': 'const TextStyle(fontSize: 15)',
    'UndoHistoryController': 'heldUndo',
    'ValueListenable<GlassFrame>': 'heldFrame',
    'ValueListenable<MotionPose>': 'heldPose',
    'ValueListenable<MotionScroll?>': 'ValueNotifier<MotionScroll?>(null)',
    'ValueListenable<Object?>': 'heldHalf',
    'ValueListenable<Offset>': 'heldOffset',
    'ValueListenable<Set<WidgetState>>': 'heldStates',
    'ValueListenable<bool>': 'heldFlag',
    'ValueListenable<double>': 'heldHalf',
    'ValueNotifier<GlassLensContent?>': 'ValueNotifier(null)',
    'Widget': 'heldOther',
    'Widget Function(BuildContext)': '(_) => heldOther',
    'Widget Function(BuildContext, EditableTextState)': '(_, _) => heldOther',
    'Widget Function(BuildContext, GlassButtonDetails)':
        '(_, details) => details.label',
    'Widget Function(BuildContext, List<Widget>)':
        '(_, children) => Column(children: children)',
    'Widget Function(BuildContext, RawGlassTooltipDetails)':
        '(_, _) => heldOther',
    'Widget Function(BuildContext, int)': '(_, _) => heldOther',
    'Widget? Function(BuildContext, int)': '(_, _) => heldOther',
    'WidgetStatesController': 'heldStates',
    'bool': 'true',
    'bool Function()': '() => true',
    'bool Function(T, T)': '(_, _) => true',
    'bool Function(ScrollNotification)': '(_) => true',
    'double': '1',
    'int': '1',
    'int Function(int)': '(index) => index',
    'int? Function(Object)': '(_) => 0',
  };

  // Flutter's enums, whose values the listing does not hold.
  static const _flutterEnums = {
    'Axis',
    'AxisDirection',
    'Brightness',
    'MaxLengthEnforcement',
    'SmartDashesType',
    'SmartQuotesType',
    'TextAlign',
    'TextCapitalization',
    'TextDirection',
    'TextInputAction',
    'TextOverflow',
  };

  late final Set<String> _enums = {
    ..._flutterEnums,
    for (final declaration in _listing)
      if (declaration.kind == 'enum' && !declaration.byReference)
        declaration.name!,
  };

  /// The text of the cases' library.
  String write({
    // The parameters whose change makes another child or none of it, and
    // why: `Widget.parameter`, or `Widget.child, parameter` for one child,
    // `*` for all its parameters.
    required Map<String, String> not,
    // What each widget stands in, with `$` in its place.
    required Map<String, String> hosts,
    // Values some widget's own parameter needs, by `Widget.parameter`; with
    // an exclamation mark, one it is always given.
    required Map<String, String> given,
  }) {
    final out = StringBuffer()
      ..writeln(
        '// Written by child_state_test.dart from test/api/public_api.txt; '
        'rewrite with',
      )
      ..writeln('// UPDATE_CHILD_STATE=1.')
      ..writeln("part of 'child_state_test.dart';")
      ..writeln()
      ..writeln('final Map<String, Map<String, _Change>> _written = {');
    final byName = [
      for (final declaration in _listing)
        if (declaration.kind == 'class') declaration,
    ]..sort((a, b) => a.name!.compareTo(b.name!));
    for (final declaration in byName) {
      if (declaration.byReference ||
          declaration.reExported ||
          !childStateLibraries.contains(declaration.library) ||
          !_widgets.contains(declaration.superclass)) {
        continue;
      }
      final name = declaration.name!;
      if (not.containsKey(name)) continue;
      // Presets that take the same parameters build one way.
      final written = <String>{};
      for (final member in declaration.members) {
        final constructor = _Constructor.parse(name, member);
        if (constructor == null || !written.add(constructor.signature)) {
          continue;
        }
        _constructor(out, name, constructor, not, hosts, given);
      }
    }
    out.writeln('};');
    return '$out';
  }

  void _constructor(
    StringBuffer out,
    String name,
    _Constructor constructor,
    Map<String, String> not,
    Map<String, String> hosts,
    Map<String, String> given,
  ) {
    for (final slot in constructor.parameters) {
      final held = switch (slot.type) {
        'Widget' || 'Widget?' => '_child',
        'List<Widget>' => 'const [_child]',
        'Widget Function(BuildContext)' ||
        'Widget Function(BuildContext)?' => '(_) => _child',
        _ => null,
      };
      if (held == null ||
          not.containsKey('$name.${slot.name}') ||
          not.containsKey('$name.${slot.name}, *')) {
        continue;
      }
      String? value(_Parameter parameter) =>
          given['$name.${parameter.name}'] ??
          _valueOf(parameter.type, on: true);
      final needs = [
        for (final parameter in constructor.parameters)
          if (parameter != slot &&
              (parameter.required ||
                  given.containsKey('$name.${parameter.name}!')))
            parameter,
      ];
      String? unset(_Parameter parameter) => (parameter.type.endsWith('?')
          ? 'null'
          : _valueOf(parameter.type, on: false));
      // [changed] with [argument], or left out with none.
      String build(_Parameter changed, String? argument) {
        final arguments = StringBuffer();
        for (final parameter in constructor.parameters) {
          final value = parameter == slot
              ? held
              : parameter == changed
              ? argument
              : needs.contains(parameter)
              ? given['$name.${parameter.name}!'] ??
                    _valueOf(parameter.type, on: true)
              : null;
          if (value == null) continue;
          arguments.write(
            parameter.named ? '${parameter.name}: $value, ' : '$value, ',
          );
        }
        final widget = '${constructor.name}($arguments)';
        return hosts[name]?.replaceFirst(r'$', widget) ?? widget;
      }

      // A parameter with a default of its own is left out where it is unset.
      String change(_Parameter parameter) => switch (unset(parameter)) {
        'false' when value(parameter) == 'true' => build(parameter, 'on'),
        final off? => build(parameter, 'on ? ${value(parameter)} : $off'),
        null =>
          'on ? ${build(parameter, value(parameter))} '
              ': ${build(parameter, null)}',
      };

      for (final need in needs) {
        if (given['$name.${need.name}!'] == null && value(need) == null) {
          missing.add('$name.${need.name}: ${need.type}');
        }
      }
      final cases = <String>[];
      for (final parameter in constructor.parameters) {
        if (parameter == slot ||
            parameter.required ||
            parameter.name == 'key' ||
            _builds(parameter) ||
            not.containsKey('$name.${parameter.name}') ||
            not.containsKey('$name.${slot.name}, ${parameter.name}') ||
            not.containsKey('*.${parameter.name}')) {
          continue;
        }
        if (value(parameter) == null) {
          missing.add('$name.${parameter.name}: ${parameter.type}');
          continue;
        }
        cases.add(
          "    '${parameter.name}': ({required on}) => ${change(parameter)},",
        );
      }
      if (cases.isEmpty) continue;
      out
        ..writeln("  '${constructor.name}, ${slot.name}': {")
        ..writeAll(cases, '\n')
        ..writeln()
        ..writeln('  },');
    }
  }

  // An app's own builder places what it is given as it likes.
  static bool _builds(_Parameter parameter) =>
      parameter.type.startsWith('Widget Function(BuildContext, ');

  // The value of [type], set or, where it is always given one, unset.
  String? _valueOf(String type, {required bool on}) {
    final bare = type.endsWith('?') ? type.substring(0, type.length - 1) : type;
    if (_enums.contains(bare)) {
      if (type.endsWith('?') && !on) return null;
      return on ? '$bare.values.last' : '$bare.values.first';
    }
    if (bare == 'bool') {
      return on
          ? 'true'
          : type.endsWith('?')
          ? null
          : 'false';
    }
    if (!on) return null;
    if (bare.startsWith('void Function(')) {
      final count = _split(bare.substring(14, bare.lastIndexOf(')'))).length;
      return '(${[for (var i = 0; i < count; i++) '_'].join(', ')}) {}';
    }
    if (_style.hasMatch(bare)) return 'const $bare()';
    return values[bare];
  }
}

final _style = RegExp(r'^Glass\w*Style$');

final class _Parameter(
  final String type,
  final String name, {
  required final bool named,
  required final bool required,
}) {}

final class _Constructor(final String name, final List<_Parameter> parameters) {
  String get signature =>
      [for (final p in parameters) '${p.type} ${p.name}'].join(', ');

  static _Constructor? parse(String widget, List<String> member) {
    final text = member.map((line) => line.trim()).join(' ');
    final match = RegExp(
      '^(?:const |factory )*($widget(?:\\.\\w+)?)\\((.*)\\)\$',
    ).firstMatch(text);
    if (match == null) return null;
    final all = match[2]!;
    final brace = _split(all).where((part) => part.startsWith('{')).firstOrNull;
    return _Constructor(match[1]!, [
      for (final part in _split(all))
        if (part != brace) _parameter(part, named: false),
      if (brace != null)
        for (final part in _split(
          brace.substring(1, brace.lastIndexOf('}')),
        ))
          _parameter(part, named: true),
    ]);
  }

  static _Parameter _parameter(String text, {required bool named}) {
    final needed = text.startsWith('required ');
    final plain = (needed ? text.substring(9) : text).split(' = ').first;
    final at = plain.lastIndexOf(' ');
    return _Parameter(
      plain.substring(0, at),
      plain.substring(at + 1),
      named: named,
      required: needed || !named,
    );
  }
}

// [text] at the commas outside its brackets.
List<String> _split(String text) {
  final parts = <String>[];
  var depth = 0;
  var from = 0;
  for (var i = 0; i < text.length; i++) {
    switch (text[i]) {
      case '(' || '[' || '{' || '<':
        depth++;
      case ')' || ']' || '}' || '>':
        depth--;
      case ',' when depth == 0:
        parts.add(text.substring(from, i).trim());
        from = i + 1;
    }
  }
  final last = text.substring(from).trim();
  if (last.isNotEmpty) parts.add(last);
  return parts;
}
