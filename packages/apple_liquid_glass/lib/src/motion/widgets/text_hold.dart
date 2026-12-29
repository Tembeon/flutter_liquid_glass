import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/widgets/pointer_line.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// Text that can be selected, under a finger whose hold something around it
/// took.
///
/// The text's own long press lost the finger to that hold. It gets it back as
/// the finger lifts where it rested ([release]).
@internal
final class TextHold._(
  final Element _detector,

  // Where the finger rests, in the coordinates of the text.
  final Offset _held,
) {
  /// The text under [context] that a finger [at] a point of the screen has
  /// [touched]; null for none.
  static TextHold? of(
    BuildContext context,
    Iterable<HitTestTarget> touched, {
    required Offset at,
  }) {
    final detector = textsUnder(context, touched).firstOrNull;
    final box = detector?.findRenderObject();
    return detector != null && box is RenderBox
        ? TextHold._(detector, box.globalToLocal(at))
        : null;
  }

  /// Whether [target] is the text of a field that takes text, which has a hold
  /// move its caret.
  static bool isCarets(HitTestTarget target) =>
      target is RenderEditable && target.selectionEnabled && !target.readOnly;

  /// A finger of [kind] lifts [at] a point of the screen: the text does what a
  /// long press there has it do, and selects the word.
  ///
  /// Text that was scrolled from under the finger stays as it is.
  void release(Offset at, {required PointerDeviceKind kind}) {
    if (!_detector.mounted) return;
    final box = _detector.findRenderObject();
    final factory = switch (_detector.widget) {
      RawGestureDetector(:final gestures) =>
        gestures[LongPressGestureRecognizer],
      _ => null,
    };
    if (box is! RenderBox || !box.hasSize || factory == null) return;
    if ((box.localToGlobal(_held) - at).distance > kTouchSlop) return;
    // As the detector itself answers the long press of a screen reader, which
    // has no touch either.
    final press = factory.constructor();
    factory.initializer(press);
    if (press is LongPressGestureRecognizer &&
        (press.supportedDevices?.contains(kind) ?? true)) {
      final local = box.globalToLocal(at);
      final start = LongPressStartDetails(
        globalPosition: at,
        localPosition: local,
      );
      final end = LongPressEndDetails(globalPosition: at, localPosition: local);
      tellApp(() => press.onLongPressStart?.call(start));
      tellApp(() => press.onLongPressEnd?.call(end));
    }
    press.dispose();
  }
}
