import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// A semantics node that shows in the window, with where it stands and what
/// it takes.
final class ShownNode(
  final SemanticsNode node,
  final Rect rect,
  final List<ui.SemanticsAction> actions,
) {
  String get name {
    final data = node.getSemanticsData();
    final words = [
      data.label,
      data.value,
      data.hint,
      data.tooltip,
    ].firstWhere((text) => text.isNotEmpty, orElse: () => 'no name');
    return words.replaceAll('\n', ' / ');
  }

  // What Flutter leaves as it was: a Focus built while the scopes over it
  // refuse the focus keeps saying so, as under a page a swipe back uncovers,
  // and a Scrollable keeps the actions of the direction it was read in.
  static const _flutters = {
    ui.SemanticsAction.focus,
    ui.SemanticsAction.scrollLeft,
    ui.SemanticsAction.scrollRight,
  };

  /// What it reads as and takes, the same for an app brought to the same
  /// state another way.
  @override
  String toString() {
    final data = node.getSemanticsData();
    return "'${data.label}' '${data.value}' "
        '${[
          for (final flag in data.flagsCollection.toStrings())
            // Who holds the focus is up to who held it before.
            if (flag != 'isFocusable' && flag != 'isFocused') flag,
        ]} '
        '${[
          for (final action in actions)
            if (!_flutters.contains(action)) action.name,
        ]}';
  }
}

/// The nodes a screen reader finds in the window, in the order of the tree.
List<ShownNode> semanticsShown(WidgetTester tester) {
  final ratio = tester.view.devicePixelRatio;
  final window = Offset.zero & (tester.view.physicalSize / ratio);
  final shown = <ShownNode>[];
  void walk(SemanticsNode node, Matrix4 to) {
    if (node.isInvisible) return;
    final here = node.transform == null ? to : to.multiplied(node.transform!);
    final data = node.getSemanticsData();
    final drawn = MatrixUtils.transformRect(here, node.rect);
    final rect = Rect.fromLTRB(
      drawn.left / ratio,
      drawn.top / ratio,
      drawn.right / ratio,
      drawn.bottom / ratio,
    );
    final seen = rect.intersect(window);
    if (!node.isMergedIntoParent &&
        !data.flagsCollection.isHidden &&
        seen.width > 1 &&
        seen.height > 1) {
      shown.add(
        ShownNode(node, rect, [
          for (final action in ui.SemanticsAction.values)
            if (data.hasAction(action)) action,
        ]),
      );
    }
    node.visitChildren((child) {
      walk(child, here);
      return true;
    });
  }

  final root =
      tester.binding.renderViews.first.owner!.semanticsOwner?.rootSemanticsNode;
  if (root != null) walk(root, Matrix4.identity());
  return shown;
}

/// The ancestor that does not paint [render], or null where it shows.
RenderObject? hiddenBy(RenderObject render) {
  for (var at = render; at.parent != null; at = at.parent!) {
    final parent = at.parent!;
    if (!parent.paintsChild(at)) return parent;
  }
  return null;
}

/// What a view shows and takes: its texts, its semantics and what a finger
/// anywhere on it meets.
final class ViewShot(
  final List<(String, Rect)> texts,
  final List<(String, Rect)> semantics,
  final List<(Offset, String)> touched,
) {
  // ignore: prefer_constructors_over_static_methods, it reads a tester
  static ViewShot take(WidgetTester tester) {
    final root = tester.binding.renderViews.first;
    final ratio = tester.view.devicePixelRatio;
    final window = Offset.zero & (tester.view.physicalSize / ratio);
    final texts = <(String, Rect)>[];
    void walk(RenderObject object) {
      if (object case RenderParagraph(hasSize: true)) {
        final drawn = MatrixUtils.transformRect(
          object.getTransformTo(root),
          Offset.zero & object.size,
        );
        final rect = Rect.fromLTRB(
          drawn.left / ratio,
          drawn.top / ratio,
          drawn.right / ratio,
          drawn.bottom / ratio,
        );
        if (rect.overlaps(window)) {
          texts.add((object.text.toPlainText(), rect));
        }
      }
      void visit(RenderObject child) {
        if (object.paintsChild(child)) walk(child);
      }

      // What a part of a widget keeps while it is hidden stands anywhere:
      // semantics leave it out, and the pages an overlay does not lay out.
      if (object is RenderExcludeSemantics) {
        object.visitChildren(visit);
      } else {
        object.visitChildrenForSemantics(visit);
      }
    }

    walk(root);
    const columns = 9;
    const rows = 14;
    return ViewShot(
      _sorted(texts),
      _sorted([
        for (final shown in semanticsShown(tester))
          // One that says and takes nothing only orders others: a menu keeps
          // such a one from its first opening on.
          if ('$shown' case final text when text != "'' '' [] []")
            (text, shown.rect),
      ]),
      [
        for (var row = 0; row < rows; row++)
          for (var column = 0; column < columns; column++)
            _touch(
              tester,
              Offset(
                window.width * (column + 0.5) / columns,
                window.height * (row + 0.5) / rows,
              ),
            ),
      ],
    );
  }

  static (Offset, String) _touch(WidgetTester tester, Offset at) {
    final result = tester.hitTestOnBinding(at);
    return (
      at,
      [
        for (final entry in result.path)
          if (entry.target
              case RenderPointerListener() ||
                  RenderAbsorbPointer() ||
                  RenderEditable())
            '${entry.target.runtimeType}',
      ].join(' < '),
    );
  }

  static List<(String, Rect)> _sorted(List<(String, Rect)> list) =>
      list..sort((a, b) {
        final byText = a.$1.compareTo(b.$1);
        if (byText != 0) return byText;
        final down = a.$2.top.compareTo(b.$2.top);
        return down != 0 ? down : a.$2.left.compareTo(b.$2.left);
      });

  /// How [other] differs from this one: which and every difference, or null.
  (String, String)? differenceFrom(ViewShot other) =>
      _differing('a text stands elsewhere', texts, other.texts) ??
      _differing(
        'a control reads otherwise',
        semantics,
        other.semantics,
        // The room for a finger around a control is cut where it was when the
        // control's own place last changed.
        within: 8,
      ) ??
      _touchedDiffering(other);

  static (String, String)? _differing(
    String what,
    List<(String, Rect)> expected,
    List<(String, Rect)> got, {
    double within = 0.6,
  }) {
    final missing = [...expected];
    final extra = <(String, Rect)>[];
    for (final (text, rect) in got) {
      final at = missing.indexWhere(
        (other) => other.$1 == text && _near(other.$2, rect, within),
      );
      if (at < 0) {
        extra.add((text, rect));
      } else {
        missing.removeAt(at);
      }
    }
    if (missing.isEmpty && extra.isEmpty) return null;
    return (
      '$what (${[
        ...missing,
        ...extra,
      ].map((entry) => entry.$1).toSet().take(1).join()})',
      [
        for (final (text, rect) in missing.take(12)) '- directly: $text $rect',
        for (final (text, rect) in extra.take(12)) '+ in the run: $text $rect',
      ].join('\n'),
    );
  }

  static bool _near(Rect a, Rect b, double within) =>
      (a.left - b.left).abs() < within &&
      (a.top - b.top).abs() < within &&
      (a.right - b.right).abs() < within &&
      (a.bottom - b.bottom).abs() < within;

  (String, String)? _touchedDiffering(ViewShot other) {
    final differing = [
      for (final (index, (at, path)) in touched.indexed)
        if (other.touched[index].$2 != path)
          '$at\n  directly: $path\n  in the run: ${other.touched[index].$2}',
    ];
    if (differing.isEmpty) return null;
    return ('a finger meets something else', differing.join('\n'));
  }
}
