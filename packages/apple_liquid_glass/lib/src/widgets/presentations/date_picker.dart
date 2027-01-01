import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show DisplayFeature;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/presentation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/direction.dart';
import 'package:apple_liquid_glass/src/foundation/media.dart';
import 'package:apple_liquid_glass/src/foundation/row_actions.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/raw/anchor.dart';
import 'package:apple_liquid_glass/src/raw/centered.dart';
import 'package:apple_liquid_glass/src/raw/control_group.dart';
import 'package:apple_liquid_glass/src/raw/date_picker_values.dart'
    show dateOnly;
import 'package:apple_liquid_glass/src/widgets/controls/date_picker.dart';
import 'package:apple_liquid_glass/src/widgets/controls/date_picker_style.dart';
import 'package:apple_liquid_glass/src/widgets/controls/wheel_look.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/presentations/date_picker_label.dart';
part 'package:apple_liquid_glass/src/widgets/presentations/date_picker_look.dart';
part 'package:apple_liquid_glass/src/widgets/presentations/date_picker_overlay.dart';

/// What a [GlassCompactDatePicker] picks.
enum GlassDatePickerMode() {
  /// A day: one label that opens a month calendar.
  date,

  /// A time of day: one label that opens the hour and minute wheels.
  time,

  /// A day and a time: a date label and a time label side by side.
  dateAndTime,
}

/// [value] floored to [interval] as [GlassCompactDatePicker.minuteInterval]
/// describes; unchanged for an interval of 1.
DateTime _floorToMinuteInterval(DateTime value, int interval) {
  if (interval < 2) return value;
  return value.copyWith(
    minute: value.minute - value.minute % interval,
    second: 0,
    millisecond: 0,
    microsecond: 0,
  );
}

/// The iOS 27 compact date picker: a label that opens its picker in an
/// overlay.
///
/// UIKit: `UIDatePicker` with `.compact`. SwiftUI: `DatePicker` with
/// `.compact`. Flutter: `showDatePicker` and `showTimePicker`.
///
/// The label is a tinted capsule showing [value]; a touch dims its text, and a
/// tap opens the overlay out of it: a [GlassDatePicker] for a date, the hour
/// and minute wheels for a time. The overlay grows out of the label's center on
/// a spring while it fades in and reveals its content from the label's side,
/// hangs below the label (above it when there is no room), and extends toward
/// the leading side. While it is open the label's text takes the accent color.
/// Choosing a day calls [onChanged] at once, a time wheel when it comes to
/// rest, and the overlay stays open; a tap outside or Escape closes it, turning
/// an overlay that still opens around. A tap on the label while the overlay
/// closes opens a new one after a shorter delay than a first open, as UIKit
/// does, while the old one finishes its close. With both labels, a tap on the
/// other label turns the open overlay into its picker.
///
/// The labels follow the text size up to AX3. With both, they stand in one
/// row, the time at its own width and the date in what is left, and the
/// time stands under the date, at the trailing side, at every accessibility
/// size, as UIKit's do. A date that does not fit shows its numeric form
/// ([GlassLocalizations.compactNumericDate]), and a label that still does
/// not fit ends in an ellipsis at its own size: the text never wraps.
///
/// In 12-hour time the wheels are the hour (1 to 12), the minute and AM/PM,
/// as UIKit lays them out; the hour wheel turning past 11 and 12 switches
/// AM and PM.
///
/// The texts come from [GlassLocalizations]. The label is a button and a
/// Tab stop; Space and Enter open it, and screen readers hear it expand. The
/// overlay is a dialog to screen readers, with a barrier that dismisses it;
/// it takes the focus at the picked day or the hour's wheel, and the focus
/// returns to the label when it closes. Focused from the keyboard, the label
/// draws Flutter's Cupertino focus ring, and a mouse over it washes it as a
/// glass body's hover does (an approximation, not measured). A disabled picker
/// draws its labels as text without their capsules and does not open.
///
/// Fidelity. Fitted to iPhone 16 Pro frames: the springs and delays of the
/// overlay (date picker passport, "Overlay"). NEAR: the content fades inside
/// the overlay's clip, so the clip's anti-aliased edge row differs by up to 23
/// of 255 in the first frames of the opening. NEAR: a label dims under the
/// finger through the alpha of its text color instead of an opacity layer, one
/// rounding instead of two, at most 1 of 255 per channel, except where the
/// anti-aliased edges of two glyphs share a pixel, which a layer would cover
/// once and the color covers twice.
///
/// See also:
///
///  * [GlassDatePicker], the calendar it opens.
///  * [GlassTimePicker], the wheels of a time.
///  * [GlassCountDownPicker], a picker of a duration.
class const GlassCompactDatePicker({
  /// The picked moment.
  required final DateTime value,

  /// Called with the new moment when the user picks one; null disables
  /// the picker.
  ///
  /// Set the value first, then save it: a picker goes back to the old value
  /// if the app has not set the new one by the next frame.
  required final ValueChanged<DateTime>? onChanged,

  /// What the picker picks.
  final GlassDatePickerMode mode = GlassDatePickerMode.date,

  /// The colors, over the theme's and the picker's defaults.
  final GlassDatePickerStyle? style,

  /// The step of the minute wheel in minutes, a divisor of 60 from 1 to 30
  /// (UIKit `minuteInterval`).
  ///
  /// As UIKit's `roundsToMinuteInterval` does, a time between two multiples is
  /// rounded DOWN to the earlier one with its seconds dropped, in the label and
  /// on the wheel alike, and the picker reports only such times, or a bound
  /// that lies between two.
  ///
  /// Measured on the iOS 27.2 simulator (date picker passport, "Count-down
  /// layout, rounding off").
  final int minuteInterval = 1,

  /// Whether a time between two multiples of [minuteInterval] shows floored in
  /// the label (UIKit `roundsToMinuteInterval`, true by default).
  ///
  /// False shows it as it is; the wheels still stand on the earlier multiple
  /// and a turn reports multiples, as UIKit's wheels show 12:00 for 12:07 with
  /// an interval of 15 while `date` keeps 12:07.
  ///
  /// Measured on the iOS 27.2 simulator (date picker passport, "Count-down
  /// layout, rounding off").
  final bool roundsToMinuteInterval = true,

  /// The earliest moment that can be picked; null for no limit.
  ///
  /// The calendar disables earlier days and the time wheels honor the time on
  /// the boundary day. Later than [maximumDate], both are ignored, as UIKit
  /// ignores them.
  final DateTime? minimumDate,

  /// The latest moment that can be picked; null for no limit.
  ///
  /// The time wheels honor its time on the boundary day.
  final DateTime? maximumDate,

  /// Whether a day, given at midnight, can be picked; null for every day
  /// between [minimumDate] and [maximumDate].
  ///
  /// The calendar disables the other days; the time wheels do not ask it.
  /// Where the picker shows a date, [value]'s day must be one it allows. See
  /// [GlassDatePicker.selectableDayPredicate].
  final bool Function(DateTime day)? selectableDayPredicate,

  /// Whether times use 24 hours; null follows the platform's
  /// [MediaQueryData.alwaysUse24HourFormat] (the device's 24-Hour Time
  /// setting on iOS), as UIKit follows the locale's.
  final bool? use24HourFormat,

  /// The first column of the calendar, as a [DateTime] weekday; null for
  /// the locale's ([GlassLocalizations.firstDayOfWeek]).
  final int? firstDayOfWeek,

  /// The day to tint as today; null for the current day.
  final DateTime? today,

  /// The label screen readers announce before the value.
  final String? semanticLabel,

  /// The picker's focus node, which has focus while either label does;
  /// focusing it focuses the first label, the date's in date-and-time mode.
  /// Null makes one.
  final FocusNode? focusNode,

  /// Whether the first label takes focus when the picker is first built.
  final bool autofocus = false,

  /// The picker's states: disabled without [onChanged], pressed while a
  /// finger holds a label, focused while a label has focus, and hovered
  /// while a pointer is over one. A state the app writes there, such as
  /// selected or error, stays.
  final WidgetStatesController? statesController,
  super.key,
}) extends StatefulWidget {
  /// Creates a picker.
  this
    : assert(
        minuteInterval >= 1 && minuteInterval <= 30 && 60 % minuteInterval == 0,
        'minuteInterval divides an hour: 1, 2, 3, 4, 5, 6, 10, 12, 15, '
        '20 or 30, not $minuteInterval.',
      );

  @override
  State<GlassCompactDatePicker> createState() => _GlassCompactDatePickerState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<DateTime>('value', value))
      ..add(
        ObjectFlagProperty<ValueChanged<DateTime>>.has('onChanged', onChanged),
      )
      ..add(
        EnumProperty<GlassDatePickerMode>(
          'mode',
          mode,
          defaultValue: GlassDatePickerMode.date,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassDatePickerStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      )
      ..add(IntProperty('minuteInterval', minuteInterval, defaultValue: 1))
      ..add(
        DiagnosticsProperty<bool>(
          'roundsToMinuteInterval',
          roundsToMinuteInterval,
          defaultValue: true,
        ),
      )
      ..add(
        DiagnosticsProperty<DateTime>(
          'minimumDate',
          minimumDate,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<DateTime>(
          'maximumDate',
          maximumDate,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<bool Function(DateTime day)>.has(
          'selectableDayPredicate',
          selectableDayPredicate,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'use24HourFormat',
          use24HourFormat,
          defaultValue: null,
        ),
      )
      ..add(IntProperty('firstDayOfWeek', firstDayOfWeek, defaultValue: null))
      ..add(DiagnosticsProperty<DateTime>('today', today, defaultValue: null))
      ..add(StringProperty('semanticLabel', semanticLabel, defaultValue: null))
      ..add(
        DiagnosticsProperty<FocusNode>(
          'focusNode',
          focusNode,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>('autofocus', autofocus, defaultValue: false),
      )
      ..add(
        DiagnosticsProperty<WidgetStatesController>(
          'statesController',
          statesController,
          defaultValue: null,
        ),
      );
  }
}

enum _Part() {
  date,
  time,
}

// What the open overlay shows of its picker; null once the picker is gone.
typedef _PickerConfig = ({
  GlassCompactDatePicker picker,
  bool twentyFour,
  _PickerLanguage language,
});

// The language and the direction where the picker stands. Its overlay is in
// them too, whatever the navigator it goes on is in: the app's builders of a
// style find there every string they find at the picker, loaded already.
@immutable
final class const _PickerLanguage({
  // Null where no Localizations is around the picker.
  required final Locale? _locale,
  required final Map<Type, Object> _strings,
  required final TextDirection direction,
}) {
  factory _PickerLanguage.at(BuildContext context) {
    final around = context.findAncestorWidgetOfExactType<Localizations>();
    return _PickerLanguage(
      locale: Localizations.maybeLocaleOf(context),
      strings: {
        for (final LocalizationsDelegate(:type)
            in around?.delegates ?? const <LocalizationsDelegate<Object?>>[])
          type: ?Localizations.of<Object>(context, type),
      },
      direction: Directionality.of(context),
    );
  }

  Widget around(Widget child) {
    final directed = Directionality(textDirection: direction, child: child);
    return switch (_locale) {
      final locale? => Localizations(
        locale: locale,
        delegates: [
          for (final MapEntry(key: type, value: strings) in _strings.entries)
            if (strings is WidgetsLocalizations)
              _Loaded<WidgetsLocalizations>(type, strings)
            else
              _Loaded<Object>(type, strings),
        ],
        child: directed,
      ),
      null => directed,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is _PickerLanguage &&
      other._locale == _locale &&
      other.direction == direction &&
      mapEquals(other._strings, _strings);

  @override
  int get hashCode => Object.hash(_locale, direction, _strings.length);
}

// Strings another Localizations has loaded.
class const _Loaded<T>(@override final Type type, final T _strings)
    extends LocalizationsDelegate<T> {
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<T> load(Locale locale) => SynchronousFuture(_strings);

  @override
  bool shouldReload(_Loaded<T> old) =>
      old.type != type || old._strings != _strings;
}

class _GlassCompactDatePickerState() extends State<GlassCompactDatePicker> {
  _Part? _open;
  DatePickerMotion? _overlay;
  final _config = ValueNotifier<_PickerConfig?>(null);
  late _PickerLanguage _language;
  final Map<_Part, GlobalKey> _labels = {
    _Part.date: GlobalKey(debugLabel: 'date'),
    _Part.time: GlobalKey(debugLabel: 'time'),
  };
  final Map<_Part, FocusNode> _focus = {
    for (final part in _Part.values)
      part: FocusNode(debugLabel: 'GlassCompactDatePicker ${part.name}'),
  };
  final Map<_Part, WidgetStatesController> _states = {
    for (final part in _Part.values) part: WidgetStatesController(),
  };
  late final Listenable _partStates = Listenable.merge([..._states.values]);

  GlassAnchor? _anchorOf(_Part part) => switch (_labels[part]!.currentContext) {
    final label? => GlassAnchor.context(label),
    null => null,
  };

  void _switched(_Part part) {
    if (mounted) setState(() => _open = part);
  }

  bool get _enabled => widget.onChanged != null;

  bool get _twentyFour => use24HourFormatAt(context, widget.use24HourFormat);

  void _configure() => _config.value = (
    picker: widget,
    twentyFour: _twentyFour,
    language: _language,
  );

  Future<void> _show(_Part part, BuildContext anchor) async {
    if (!_enabled || _open != null) return;
    final label = GlassAnchor.context(anchor).opening;
    if (label == null) return;
    setState(() => _open = part);
    final reopening = _overlay?.presence == PresenceStatus.leaving;
    final days = FocusNode(debugLabel: 'GlassCompactDatePicker days');
    final wheels = FocusNode(debugLabel: 'GlassCompactDatePicker wheels');
    await showPresentation<void>(
      context,
      PresentationRoute(
        leavesWithPlace: true,
        presentation: Presentation<void, DatePickerMotion>(
          motion: (environment) => _overlay = DatePickerMotion(
            reopening: reopening,
            clock: environment.clock,
          ),
          onDismissed: (_) {
            days.dispose();
            wheels.dispose();
          },
          semanticLabel: widget.semanticLabel,
          semanticsRole: SemanticsRole.dialog,
          barrierLabelOf: _dismissLabelAt,
          initialFocus: part == _Part.date ? days : null,
          builder: (context, motion) => GlassPresentationBoundary(
            level: GlassInterfaceLevel.elevated,
            child: _OverlayView(
              config: _config,
              anchorOf: _anchorOf,
              onSwitched: _switched,
              onChanged: _changed,
              motion: motion,
              part: part,
              anchor: label,
              days: days,
              wheels: wheels,
            ),
          ),
        ),
      ),
    );
    if (mounted) setState(() => _open = null);
  }

  String _dismissLabelAt(BuildContext route) {
    // The route builds again as the app changes its language.
    final around = GlassLocalizations.of(route);
    return (mounted ? GlassLocalizations.of(context) : around)
        .datePickerDismissLabel;
  }

  void _changed(DateTime value) => tellApp(() => widget.onChanged?.call(value));

  DateTime get _day => dateOnly(
    GlassDateBounds(
      widget.minimumDate,
      widget.maximumDate,
    ).clamp(widget.value),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _language = _PickerLanguage.at(context);
    _configure();
  }

  @override
  void didUpdateWidget(GlassCompactDatePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    _configure();
  }

  @override
  void dispose() {
    _config.value = null;
    _config.dispose();
    for (final node in _focus.values) {
      node.dispose();
    }
    for (final states in _states.values) {
      states.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(
      widget.mode == GlassDatePickerMode.time ||
          (widget.selectableDayPredicate?.call(_day) ?? true),
      'The picked day $_day must satisfy selectableDayPredicate.',
    );
    final loc = GlassLocalizations.of(context);
    final value = widget.roundsToMinuteInterval
        ? _floorToMinuteInterval(widget.value, widget.minuteInterval)
        : widget.value;
    final date = loc.compactDate(value);
    final numericDate = loc.compactNumericDate(value);
    final time = loc.compactTime(value, use24HourFormat: _twentyFour);
    final parts = switch (widget.mode) {
      GlassDatePickerMode.date => [(_Part.date, date)],
      GlassDatePickerMode.time => [(_Part.time, time)],
      GlassDatePickerMode.dateAndTime => [
        (_Part.date, date),
        (_Part.time, time),
      ],
    };
    final look = GlassDatePickerStyleInternal.resolve(context, widget.style);
    // At the accessibility sizes the date stands above the time, even where
    // both would fit in one row (iOS 27.2 simulator).
    final stacked =
        parts.length > 1 && GlassTextScale.of(context).isAccessibilitySize;
    Widget label(int i) => _CompactLabel(
      key: _labels[parts[i].$1],
      text: parts[i].$2,
      value: value,
      isTime: parts[i].$1 == _Part.time,
      fallback: parts[i].$1 == _Part.date ? numericDate : null,
      minHeight: parts[i].$1 == _Part.date && (parts.length == 1 || stacked)
          ? _DatePickerLook.dateLabelHeight
          : _DatePickerLook.timeLabelHeight,
      open: _open == parts[i].$1,
      enabled: _enabled,
      focusNode: _focus[parts[i].$1]!,
      statesController: _states[parts[i].$1]!,
      look: look,
      semanticLabel: widget.semanticLabel,
      onOpen: (BuildContext anchor) => _show(parts[i].$1, anchor),
    );
    return ControlGroup(
      focusNode: widget.focusNode,
      entry: _focus[parts.first.$1]!,
      autofocus: widget.autofocus && _enabled,
      enabled: _enabled,
      statesController: widget.statesController,
      parts: _partStates,
      states: () => {
        for (final (part, _) in parts) ..._states[part]!.value,
      },
      shown: const {
        WidgetState.pressed,
        WidgetState.focused,
        WidgetState.hovered,
      },
      child: stacked
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                label(0),
                const SizedBox(height: _DatePickerLook.labelGap),
                label(1),
              ],
            )
          : CenteredControl(
              alignment: AlignmentDirectional.centerStart,
              child: parts.length > 1
                  ? _LabelRow(children: [label(0), label(1)])
                  : label(0),
            ),
    );
  }
}
