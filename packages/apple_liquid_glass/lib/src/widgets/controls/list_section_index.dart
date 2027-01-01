import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/src/foundation/direction.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:apple_liquid_glass/src/raw/section_index.dart';
import 'package:apple_liquid_glass/src/surfaces/highlight.dart';
import 'package:apple_liquid_glass/src/widgets/controls/list.dart';
import 'package:apple_liquid_glass/src/widgets/controls/list_style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/raw.dart'
    show
        GlassSectionIndexBuilder,
        GlassSectionIndexDetails,
        GlassSectionIndexTarget,
        GlassSectionIndexTitleBuilder,
        GlassSectionIndexTitleDetails;

part 'package:apple_liquid_glass/src/widgets/controls/list_section_index.style.g.dart';

/// The look of a [GlassSectionIndex]; a null field leaves it to the theme's
/// style, then the default.
///
/// UIKit: `UITableView`'s `sectionIndexColor`, `sectionIndexBackgroundColor`
/// and `sectionIndexTrackingBackgroundColor`.
///
/// See also:
///
///  * [GlassSectionIndex], the index it styles, and
///    [GlassSectionIndex.styleFrom], which builds one from plain values.
///  * [GlassThemeData.styles], where a theme keeps one.
@immutable
final class const GlassSectionIndexStyle({
  /// The titles' color (UIKit `sectionIndexColor`); the theme's tint by
  /// default.
  final Color? foregroundColor,

  /// What fills the strip behind the titles, by state: at rest (UIKit
  /// `sectionIndexBackgroundColor`) and pressed while a finger is on it
  /// (`sectionIndexTrackingBackgroundColor`); nothing by default.
  ///
  /// Measured on the iOS 27.2 simulator: UIKit fills the whole strip, square
  /// (list API passport, "Index glyphs and scrubbing").
  final WidgetStateProperty<Color?>? backgroundColor,

  /// The titles' text: 11 points, semibold, by default, at every text size.
  ///
  /// Its color does nothing: [foregroundColor] colors the titles.
  final TextStyle? textStyle,

  /// The ring inside the strip focused from the keyboard; null derives it
  /// from [foregroundColor], and a transparent color draws none.
  final Color? focusColor,

  /// What a mouse over the strip fills it with; null for none, as UIKit's
  /// index draws nothing behind its titles by default.
  final Color? hoverColor,

  /// Builds each title in place of its text in [textStyle] and
  /// [foregroundColor], such as a symbol for the favorites.
  ///
  /// The titles keep their places, the touch and what screen readers hear, so a
  /// title taller than their pitch, 13.79 points, runs over the next. Null
  /// leaves it to the theme's builder, then the text.
  final GlassSectionIndexTitleBuilder? titleBuilder,

  /// Builds what stands under the titles in place of [backgroundColor], as wide
  /// and as tall as the strip; it runs again as a finger comes and goes
  /// ([GlassSectionIndexDetails.states]).
  ///
  /// The focus ring stays over it. Null leaves it to the theme's builder, then
  /// the fill.
  final GlassSectionIndexBuilder? backgroundBuilder,
}) extends GlassStyle<GlassSectionIndexStyle> with _$GlassSectionIndexStyle {
  /// Creates a style.
  this;
}

/// A strip of section titles along a list's trailing edge that a finger
/// taps or slides along to jump between sections.
///
/// UIKit: a table's `sectionIndexTitles(for:)`, a collection view list's
/// `indexTitles(for:)`. SwiftUI: `sectionIndexLabel(_:)` and
/// `listSectionIndexVisibility(_:)`. Flutter: none.
///
/// ```dart
/// GlassSectionIndex(
///   titles: letters,
///   child: CustomScrollView(
///     slivers: [
///       for (final letter in letters)
///         GlassSliverListSection(
///           layout: GlassListLayout.plain,
///           header: Text(letter),
///           itemCount: contacts[letter]!.length,
///           itemBuilder: (context, i) => GlassListRow(
///             title: Text(contacts[letter]![i]),
///           ),
///         ),
///     ],
///   ),
/// )
/// ```
///
/// The strip stands over [child] at the trailing edge of the safe area, from
/// its top to its bottom, its titles 11 point semibold in the theme's tint,
/// 13.79 points apart around its middle, with no background, unless the
/// [style] or the theme's says otherwise. It is 15 points wide beside the
/// sections of a layout without them and 18.33 beside inset grouped
/// cards, as the sections in [child] say, or [layout]. [child] sees its
/// trailing padding grown by what of that width the cards' margin does not
/// already leave, so inset grouped cards narrow beside the strip, and plain and
/// grouped rows run under it with their content beside it, as UIKit's do.
///
/// A touch picks the title under it at once and a slide picks every title it
/// passes, each with the selection haptic: the index jumps to the section
/// [sectionForTitle] names, at once, putting its header at the top of the
/// safe area as UIKit does, and [onSelected] hears the title's index. The
/// sections are the `GlassSliverListSection`s, and an app's own
/// [GlassSectionIndexTarget]s, below the index; a lazy list's sections not
/// built yet land exactly too. Above the first title the finger keeps the
/// first, below the last the last; past the strip's ends it picks nothing
/// until it comes back, and lifting picks nothing more. Its touch, keys and
/// semantics are [RawGlassSectionIndex]'s.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the strip, its glyphs, the
/// titles 13.79 apart, the jump (list API passport, "Section index" and "Index
/// glyphs and scrubbing") and the 18.33 point strip beside an inset grouped
/// table's cards (diffable API passport, the table's section index). Fitted to
/// the iOS 27.2 simulator's touches: the letters picked 13.56 apart around the
/// same middle (list API passport, "Index glyphs and scrubbing"). Not
/// measured: the strip inside the safe area's trailing side in landscape. A
/// list longer than the strip is cut off, where UIKit drops titles.
///
/// See also:
///
///  * [GlassSectionIndexStyle], its look.
///  * [RawGlassSectionIndex], its core, in `raw.dart`.
///  * `GlassListSection` and `GlassSliverListSection`, the sections it jumps
///    between.
///  * `Scrollbar`, Flutter's way to scroll a long list.
class const GlassSectionIndex({
  /// The titles, one per section, in the list's order.
  required final List<String> titles,

  /// The list.
  required final Widget child,

  /// Called with the index of the title a touch picks, or null.
  final ValueChanged<int>? onSelected,

  /// The section a title jumps to, by the title's index; null jumps to the
  /// section of the same index.
  final int Function(int index)? sectionForTitle,

  /// The layout of the list's sections, which sets the strip's width and how
  /// far the sections end from the list's trailing edge; null for the one the
  /// `GlassListSection`s and `GlassSliverListSection`s in [child] have.
  ///
  /// Slivers of an app's own say none: give the layout they look like.
  final GlassListLayout? layout,

  /// The look, over the theme's and the index's defaults.
  final GlassSectionIndexStyle? style,

  /// Where the index publishes its states, or null for its own.
  final WidgetStatesController? statesController,

  /// The index's focus node, or null for its own.
  final FocusNode? focusNode,

  /// What a screen reader calls the index, or null for
  /// [GlassLocalizations.sectionIndexLabel].
  final String? semanticLabel,
  super.key,
}) extends StatefulWidget {
  /// Shows [titles] beside [child].
  this;

  /// A style from plain values: [pressedBackgroundColor] fills the strip while
  /// a finger is on it, [backgroundColor] otherwise, and there too where no
  /// pressed color is given; a null value keeps the default.
  static GlassSectionIndexStyle styleFrom({
    Color? foregroundColor,
    Color? backgroundColor,
    Color? pressedBackgroundColor,
    TextStyle? textStyle,
    Color? focusColor,
    Color? hoverColor,
    GlassSectionIndexTitleBuilder? titleBuilder,
    GlassSectionIndexBuilder? backgroundBuilder,
  }) => GlassSectionIndexStyle(
    foregroundColor: foregroundColor,
    backgroundColor: backgroundColor == null && pressedBackgroundColor == null
        ? null
        : WidgetStateMapper<Color?>({
            WidgetState.pressed: pressedBackgroundColor ?? backgroundColor,
            WidgetState.any: backgroundColor,
          }),
    textStyle: textStyle,
    focusColor: focusColor,
    hoverColor: hoverColor,
    titleBuilder: titleBuilder,
    backgroundBuilder: backgroundBuilder,
  );

  /// UIKit's index font, SF semibold 11, its own at every text size (list
  /// API passport, "Index glyphs and scrubbing").
  static const _text = TextStyle(fontSize: 11, fontWeight: FontWeight.w600);

  static GlassSectionIndexStyle _defaults(BuildContext context) =>
      GlassSectionIndexStyle(
        foregroundColor: GlassTheme.tintOf(context),
        textStyle: _text,
      );

  // UIKit's inset grouped cards end at the strip, 18.33 from the edge, not
  // 18.33 past their margin (diffable API passport, the table's index).
  static double _insetOf(GlassListLayout layout, double margin) =>
      math.max(0, _metricsOf(layout).width - margin);

  static GlassSectionIndexMetrics _metricsOf(GlassListLayout layout) =>
      layout == GlassListLayout.insetGrouped
      ? GlassSectionIndexMetrics.insetGrouped
      : GlassSectionIndexMetrics.plain;

  @override
  State<GlassSectionIndex> createState() => _GlassSectionIndexState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IterableProperty<String>('titles', titles))
      ..add(ObjectFlagProperty<ValueChanged<int>>.has('onSelected', onSelected))
      ..add(
        ObjectFlagProperty<int Function(int)>.has(
          'sectionForTitle',
          sectionForTitle,
        ),
      )
      ..add(
        EnumProperty<GlassListLayout>(
          'layout',
          layout,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassSectionIndexStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      )
      ..add(StringProperty('semanticLabel', semanticLabel, defaultValue: null));
    properties
      ..add(
        DiagnosticsProperty<WidgetStatesController>(
          'statesController',
          statesController,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<FocusNode>(
          'focusNode',
          focusNode,
          defaultValue: null,
        ),
      );
  }
}

// One title builder per look: a build with an equal look then builds no
// title.
class _GlassSectionIndexState() extends State<GlassSectionIndex> {
  (TextStyle, GlassTextScale)? _titleLook;
  GlassSectionIndexTitleBuilder? _title;
  (
    GlassSectionIndexBuilder?,
    WidgetStateProperty<Color?>?,
    Color?,
    Color?,
    Color,
  )?
  _backgroundLook;
  GlassSectionIndexBuilder? _background;

  // The layout of the sections below, or null before one was built; and the
  // one the index stands beside, which follows after the frame.
  GlassListLayout? _told;
  GlassListLayout? _followed;
  bool _settles = false;

  void _tell(GlassListLayout layout) {
    _told = layout;
    if (_settles || widget.layout != null || layout == _followed) return;
    _settles = true;
    // After the frame: a section tells as it builds below the index, and has
    // its own place in this frame already.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _settles = false;
      if (mounted && _told != _followed) setState(() => _followed = _told);
    });
  }

  @override
  Widget build(BuildContext context) {
    final look = GlassTheme.resolveStyle(
      context,
      widget.style,
      GlassSectionIndex._defaults(context),
    );
    final backgroundBuilder = look.backgroundBuilder;
    final scale = GlassTextScale.fixed(context).inRow;
    final style = scale
        .resolve(
          look.textStyle!.copyWith(
            color: GlassDynamicColor.resolve(look.foregroundColor!, context),
          ),
        )
        .alone;
    if (_titleLook != (style, scale)) {
      _titleLook = (style, scale);
      _title = (context, details) => Text(
        details.title,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.visible,
        textScaler: scale.scaler,
        textHeightBehavior: scale.lineBehavior,
        style: style,
      );
    }
    final fill = look.backgroundColor;
    final background = (
      backgroundBuilder,
      fill,
      look.focusColor,
      look.hoverColor,
      look.foregroundColor!,
    );
    if (background != _backgroundLook) {
      _backgroundLook = background;
      final (_, _, focusColor, hoverColor, tint) = background;
      _background = (context, details) => GlassHighlightPaint.held(
        heldStates: details.states,
        focusColor: focusColor,
        hoverColor: hoverColor ?? GlassHighlightsInternal.noHover,
        tint: tint,
        inside: true,
        child: switch (fill?.resolve(details.states)) {
          _ when backgroundBuilder != null => backgroundBuilder(
            context,
            details,
          ),
          final color? => ColoredBox(
            color: GlassDynamicColor.resolve(color, context),
          ),
          null => const SizedBox.expand(),
        },
      );
    }
    final layout = widget.layout ?? _followed;
    // Until a section has said its layout the padding is the least one, that of
    // a sidebar: a section adds what it lacks, and none could take back a
    // padding a SliverSafeArea has spent. It is never 0 then: the least double
    // moves nothing, and a section sees by it whether a safe area spent it.
    final margin =
        GlassTheme.styleOf<GlassListStyle>(context)?.sectionMargin ??
        GlassListSection.margin;
    final inset = switch (layout) {
      null => math.max(
        GlassSectionIndex._insetOf(GlassListLayout.sidebar, margin),
        double.minPositive,
      ),
      GlassListLayout.insetGrouped ||
      GlassListLayout.sidebar => GlassSectionIndex._insetOf(layout, margin),
      GlassListLayout.grouped ||
      GlassListLayout.plain => GlassSectionIndex._insetOf(layout, 0),
    };
    return RawGlassSectionIndex(
      titles: widget.titles,
      onSelected: widget.onSelected,
      sectionForTitle: widget.sectionForTitle,
      metrics: GlassSectionIndex._metricsOf(layout ?? GlassListLayout.plain),
      inset: inset,
      statesController: widget.statesController,
      focusNode: widget.focusNode,
      semanticLabel: widget.semanticLabel,
      titleBuilder: look.titleBuilder ?? _title,
      backgroundBuilder: _background,
      child: SectionIndexRoom(
        inset: inset,
        tell: _tell,
        child: widget.child,
      ),
    );
  }
}

/// What a [GlassSectionIndex] leaves the sections of its list, which tell it
/// their layout.
@internal
class const SectionIndexRoom({
  /// How far the index has grown the trailing padding.
  required final double inset,

  /// Hears the layout of a section as it builds.
  required final void Function(GlassListLayout layout) tell,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Makes room for an index beside [child].
  this;

  /// How far a section of [layout], its card [margin] in from the padding, ends
  /// before that margin to clear the index above [context], 0 without one, and
  /// whether a safe area around the section has spent the index's [inset].
  static ({double lacking, bool spent}) of(
    BuildContext context, {
    required GlassListLayout layout,
    required double margin,
  }) {
    final room = context.dependOnInheritedWidgetOfExactType<SectionIndexRoom>();
    if (room == null) return (lacking: 0, spent: false);
    room.tell(layout);
    final padding = MediaQuery.paddingOf(context);
    final end = context.isRightToLeft ? padding.left : padding.right;
    return (
      lacking: math.max(
        0,
        GlassSectionIndex._insetOf(layout, margin) - room.inset,
      ),
      spent: end < room.inset,
    );
  }

  @override
  bool updateShouldNotify(SectionIndexRoom oldWidget) =>
      inset != oldWidget.inset;
}
