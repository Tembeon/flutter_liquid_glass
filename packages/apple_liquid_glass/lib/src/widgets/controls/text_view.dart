import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/widgets/controls/text_loupe.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/edit_menu.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

/// An iOS text view: text of any length that fills its box with no border
/// and scrolls within it, its scroll indicator showing while it scrolls.
///
/// UIKit: `UITextView`. SwiftUI: `TextEditor`. Flutter: a `TextField` with
/// `expands` and no decoration.
///
/// ```dart
/// SizedBox(
///   height: 200,
///   child: GlassTextView(controller: notes),
/// )
/// ```
///
/// It fills the height it is given, so give it one. The text is the body style
/// in the label color, 8 points inside the top and the bottom and 5 inside the
/// sides; the scroll indicator is 3 points wide, black at 0.35 with 1.5 point
/// corners, and fades out once the text rests. Input, focus, the selection, the
/// loupe and the edit menu are [RawGlassTextField]'s.
///
/// Fidelity. Measured on the iOS 27.2 simulator (`UITextView`): the insets and
/// the scroll indicator (text field passport, "Text view"). The indicator's
/// color in dark mode, white at 0.35, is this package's.
///
/// See also:
///
///  * `GlassTextField`, a field of a few lines.
///  * [RawGlassTextField], the core it is built on.
///  * `TextField`, whose `expands` form Flutter offers.
class GlassTextView extends StatefulWidget {
  /// Creates a text view.
  const GlassTextView({
    this.controller,
    this.focusNode,
    this.onChanged,
    this.keyboardType = TextInputType.multiline,
    this.textCapitalization = TextCapitalization.sentences,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.semanticLabel,
    this.restorationId,
    super.key,
  });

  /// The text, or null for the view's own.
  final TextEditingController? controller;

  /// The view's focus node, or null for its own.
  final FocusNode? focusNode;

  /// Called with the text as the user edits it.
  final ValueChanged<String>? onChanged;

  /// The keyboard the view raises: multiline by default.
  final TextInputType keyboardType;

  /// What the keyboard capitalizes: sentences by default.
  final TextCapitalization textCapitalization;

  /// Whether the keyboard corrects spelling.
  final bool autocorrect;

  /// Whether the keyboard suggests words.
  final bool enableSuggestions;

  /// Whether the view takes input.
  final bool enabled;

  /// Whether the text can be selected and copied but not edited.
  final bool readOnly;

  /// Whether the view takes focus when it first appears.
  final bool autofocus;

  /// What accessibility reads for the view, or null for nothing.
  final String? semanticLabel;

  /// Restores the view's own text, with no [controller], under this id;
  /// null restores nothing.
  final String? restorationId;

  /// The space between the view's edges and its text: 8 at the top and the
  /// bottom, 5 at the sides.
  static const EdgeInsets textInset = EdgeInsets.symmetric(
    horizontal: 5,
    vertical: 8,
  );

  /// The scroll indicator: black at 0.35 in light, white at 0.35 in dark.
  static const indicatorColor = GlassDynamicColor.withBrightness(
    color: Color(0x59000000),
    darkColor: Color(0x59FFFFFF),
  );

  /// The scroll indicator's width.
  static const double indicatorThickness = 3;

  @override
  State<GlassTextView> createState() => _GlassTextViewState();
}

class _GlassTextViewState extends State<GlassTextView> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawGlassTextField(
    controller: widget.controller,
    focusNode: widget.focusNode,
    onChanged: widget.onChanged,
    keyboardType: widget.keyboardType,
    textCapitalization: widget.textCapitalization,
    autocorrect: widget.autocorrect,
    enableSuggestions: widget.enableSuggestions,
    enabled: widget.enabled,
    readOnly: widget.readOnly,
    autofocus: widget.autofocus,
    semanticLabel: widget.semanticLabel,
    restorationId: widget.restorationId,
    maxLines: null,
    expands: true,
    scrollController: _scroll,
    contextMenuBuilder: (context, state) =>
        GlassEditMenu.editableText(editableTextState: state),
    builder: (context, details) {
      final scale = GlassTextScale.of(context);
      final cursor = GlassTheme.caretColorOf(context);
      return GlassHighlightPaint.of(
        context,
        states: details.statesListenable,
        hoverColor: const Color(0x00000000),
        shape: const LiquidRoundedRectangle(radius: 0),
        child: _indicated(context, details, scale, cursor),
      );
    },
  );

  Widget _indicated(
    BuildContext context,
    GlassTextFieldDetails details,
    GlassTextScale scale,
    Color cursor,
  ) => RawScrollbar(
    controller: _scroll,
    thickness: GlassTextView.indicatorThickness,
    radius: const Radius.circular(GlassTextView.indicatorThickness / 2),
    thumbColor: GlassDynamicColor.resolve(
      GlassTextView.indicatorColor,
      context,
    ),
    child: Padding(
      padding: GlassTextView.textInset,
      child: details.text(
        style: scale.resolve(
          GlassTextRole.body.style.copyWith(
            color: GlassDynamicColor.resolve(
              GlassTheme.labelColorOf(context),
              context,
            ),
          ),
        ),
        cursorColor: cursor,
        selectionColor: GlassColors.selectionFor(cursor, context),
        scale: scale,
        handleColor: GlassColors.selectionHandleFor(cursor),
        loupeBuilder: glassTextLoupe,
      ),
    ),
  );
}
