import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/place_on_screen.dart';
import 'package:apple_liquid_glass/src/raw/text_place.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/widgets.dart' show MotionSource;

/// Where an anchored presentation, such as a popover, points: a widget, a
/// rect on the screen, a source a control shows, or the text of a field.
///
/// UIKit: a popover presentation controller's `sourceView` with its
/// `sourceRect`, or its `sourceItem`. SwiftUI: the view a `popover` is
/// attached to.
///
/// The presentation reads where the anchor is in every frame after layout
/// ([locate]), so it follows a widget that scrolls, reflows or slides with
/// a page, in the frame it moves. An anchor whose widget leaves keeps the
/// presentation where it last pointed.
///
/// A widget in a row of a lazy list does not leave as the row is scrolled out
/// of view: while a popover points at it the list keeps the row, as it keeps
/// one whose text field has the focus ([AutomaticKeepAlive]), and the popover
/// goes along with its place in the list. A list built with
/// `addAutomaticKeepAlives: false` lets the row go.
///
/// See also:
///
///  * `showGlassPopover` and `RawGlassPopover`, which point at one.
///  * [MotionSource], the source of [GlassAnchor.source], and the identity a
///    presentation that grows out of a control, such as a menu, follows.
///  * `GlassSource`, through which a control shows its source to such a
///    presentation.
///  * `GlassZoomSource`, the source of a zoom transition.
@immutable
sealed class const GlassAnchor._() {
  /// The widget whose context is [context], laid out: its box, or [rect] in
  /// the box's coordinates.
  const factory GlassAnchor.context(BuildContext context, {Rect? rect}) =
      _ContextAnchor;

  /// [rect], in global coordinates, which does not move: the form a
  /// restored presentation takes, as the widget it pointed at is gone.
  const factory GlassAnchor.rect(Rect rect) = _RectAnchor;

  /// Where [source] is, as the latest view laid out that shows it reports
  /// it ([MotionSource.geometry]).
  const factory GlassAnchor.source(MotionSource source) = _SourceAnchor;

  /// The text of the field whose focus node is [field]: [range] of it, or its
  /// caret with none, for what shows while somebody types, such as commands
  /// after a slash or names after an at sign.
  ///
  /// UIKit: `UITextInput.firstRect(for:)` and `caretRect(for:)`. A range over
  /// several lines is its first, and it follows the text as that is edited,
  /// wraps and scrolls. Give what is to stand still while the user types the
  /// range of the word that opened it.
  ///
  /// ```dart
  /// showGlassPopover<void>(
  ///   context: context,
  ///   anchor: GlassAnchor.text(noteFocus, range: mention),
  ///   modal: false,
  ///   takesFocus: false,
  ///   builder: (context) => const People(),
  /// )
  /// ```
  const factory GlassAnchor.text(FocusNode field, {TextRange? range}) =
      _TextAnchor;

  /// Where the anchor is now, in global coordinates, or null when nothing
  /// laid out shows it: its widget left or is not laid out. In a row that a
  /// lazy list keeps alive out of view it is where the row has its place.
  ///
  /// Read it after layout, as a render object's resolve phase does
  /// (`MotionResolveHost`), or later in the frame.
  Rect? locate();
}

/// What a presentation keeps of its anchor from the call that opens it.
@internal
extension GlassAnchorInternal on GlassAnchor {
  /// The anchor with where it is now, for a presentation that opens at it in
  /// the frame its widget leaves; null when nothing laid out shows it.
  GlassAnchor? get opening {
    final at = locate();
    return at == null ? null : _OpeningAnchor(this, at: at);
  }

  /// Where a presentation that points at the anchor finds it: where it is
  /// now, or, if it left before the presentation first [found] it, where it
  /// was as the presentation was asked for ([opening]); null once it left
  /// later, so the presentation stays.
  Rect? whereabouts({required bool found}) =>
      locate() ??
      switch (this) {
        _OpeningAnchor(:final at) when !found => at,
        _ => null,
      };

  /// Has the lazy lists that the anchor's widget is in keep its rows until
  /// [until] is notified or the widget leaves by itself.
  ///
  /// Not for a [GlassAnchor.source], which does not say what widget shows it.
  void keepAlive(KeepAliveHandle until) => KeepAliveNotification(
    until,
  ).dispatch(_shownBy);

  BuildContext? get _shownBy => switch (this) {
    _OpeningAnchor(:final anchor) => anchor._shownBy,
    _ContextAnchor(:final context) => context.mounted ? context : null,
    _TextAnchor(:final field) => editableTextOf(field)?.context,
    _RectAnchor() || _SourceAnchor() => null,
  };
}

final class const _OpeningAnchor(
  final GlassAnchor anchor, {
  required final Rect at,
}) extends GlassAnchor {
  this : super._();

  @override
  Rect? locate() => anchor.locate();

  @override
  bool operator ==(Object other) =>
      other is _OpeningAnchor && other.anchor == anchor && other.at == at;

  @override
  int get hashCode => Object.hash(anchor, at);

  @override
  String toString() => '$anchor';
}

final class const _ContextAnchor(
  final BuildContext context, {
  final Rect? rect,
}) extends GlassAnchor {
  this : super._();

  @override
  Rect? locate() {
    if (!context.mounted) return null;
    // In the frame its widget leaves, the element is no longer active and
    // `findRenderObject` asserts; its render object is detached by then.
    final box = (context as Element).renderObject;
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return placeOnScreen(box, rect ?? Offset.zero & box.size);
  }

  @override
  bool operator ==(Object other) =>
      other is _ContextAnchor &&
      identical(other.context, context) &&
      other.rect == rect;

  @override
  int get hashCode => Object.hash(identityHashCode(context), rect);

  @override
  String toString() =>
      'GlassAnchor.context('
      '${context.mounted ? context.widget.toStringShort() : 'a widget gone'}, '
      '$rect)';
}

final class const _RectAnchor(final Rect rect) extends GlassAnchor {
  this : super._();

  @override
  Rect? locate() => rect;

  @override
  bool operator ==(Object other) => other is _RectAnchor && other.rect == rect;

  @override
  int get hashCode => rect.hashCode;

  @override
  String toString() => 'GlassAnchor.rect($rect)';
}

final class const _SourceAnchor(final MotionSource source) extends GlassAnchor {
  this : super._();

  @override
  Rect? locate() => source.geometry?.rect;

  @override
  bool operator ==(Object other) =>
      other is _SourceAnchor && identical(other.source, source);

  @override
  int get hashCode => identityHashCode(source);

  @override
  String toString() => 'GlassAnchor.source($source)';
}

final class const _TextAnchor(
  final FocusNode field, {
  final TextRange? range,
}) extends GlassAnchor {
  this : super._();

  @override
  Rect? locate() {
    final text = editableTextOf(field);
    final rect = text == null ? null : rectOfText(text, range);
    return rect == null ? null : placeOnScreen(text!.renderEditable, rect);
  }

  @override
  bool operator ==(Object other) =>
      other is _TextAnchor &&
      identical(other.field, field) &&
      other.range == range;

  @override
  int get hashCode => Object.hash(identityHashCode(field), range);

  @override
  String toString() => range == null
      ? 'GlassAnchor.text(the caret)'
      : 'GlassAnchor.text($range)';
}
