import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Builds the loupe of a text field from [details]: it runs when the loupe
/// appears and when the field builds, never on a frame of its motion.
typedef GlassTextLoupeBuilder = Widget Function(
  BuildContext context,
  GlassTextLoupeDetails details,
);

/// What a [GlassTextLoupeBuilder] builds a text field's loupe from.
///
/// The builder is laid out over the whole overlay the loupe stands in, in
/// whose coordinates [frame]'s frames are, and lays the magnified line and
/// the loupe's glass over the whole of that box.
///
/// See also:
///
///  * `RawGlassTextField` and `RawGlassSearchField`, whose loupes it
///    describes.
///  * `TextLoupeMotion`, which moves the loupe.
///  * [RawMagnifier], Flutter's own magnifier.
final class GlassTextLoupeDetails {
  const GlassTextLoupeDetails._({required this.frame, required this.lens});

  /// The frames of the loupe's body as `TextLoupeMotion` moves it: a lifted
  /// lens, for a body of `GlassRole.lens`, that fades in and out with
  /// [GlassFrame.opacity].
  final MotionSelection<GlassFrame> frame;

  /// The magnification of the caret's line into the body, in the view's
  /// coordinates, for a `GlassMagnifier` laid under the loupe's glass: it
  /// magnifies what is drawn before it, so the glass goes after it.
  final MotionSelection<Matrix4> lens;
}

/// Package-internal members of [GlassTextLoupeDetails].
@internal
extension GlassTextLoupeDetailsInternal on GlassTextLoupeDetails {
  /// Describes a loupe whose body moves by [frame] and magnifies its line
  /// by [lens].
  static GlassTextLoupeDetails create({
    required MotionSelection<GlassFrame> frame,
    required MotionSelection<Matrix4> lens,
  }) => GlassTextLoupeDetails._(frame: frame, lens: lens);
}

/// Stands for a text field's loupe where Flutter places its magnifier,
/// which Flutter takes out at once when the gesture ends: its leaving
/// closes the loupe, which shrinks back into the caret on its own.
@internal
class LoupeRelay extends StatefulWidget {
  /// Creates a stand-in that calls [onGone] as it leaves the tree.
  const LoupeRelay(this.onGone, {super.key});

  /// Closes the loupe.
  final VoidCallback onGone;

  @override
  State<LoupeRelay> createState() => _LoupeRelayState();
}

class _LoupeRelayState extends State<LoupeRelay> {
  @override
  void dispose() {
    widget.onGone();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
