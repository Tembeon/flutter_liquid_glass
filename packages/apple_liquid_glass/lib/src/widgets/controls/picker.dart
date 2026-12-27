import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:apple_liquid_glass/src/widgets/controls/wheel_frame.dart';
import 'package:apple_liquid_glass/src/widgets/controls/wheel_look.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/controls/picker.style.g.dart';

/// Builds the band behind the selected rows of a picker's wheels.
typedef GlassPickerBandBuilder = Widget Function(
  BuildContext context,
  GlassPickerBandDetails details,
);

/// What a [GlassPickerBandBuilder] builds a picker's band from.
///
/// The builder is given the band's box: across all the wheels, less a margin
/// at either side, and two points taller than a row. The rows draw over it.
///
/// See also:
///
///  * [GlassPickerStyle.bandBuilder], which takes it.
@immutable
final class const GlassPickerBandDetails({
  /// The capsule the picker draws by default, in
  /// [GlassPickerStyle.bandColor].
  required final Widget child,
}) {
  /// Describes a band.
  this;
}

/// The look of [GlassPicker]s; a null field leaves it to the theme's style,
/// then the default.
///
/// See also:
///
///  * [GlassPicker], which it styles.
///  * `GlassDatePickerStyle.wheels`, which styles the date pickers' wheels
///    over it.
@immutable
final class const GlassPickerStyle({
  /// The capsule behind the selected rows; quaternarySystemFill by default.
  final Color? bandColor,

  /// Builds the band in place of the capsule in [bandColor], which it may keep:
  /// two hairlines, or a frame of the app's own.
  ///
  /// The focus ring and the hover wash of a wheel stay where the wheel draws
  /// them. Null leaves it to the theme's builder, then the capsule.
  final GlassPickerBandBuilder? bandBuilder,

  /// The titles' text, over 21 points in label; the selected title draws 23.5
  /// points.
  ///
  /// Measured (picker passport, "Wheel geometry").
  final TextStyle? textStyle,

  /// The ring inside the band of a wheel focused from the keyboard; null
  /// derives it from the theme's primary color as the other controls do,
  /// and a transparent color draws none.
  final Color? focusColor,

  /// What a mouse over a wheel washes its band with; null for the
  /// controls' own wash, and a transparent color shows none.
  final Color? hoverColor,
}) extends GlassStyle<GlassPickerStyle> with _$GlassPickerStyle {
  /// Creates a style.
  this;
}

/// Package-internal members of [GlassPickerStyle].
@internal
extension GlassPickerStyleInternal on GlassPickerStyle {
  /// [style] over the theme's style over a picker's defaults at [context]:
  /// every wheel's look, a [GlassPicker]'s and the date pickers'.
  static GlassPickerStyle resolve(
    BuildContext context,
    GlassPickerStyle? style,
  ) => GlassTheme.resolveStyle(
    context,
    style,
    GlassPickerStyle(
      bandColor: GlassColors.quaternarySystemFill,
      textStyle: TextStyle(
        fontSize: WheelLook.titleSize,
        color: GlassTheme.colorsOf(context).label,
      ),
    ),
  );

  /// The colors a resolved look's wheels show the keyboard focus and the
  /// pointer over them in at [context].
  GlassHighlightLook highlightsAt(BuildContext context) =>
      GlassHighlightLook.of(
        context,
        focusColor: focusColor,
        hoverColor: hoverColor,
        tint: GlassTheme.tintOf(context),
      );
}

/// The band of [look] and the fade of a group of picker wheels ([child]): a
/// [GlassWheelFrame], with the app's own band behind it where the look builds
/// one.
@internal
Widget pickerFrame({
  required GlassPickerStyle look,
  required double bandHeight,
  required GlassWheelFade fade,
  required Widget child,
  double bandInset = 0,
}) {
  Widget framed(Color bandColor) => GlassWheelFrame(
    bandColor: bandColor,
    bandHeight: bandHeight,
    bandInset: bandInset,
    fade: fade,
    child: child,
  );
  final build = look.bandBuilder;
  if (build == null) return framed(look.bandColor!);
  return Stack(
    fit: StackFit.passthrough,
    children: [
      Positioned.fill(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: bandInset),
          child: Center(
            child: SizedBox(
              height: bandHeight,
              width: double.infinity,
              child: Builder(
                builder: (context) => build(
                  context,
                  GlassPickerBandDetails(
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: GlassDynamicColor.resolve(
                          look.bandColor!,
                          context,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      framed(const Color(0x00000000)),
    ],
  );
}

/// One wheel of a [GlassPicker]: its rows, the selected one and what turning
/// the wheel calls.
///
/// See also:
///
///  * [GlassPicker], which shows its columns side by side.
///  * [RawGlassWheel], the wheel each is drawn on.
@immutable
final class GlassPickerColumn {
  /// A wheel of [titles], the selected one magnified in the band.
  const GlassPickerColumn({
    required List<String> this.titles,
    required this.value,
    this.onChanged,
    this.looping = false,
    this.semanticLabel,
    this.statesController,
    this.focusNode,
    this.autofocus = false,
    this.scrollController,
    this.width,
  }) : _itemCount = null,
       _itemBuilder = null,
       _rowLabel = null;

  /// A wheel of `itemCount` rows that `itemBuilder` builds, each at its own
  /// size in the middle of its row, not magnified in the band; `rowLabel` names
  /// a row for screen readers.
  const GlassPickerColumn.builder({
    required int this._itemCount,
    required IndexedWidgetBuilder this._itemBuilder,
    required String Function(int row) this._rowLabel,
    required this.value,
    this.onChanged,
    this.looping = false,
    this.semanticLabel,
    this.statesController,
    this.focusNode,
    this.autofocus = false,
    this.scrollController,
    this.width,
  }) : titles = null;

  /// The rows' titles; null in a [GlassPickerColumn.builder].
  final List<String>? titles;

  final int? _itemCount;
  final IndexedWidgetBuilder? _itemBuilder;
  final String Function(int row)? _rowLabel;

  /// The selected row.
  final int value;

  /// Called with the row the wheel rests on once the user's turn ends on
  /// another row, as UIKit calls `pickerView(_:didSelectRow:inComponent:)`;
  /// null leaves the wheel still.
  ///
  /// Set the value first, then save it: a picker goes back to the old value
  /// if the app has not set the new one by the next frame.
  final ValueChanged<int>? onChanged;

  /// Whether the rows repeat past the last one.
  final bool looping;

  /// What screen readers call the wheel.
  final String? semanticLabel;

  /// Where the wheel publishes its states, or null for its own; see
  /// [RawGlassWheel.statesController].
  final WidgetStatesController? statesController;

  /// The wheel's focus node, or null for its own.
  final FocusNode? focusNode;

  /// Whether the wheel takes focus when it first appears.
  final bool autofocus;

  /// The wheel's scroll position, or null for its own; see
  /// [RawGlassWheel.scrollController].
  final FixedExtentScrollController? scrollController;

  /// The wheel's width, as UIKit's `pickerView(_:widthForComponent:)` gives
  /// it; null shares what the other wheels leave, as UIKit's wheels share
  /// a picker without it.
  final double? width;

  /// How many rows the wheel has.
  int get itemCount => titles?.length ?? _itemCount!;
}

/// An iOS picker: wheels of rows side by side, turned by a finger, behind a
/// capsule that marks the selected row of each.
///
/// UIKit: `UIPickerView`. SwiftUI: `Picker` with `.pickerStyle(.wheel)`.
/// Flutter: `CupertinoPicker`.
///
/// ```dart
/// GlassPicker(
///   columns: [
///     GlassPickerColumn(
///       titles: const ['Small', 'Medium', 'Large'],
///       value: size,
///       onChanged: (value) => setState(() => size = value),
///     ),
///   ],
/// )
/// ```
///
/// It is 216 points tall and as wide as it is let be, 320 where nothing bounds
/// it. The rows are 32 points apart on [GlassPickerCylinder]'s cylinder, 19
/// rows a turn on a radius of 97.26, seen in UIKit's perspective. The band is a
/// continuous capsule the row and 2 points tall, 9 points in from either side
/// ([GlassWheelFrame]), and the wheels share its width, 5 points apart, but for
/// a column's own [GlassPickerColumn.width]. Titles are 21 points, the selected
/// one 23.5 in the band, the others at 0.447 of their opacity and fading toward
/// the top and bottom; rows a column builds keep their own size. A column
/// without `onChanged` does not turn and looks the same, as a picker that takes
/// no touches does on iOS.
///
/// Fidelity. Measured: the cylinder, the fonts and the band (picker passport,
/// "Wheel geometry"). Measured on the iOS 27.2 simulator: the sizes, the
/// columns' gaps and the opacity (picker passport, "Geometry" and "Row height,
/// custom views, disabled"). UIKit draws the band from a second, flat table of
/// 23.5 point titles; here the wheel's middle is drawn magnified by 23.5 / 21,
/// the same title at rest, whose titles move that much faster through the band
/// while it turns.
///
/// See also:
///
///  * [RawGlassWheel], the wheel it is built on.
///  * [GlassWheelFrame], its band and fade.
///  * [GlassPickerStyle], its look.
///  * `GlassTimePicker`, the same wheels set to a time.
///  * `CupertinoPicker`, Flutter's iOS picker.
class const GlassPicker({
  /// The wheels, from the leading side.
  required final List<GlassPickerColumn> columns,

  /// The look, merged over the theme's.
  final GlassPickerStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Creates a picker of [columns].
  this;

  /// The width of a picker nothing bounds.
  static const double _defaultWidth = 320;

  static const double _inset = 9;
  static const double _gap = 5;
  static const double _fadedOpacity = 0.447;

  @override
  Widget build(BuildContext context) {
    assert(() {
      for (final (i, column) in columns.indexed) {
        final GlassPickerColumn(:itemCount, :value) = column;
        if (value >= 0 && value < itemCount) continue;
        throw FlutterError.fromParts([
          ErrorSummary(
            itemCount == 0
                ? 'Column $i of a GlassPicker has no rows.'
                : 'Column $i of a GlassPicker has the value $value, which is '
                      'none of its rows.',
          ),
          ErrorDescription(
            'A value is the place of the selected row among the rows of its '
            'column, from 0'
            '${itemCount == 0 ? '.' : ' to ${itemCount - 1} here.'}',
          ),
          ErrorHint(
            itemCount == 0
                ? 'Show the picker once its rows are there, or give the column '
                      'a row that says there are none.'
                : 'Where the rows of a column follow another column, move its '
                      'value into the new rows in the setState that changes '
                      'them.',
          ),
          context.describeElement('The picker is'),
        ]);
      }
      return true;
    }(), 'says which column is wrong');
    final look = GlassPickerStyleInternal.resolve(context, style);
    final scale = GlassTextScale.fixed(context).inRow;
    final text = scale.resolve(look.textStyle!);
    final highlights = look.highlightsAt(context);
    final cylinder = GlassPickerCylinder.of(WheelLook.height);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : _defaultWidth;
        final inner = math.max<double>(0, width - 2 * _inset);
        var given = 0.0;
        var shared = 0;
        for (final column in columns) {
          final width = column.width;
          if (width == null) {
            shared++;
          } else {
            given += width;
          }
        }
        final share = shared == 0
            ? 0.0
            : math.max<double>(
                0,
                (inner - _gap * (columns.length - 1) - given) / shared,
              );
        return SizedBox(
          width: width,
          height: WheelLook.height,
          child: pickerFrame(
            look: look,
            bandHeight: cylinder.row + 2,
            bandInset: _inset,
            fade: pickerWheelFade,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: _inset),
              child: Row(
                children: [
                  for (var i = 0; i < columns.length; i++) ...[
                    if (i > 0) const SizedBox(width: _gap),
                    SizedBox(
                      width: columns[i].width ?? share,
                      child: _wheel(
                        columns[i],
                        cylinder,
                        text,
                        scale,
                        highlights,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _wheel(
    GlassPickerColumn column,
    GlassPickerCylinder cylinder,
    TextStyle text,
    GlassTextScale scale,
    GlassHighlightLook highlights,
  ) {
    final titles = column.titles;
    return RawGlassWheel(
      itemCount: column.itemCount,
      value: column.value,
      onChanged: column.onChanged,
      looping: column.looping,
      cylinder: cylinder,
      magnification: titles == null
          ? 1
          : WheelLook.selectedTitleSize / WheelLook.titleSize,
      overAndUnderCenterOpacity: _fadedOpacity,
      rowsKey: titles == null ? null : (titles, text, scale),
      semanticLabel: column.semanticLabel,
      rowLabel: titles == null ? column._rowLabel : (row) => titles[row],
      statesController: column.statesController,
      focusNode: column.focusNode,
      autofocus: column.autofocus,
      scrollController: column.scrollController,
      selectionBuilder: (context, selection) => glassPickerHighlight(
        highlights,
        states: selection.statesListenable,
        child: const SizedBox.expand(),
      ),
      rowBuilder: (context, row) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: _inset),
        child: titles == null
            ? Center(child: column._itemBuilder!(context, row))
            // Not cut to the row: a script with tall lines keeps its middle
            // on the row's.
            : OverflowBox(
                minWidth: 0,
                minHeight: 0,
                maxHeight: double.infinity,
                child: Text(
                  titles[row],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: scale.scaler,
                  textHeightBehavior: scale.lineBehavior,
                  style: text.alone,
                ),
              ),
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IterableProperty<GlassPickerColumn>('columns', columns))
      ..add(
        DiagnosticsProperty<GlassPickerStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      );
  }
}
