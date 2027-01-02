import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart' show RawGlassWheel;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A control on screen, and what an app's developer may change of it there.
final class const ChangedControl(
  /// The control as it is first shown.
  final Widget first,

  /// The same control with one parameter changed, by the parameter's name; a
  /// name goes on after a dot where a parameter is changed in several ways.
  final Map<String, Widget> changed, {

  /// The parameters that show nothing on the screen or are read as they are
  /// needed, each held by the tests of its widget: callbacks, controllers and
  /// what the platform's keyboard is told.
  final Set<String> unseen = const {},

  /// Brings the control into the state it is changed in, as an open menu.
  final Future<void> Function(WidgetTester tester)? reach,
}) {}

void _nothing([Object? _]) {}
const _box = SizedBox(width: 24, height: 24, child: Text('b'));
const _red = Color(0xFFFF0000);
const _icon = Icon(IconData(0x42));
const _style = TextStyle(fontSize: 22, color: _red);

/// What every control takes and shows nothing of.
const _controls = {'statesController', 'focusNode', 'autofocus', 'style'};
const _keyboard = {
  'autofillHints',
  'autocorrect',
  'autofocus',
  'contextMenuBuilder',
  'enableSuggestions',
  'focusNode',
  'inputFormatters',
  'keyboardAppearance',
  'keyboardType',
  'mouseCursor',
  'onChanged',
  'onEditingComplete',
  'onSubmitted',
  'onTap',
  'onTapOutside',
  'readOnly',
  'restorationId',
  'scrollController',
  'scrollPhysics',
  'selectionControls',
  'smartDashesType',
  'smartQuotesType',
  'spellCheckConfiguration',
  'statesController',
  'style',
  'textCapitalization',
  'textInputAction',
  'undoController',
  'maxLengthEnforcement',
  'contentInsertionConfiguration',
  'enableIMEPersonalizedLearning',
  'hintLocales',
  'enableInteractiveSelection',
  'showCursor',
  'scrollPadding',
  // The caret shows in a field that has the focus.
  'cursorWidth',
  'cursorRadius',
};

Widget _wide(Widget child, {double? height}) =>
    SizedBox(width: 340, height: height, child: child);

final _day = DateTime(2026, 10, 3, 9, 41);
final _text = TextEditingController(text: 'glass');
final _otherText = TextEditingController(text: 'water');

Widget _switch({bool value = false, bool enabled = true, String? label}) =>
    GlassSwitch(
      value: value,
      onChanged: enabled ? _nothing : null,
      semanticLabel: label,
    );

Widget _segments({
  List<GlassSegment<int>> segments = const [
    GlassSegment(value: 0, label: Text('A')),
    GlassSegment(value: 1, label: Text('Longer')),
  ],
  int? value = 0,
  bool proportional = false,
  bool enabled = true,
  String? label,
}) => _wide(
  GlassSegmentedControl<int>(
    segments: segments,
    value: value,
    onChanged: enabled ? _nothing : null,
    proportionalWidth: proportional,
    semanticLabel: label,
  ),
);

Widget _slider({
  double value = 0.4,
  bool enabled = true,
  double min = 0,
  double max = 1,
  int ticks = 0,
  double? neutral,
  bool snaps = true,
  double? enabledMin,
  double? enabledMax,
  double? step,
  bool animated = true,
  bool showsThumb = true,
  String? label,
  String Function(double)? formatter,
}) => _wide(
  GlassSlider(
    value: value,
    onChanged: enabled ? _nothing : null,
    min: min,
    max: max,
    ticks: ticks,
    neutralValue: neutral,
    snapsToTicks: snaps,
    enabledMin: enabledMin,
    enabledMax: enabledMax,
    adjustmentStep: step,
    animated: animated,
    showsThumb: showsThumb,
    semanticLabel: label,
    semanticFormatterCallback: formatter,
  ),
);

Widget _stepper({
  double value = 1,
  bool enabled = true,
  double min = 0,
  double max = 5,
  double step = 1,
  bool wraps = false,
  Widget? decrement,
  Widget? increment,
  String? decrementLabel,
  String? incrementLabel,
  String? label,
  String Function(double)? formatter,
}) => GlassStepper(
  value: value,
  onChanged: enabled ? _nothing : null,
  min: min,
  max: max,
  step: step,
  wraps: wraps,
  decrementIcon: decrement,
  incrementIcon: increment,
  decrementSemanticLabel: decrementLabel,
  incrementSemanticLabel: incrementLabel,
  semanticLabel: label,
  semanticFormatterCallback: formatter,
);

Widget _pageControl({
  int count = 5,
  int page = 2,
  bool enabled = true,
  double? progress,
  GlassPageControlBackground background = GlassPageControlBackground.automatic,
  AxisDirection? direction,
  bool hides = false,
  bool continuous = true,
  String? label,
  String Function(int, int)? formatter,
}) => GlassPageControl(
  count: count,
  page: page,
  onChanged: enabled ? _nothing : null,
  progress: progress,
  backgroundStyle: background,
  direction: direction,
  hidesForSinglePage: hides,
  allowsContinuousInteraction: continuous,
  semanticLabel: label,
  semanticFormatterCallback: formatter,
);

Widget _picker({
  List<String> titles = const ['Zero', 'One', 'Two', 'Three', 'Four'],
  int value = 2,
  bool enabled = true,
  String label = 'Size',
  bool two = false,
}) => _wide(
  GlassPicker(
    columns: [
      GlassPickerColumn(
        titles: titles,
        value: value,
        semanticLabel: label,
        onChanged: enabled ? _nothing : null,
      ),
      if (two)
        const GlassPickerColumn(
          titles: ['a', 'b'],
          value: 1,
          semanticLabel: 'Other',
          onChanged: _nothing,
        ),
    ],
  ),
);

Widget _popUp({
  int value = 1,
  List<GlassMenuEntry> children = const [
    GlassPopUpItem(value: 1, title: 'First'),
    GlassPopUpItem(value: 2, title: 'Second'),
  ],
  bool enabled = true,
  GlassMenuOrder order = GlassMenuOrder.automatic,
  GlassPopUpButtonStyle? style,
  String? label,
}) => GlassPopUpButton<int>(
  value: value,
  menuChildren: children,
  onChanged: enabled ? _nothing : null,
  menuOrder: order,
  semanticLabel: label,
  style: style,
);

Widget _date({
  DateTime? value,
  bool enabled = true,
  DateTime? minimum,
  DateTime? maximum,
  bool Function(DateTime)? selectable,
  int? firstDay,
  DateTime? today,
  bool defers = false,
}) => GlassDatePicker(
  value: value ?? _day,
  onChanged: enabled ? _nothing : null,
  minimumDate: minimum,
  maximumDate: maximum,
  selectableDayPredicate: selectable,
  firstDayOfWeek: firstDay,
  today: today ?? DateTime(2026, 10, 5),
  defersDays: defers,
);

Widget _compact({
  DateTime? value,
  bool enabled = true,
  GlassDatePickerMode mode = GlassDatePickerMode.dateAndTime,
  int interval = 1,
  bool rounds = true,
  DateTime? minimum,
  DateTime? maximum,
  bool Function(DateTime)? selectable,
  bool? use24,
  int? firstDay,
  DateTime? today,
  String? label,
}) => GlassCompactDatePicker(
  value: value ?? _day,
  onChanged: enabled ? _nothing : null,
  mode: mode,
  minuteInterval: interval,
  roundsToMinuteInterval: rounds,
  minimumDate: minimum,
  maximumDate: maximum,
  selectableDayPredicate: selectable,
  use24HourFormat: use24,
  firstDayOfWeek: firstDay,
  today: today ?? DateTime(2026, 10, 5),
  semanticLabel: label,
);

Widget _time({
  DateTime? value,
  bool enabled = true,
  int interval = 1,
  bool? use24,
  DateTime? minimum,
  DateTime? maximum,
}) => GlassTimePicker(
  value: value ?? _day,
  onChanged: enabled ? _nothing : null,
  minuteInterval: interval,
  use24HourFormat: use24,
  minimumDate: minimum,
  maximumDate: maximum,
);

Widget _countDown({
  Duration value = const Duration(hours: 1, minutes: 30),
  bool enabled = true,
  int interval = 1,
}) => GlassCountDownPicker(
  value: value,
  onChanged: enabled ? _nothing : null,
  minuteInterval: interval,
);

Widget _monthYear({
  DateTime? value,
  bool enabled = true,
  DateTime? minimum,
  DateTime? maximum,
}) => GlassMonthYearPicker(
  value: value ?? _day,
  onChanged: enabled ? _nothing : null,
  minimumDate: minimum,
  maximumDate: maximum,
);

Widget _search({
  TextEditingController? controller,
  String? placeholder,
  int? maxLength,
  bool enabled = true,
  String? label,
  String? clearLabel,
}) => _wide(
  GlassSearchField(
    controller: controller,
    placeholder: placeholder,
    maxLength: maxLength,
    enabled: enabled,
    semanticLabel: label,
    clearSemanticLabel: clearLabel,
  ),
);

Widget _field({
  TextEditingController? controller,
  String? label,
  String? placeholder,
  String? helper,
  String? error,
  Widget? prefix,
  Widget? suffix,
  GlassClearButtonMode clear = GlassClearButtonMode.never,
  String? clearLabel,
  bool obscure = false,
  String character = '•',
  int? maxLines = 1,
  int? minLines,
  TextAlign align = TextAlign.start,
  bool enabled = true,
  String? semanticLabel,
}) => _wide(
  GlassTextField(
    controller: controller ?? _text,
    labelText: label,
    placeholder: placeholder,
    helperText: helper,
    errorText: error,
    prefix: prefix,
    suffix: suffix,
    clearButtonMode: clear,
    clearSemanticLabel: clearLabel,
    obscureText: obscure,
    obscuringCharacter: character,
    maxLines: maxLines,
    minLines: minLines,
    textAlign: align,
    enabled: enabled,
    semanticLabel: semanticLabel,
  ),
);

Widget _view({
  TextEditingController? controller,
  String? placeholder,
  TextAlign align = TextAlign.start,
  bool enabled = true,
  String? label,
}) => _wide(
  height: 120,
  GlassTextView(
    controller: controller,
    placeholder: placeholder,
    textAlign: align,
    enabled: enabled,
    semanticLabel: label,
  ),
);

Widget _toolbar({
  List<GlassBarEntry> items = const [
    GlassBarItem(icon: Text('A'), onPressed: _nothing),
    GlassBarItem(icon: Text('B'), onPressed: _nothing),
  ],
  Widget Function(BuildContext, GlassBarItemDetails)? builder,
}) => GlassPageScaffold(
  toolbar: GlassToolbar(
    items: items,
    style: GlassToolbar.styleFrom(itemBuilder: builder),
  ),
  child: _box,
);

Widget _bar({
  List<GlassBarEntry> leading = const [],
  List<GlassBarEntry> trailing = const [
    GlassBarItem(icon: Text('A'), onPressed: _nothing),
  ],
  Widget? title = const Text('Title'),
  Widget? subtitle,
  List<GlassMenuEntry>? titleMenu,
  GlassBarItem? titleItem,
  GlassTitleItemWidth titleItemWidth = const GlassTitleItemWidth.fill(),
  Widget? largeTitle,
  Widget? largeSubtitle,
  Widget Function(BuildContext, GlassBarItemDetails)? builder,
}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    leading: leading,
    trailing: trailing,
    title: title,
    subtitle: subtitle,
    titleMenu: titleMenu,
    titleItem: titleItem,
    titleItemWidth: titleItemWidth,
    largeTitle: largeTitle,
    largeSubtitle: largeSubtitle,
    style: GlassNavigationBar.styleFrom(itemBuilder: builder),
  ),
  child: ListView(children: const [_box]),
);

Widget _tabs({
  List<GlassTabDestination> destinations = const [
    GlassTabDestination(icon: Text('A'), label: Text('Tab A')),
    GlassTabDestination(icon: Text('B'), label: Text('Tab B')),
  ],
  int selected = 0,
  bool enabled = true,
  String? label,
  GlassTabBarTrailing? trailing,
}) => _wide(
  GlassTabBar(
    destinations: destinations,
    selectedIndex: selected,
    onDestinationSelected: enabled ? _nothing : null,
    semanticLabel: label,
    trailing: trailing,
  ),
);

Widget _progress({
  double value = 0.4,
  double total = 1,
  GlassProgressViewKind kind = GlassProgressViewKind.standard,
  bool animated = true,
  String? semanticLabel,
  Widget? label,
  Widget? current,
}) => _wide(
  GlassProgressView(
    value: value,
    total: total,
    kind: kind,
    animated: animated,
    semanticLabel: semanticLabel,
    label: label,
    currentValueLabel: current,
  ),
);

Widget _wheel({
  int count = 12,
  int value = 4,
  String label = 'Hour',
  String prefix = '',
}) => SizedBox(
  width: 100,
  height: 200,
  child: RawGlassWheel(
    itemCount: count,
    looping: true,
    value: value,
    semanticLabel: label,
    rowLabel: (row) => '$prefix$row',
    onChanged: _nothing,
    rowBuilder: (context, row) => Center(child: Text('$prefix$row')),
  ),
);

TestGesture? _mouse;

// The one mouse of a test, off every widget.
Future<TestGesture> _movedMouse(WidgetTester tester) async {
  if (_mouse case final mouse?) {
    await mouse.moveTo(Offset.zero);
    return mouse;
  }
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(() async {
    _mouse = null;
    await mouse.removePointer();
  });
  await mouse.addPointer(location: Offset.zero);
  return _mouse = mouse;
}

const _menuItems = <GlassMenuEntry>[
  GlassMenuItem(title: 'Copy', onPressed: _nothing),
  GlassMenuItem(title: 'Share', onPressed: _nothing),
];

Widget _menu({
  List<GlassMenuEntry> children = _menuItems,
  GlassMenuStyle? style,
  String? label,
}) => GlassMenuAnchor(
  menuChildren: children,
  style: style,
  semanticLabel: label,
  builder: (context, controller, _) =>
      GlassButton(onPressed: controller.open, child: const Text('Menu')),
);

Widget _contextMenu({List<GlassMenuEntry> children = _menuItems}) =>
    GlassContextMenu(
      menuChildren: children,
      child: const SizedBox(width: 120, height: 80, child: Text('Hold')),
    );

Map<String, Widget> _menuChanges(
  Widget Function(List<GlassMenuEntry> children) build,
) => {
  'menuChildren.title': build(const [
    GlassMenuItem(title: 'Copy it all', onPressed: _nothing),
    GlassMenuItem(title: 'Share', onPressed: _nothing),
  ]),
  'menuChildren.icon': build(const [
    GlassMenuItem(title: 'Copy', icon: _icon, onPressed: _nothing),
    GlassMenuItem(title: 'Share', onPressed: _nothing),
  ]),
  'menuChildren.disabled': build(const [
    GlassMenuItem(title: 'Copy', enabled: false, onPressed: _nothing),
    GlassMenuItem(title: 'Share', onPressed: _nothing),
  ]),
  'menuChildren.destructive': build(const [
    GlassMenuItem(title: 'Copy', destructive: true, onPressed: _nothing),
    GlassMenuItem(title: 'Share', onPressed: _nothing),
  ]),
  'menuChildren.more': build(const [
    ..._menuItems,
    GlassMenuItem(title: 'A third, longer one', onPressed: _nothing),
  ]),
  'menuChildren.fewer': build(const [
    GlassMenuItem(title: 'Copy', onPressed: _nothing),
  ]),
};

const _row = ValueKey('row');

Widget _swipe({
  List<GlassSwipeAction> actions = const [
    GlassSwipeAction(title: 'Delete', onPressed: _nothing),
    GlassSwipeAction(title: 'Flag', onPressed: _nothing),
  ],
  String title = 'Row',
}) => GlassSwipeActions(
  trailing: actions,
  child: SizedBox(
    key: _row,
    width: 402,
    height: 52,
    child: Text(title),
  ),
);

Widget _held({
  String title = 'Day',
  Widget? icon,
}) => Builder(
  builder: (context) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: const TextScaler.linear(53 / 17)),
    child: GlassLargeContentViewer(
      title: title,
      icon: icon,
      child: const ColoredBox(
        color: _red,
        child: SizedBox(width: 80, height: 40, child: Text('Held')),
      ),
    ),
  ),
);

Widget _tooltip({
  String message = 'Hint',
  Widget? shortcut,
  GlassTooltipStyle? style,
}) => GlassTooltip(
  message: message,
  shortcut: shortcut,
  style: style,
  child: const SizedBox(width: 80, height: 40, child: Text('Here')),
);

Widget _built(BuildContext context, Object details) => _box;

/// The controls that hold no child of the app's, and those whose values say
/// more than set and unset, by the name of their class.
final Map<String, ChangedControl> changedControls = {
  'GlassSwitch': ChangedControl(
    _switch(),
    {
      'value': _switch(value: true),
      'onChanged': _switch(enabled: false),
      'semanticLabel': _switch(label: 'other'),
    },
    unseen: _controls,
  ),
  'GlassSegmentedControl': ChangedControl(
    _segments(),
    {
      'segments.label': _segments(
        segments: const [
          GlassSegment(value: 0, label: Text('Other')),
          GlassSegment(value: 1, label: Text('Longer')),
        ],
      ),
      'segments.icon': _segments(
        segments: const [
          GlassSegment(value: 0, label: _icon),
          GlassSegment(value: 1, label: Text('Longer')),
        ],
      ),
      'segments.more': _segments(
        segments: const [
          GlassSegment(value: 2, label: Text('First')),
          GlassSegment(value: 0, label: Text('A')),
          GlassSegment(value: 1, label: Text('Longer')),
        ],
      ),
      'value': _segments(value: 1),
      'value.none': _segments(value: null),
      'proportionalWidth': _segments(proportional: true),
      'onChanged': _segments(enabled: false),
      'semanticLabel': _segments(label: 'other'),
    },
    unseen: {..._controls, 'onReselected', 'allowsContinuousInteraction'},
  ),
  'GlassSlider': ChangedControl(
    _slider(),
    {
      'value': _slider(value: 0.9),
      'onChanged': _slider(enabled: false),
      'min': _slider(min: -1),
      'max': _slider(max: 2),
      'ticks': _slider(ticks: 5),
      'neutralValue': _slider(neutral: 0.5),
      'enabledMin': _slider(enabledMin: 0.6),
      'enabledMax': _slider(enabledMax: 0.2),
      'adjustmentStep': _slider(step: 0.3),
      'animated': _slider(animated: false, value: 0.7),
      'snapsToTicks': _slider(ticks: 3, snaps: false),
      'showsThumb': _slider(showsThumb: false),
      'semanticLabel': _slider(label: 'other'),
      'semanticFormatterCallback': _slider(formatter: (v) => 'v $v'),
      'minimumValueLabel': _wide(
        const GlassSlider(
          value: 0.4,
          onChanged: _nothing,
          minimumValueLabel: _box,
        ),
      ),
      'maximumValueLabel': _wide(
        const GlassSlider(
          value: 0.4,
          onChanged: _nothing,
          maximumValueLabel: _box,
        ),
      ),
    },
    unseen: {..._controls, 'onChangeStart', 'onChangeEnd'},
  ),
  'GlassStepper': ChangedControl(
    _stepper(),
    {
      'value': _stepper(value: 5),
      'onChanged': _stepper(enabled: false),
      'min': _stepper(min: 1),
      'max': _stepper(max: 1),
      'step': _stepper(step: 2),
      'wraps': _stepper(value: 5, wraps: true),
      'decrementIcon': _stepper(decrement: _icon),
      'incrementIcon': _stepper(increment: _icon),
      'decrementSemanticLabel': _stepper(decrementLabel: 'less'),
      'incrementSemanticLabel': _stepper(incrementLabel: 'more'),
      'semanticLabel': _stepper(label: 'other'),
      'semanticFormatterCallback': _stepper(formatter: (v) => 'v $v'),
    },
    unseen: {..._controls, 'onChangeStart', 'onChangeEnd', 'autorepeat'},
  ),
  'GlassPageControl': ChangedControl(
    _pageControl(),
    {
      'count': _pageControl(count: 3),
      'count.many': _pageControl(count: 40),
      'page': _pageControl(page: 4),
      'onChanged': _pageControl(enabled: false),
      'progress': _pageControl(progress: 2.5),
      'backgroundStyle': _pageControl(
        background: GlassPageControlBackground.prominent,
      ),
      'direction': _pageControl(direction: AxisDirection.down),
      'hidesForSinglePage': _pageControl(count: 1, page: 0, hides: true),
      'semanticLabel': _pageControl(label: 'other'),
      'semanticFormatterCallback': _pageControl(formatter: (a, b) => '$a/$b'),
    },
    // page_control_timer_test.dart, page_control_test.dart
    unseen: {..._controls, 'timer', 'allowsContinuousInteraction'},
  ),
  'GlassPicker': ChangedControl(
    _picker(),
    {
      'columns.titles': _picker(titles: const ['x', 'y', 'z', 'w', 'v']),
      'columns.fewer': _picker(titles: const ['x', 'y', 'z']),
      'columns.value': _picker(value: 4),
      'columns.onChanged': _picker(enabled: false),
      'columns.semanticLabel': _picker(label: 'other'),
      'columns.more': _picker(two: true),
    },
    unseen: {'style'},
  ),
  'RawGlassWheel': ChangedControl(_wheel(), {
    'count': _wheel(count: 5),
    'value': _wheel(value: 7),
    'semanticLabel': _wheel(label: 'other'),
    'rowBuilder': _wheel(prefix: 'r'),
  }),
  'GlassPopUpButton': ChangedControl(
    _popUp(),
    {
      'value': _popUp(value: 2),
      'onChanged': _popUp(enabled: false),
      'menuChildren': _popUp(
        children: const [
          GlassPopUpItem(value: 1, title: 'Another'),
          GlassPopUpItem(value: 2, title: 'Second'),
        ],
      ),
      'style.builder': _popUp(
        style: const GlassPopUpButtonStyle(builder: _built),
      ),
    },
    unseen: {
      ..._controls,
      // Held open.
      'semanticLabel',
      'menuOrder',
      'controller',
      'onOpen',
      'onClose',
    },
  ),
  'GlassPopUpButton, open': ChangedControl(
    _popUp(),
    {
      'value': _popUp(value: 2),
      'menuChildren': _popUp(
        children: const [
          GlassPopUpItem(value: 1, title: 'Another'),
          GlassPopUpItem(value: 2, title: 'Second'),
        ],
      ),
      'menuChildren.more': _popUp(
        children: const [
          GlassPopUpItem(value: 1, title: 'First'),
          GlassPopUpItem(value: 2, title: 'Second'),
          GlassPopUpItem(value: 3, title: 'Third, a longer one'),
        ],
      ),
      'menuChildren.subtitle': _popUp(
        children: const [
          GlassPopUpItem(value: 1, title: 'First', subtitle: 'Under it'),
          GlassPopUpItem(value: 2, title: 'Second'),
        ],
      ),
      'semanticLabel': _popUp(label: 'other'),
      'style.menuStyle': _popUp(
        style: const GlassPopUpButtonStyle(
          menuStyle: GlassMenuStyle(backgroundColor: _red),
        ),
      ),
    },
    reach: (tester) => tester.tap(find.byType(GlassPopUpButton<int>)),
  ),
  'GlassDatePicker': ChangedControl(
    _date(),
    {
      'value': _date(value: DateTime(2026, 10, 20)),
      'onChanged': _date(enabled: false),
      'minimumDate': _date(minimum: DateTime(2026, 10, 2)),
      'maximumDate': _date(maximum: DateTime(2026, 10, 12)),
      'selectableDayPredicate': _date(selectable: (day) => day.day.isOdd),
      'firstDayOfWeek': _date(firstDay: 3),
      'today': _date(today: DateTime(2026, 10, 8)),
    },
    unseen: {
      ..._controls,
      'onDisplayedMonthChanged',
      'restorationId',
      'defersDays',
    },
  ),
  'GlassCompactDatePicker': ChangedControl(
    _compact(),
    {
      'value': _compact(value: DateTime(2026, 12, 20, 22, 5)),
      'onChanged': _compact(enabled: false),
      'mode': _compact(mode: GlassDatePickerMode.time),
      'minuteInterval': _compact(interval: 15),
      'use24HourFormat': _compact(use24: true),
      'semanticLabel': _compact(label: 'other'),
    },
    unseen: {
      ..._controls,
      // Held open.
      'minimumDate',
      'maximumDate',
      'selectableDayPredicate',
      'firstDayOfWeek',
      'today',
      // picker_answer tests: it says what a pick becomes.
      'roundsToMinuteInterval',
    },
  ),
  'GlassCompactDatePicker, open': ChangedControl(
    _compact(mode: GlassDatePickerMode.date),
    {
      'minimumDate': _compact(
        mode: GlassDatePickerMode.date,
        minimum: DateTime(2026, 10, 2),
      ),
      'maximumDate': _compact(
        mode: GlassDatePickerMode.date,
        maximum: DateTime(2026, 10, 12),
      ),
      'selectableDayPredicate': _compact(
        mode: GlassDatePickerMode.date,
        selectable: (day) => day.day.isOdd,
      ),
      'firstDayOfWeek': _compact(mode: GlassDatePickerMode.date, firstDay: 3),
      'today': _compact(
        mode: GlassDatePickerMode.date,
        today: DateTime(2026, 10, 8),
      ),
    },
    reach: (tester) => tester.tap(find.byType(GlassCompactDatePicker)),
  ),
  'GlassTimePicker': ChangedControl(
    _time(),
    {
      'value': _time(value: DateTime(2026, 10, 3, 17, 20)),
      'onChanged': _time(enabled: false),
      'minuteInterval': _time(interval: 15),
      'use24HourFormat': _time(use24: true),
    },
    // date_bounds_test.dart
    unseen: {..._controls, 'minimumDate', 'maximumDate'},
  ),
  'GlassCountDownPicker': ChangedControl(
    _countDown(),
    {
      'value': _countDown(value: const Duration(hours: 3, minutes: 5)),
      'onChanged': _countDown(enabled: false),
      'minuteInterval': _countDown(interval: 15),
    },
    unseen: _controls,
  ),
  'GlassMonthYearPicker': ChangedControl(
    _monthYear(),
    {
      'value': _monthYear(value: DateTime(2028, 2)),
      'onChanged': _monthYear(enabled: false),
    },
    // date_bounds_test.dart
    unseen: {..._controls, 'minimumDate', 'maximumDate'},
  ),
  'GlassSearchField': ChangedControl(
    _search(),
    {
      'placeholder': _search(placeholder: 'Find'),
      'enabled': _search(enabled: false),
      'semanticLabel': _search(label: 'other'),
    },
    unseen: {
      ..._keyboard,
      'clearSemanticLabel',
      'maxLength',
      // Held with text: a field that loses its controller keeps its text.
      'controller',
    },
  ),
  'GlassSearchField, with text': ChangedControl(
    _search(controller: _text),
    {
      'controller': _search(controller: _otherText),
      'clearSemanticLabel': _search(controller: _text, clearLabel: 'other'),
    },
  ),
  'GlassTextField': ChangedControl(
    _field(),
    {
      'controller': _field(controller: _otherText),
      'labelText': _field(label: 'Name'),
      'helperText': _field(helper: 'Help'),
      'errorText': _field(error: 'Wrong'),
      'prefix': _field(prefix: _box),
      'suffix': _field(suffix: _box),
      'clearButtonMode': _field(clear: GlassClearButtonMode.always),
      'obscureText': _field(obscure: true),
      'obscuringCharacter': _field(obscure: true, character: '*'),
      'maxLines': _field(maxLines: 3),
      'minLines': _field(maxLines: 5, minLines: 3),
      'textAlign': _field(align: TextAlign.end),
      'enabled': _field(enabled: false),
      'semanticLabel': _field(semanticLabel: 'other'),
      'placeholder': _field(
        controller: TextEditingController(),
        placeholder: 'Type',
      ),
    },
    unseen: {
      ..._keyboard,
      // text_form_test.dart
      'initialValue',
      'validator',
      'onSaved',
      'autovalidateMode',
      'expands',
      'maxLength',
      // Shown with a clear button.
      'clearSemanticLabel',
    },
  ),
  'GlassTextField, with a clear button': ChangedControl(
    _field(clear: GlassClearButtonMode.always),
    {
      'clearSemanticLabel': _field(
        clear: GlassClearButtonMode.always,
        clearLabel: 'other',
      ),
    },
  ),
  'GlassTextView': ChangedControl(
    _view(),
    {
      'placeholder': _view(placeholder: 'Type'),
      'textAlign': _view(placeholder: 'Type', align: TextAlign.end),
      'enabled': _view(enabled: false),
      'semanticLabel': _view(label: 'other'),
    },
    unseen: {..._keyboard, 'maxLength', 'controller'},
  ),
  'GlassToolbar': ChangedControl(
    _toolbar(),
    {
      'items.icon': _toolbar(
        items: const [
          GlassBarItem(icon: Text('C'), onPressed: _nothing),
          GlassBarItem(icon: Text('B'), onPressed: _nothing),
        ],
      ),
      'items.disabled': _toolbar(
        items: const [
          GlassBarItem(icon: Text('A')),
          GlassBarItem(icon: Text('B'), onPressed: _nothing),
        ],
      ),
      'items.more': _toolbar(
        items: const [
          GlassBarItem(icon: Text('A'), onPressed: _nothing),
          GlassBarItem(icon: Text('B'), onPressed: _nothing),
          GlassBarItem(icon: Text('C'), onPressed: _nothing),
        ],
      ),
      'items.gap': _toolbar(
        items: const [
          GlassBarItem(icon: Text('A'), onPressed: _nothing),
          GlassBarSpacer.flexible(),
          GlassBarItem(icon: Text('B'), onPressed: _nothing),
        ],
      ),
      'style.itemBuilder': _toolbar(builder: _built),
    },
    unseen: {'closeSemanticLabel'},
  ),
  'GlassNavigationBar': ChangedControl(
    _bar(),
    {
      'leading': _bar(
        leading: const [GlassBarItem(icon: Text('L'), onPressed: _nothing)],
      ),
      'trailing.icon': _bar(
        trailing: const [GlassBarItem(icon: Text('C'), onPressed: _nothing)],
      ),
      'trailing.more': _bar(
        trailing: const [
          GlassBarItem(icon: Text('A'), onPressed: _nothing),
          GlassBarItem(icon: Text('C'), onPressed: _nothing),
        ],
      ),
      'title.text': _bar(title: const Text('Another title')),
      'title.style': _bar(title: const Text('Title', style: _style)),
      'title.none': _bar(title: null),
      'subtitle': _bar(subtitle: const Text('Sub')),
      'largeTitle': _bar(largeTitle: const Text('Large')),
      'titleMenu': _bar(
        titleMenu: const [GlassMenuItem(title: 'Copy', onPressed: _nothing)],
      ),
      'style.itemBuilder': _bar(builder: _built),
    },
    unseen: {
      'titleItem',
      'titleItemWidth',
      'largeTitleInBar',
      'largeSubtitle',
      'searchField',
      'searchPlacement',
      'automaticallyImplyLeading',
      'leadingSupplementsBackButton',
      'previousPageTitle',
      'backButtonDisplayMode',
      'backButtonTooltip',
    },
  ),
  'GlassNavigationBar, a title item': ChangedControl(
    _bar(titleItem: const GlassBarItem.custom(child: Text('Item'))),
    {
      'titleItem': _bar(
        titleItem: const GlassBarItem.custom(child: Text('Another item')),
      ),
      'titleItem.kind': _bar(
        titleItem: const GlassBarItem(
          label: Text('Item'),
          onPressed: _nothing,
        ),
      ),
      'titleItemWidth': _bar(
        titleItem: const GlassBarItem.custom(child: Text('Item')),
        titleItemWidth: const GlassTitleItemWidth.fitted(),
      ),
      'titleItemWidth.max': _bar(
        titleItem: const GlassBarItem.custom(child: Text('Item')),
        titleItemWidth: const GlassTitleItemWidth.fill(max: 120),
      ),
    },
  ),
  'GlassNavigationBar, a large title': ChangedControl(
    _bar(largeTitle: const Text('Large')),
    {
      'largeTitle.text': _bar(largeTitle: const Text('Longer large title')),
      'largeTitle.style': _bar(largeTitle: const Text('Large', style: _style)),
      'largeSubtitle': _bar(
        largeTitle: const Text('Large'),
        largeSubtitle: const Text('Sub'),
      ),
    },
  ),
  'GlassTabBar': ChangedControl(
    _tabs(),
    {
      'destinations.label': _tabs(
        destinations: const [
          GlassTabDestination(icon: Text('A'), label: Text('Other')),
          GlassTabDestination(icon: Text('B'), label: Text('Tab B')),
        ],
      ),
      'destinations.icon': _tabs(
        destinations: const [
          GlassTabDestination(icon: _icon, label: Text('Tab A')),
          GlassTabDestination(icon: Text('B'), label: Text('Tab B')),
        ],
      ),
      'destinations.badge': _tabs(
        destinations: const [
          GlassTabDestination(
            icon: Text('A'),
            label: Text('Tab A'),
            badge: GlassBadge.count(3),
          ),
          GlassTabDestination(icon: Text('B'), label: Text('Tab B')),
        ],
      ),
      'destinations.more': _tabs(
        destinations: const [
          GlassTabDestination(icon: Text('A'), label: Text('Tab A')),
          GlassTabDestination(icon: Text('B'), label: Text('Tab B')),
          GlassTabDestination(icon: Text('C'), label: Text('Tab C')),
        ],
      ),
      'selectedIndex': _tabs(selected: 1),
      'onDestinationSelected': _tabs(enabled: false),
      'semanticLabel': _tabs(label: 'other'),
      'trailing': _tabs(
        trailing: const GlassTabBarAction(
          icon: Text('+'),
          semanticLabel: 'Add',
          onPressed: _nothing,
        ),
      ),
    },
    unseen: {
      ..._controls,
      'minimizeBehavior',
      'bottomAccessory',
      'accessoryBuilder',
    },
  ),
  'GlassMenuAnchor, open': ChangedControl(
    _menu(),
    _menuChanges((children) => _menu(children: children))..addAll({
      'style': _menu(style: const GlassMenuStyle(backgroundColor: _red)),
      'semanticLabel': _menu(label: 'other'),
    }),
    reach: (tester) => tester.tap(find.text('Menu')),
  ),
  'GlassContextMenu, open': ChangedControl(
    _contextMenu(),
    _menuChanges((children) => _contextMenu(children: children)),
    reach: (tester) => tester.longPress(find.text('Hold')),
  ),
  'GlassSwipeActions, swiped': ChangedControl(
    _swipe(),
    {
      'trailing.title': _swipe(
        actions: const [
          GlassSwipeAction(title: 'Delete now', onPressed: _nothing),
          GlassSwipeAction(title: 'Flag', onPressed: _nothing),
        ],
      ),
      'trailing.color': _swipe(
        actions: const [
          GlassSwipeAction(
            title: 'Delete',
            onPressed: _nothing,
            backgroundColor: _red,
          ),
          GlassSwipeAction(title: 'Flag', onPressed: _nothing),
        ],
      ),
      'trailing.icon': _swipe(
        actions: const [
          GlassSwipeAction(title: 'Delete', onPressed: _nothing, icon: _icon),
          GlassSwipeAction(title: 'Flag', onPressed: _nothing),
        ],
      ),
      'trailing.fewer': _swipe(
        actions: const [GlassSwipeAction(title: 'Delete', onPressed: _nothing)],
      ),
      'child': _swipe(title: 'Another'),
    },
    reach: (tester) => tester.drag(find.byKey(_row), const Offset(-200, 0)),
  ),
  'GlassLargeContentViewer, held': ChangedControl(
    _held(),
    {'title': _held(title: 'Week'), 'icon': _held(icon: _icon)},
    reach: (tester) async {
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Held')),
      );
      addTearDown(finger.cancel);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    },
  ),
  'GlassTooltip, shown': ChangedControl(
    _tooltip(),
    {
      'message': _tooltip(message: 'Another hint'),
      'shortcut': _tooltip(shortcut: const Text('K')),
      'style': _tooltip(style: const GlassTooltipStyle(backgroundColor: _red)),
    },
    reach: (tester) async {
      final mouse = await _movedMouse(tester);
      await mouse.moveTo(tester.getCenter(find.text('Here')));
      await tester.pump(const Duration(seconds: 2));
    },
  ),
  'GlassProgressView': ChangedControl(
    _progress(),
    {
      'value': _progress(value: 0.8),
      'total': _progress(total: 2),
      'kind': _progress(kind: GlassProgressViewKind.bar),
      'animated': _progress(value: 0.7, animated: false),
      'semanticLabel': _progress(semanticLabel: 'other'),
      'label': _progress(label: _box),
      'currentValueLabel': _progress(current: _box),
    },
    unseen: {'style'},
  ),
};

/// Sets what the code of [editedBuilders] says, as an app's developer edits
/// the body of a function.
void editBuilders({required bool on}) => _edited = on;

bool _edited = false;

/// Has the code of [editedBuilders] throw, as an app's developer saves a
/// mistake in it.
void breakBuilders({required bool on}) => _broken = on;

bool _broken = false;

/// The builders whose mistake takes what was open with it, and why.
final Map<String, String> closedByMistake = {
  'GlassListContextMenu.menuBuilder, open': 'the row that holds the menu goes',
  for (final part in const ['dayBuilder', 'titleBuilder', 'arrowBuilder'])
    'GlassDatePickerStyle.$part, open':
        'the calendar goes, and the focus in it',
  'GlassDatePickerStyle.weekdayBuilder, open':
      'the calendar goes, and the focus in it',
  'GlassCompactDatePicker.selectableDayPredicate, open':
      'the calendar goes, and the focus in it',
};

T _working<T>(T made) => _broken ? throw StateError('A mistake') : made;

Widget _code([Object? _, Object? _, Object? _]) => _working(
  Text(
    _edited ? 'new' : 'old',
    style: TextStyle(fontSize: 14, color: _edited ? _red : _blue),
  ),
);
const _blue = Color(0xFF0000FF);
const _wideBox = SizedBox(width: 200, height: 120);
Path _outline(Size size) => _working(Path())
  ..moveTo(size.width / 2, 0)
  ..lineTo(size.width, size.height)
  ..lineTo(0, size.height * (_edited ? 0.4 : 1))
  ..close();
String _says(Object _, [Object? _]) => _working(_edited ? 'new' : 'old');
bool _open(DateTime day) => _working(_edited ? day.day < 9 : day.day.isOdd);
List<GlassMenuEntry> _entries([Object? _, Object? _]) => _working([
  GlassMenuItem(title: _edited ? 'New entry' : 'Entry', onPressed: _nothing),
]);

Widget _themed(GlassStyle<Object> style, Widget child) => GlassTheme(
  data: GlassThemeData(styles: [style]),
  child: child,
);

Future<void> _hover(WidgetTester tester, Finder target) async {
  final mouse = await _movedMouse(tester);
  await mouse.moveTo(tester.getCenter(target));
  await tester.pump(const Duration(seconds: 2));
}

Widget _presents(void Function(BuildContext context) show) => Builder(
  builder: (context) =>
      GlassButton(onPressed: () => show(context), child: const Text('Show')),
);

Future<void> _show(WidgetTester tester) => tester.tap(find.text('Show'));

/// A widget for each builder an app gives, all of them functions that stay
/// equal while what they do changes, and what brings the widget to where the
/// builder shows.
final Map<String, (Widget, Future<void> Function(WidgetTester)?)>
editedBuilders = {
  'GlassActivityIndicatorStyle.builder': (
    const GlassActivityIndicator(
      style: GlassActivityIndicatorStyle(builder: _code),
    ),
    null,
  ),
  'GlassButtonStyle.builder': (
    _themed(
      const GlassButtonStyle(builder: _code),
      const GlassButton(onPressed: _nothing, child: Text('x')),
    ),
    null,
  ),
  'GlassSwitchStyle.builder': (
    _themed(const GlassSwitchStyle(builder: _code), _switch()),
    null,
  ),
  'GlassSliderStyle.builder': (
    _themed(const GlassSliderStyle(builder: _code), _slider()),
    null,
  ),
  'GlassSlider.semanticFormatterCallback': (_slider(formatter: _says), null),
  'GlassStepperStyle.builder': (
    _themed(const GlassStepperStyle(builder: _code), _stepper()),
    null,
  ),
  'GlassStepper.semanticFormatterCallback': (_stepper(formatter: _says), null),
  'GlassSegmentedControlStyle.builder': (
    _themed(const GlassSegmentedControlStyle(builder: _code), _segments()),
    null,
  ),
  'GlassPageControlStyle.builder': (
    _themed(const GlassPageControlStyle(builder: _code), _pageControl()),
    null,
  ),
  'GlassPageControl.semanticFormatterCallback': (
    _pageControl(formatter: _says),
    null,
  ),
  'GlassProgressViewStyle.builder': (
    _themed(const GlassProgressViewStyle(builder: _code), _progress()),
    null,
  ),
  'GlassTabBarStyle.builder': (
    _themed(const GlassTabBarStyle(builder: _code), _tabs()),
    null,
  ),
  'GlassTabBarCustomTrailing.builder': (
    _tabs(
      trailing: const GlassTabBarCustomTrailing(_code),
    ),
    null,
  ),
  'GlassSearchFieldStyle.builder': (
    _themed(const GlassSearchFieldStyle(builder: _code), _search()),
    null,
  ),
  'GlassTextFieldStyle.builder': (
    _themed(const GlassTextFieldStyle(builder: _code), _field()),
    null,
  ),
  'GlassPickerColumn.itemBuilder': (
    _wide(
      const GlassPicker(
        columns: [
          GlassPickerColumn.builder(
            itemCount: 5,
            value: 2,
            itemBuilder: _code,
            rowLabel: _says,
            onChanged: _nothing,
          ),
        ],
      ),
    ),
    null,
  ),
  'GlassPickerStyle.bandBuilder': (
    _themed(const GlassPickerStyle(bandBuilder: _code), _picker()),
    null,
  ),
  for (final (name, style) in const [
    ('dayBuilder', GlassDatePickerStyle(dayBuilder: _code)),
    ('titleBuilder', GlassDatePickerStyle(titleBuilder: _code)),
    ('arrowBuilder', GlassDatePickerStyle(arrowBuilder: _code)),
    ('weekdayBuilder', GlassDatePickerStyle(weekdayBuilder: _code)),
  ]) ...{
    'GlassDatePickerStyle.$name': (_themed(style, _date()), null),
    'GlassDatePickerStyle.$name, open': (
      _themed(style, _compact(mode: GlassDatePickerMode.date)),
      (tester) => tester.tap(find.byType(GlassCompactDatePicker)),
    ),
  },
  'GlassDatePickerStyle.labelBuilder': (
    _themed(const GlassDatePickerStyle(labelBuilder: _code), _compact()),
    null,
  ),
  'GlassDatePickerStyle.monthYearBuilder': (
    _themed(const GlassDatePickerStyle(monthYearBuilder: _code), _date()),
    (tester) => tester.tap(find.text('October 2026')),
  ),
  'GlassDatePicker.selectableDayPredicate': (_date(selectable: _open), null),
  'GlassCompactDatePicker.selectableDayPredicate, open': (
    _compact(mode: GlassDatePickerMode.date, selectable: _open),
    (tester) => tester.tap(find.byType(GlassCompactDatePicker)),
  ),
  'GlassListStyle.builder': (
    _themed(
      const GlassListStyle(builder: _code),
      GlassListSection(
        ids: const [1],
        children: const [GlassListRow(title: Text('x'), onPressed: _nothing)],
      ),
    ),
    null,
  ),
  'GlassSliverListSection.itemBuilder': (
    CustomScrollView(
      slivers: [
        GlassSliverListSection(
          itemCount: 3,
          itemBuilder: (context, index) => GlassListRow(title: _code()),
        ),
      ],
    ),
    null,
  ),
  'GlassListContextMenu.menuBuilder, open': (
    GlassListContextMenu<int>(
      menuBuilder: _entries,
      child: GlassListSection(
        ids: const [1],
        children: const [GlassListRow(title: Text('Row'))],
      ),
    ),
    (tester) => tester.longPress(find.text('Row')),
  ),
  for (final (name, widget) in const [
    (
      'GlassSurface.outline',
      GlassSurface(shape: LiquidPathShape(_outline), child: _wideBox),
    ),
    (
      'GlassSurface.interactive',
      GlassSurface.interactive(
        shape: LiquidPathShape(_outline),
        child: _wideBox,
      ),
    ),
    (
      'GlassClip',
      GlassClip(
        shape: LiquidPathShape(_outline),
        child: ColoredBox(color: _red, child: _wideBox),
      ),
    ),
    (
      'GlassButtonStyle.shape',
      GlassButton(
        onPressed: _nothing,
        style: GlassButtonStyle(shape: LiquidPathShape(_outline)),
        child: _wideBox,
      ),
    ),
    (
      'GlassHighlightPaint',
      GlassHighlightPaint.held(
        heldStates: {WidgetState.hovered},
        shape: LiquidPathShape(_outline),
        child: _wideBox,
      ),
    ),
  ])
    'LiquidPathShape in $name': (widget, null),
  'GlassBarItemStyle.builder': (
    _themed(
      const GlassNavigationBarStyle(
        itemStyle: GlassBarItemStyle(builder: _code),
      ),
      _bar(),
    ),
    null,
  ),
  'GlassMenuStyle.rowBuilder': (
    _themed(const GlassMenuStyle(rowBuilder: _code), _menu()),
    (tester) => tester.tap(find.text('Menu')),
  ),
  'GlassMenuStyle.headerBuilder': (
    _themed(
      const GlassMenuStyle(headerBuilder: _code),
      _menu(
        children: const [
          GlassMenuSection(title: 'Section', children: _menuItems),
        ],
      ),
    ),
    (tester) => tester.tap(find.text('Menu')),
  ),
  'GlassMenuStyle.submenuHeaderBuilder': (
    _themed(
      const GlassMenuStyle(submenuHeaderBuilder: _code),
      _menu(
        children: const [GlassSubmenu(title: 'More', children: _menuItems)],
      ),
    ),
    (tester) async {
      await tester.tap(find.text('Menu'));
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.tap(find.text('More'));
    },
  ),
  'GlassMenuStyle.backgroundBuilder': (
    _themed(const GlassMenuStyle(backgroundBuilder: _code), _menu()),
    (tester) => tester.tap(find.text('Menu')),
  ),
  'GlassMenuWidget.builder': (
    _menu(
      children: const [
        ..._menuItems,
        GlassMenuWidget(builder: _code),
      ],
    ),
    (tester) => tester.tap(find.text('Menu')),
  ),
  'GlassMenuAnchor.builder': (
    const GlassMenuAnchor(menuChildren: _menuItems, builder: _code),
    null,
  ),
  'GlassContextMenu.previewBuilder': (
    const GlassContextMenu(
      menuChildren: _menuItems,
      previewBuilder: _code,
      child: SizedBox(width: 120, height: 80, child: Text('Hold')),
    ),
    (tester) => tester.longPress(find.text('Hold')),
  ),
  'GlassContextMenu.accessoryBuilder': (
    const GlassContextMenu(
      menuChildren: _menuItems,
      accessoryBuilder: _code,
      child: SizedBox(width: 120, height: 80, child: Text('Hold')),
    ),
    (tester) => tester.longPress(find.text('Hold')),
  ),
  'GlassPopUpButtonStyle.builder': (
    _themed(const GlassPopUpButtonStyle(builder: _code), _popUp()),
    null,
  ),
  'GlassPageView.itemBuilder': (
    const GlassPageView.builder(itemCount: 3, itemBuilder: _code),
    null,
  ),
  'GlassSectionIndexStyle.titleBuilder': (
    _themed(
      const GlassSectionIndexStyle(titleBuilder: _code),
      const GlassSectionIndex(titles: ['A', 'B', 'C'], child: _box),
    ),
    null,
  ),
  'GlassSwipeActionsStyle.builder': (
    _themed(const GlassSwipeActionsStyle(builder: _code), _swipe()),
    (tester) => tester.drag(find.byKey(_row), const Offset(-200, 0)),
  ),
  'GlassTab.builder': (
    const GlassTabScaffold(
      tabs: [
        GlassTab(
          id: 'a',
          icon: Text('A'),
          label: Text('Tab A'),
          builder: _code,
        ),
        GlassTab(
          id: 'b',
          icon: Text('B'),
          label: Text('Tab B'),
          builder: _code,
        ),
      ],
    ),
    null,
  ),
  'GlassTooltipStyle.builder': (
    _themed(const GlassTooltipStyle(builder: _code), _tooltip()),
    (tester) => _hover(tester, find.text('Here')),
  ),
  for (final (name, style) in const [
    ('builder', GlassAlertStyle(builder: _code)),
    ('backgroundBuilder', GlassAlertStyle(backgroundBuilder: _code)),
    ('actionBuilder', GlassAlertStyle(actionBuilder: _code)),
  ])
    'GlassAlertStyle.$name': (
      _presents(
        (context) => showGlassAlert<int>(
          context: context,
          title: const Text('Title'),
          actions: const [GlassAlertAction(value: 1, child: Text('OK'))],
          style: style,
        ),
      ),
      _show,
    ),
  'showGlassSheet.builder': (
    _presents(
      (context) => showGlassSheet<void>(context: context, builder: _code),
    ),
    _show,
  ),
  for (final (name, style) in const [
    ('backgroundBuilder', GlassSheetStyle(backgroundBuilder: _code)),
    ('dragHandleBuilder', GlassSheetStyle(dragHandleBuilder: _code)),
  ])
    'GlassSheetStyle.$name': (
      _presents(
        (context) => showGlassSheet<void>(
          context: context,
          showDragHandle: true,
          style: style,
          builder: (_) => _box,
        ),
      ),
      _show,
    ),
  'showGlassFullScreen.builder': (
    _presents(
      (context) => showGlassFullScreen<void>(context: context, builder: _code),
    ),
    _show,
  ),
  'GlassPageRoute.builder': (
    _presents(
      (context) =>
          Navigator.of(context).push(GlassPageRoute<void>(builder: _code)),
    ),
    _show,
  ),
};
