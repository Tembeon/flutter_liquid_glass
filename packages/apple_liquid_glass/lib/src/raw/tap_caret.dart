import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Whether a tap of a [kind] of pointer goes to the edge of a word, as a
/// finger's does on iOS; every other goes to the character it is on.
@internal
bool tapsWords(PointerDeviceKind kind) =>
    defaultTargetPlatform == TargetPlatform.iOS &&
    (kind == PointerDeviceKind.touch || kind == PointerDeviceKind.unknown);

/// Where UIKit leaves the caret for a finger that taps a text.
///
/// Measured on the iOS 27.3 simulator, in steps of a point: of the places
/// between two letters the one nearest to the finger decides. At a word's start
/// or after its first letter the caret goes before the word, further on after
/// it, and at its end, before a space, to the word after that space. Flutter's
/// [RenderEditable.selectWordEdge] takes the first letter's end for the word's
/// inside, and leaves the caret at the end of a word before the space.
///
/// Above the first line and beside any the finger counts as on that line. Under
/// the last one of a text of several the caret goes to the end, wherever along
/// it the finger is, where Flutter's goes to the place above the finger.
@internal
extension TapCaret on RenderEditable {
  /// Where a finger that taps at [global] leaves the caret.
  TextPosition wordEdgeAt(Offset global) {
    if (_isUnderLines(global)) return _end;
    final at = getPositionForPoint(global);
    final offset = at.offset;
    final text = plainText;
    final next = text.length - text.substring(offset).trimLeft().length;
    final spaced = next > offset;
    // The caret stays on the line the finger is on.
    if (spaced && offset > 0 && next < getLineAtOffset(at).end) {
      return TextPosition(offset: next);
    }
    final word = getWordBoundary(TextPosition(offset: offset));
    if (offset <= word.start) return at;
    final before = text.substring(word.start, offset);
    return !spaced && before.characters.length == 1
        ? TextPosition(offset: word.start)
        : TextPosition(offset: word.end, affinity: TextAffinity.upstream);
  }

  /// The point at which [selectWordEdge] finds [wordEdgeAt] of [global].
  Offset aimAtWordEdge(Offset global) {
    final text = plainText;
    if (_isUnderLines(global)) {
      final last = text.characters.lastOrNull ?? '';
      return _pointIn(text.length - last.length, last, 3 / 4) ??
          localToGlobal(getLocalRectForCaret(_end).center);
    }
    final edge = wordEdgeAt(global);
    if (edge.affinity == TextAffinity.upstream ||
        edge.offset == getPositionForPoint(global).offset) {
      return global;
    }
    final first = text.substring(edge.offset).characters.first;
    return _pointIn(edge.offset, first, 1 / 4) ?? global;
  }

  TextPosition get _end =>
      TextPosition(offset: plainText.length, affinity: TextAffinity.upstream);

  bool _isUnderLines(Offset global) =>
      maxLines != 1 &&
      globalToLocal(global).dy >
          getEndpointsForSelection(
            TextSelection.fromPosition(_end),
          ).last.point.dy;

  // The point a [part] of its width into the [letter] at [offset], or null for
  // one that is not drawn.
  Offset? _pointIn(int offset, String letter, double part) {
    if (letter.trim().isEmpty) return null;
    final box = getBoxesForSelection(
      TextSelection(baseOffset: offset, extentOffset: offset + letter.length),
    ).firstOrNull;
    return box == null
        ? null
        : localToGlobal(
            Offset(
              box.start + (box.end - box.start) * part,
              (box.top + box.bottom) / 2,
            ),
          );
  }
}
