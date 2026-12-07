part of 'date_picker.dart';

/// The overlay's box at one time: where it sits, how it scales about its
/// anchor and how far it shows.
@immutable
class const _BoxFrame({
  /// The box before the scale, in the overlay's coordinates.
  required final Rect box,

  /// The scale about the anchor, in the overlay's coordinates.
  required final Matrix4 transform,

  /// The platter's and the content's opacity.
  required final double opacity,
}) {
  factory _BoxFrame.of(
    DatePickerMotion motion,
    DatePickerPlacement placement, {
    required bool below,
  }) {
    final rect = placement.rect;
    final anchor = placement.anchor;
    final s = motion.scale;
    final h = math.min(rect.height, motion.height(rect.height));
    final box = Rect.fromLTWH(
      rect.left,
      below ? rect.top : rect.bottom - h,
      rect.width,
      math.max(0, h),
    );
    final transform = Matrix4.diagonal3Values(s, s, 1);
    transform.setTranslationRaw(
      anchor.dx - s * anchor.dx,
      anchor.dy - s * anchor.dy,
      0,
    );
    return _BoxFrame(
      box: box,
      transform: transform,
      opacity: motion.opacity,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _BoxFrame &&
      other.box == box &&
      other.transform == transform &&
      other.opacity == opacity;

  @override
  int get hashCode => Object.hash(box, transform, opacity);
}

class const _Crossfade({
  required final ValueListenable<double> fadeIn,
  required final ValueListenable<double> fadeOut,
  required final Widget from,
  required final Widget to,
  required final AlignmentDirectional alignment,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Stack(
    alignment: alignment,
    clipBehavior: Clip.none,
    children: [
      IgnorePointer(
        child: MotionTransition(opacity: fadeOut, child: from),
      ),
      MotionTransition(opacity: fadeIn, child: to),
    ],
  );
}

abstract final class _DatePickerLook() {
  static const double cornerRadius = 28;

  // Each label is its text with 12 points on either side and 7 above and
  // below: 34.33 tall for a date alone at the default size, 62 at AX3's 40
  // points. With both labels, and for a time, they are 36 tall at the
  // default size, their lines 22 points (simulator, iOS 27.2).
  static const double labelPadding = 12;

  static const double labelVerticalPadding = 7;

  static const double dateLabelHeight = 34.33;

  static const double timeLabelHeight = 36;

  // Between the labels, and between the date and the time wrapped under it.
  static const double labelGap = 4;

  // AX3's 40 points, the largest text size measured on the labels.
  static const double maxTextScale = 40 / 17;
}
