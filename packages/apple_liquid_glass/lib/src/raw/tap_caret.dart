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
@internal
extension TapCaret on RenderEditable {
  /// Where a finger that taps at [global] leaves the caret.
  TextPosition wordEdgeAt(Offset global) {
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
    final edge = wordEdgeAt(global);
    if (edge.affinity == TextAffinity.upstream ||
        edge.offset == getPositionForPoint(global).offset) {
      return global;
    }
    final letter = plainText.substring(edge.offset).characters.first;
    final box = getBoxesForSelection(
      TextSelection(
        baseOffset: edge.offset,
        extentOffset: edge.offset + letter.length,
      ),
    ).firstOrNull;
    if (box == null) return global;
    return localToGlobal(
      Offset(
        box.start + (box.end - box.start) / 4,
        (box.top + box.bottom) / 2,
      ),
    );
  }
}
