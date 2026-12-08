part of 'date_picker.dart';

class _TimeWheelsState() extends State<GlassTimePicker> {
  late int _hour = _bounded(widget.value).hour;
  late int _minute = _rounded(_bounded(widget.value).minute);
  late (int, int) _emitted;
  bool? _twentyFourShown;
  int _hourLaps = 0;
  bool _meridiemSteps = false;

  bool get _twentyFour => use24HourFormatAt(context, widget.use24HourFormat);
  int get _hourCount => _twentyFour ? 24 : 12;
  int get _step => widget.minuteInterval;
  int get _minuteCount => 60 ~/ _step;
  bool get _enabled => widget.onChanged != null;
  bool get _pm => _hour >= 12;

  int _rounded(int minute) => minute - minute % _step;

  @override
  void initState() {
    super.initState();
    _emitted = (_hour, _minute);
  }

  @override
  void didUpdateWidget(GlassTimePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reformatted = _formatChanged();
    if (reformatted ||
        widget.value != oldWidget.value ||
        widget.minuteInterval != oldWidget.minuteInterval ||
        widget.minimumDate != oldWidget.minimumDate ||
        widget.maximumDate != oldWidget.maximumDate) {
      _sync(_bounded(widget.value));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_formatChanged()) _sync(_bounded(widget.value));
  }

  bool _formatChanged() {
    final was = _twentyFourShown;
    _twentyFourShown = _twentyFour;
    return was != null && was != _twentyFourShown;
  }

  DateTime _bounded(DateTime value) =>
      GlassDateBounds(widget.minimumDate, widget.maximumDate).clamp(value);

  void _sync(DateTime value) {
    // An hour the app sets jumps the day period; only the hour wheel's own
    // wrap turns it in a step.
    if (value.hour != _hour) _meridiemSteps = false;
    _hour = value.hour;
    _minute = _rounded(value.minute);
    _emitted = (_hour, _minute);
  }

  bool _settled(ScrollEndNotification notification) {
    if (_emitted != (_hour, _minute)) {
      _emitted = (_hour, _minute);
      final v = widget.value;
      widget.onChanged?.call(
        _bounded(DateTime(v.year, v.month, v.day, _hour, _minute)),
      );
    }
    return false;
  }

  String _hourText(int h) {
    if (_twentyFour) return _two(h);
    return '${h == 0 ? 12 : h}';
  }

  void _hourChanged(int row) {
    final laps = _hourLaps;
    _hourLaps = 0;
    final pm = laps.isOdd != _pm;
    setState(() {
      _meridiemSteps = pm != _pm;
      _hour = _twentyFour ? row : row + (pm ? 12 : 0);
    });
  }

  void _minuteChanged(int row) => setState(() => _minute = row * _step);

  void _meridiemChanged(int row) {
    final pm = row == 1;
    if (pm == _pm) return;
    setState(() => _hour = _hour % 12 + (pm ? 12 : 0));
  }

  Widget _column(_WheelColumn column, Widget wheel) => Positioned(
    left: column.left - _WheelMetrics.inset,
    width: column.width,
    top: 0,
    bottom: 0,
    child: wheel,
  );

  @override
  Widget build(BuildContext context) {
    final look = GlassDatePickerStyleInternal.resolve(context, widget.style);
    final loc = GlassLocalizations.of(context);
    final twelve = !_twentyFour;
    final hour = twelve ? _WheelMetrics.hour12 : _WheelMetrics.hour24;
    final minute = twelve ? _WheelMetrics.minute12 : _WheelMetrics.minute24;
    const geometry = _WheelMetrics.geometry;
    final wheels = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: _WheelMetrics.inset,
        vertical: _WheelMetrics.top,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: _WheelMetrics.bandInset,
            right: _WheelMetrics.bandInset,
            height: _WheelMetrics.band,
            child: _wheelBand(look),
          ),
          Positioned.fill(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: geometry.fade.shade,
              child: Stack(
                children: [
                  _column(
                    hour,
                    _wheel(
                      geometry: geometry,
                      look: look,
                      count: _hourCount,
                      text: _hourText,
                      value: _hour % _hourCount,
                      label: loc.hourLabel,
                      alignment: twelve
                          ? Alignment.centerRight
                          : Alignment.center,
                      padding: EdgeInsets.only(
                        right: twelve ? _WheelMetrics.hour12End : 0,
                      ),
                      onChanged: _enabled ? _hourChanged : null,
                      onWrapped: (laps) => _hourLaps = laps,
                      rowsKey: _twentyFour,
                      context: context,
                    ),
                  ),
                  _column(
                    minute,
                    _wheel(
                      geometry: geometry,
                      look: look,
                      count: _minuteCount,
                      text: (int i) => _two(i * _step),
                      value: _minute ~/ _step,
                      label: loc.minuteLabel,
                      onChanged: _enabled ? _minuteChanged : null,
                      rowsKey: _step,
                      context: context,
                    ),
                  ),
                  if (twelve)
                    _column(
                      _WheelMetrics.meridiem,
                      _wheel(
                        geometry: geometry,
                        look: look,
                        count: 2,
                        looping: false,
                        animatesValue: _meridiemSteps,
                        text: (int i) => i == 0
                            ? loc.anteMeridiemAbbreviation
                            : loc.postMeridiemAbbreviation,
                        value: _pm ? 1 : 0,
                        label: loc.dayPeriodLabel,
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.only(
                          left: _WheelMetrics.meridiemStart,
                        ),
                        onChanged: _enabled ? _meridiemChanged : null,
                        rowsKey: loc,
                        context: context,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    return DefaultTextStyle(
      style: look.labelStyle(context, GlassTextScale.fixed(context)),
      child: SizedBox.fromSize(
        size: DatePickerMotion.timeSize,
        child: _enabled
            ? NotificationListener<ScrollEndNotification>(
                onNotification: _settled,
                child: wheels,
              )
            : AbsorbPointer(child: wheels),
      ),
    );
  }
}
