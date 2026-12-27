import 'dart:math' as math;

import 'package:apple_liquid_glass/src/raw/reveal_glide.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The text field whose focus node is [focusNode], or null where none that is
/// laid out has it.
@internal
EditableTextState? editableTextOf(FocusNode? focusNode) {
  final context = focusNode?.context;
  if (context == null || !context.mounted) return null;
  final text = context.findAncestorStateOfType<EditableTextState>();
  final box = context.findRenderObject();
  return box is RenderBox && box.attached && box.hasSize ? text : null;
}

/// Where [range] of [text] stands, in the coordinates of its render object: its
/// first line, as UIKit's `firstRect(for:)`, or the caret at a range that holds
/// nothing; null for the text's own caret where that has none.
@internal
Rect? rectOfText(EditableTextState text, TextRange? range) {
  final value = text.textEditingValue;
  final render = text.renderEditable;
  if (range == null) {
    if (!value.selection.isValid) return null;
    return render.getLocalRectForCaret(value.selection.extent);
  }
  if (!range.isValid) return null;
  // The range may be of the text before an edit.
  final length = value.text.length;
  final start = math.min(range.start, length);
  final end = math.min(range.end, length);
  final boxes = render.getBoxesForSelection(
    TextSelection(baseOffset: start, extentOffset: end),
  );
  if (boxes.isEmpty) {
    return render.getLocalRectForCaret(TextPosition(offset: start));
  }
  var line = boxes.first.toRect();
  for (final box in boxes.skip(1)) {
    final rect = box.toRect();
    if (rect.top >= line.bottom || rect.bottom <= line.top) break;
    line = line.expandToInclude(rect);
  }
  return line;
}

/// Scrolls [range] of a text field into view, clear of the bars and the
/// keyboard: the match a search steps to, or the word a mistake is in.
///
/// UIKit: `UITextView.scrollRangeToVisible`. Flutter:
/// `EditableTextState.bringIntoView`, which takes the state of the field.
///
/// ```dart
/// void showMatch(TextRange match) {
///   controller.current = match;
///   revealGlassText(noteFocus, match);
/// }
/// ```
///
/// [field] is the focus node the field was given, with the focus or not. The
/// text scrolls by itself where it does, as a `GlassTextView`, and so does what
/// it stands in, as it would for the caret; what is in view already stays. A
/// range over several lines shows its first. Nothing happens where the field is
/// not laid out, and the focus and the selection stay as they are.
///
/// See also:
///
///  * `GlassAnchor.text`, which points a popover at a range.
void revealGlassText(FocusNode field, TextRange range) {
  final text = editableTextOf(field);
  if (text == null) return;
  final rect = rectOfText(text, range);
  if (rect == null) return;
  final render = text.renderEditable;
  var shown = rect;
  if (render.offset case final ScrollPosition position
      when position.hasContentDimensions) {
    final down = axisDirectionToAxis(position.axisDirection) == Axis.vertical;
    final (start, end, room) = down
        ? (rect.top, rect.bottom, render.size.height)
        : (rect.left, rect.right, render.size.width);
    final by = end - start >= room
        ? start
        : math.min(start, math.max(0, end - room)).toDouble();
    final target = (position.pixels + by).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    final travel = position.pixels - target;
    if (travel != 0) {
      position
          .animateTo(
            target,
            duration: caretRevealDuration,
            curve: caretRevealCurve,
          )
          .ignore();
      shown = rect.shift(down ? Offset(0, travel) : Offset(travel, 0));
    }
  }
  render.showOnScreen(
    rect: text.widget.scrollPadding.inflateRect(shown),
    duration: caretRevealDuration,
    curve: caretRevealCurve,
  );
}
