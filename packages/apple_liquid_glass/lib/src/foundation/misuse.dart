import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/platform_silent.dart'
    if (dart.library.ffi) 'package:apple_liquid_glass/src/foundation/platform_native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

// What the package tells an author who used it wrong. A use that can only be
// a mistake throws, in a debug build alone, and one that might be meant is
// printed once. Either says what was found and how to put it right.

/// Whether [caller] can show something from [context] now; throws what is
/// wrong otherwise.
///
/// To be asserted where [caller] starts, before it reads anything from
/// [context]: `assert(debugCheckCanShow(context, 'showGlassSheet'))`.
@internal
bool debugCheckCanShow(BuildContext context, String caller) {
  assert(() {
    debugCheckMounted(context, caller);
    if (context.owner?.debugBuilding ?? false) {
      throw FlutterError.fromParts([
        ErrorSummary('$caller was called while widgets were being built.'),
        ErrorDescription(
          'It pushes a route, which no build, initState or '
          'didChangeDependencies can do.',
        ),
        ErrorHint(
          'Call it from a callback, such as onPressed. To show something as '
          'soon as a page opens, wait for the end of the frame: '
          'WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) '
          '$caller(...); });',
        ),
        context.describeElement('The context given was'),
      ]);
    }
    if (Navigator.maybeOf(context) == null) {
      throw FlutterError.fromParts([
        ErrorSummary('$caller found no Navigator.'),
        ErrorDescription(
          'It shows on a Navigator above the context it is given, and there '
          'is none.',
        ),
        ErrorHint(
          debugHasBelow(context, (widget) => widget is Navigator)
              ? 'The Navigator stands below that context, which is the one of '
                    'a widget that builds the app. Give the context of a '
                    "widget on a page, or the currentContext of the app's "
                    'navigatorKey.'
              : 'Give the context of a widget on a page of a GlassApp, a '
                    'MaterialApp or a CupertinoApp.',
        ),
        context.describeOwnershipChain(
          'The ownership chain of the context given is',
        ),
      ]);
    }
    return true;
  }(), 'says what is wrong');
  return true;
}

/// Whether [context], given to [caller], is still in the tree; throws
/// otherwise.
@internal
bool debugCheckMounted(BuildContext context, String caller) {
  assert(() {
    if (context.mounted) return true;
    throw FlutterError.fromParts([
      ErrorSummary(
        '$caller was given the context of a widget that has left the tree.',
      ),
      ErrorDescription(
        'It looks up the tree from that context, which is no longer in it.',
      ),
      ErrorHint(
        'This happens after an await, or in a menu, a sheet or a list row '
        'that closed meanwhile. Check "if (!context.mounted) return;" after '
        'each await, or use the context of the page, which stays.',
      ),
    ]);
  }(), 'says what is wrong');
  return true;
}

/// Whether a widget below [context] is what [test] asks for, for an error to
/// say so; false while widgets are built, when what is below cannot be read.
@internal
bool debugHasBelow(BuildContext context, bool Function(Widget widget) test) {
  if (context.owner?.debugBuilding ?? true) return false;
  var found = false;
  void visit(Element element) {
    if (found) return;
    found = test(element.widget);
    if (!found) element.visitChildren(visit);
  }

  context.visitChildElements(visit);
  return found;
}

/// Whether the [toaster] at [context] has the reading direction its toasts are
/// laid out in; throws where to put it otherwise.
@internal
bool debugCheckToasterInApp(BuildContext context, {required String toaster}) {
  assert(() {
    if (context.getInheritedWidgetOfExactType<Directionality>() != null) {
      return true;
    }
    throw FlutterError.fromParts([
      ErrorSummary('$toaster found no Directionality.'),
      ErrorDescription(
        'It lays its toasts out in the reading direction of the app, and '
        'stands above the app that brings it.',
      ),
      ErrorHint(
        'Put it in the builder of the app, under the GlassScope and above the '
        'navigator: builder: (context, child) => '
        'GlassScope(child: $toaster(child: child!)).',
      ),
      context.describeOwnershipChain('The ownership chain of the toaster is'),
    ]);
  }(), 'says what is wrong');
  return true;
}

/// The error of [caller] with no [needs] above [context], which [hint] says
/// how to give it.
@internal
FlutterError debugNoneAbove(
  BuildContext context, {
  required String caller,
  required String needs,
  required String hint,
}) => FlutterError.fromParts([
  ErrorSummary('$caller found no $needs.'),
  ErrorDescription(
    'It looks for one above the context it is given, and there is none.',
  ),
  ErrorHint(hint),
  context.describeOwnershipChain('The ownership chain of the context given is'),
]);

/// Whether no two of [ids] are equal; throws otherwise, naming whose they are,
/// such as the `rows` of a [owner], and what it needs them for ([because]).
/// [called] is what one is, such as an `id`.
@internal
bool debugCheckDistinct(
  Iterable<Object?> ids, {
  required String owner,
  required String whose,
  required String called,
  required String because,
}) {
  assert(() {
    final seen = <Object?>{};
    for (final id in ids) {
      if (seen.add(id)) continue;
      throw FlutterError.fromParts([
        ErrorSummary('Two $whose of a $owner have the same $called, $id.'),
        ErrorDescription(because),
        ErrorHint('Give each of the $whose its own $called.'),
        IterableProperty<Object?>('The $whose have', ids),
      ]);
    }
    return true;
  }(), 'says what is wrong');
  return true;
}

// The controls whose value was named so far.
final _toldValues = Expando<bool>('told values');

/// Prints, once for the control at [context], that its [value] is the value of
/// none of its [whose], so it shows no [shown]: that looks broken, and may
/// still be meant where what was chosen is no longer offered.
@internal
void debugTellNoneHas(
  BuildContext context,
  Object value, {
  required Iterable<Object?> values,
  required String control,
  required String whose,
  required String shown,
}) {
  if (!kDebugMode || values.isEmpty || values.contains(value)) return;
  if (_toldValues[context] ?? false) return;
  _toldValues[context] = true;
  debugPrint(
    'apple_liquid_glass: a $control shows no $shown, because its value, '
    '$value, is the value of none of its $whose: ${values.join(', ')}. Values '
    "are equal by ==, so a class of the app's needs one.",
  );
}

// The lists named so far whose rows cannot be selected.
final _toldSelections = Expando<bool>('told selections');

/// Prints, once for the [selection] of ids of the type [type], that the [row]
/// in it selects nothing: it has no id, or, where [id] is given, one of another
/// type. A row that is not to be selected has an id the selection does not
/// have, or its own `onPressed`.
@internal
void debugTellNotSelectable(
  Object selection, {
  required Object? id,
  required Type type,
  required Object? row,
}) {
  if (!kDebugMode || (_toldSelections[selection] ?? false)) return;
  _toldSelections[selection] = true;
  final what = id == null
      ? 'has no id'
      : 'has the id $id of type ${id.runtimeType}, not $type';
  debugPrint(
    'apple_liquid_glass: the row $row in a GlassListSelection<$type> $what, so '
    'no click and no key selects it. Give its section the ids of its rows, or '
    'the row its own, GlassListRow(id: ...), as the ids of the selection have '
    'it.',
  );
}

// The sources named so far.
final _toldSources = Expando<bool>('told sources');

/// Prints, once for each [source] given to [caller], that no widget on the
/// page holds it, so nothing grows out of a control.
@internal
void debugTellSource(MotionSource? source, String caller) {
  if (!kDebugMode ||
      source == null ||
      source.geometry != null ||
      (_toldSources[source] ?? false)) {
    return;
  }
  _toldSources[source] = true;
  debugPrint(
    'apple_liquid_glass: $caller was given $source, which no widget holds, so '
    'nothing grows out of a control. Put the control in a GlassZoomSource '
    'with the same source, or give the source to its bar item or the action of '
    'its tab bar as zoomSource.',
  );
}

/// The widgets [context] is built by, from the innermost out, in the names an
/// app's code has: what lays out, paints or inherits, what is private and the
/// everyday parts of Flutter's are left out.
@internal
String debugBuiltBy(BuildContext context) {
  final names = <String>[];
  void add(Element element) {
    final widget = element.widget;
    if (widget is! StatelessWidget && widget is! StatefulWidget) return;
    final name = '${widget.runtimeType}';
    if (name.startsWith('_') ||
        name.contains('<') ||
        _everyday.contains(name)) {
      return;
    }
    names.add(name);
  }

  add(context as Element);
  context.visitAncestorElements((element) {
    add(element);
    return names.length < 8;
  });
  return names.join(' ← ');
}

const _everyday = {
  'Actions',
  'Builder',
  'Focus',
  'FocusScope',
  'KeyedSubtree',
  'LayoutBuilder',
  'ListenableBuilder',
  'NotificationListener',
  'Shortcuts',
  'StatefulBuilder',
};

/// Whether [debugTellNoScope] and [debugTellScopeAboveApp] speak under
/// `flutter test` too, where glass without a scope and a scope around a whole
/// app are common and meant.
@visibleForTesting
bool debugTellsScopesInTests = false;

bool _toldNoScope = false;
bool _toldScopeAboveApp = false;

/// Prints, once, that the glass at [context] draws flat because no
/// `GlassScope` stands above it. It is one line for the whole app: the missing
/// scope is one mistake, however much glass it leaves flat.
@internal
void debugTellNoScope(BuildContext context) {
  if (!kDebugMode || _toldNoScope) return;
  if (runsInFlutterTest && !debugTellsScopesInTests) return;
  _toldNoScope = true;
  debugPrint(
    'apple_liquid_glass: glass draws flat, a plain fill in the default colors, '
    'because no GlassScope stands above it. Make the app a GlassApp, or put '
    'one above the navigator, in the builder of a MaterialApp or CupertinoApp: '
    'builder: (context, child) => GlassScope(child: child!). One around home '
    'or inside a page does not reach the pages pushed after it. The glass is '
    'in ${debugBuiltBy(context)}.',
  );
}

/// Prints, once, that the `GlassScope` at [context] stands above an app whose
/// pages have none nearer, which [isScope] tells: what the app sets for its
/// pages then comes between the two.
///
/// To be called as the scope is built; it looks once the frame is over.
@internal
void debugTellScopeAboveApp(
  BuildContext context, {
  required bool Function(Widget widget) isScope,
}) {
  if (!kDebugMode || _toldScopeAboveApp) return;
  if (runsInFlutterTest && !debugTellsScopesInTests) return;
  // An app brings the reading direction, so a scope inside one has it. Asked
  // for with no dependency, which a release build would not have either.
  if (context.getElementForInheritedWidgetOfExactType<Directionality>() !=
      null) {
    return;
  }
  // After the frame: a report on the tree it has built.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_toldScopeAboveApp || !context.mounted) return;
    bool? pagesUnder(Element element, {required bool inApp}) {
      final widget = element.widget;
      if (inApp && isScope(widget)) return false;
      if (inApp && (widget is Navigator || widget is Router<Object?>)) {
        return true;
      }
      bool? found;
      element.visitChildren(
        (child) => found ??= pagesUnder(
          child,
          inApp: inApp || widget is WidgetsApp,
        ),
      );
      return found;
    }

    if (pagesUnder(context as Element, inApp: false) ?? false) {
      _toldScopeAboveApp = true;
      debugPrint(
        'apple_liquid_glass: a GlassScope stands above the app, so what the '
        'app sets for its pages comes after it: under a MaterialApp the plain '
        'text of a glass page is red, in a monospaced font. Put the scope in '
        'the builder of the app: '
        'builder: (context, child) => GlassScope(child: child!).',
      );
    }
  });
}

/// Makes [debugTellNoScope] and [debugTellScopeAboveApp] speak again.
@visibleForTesting
void debugForgetScopes() {
  _toldNoScope = false;
  _toldScopeAboveApp = false;
}
