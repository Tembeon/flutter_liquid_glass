import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/src/foundation/ambient.dart';
import 'package:apple_liquid_glass/src/foundation/misuse.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/widgets/controls/button.dart';
import 'package:apple_liquid_glass/src/widgets/controls/button_style.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_entries.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/presentations/pop_up_button.style.g.dart';

/// Builds the button of a [GlassPopUpButton] from [details]: its label and
/// what opens the menu.
typedef GlassPopUpButtonBuilder = Widget Function(
  BuildContext context,
  GlassPopUpButtonDetails details,
);

/// What a [GlassPopUpButtonBuilder] builds the button from.
///
/// See also:
///
///  * [GlassPopUpButtonStyle.builder], which gets them.
///  * [GlassPopUpButton], which fills them in.
@immutable
final class const GlassPopUpButtonDetails({
  /// Opens the menu, or null while the button is disabled.
  required final VoidCallback? onPressed,

  /// The chosen value's title with the pop-up chevrons after it, in the text
  /// style of the button around it.
  required final Widget label,

  /// The chosen value's title by itself, for a label of the app's own, which
  /// may keep the chevrons ([GlassPopUpButtonChevrons]); empty while no option
  /// of the menu has the value.
  required final String title,

  /// The look the button draws with: its own style over the theme's.
  required final GlassPopUpButtonStyle style,

  /// The pop-up's [GlassPopUpButton.statesController], for the button to
  /// take.
  final WidgetStatesController? statesController,

  /// The pop-up's [GlassPopUpButton.focusNode], for the button to take.
  final FocusNode? focusNode,
}) {
  /// Describes a button showing [label] that [onPressed] opens.
  this;
}

/// The look of a [GlassPopUpButton]; a null field leaves it to the theme's
/// style, then the default.
///
/// ```dart
/// GlassPopUpButtonStyle(
///   builder: (context, details) => GlassButton.gray(
///     onPressed: details.onPressed,
///     statesController: details.statesController,
///     focusNode: details.focusNode,
///     child: details.label,
///   ),
/// )
/// ```
///
/// See also:
///
///  * [GlassPopUpButton], which wears it.
///  * [GlassMenuStyle], the look of every menu, which [menuStyle] goes over.
@immutable
final class const GlassPopUpButtonStyle({
  /// The look of the default button, over the theme's [GlassButtonStyle].
  ///
  /// A button of [builder]'s takes a style of its own.
  final GlassButtonStyle? buttonStyle,

  /// The look of the menu the button opens, over the theme's [GlassMenuStyle].
  final GlassMenuStyle? menuStyle,

  /// Builds the button in place of a [GlassButton] around
  /// [GlassPopUpButtonDetails.label], which it may keep: one of iOS's other
  /// buttons, such as [GlassButton.gray], or a control of the app's own.
  ///
  /// It runs as the pop-up button builds. What it returns opens the menu with
  /// [GlassPopUpButtonDetails.onPressed]; the menu grows out of it. A label of
  /// its own keeps [GlassPopUpButtonChevrons] beside the title.
  ///
  /// Null leaves it to the theme's builder, then the default.
  final GlassPopUpButtonBuilder? builder,
}) extends GlassStyle<GlassPopUpButtonStyle> with _$GlassPopUpButtonStyle {
  /// Creates a style.
  this;
}

/// A button that shows its chosen value and opens a menu of the others.
///
/// UIKit: `UIButton` with a `menu`, `showsMenuAsPrimaryAction` and
/// `changesSelectionAsPrimaryAction`. SwiftUI: `Picker` in the `.menu`
/// style. Flutter: `DropdownButton`.
///
/// ```dart
/// GlassPopUpButton<String>(
///   value: sort,
///   menuChildren: const [
///     GlassPopUpItem(value: 'name', title: 'Name'),
///     GlassPopUpItem(value: 'date', title: 'Date'),
///     GlassSubmenu(
///       title: 'More',
///       children: [GlassPopUpItem(value: 'size', title: 'Size')],
///     ),
///   ],
///   onChanged: (value) => setState(() => sort = value),
///   style: GlassPopUpButtonStyle(
///     builder: (context, details) => GlassButton.gray(
///       onPressed: details.onPressed,
///       statesController: details.statesController,
///       focusNode: details.focusNode,
///       child: details.label,
///     ),
///   ),
/// )
/// ```
///
/// The menu is any menu of [menuChildren]: its [GlassPopUpItem]s stand for
/// values of [T], at the top or in sections, submenus and deferred groups,
/// beside any other entry. The button shows the title of the first option
/// holding [value], on as many lines as it takes, and, 4 points after it,
/// UIKit's up and down chevrons, 12.33 by 14.67 beside text of 17 points and
/// larger with it: two strokes 8.67 wide, 5 tall, in the label's color. An
/// option inside a [GlassMenuDeferred] gives its title
/// once the menu has loaded it; until then the label is empty. The button keeps
/// that answer under the group's [GlassMenuDeferred.cacheKey], as the menu's
/// cache does, so a group whose `load` is a closure made in every build needs
/// an `id` for the label to outlast the next build. A tap opens a
/// [GlassMenuAnchor] menu with the option of [value] checked, and an option
/// chosen calls [onChanged]. The button is a glass [GlassButton], or what
/// [GlassPopUpButtonStyle.builder] gives: the sample above builds UIKit's gray
/// one. A null [onChanged] disables it.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the chevrons' box, ink and
/// place, on gray and glass pop-up buttons (button passport, "Pop-up
/// chevrons"); on the iOS 27.3 simulator: the lines of a long title and the
/// chevrons' box beside text of 17, 23, 28 and 53 points. NEAR: the box
/// beside other sizes, and the ink in a larger one, which grows with it.
///
/// See also:
///
///  * [GlassMenuAnchor], which opens its menu.
///  * [GlassMenuSelection], what the anchor is given to check and report
///    the options.
///  * `GlassPicker`, wheels that pick a value in place.
///  * `DropdownButton`, Flutter's button with a menu of values.
class const GlassPopUpButton<T>({
  /// The chosen value; the option that holds it shows on the button.
  required final T value,

  /// The menu's entries, among them [GlassPopUpItem]s of [T].
  required final List<GlassMenuEntry> menuChildren,

  /// Called with the value of an option chosen from the menu; null disables
  /// the button.
  required final ValueChanged<T>? onChanged,

  /// The look of the button and of its menu, over the theme's.
  final GlassPopUpButtonStyle? style,

  /// The order of the menu's entries when opening upward or downward.
  final GlassMenuOrder menuOrder = GlassMenuOrder.automatic,

  /// Opens and closes the button's menu from code, or null.
  final GlassMenuController? controller,

  /// Called when the menu starts to show.
  final VoidCallback? onOpen,

  /// Called when the menu has gone.
  final VoidCallback? onClose,

  /// What the menu is called for screen readers; null takes the button's
  /// own `semanticLabel`, or `GlassLocalizations.menuLabel` where it has none.
  final String? semanticLabel,

  /// The states of the button, which [GlassPopUpButtonStyle.builder] is given
  /// to hand to its control; the default [GlassButton] takes it. The app's to
  /// dispose.
  final WidgetStatesController? statesController,

  /// The focus node of the button, which [GlassPopUpButtonStyle.builder] is
  /// given to hand to its control; the default [GlassButton] takes it. The
  /// app's to dispose.
  final FocusNode? focusNode,
  super.key,
}) extends StatefulWidget {
  /// Creates a pop-up button showing the option of [value].
  this;

  @override
  State<GlassPopUpButton<T>> createState() => _GlassPopUpButtonState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<T>('value', value))
      ..add(IterableProperty<GlassMenuEntry>('menuChildren', menuChildren))
      ..add(ObjectFlagProperty<ValueChanged<T>>.has('onChanged', onChanged))
      ..add(
        DiagnosticsProperty<GlassPopUpButtonStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      )
      ..add(
        EnumProperty<GlassMenuOrder>(
          'menuOrder',
          menuOrder,
          defaultValue: GlassMenuOrder.automatic,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassMenuController>(
          'controller',
          controller,
          defaultValue: null,
        ),
      )
      ..add(ObjectFlagProperty<VoidCallback>.has('onOpen', onOpen))
      ..add(ObjectFlagProperty<VoidCallback>.has('onClose', onClose))
      ..add(StringProperty('semanticLabel', semanticLabel, defaultValue: null))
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

class _GlassPopUpButtonState<T>() extends State<GlassPopUpButton<T>> {
  // What the menu's deferred groups answered, by their cache keys.
  final _loaded = <Object, List<GlassMenuEntry>>{};

  // The menu's entries, each deferred group wrapped to keep its answer.
  late List<GlassMenuEntry> _entries = _kept(widget.menuChildren);

  @override
  void didUpdateWidget(GlassPopUpButton<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.menuChildren, widget.menuChildren)) {
      _entries = _kept(widget.menuChildren);
    }
  }

  static bool _defers(GlassMenuEntry entry) => switch (entry) {
    GlassMenuDeferred() => true,
    GlassMenuSection(:final children) ||
    GlassSubmenu(:final children) => children.any(_defers),
    _ => false,
  };

  List<GlassMenuEntry> _kept(List<GlassMenuEntry> entries) {
    if (!entries.any(_defers)) return entries;
    return [
      for (final entry in entries)
        switch (entry) {
          GlassMenuDeferred() => GlassMenuDeferred(
            () => _load(entry),
            cache: entry.cache,
            id: entry.cacheKey,
            loadingTitle: entry.loadingTitle,
          ),
          GlassMenuSection(:final children) when children.any(_defers) =>
            GlassMenuSection(
              title: entry.title,
              singleSelection: entry.singleSelection,
              elementSize: entry.elementSize,
              palette: entry.palette,
              maxTitleLines: entry.maxTitleLines,
              children: _kept(children),
            ),
          GlassSubmenu(:final children) when children.any(_defers) =>
            GlassSubmenu(
              title: entry.title,
              subtitle: entry.subtitle,
              icon: entry.icon,
              destructive: entry.destructive,
              enabled: entry.enabled,
              hidden: entry.hidden,
              children: _kept(children),
            ),
          _ => entry,
        },
    ];
  }

  Future<List<GlassMenuEntry>> _load(GlassMenuDeferred deferred) async {
    final answer = await deferred.load();
    if (mounted) setState(() => _loaded[deferred.cacheKey] = answer);
    return _kept(answer);
  }

  String? _titleIn(List<GlassMenuEntry> entries) {
    for (final entry in entries) {
      final title = switch (entry) {
        GlassPopUpItem<Object?>(:final value, :final title)
            when value == widget.value =>
          title,
        GlassMenuSection(:final children) ||
        GlassSubmenu(:final children) => _titleIn(children),
        GlassMenuDeferred(:final cacheKey) => switch (_loaded[cacheKey]) {
          final answer? => _titleIn(answer),
          null => null,
        },
        _ => null,
      };
      if (title != null) return title;
    }
    return null;
  }

  void _debugTellNoTitle() {
    final value = widget.value;
    if (value == null || _entries.any(_defers)) return;
    debugTellNoneHas(
      context,
      value,
      values: _valuesIn(_entries),
      control: 'GlassPopUpButton<$T>',
      whose: 'options',
      shown: 'title',
    );
  }

  static Iterable<Object?> _valuesIn(List<GlassMenuEntry> entries) => [
    for (final entry in entries)
      ...switch (entry) {
        GlassPopUpItem<Object?>(:final value) => [value],
        GlassMenuSection(:final children) ||
        GlassSubmenu(:final children) => _valuesIn(children),
        _ => const [],
      },
  ];

  void _report(T value) => tellApp(() => widget.onChanged?.call(value));

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onChanged != null;
    final title = _titleIn(_entries);
    if (kDebugMode && title == null) _debugTellNoTitle();
    final look =
        GlassTheme.givenStyle(context, widget.style) ??
        const GlassPopUpButtonStyle();
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            title ?? '',
            textWidthBasis: TextWidthBasis.longestLine,
          ),
        ),
        const SizedBox(width: _chevronGap),
        const GlassPopUpButtonChevrons(),
      ],
    );
    return GlassMenuAnchor(
      controller: widget.controller,
      style: look.menuStyle,
      menuOrder: widget.menuOrder,
      semanticLabel: widget.semanticLabel,
      onOpen: widget.onOpen,
      onClose: widget.onClose,
      enabled: enabled,
      selection: GlassMenuSelection<T>(
        value: widget.value,
        onChanged: enabled ? _report : null,
      ),
      menuChildren: _entries,
      builder: (context, controller, _) {
        final details = GlassPopUpButtonDetails(
          onPressed: enabled ? controller.open : null,
          label: label,
          title: title ?? '',
          style: look,
          statesController: widget.statesController,
          focusNode: widget.focusNode,
        );
        return look.builder?.call(context, details) ??
            GlassButton(
              onPressed: details.onPressed,
              style: look.buttonStyle,
              statesController: details.statesController,
              focusNode: details.focusNode,
              child: label,
            );
      },
    );
  }
}

// Between the title of a pop-up button and its chevrons.
const double _chevronGap = 4;

/// The chevrons of a pop-up button, a part a [GlassPopUpButtonStyle.builder]
/// may keep beside a label of its own: one points up and one down, in the
/// color of the text beside them and as large with it.
///
/// UIKit: `chevron.up.chevron.down`. Beside text of 17 points two chevrons
/// 8.67 wide and 5 tall in a 12.33 by 14.67 box, 1.67 in from its leading side,
/// the upper from 1 point down, the lower from 8.67 (screenshot of the iOS 27.2
/// simulator at 3x). The pop-up button sets them 4 points after its title.
///
/// See also:
///
///  * [GlassPopUpButtonDetails.label], the title with them.
class const GlassPopUpButtonChevrons({super.key}) extends StatelessWidget {
  /// Creates the chevrons beside the ambient text.
  this;

  static const Size _size = Size(12.33, 14.67);

  // The box beside text of each size, as `_sizeBeside` says.
  static const List<(double, Size)> _boxes = [
    (17, _size),
    (23, Size(16.67, 20.67)),
    (28, Size(19.67, 25)),
    (53, Size(38, 47)),
  ];

  // The box beside text drawn [text] points tall.
  //
  // Measured on the iOS 27.3 simulator at the default text size, the largest
  // standard one and the first and the fifth accessibility ones. NEAR: on a
  // line between two of them, and in proportion to the text past the ends.
  static Size _sizeBeside(double text) {
    final (least, smallest) = _boxes.first;
    if (text <= least) return smallest * (text / least);
    for (var i = 1; i < _boxes.length; i++) {
      final (from, under) = _boxes[i - 1];
      final (to, over) = _boxes[i];
      if (text <= to) {
        return Size.lerp(under, over, (text - from) / (to - from))!;
      }
    }
    final (most, largest) = _boxes.last;
    return largest * (text / most);
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: _sizeBeside(
        GlassTextScale.of(context).scaler.scale(
          DefaultTextStyle.of(context).style.fontSize ??
              GlassTextRole.body.size,
        ),
      ),
      painter: _ChevronsPainter(glyphColorOf(context)),
    ),
  );
}

class _ChevronsPainter(final Color color) extends CustomPainter {
  static const double _stroke = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    const box = GlassPopUpButtonChevrons._size;
    const half = _stroke / 2;
    const left = 1.67 + half;
    const right = 1.67 + 8.67 - half;
    const middle = 1.67 + 8.67 / 2;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..scale(size.width / box.width, size.height / box.height)
      ..drawPath(
        Path()
          ..moveTo(left, 6 - half)
          ..lineTo(middle, 1 + half)
          ..lineTo(right, 6 - half),
        paint,
      )
      ..drawPath(
        Path()
          ..moveTo(left, 8.67 + half)
          ..lineTo(middle, 13.67 - half)
          ..lineTo(right, 8.67 + half),
        paint,
      );
  }

  @override
  bool shouldRepaint(_ChevronsPainter oldDelegate) =>
      oldDelegate.color != color;
}
