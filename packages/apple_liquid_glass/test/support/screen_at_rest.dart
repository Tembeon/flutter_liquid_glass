import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../conformance/harness.dart' show globalRect;

/// What a screen at rest shows, says and lets a keyboard reach, to hold one
/// that something happened to against one built there at once.
class const ScreenAtRest._({
  /// Every draw that shows, in no order, but a spinner's, which never rests.
  required final List<_Line> drawn,

  /// What a screen reader finds, in the order it visits it.
  required final List<_Line> read,

  /// What Tab goes to, from the first on.
  required final List<_Line> focused,
}) {
  /// Reads the screen of [tester], which has a semantics tree and rests.
  static Future<ScreenAtRest> of(WidgetTester tester) async => ._(
    drawn: _drawn(tester),
    read: _read(tester),
    focused: await _focused(tester),
  );

  /// How this screen differs from [built], a line a difference.
  ///
  /// Tab goes round, and starts where the focus was last: with
  /// [focusStartsAnywhere] it may start elsewhere on its way than in [built].
  List<String> differencesFrom(
    ScreenAtRest built, {
    bool focusStartsAnywhere = false,
  }) => [
    ..._differences('draws', drawn, built.drawn),
    ..._differences('reads', read, built.read, ordered: true),
    if (!focusStartsAnywhere || !_goRoundAlike(focused, built.focused))
      ..._differences('focuses', focused, built.focused, ordered: true),
  ];

  static bool _goRoundAlike(List<_Line> one, List<_Line> other) {
    final length = one.length;
    if (length != other.length) return false;
    final steps = Iterable<int>.generate(length);
    return length == 0 ||
        steps.any(
          (from) => steps.every(
            (i) => one[(from + i) % length].agreesWith(other[i]),
          ),
        );
  }

  static List<_Line> _drawn(WidgetTester tester) {
    final probe = GlassContinuityProbe(tester)..sample();
    return [
      for (final line in probe.drawn)
        if (_draw.firstMatch(line) case final match?)
          if (_Line('${match[1]} ${match[2]}', _numbers(match[3]!))
              case final line
              when line.numbers[4] > 0.01 && match[2] != '_RenderSpokes')
            line,
    ];
  }

  static final _draw = RegExp(r'^(.*?) \((\w+).*\): (-?[0-9.]+, .*)$');

  static List<double> _numbers(String line) => [
    for (final match in RegExp(r'-?\d+(\.\d+)?').allMatches(line))
      double.parse(match[0]!),
  ];

  static List<double> _sides(Rect rect) => [
    rect.left,
    rect.top,
    rect.right,
    rect.bottom,
  ];

  static List<_Line> _read(WidgetTester tester) {
    final lines = <_Line>[];
    // Each as far as the one around it goes: past that, as a touch reaches past
    // a control, Flutter leaves a node the clip it had a scroll before. It also
    // leaves hidden what a page over it covered as it came back into view
    // (flutter/flutter#193778).
    void visit(SemanticsNode node, Rect around) {
      final own = globalRect(tester, node);
      final rect = own.overlaps(around) ? own.intersect(around) : own;
      final data = node.getSemanticsData();
      final says = [
        data.label,
        data.value,
        data.hint,
        data.tooltip,
        for (final action in SemanticsAction.values)
          if (data.hasAction(action)) action.name,
        for (final flag in data.flagsCollection.toStrings())
          if (flag != 'isHidden') flag,
      ].where((part) => part.isNotEmpty).join(' | ');
      if (says.isNotEmpty &&
          !node.isInvisible &&
          (!data.flagsCollection.isHidden || around.contains(own.center))) {
        lines.add(_Line(says, _sides(rect)));
      }
      node
          .debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)
          .forEach((child) => visit(child, rect));
    }

    final owner = tester.binding.renderViews.first.owner!.semanticsOwner!;
    if (owner.rootSemanticsNode case final root?) {
      visit(root, Rect.largest);
    }
    return lines;
  }

  static Future<List<_Line>> _focused(WidgetTester tester) async {
    final lines = <_Line>[];
    final seen = <FocusNode>{};
    for (var i = 0; i < 40; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final node = FocusManager.instance.primaryFocus;
      if (node == null || !seen.add(node)) break;
      lines.add(
        _Line(node.context?.widget.runtimeType.toString() ?? '-', [
          if (node.context?.findRenderObject() case RenderBox(hasSize: true))
            ..._sides(node.rect),
        ]),
      );
    }
    return lines;
  }

  static Iterable<String> _differences(
    String does,
    List<_Line> walked,
    List<_Line> built, {
    bool ordered = false,
  }) {
    final left = [...built];
    final more = <_Line>[];
    for (final line in walked) {
      final at = left.indexWhere(line.agreesWith);
      if (at < 0) {
        more.add(line);
      } else {
        left.removeAt(at);
      }
    }
    final differs = [
      for (final line in more) '$does, where one built there does not: $line',
      for (final line in left) 'one built there $does: $line',
    ];
    if (differs.isNotEmpty || !ordered) return differs;
    for (var i = 0; i < walked.length; i++) {
      if (!walked[i].agreesWith(built[i])) {
        return ['$does in another order from $i on: ${walked[i]}, ${built[i]}'];
      }
    }
    return const [];
  }
}

class const _Line(final String what, final List<double> numbers) {
  bool agreesWith(_Line other) {
    if (what != other.what || numbers.length != other.numbers.length) {
      return false;
    }
    for (var i = 0; i < numbers.length; i++) {
      if ((numbers[i] - other.numbers[i]).abs() > 0.15) return false;
    }
    return true;
  }

  @override
  String toString() =>
      '$what at ${numbers.map((n) => n.toStringAsFixed(1)).join(' ')}';
}
