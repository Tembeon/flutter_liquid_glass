import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_example/gallery_bar.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/widgets.dart';

/// A round button that is dragged into a list: the rows make room where it
/// hovers, and it becomes the new row where it is dropped.
///
/// The gap and the row it turns into are one child of a [MotionLayout], under
/// one key, so the neighbors have moved once the finger lifts. The row is then
/// put where the button is ([LayoutMotion.placeItem]) and springs home. It
/// draws its own rect on the way ([MotionLayout.adoptItemOf]), which is why it
/// stretches from a disc to a row and is laid out once.
class const AddRowPage({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    hidesTabBar: true,
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: GlassNavigationBar(
      title: const Text('Add a row'),
      trailing: galleryItems(context),
    ),
    child: const _TaskList(),
  );
}

class const _TaskList() extends StatefulWidget {
  @override
  State<_TaskList> createState() => _TaskListState();
}

class _TaskListState() extends State<_TaskList> {
  static const _names = [
    'Repot the mint',
    'Mulch the beds',
    'Sharpen the shears',
    'Label the seeds',
  ];

  final _rows = [
    (id: 0, name: 'Water the basil'),
    (id: 1, name: 'Order seed trays'),
    (id: 2, name: 'Turn the compost'),
    (id: 3, name: 'Call the nursery'),
  ];
  // The id of the next row, which is the gap's while there is one.
  var _next = 4;
  int? _gap;

  // A new row is the button at first, all there from the start.
  final _layout = LayoutMotion(
    planner: const LayoutPlanner.flip(insert: MotionPose.identity),
  );
  final _list = MotionSource(debugLabel: 'list');
  final _button = MotionSource(debugLabel: 'button');

  // The button: how far a finger has it from home, how it is lifted, and how
  // far it is there, as it comes anew after each drop.
  final _away = MotionValue<Offset>(Offset.zero);
  final _lift = MotionValue<double>(1);
  final _there = MotionValue<double>(1);
  late final _scale = MotionSelection(() => _lift.value * _there.value);
  Offset _from = Offset.zero;

  late final _interactions = <Interaction>[
    DragInteraction(
      onStart: (_) => _from = _away.value,
      onUpdate: (drag) {
        _away.target = _from + drag.translation;
        _hover();
      },
      onEnd: (drag) => _gap == null ? _return(drag.velocity) : _drop(),
      onCancel: (_) => _return(Offset.zero),
    ),
    PressInteraction(
      onHighlightChanged: (t, {required highlighted}) =>
          _liftTo(highlighted ? 1.12 : 1),
      onTap: (_) => _drop(),
    ),
    // Without a finger the arrows and a screen reader's swipes move the gap,
    // and a tap drops the row there.
    CommandInteraction(
      onAdjust: (input) => _openGap(switch (input.command) {
        ValueCommand.toMinimum => 0,
        ValueCommand.toMaximum => _rows.length,
        ValueCommand.increase ||
        ValueCommand.increaseLarge => (_gap ?? _rows.length + 1) - 1,
        ValueCommand.decrease || ValueCommand.decreaseLarge => (_gap ?? -1) + 1,
      }),
    ),
  ];

  /// The button in the coordinates of the list, as it is drawn.
  Rect get _buttonInList {
    final list = _list.geometry!.rect;
    return _button.geometry!.rect.shift(-list.topLeft);
  }

  void _liftTo(double scale) =>
      withSpring(Spring.snappy, () => _lift.target = scale);

  void _hover() {
    final at = _buttonInList.center;
    final size = _list.geometry!.rect.size;
    if (at.dy < -40 || at.dy > size.height + 40) return _openGap(null);
    // Every place is as tall as a row, the gap too: it is the one the middle
    // of the button is over. The rows below the gap have moved by its height,
    // so to go by where they are would keep it a row behind the button.
    _openGap((at.dy / _Row.extentOf(context)).floor());
  }

  void _openGap(int? gap) {
    final to = gap?.clamp(0, _rows.length);
    if (to == _gap) return;
    if (to != null) MotionHaptic.selection.play(context);
    withSpring(Spring.snappy, () => setState(() => _gap = to));
  }

  void _return(Offset velocity) {
    _away.velocity = velocity;
    withSpring(Spring.bouncy, () => _away.target = Offset.zero);
    _liftTo(1);
    _openGap(null);
  }

  void _drop() {
    final row = (id: _next, name: _names[_next % _names.length]);
    final from = _buttonInList;
    MotionHaptic.mediumImpact.play(context);
    withSpring(const Spring(duration: 0.45, bounce: 0.2), () {
      setState(() {
        _rows.insert(_gap ?? _rows.length, row);
        _next++;
        _gap = null;
      });
    });
    // The row takes the gap's place, which the layout knows already. One
    // that a tap adds without a gap sets out once it is laid out.
    final key = ValueKey(row.id);
    _layout.contains(key)
        ? _layout.placeItem(_layout.clock.now, key, from)
        : _arrivals[key] = from;
    _away.target = Offset.zero;
    _lift.target = 1;
    _there.target = 0;
    withSpring(Spring.bouncy, () => _there.target = 1, delay: 0.1);
  }

  // The new rows that the coming layout has yet to place, and from where.
  final _arrivals = <Key, Rect>{};

  void _laidOut(LayoutChange change) {
    for (final MapEntry(key: row, value: from) in _arrivals.entries) {
      _layout.placeItem(change.time, row, from);
    }
    _arrivals.clear();
  }

  void _finish(int id) => withSpring(
    Spring.smooth,
    () => setState(() => _rows.removeWhere((row) => row.id == id)),
  );

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      GlassContentScroll(
        child: SingleChildScrollView(
          child: SafeArea(
            minimum: const EdgeInsets.fromLTRB(16, 0, 16, 120),
            child: MotionSourceBox(source: _list, child: _rowsAndGap()),
          ),
        ),
      ),
      SafeArea(
        minimum: const EdgeInsets.all(24),
        child: Align(
          alignment: AlignmentDirectional.bottomEnd,
          child: _addButton(),
        ),
      ),
    ],
  );

  Widget _rowsAndGap() => MotionLayout(
    motion: _layout,
    onLayout: _laidOut,
    raised: ValueKey(_next - 1),
    // As wide with no row left, or the last one would leave from another edge.
    layoutBuilder: (context, children) => SizedBox(
      width: double.infinity,
      child: Column(children: children),
    ),
    children: [
      for (var i = 0; i <= _rows.length; i++) ...[
        if (i == _gap)
          SizedBox(
            key: ValueKey(_next),
            height: _Row.extentOf(context),
            width: double.infinity,
          ),
        if (i < _rows.length)
          _Row(
            key: ValueKey(_rows[i].id),
            name: _rows[i].name,
            layout: _layout,
            onDone: () => _finish(_rows[i].id),
          ),
      ],
    ],
  );

  Widget _addButton() => MotionTransition(
    offset: _away,
    scale: _scale,
    opacity: _there,
    child: InputRegion(
      interactions: _interactions,
      semantics: SemanticsProperties(
        button: true,
        label: 'Add a row',
        value: switch (_gap) {
          null => 'At the end',
          0 => 'At the top',
          final gap => 'After ${_rows[gap - 1].name}',
        },
        increasedValue: 'Higher',
        decreasedValue: 'Lower',
      ),
      child: MotionSourceBox(
        source: _button,
        child: const GlassSurface(
          glass: Glass.regular(tint: GlassColors.systemBlue),
          child: SizedBox.square(dimension: _Row.disc, child: _Plus()),
        ),
      ),
    ),
  );
}

class const _Plus() extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      const Icon(CupertinoIcons.add, size: 28, color: Color(0xFFFFFFFF));
}

/// A row that draws its place in the layout itself. One that sets out from the
/// button is the button at first.
class const _Row({
  required final String name,
  required final LayoutMotion layout,
  required final VoidCallback onDone,
  super.key,
}) extends StatefulWidget {
  static const disc = 60.0;

  /// The height of a row: two lines of a large text, or one with room.
  static double extentOf(BuildContext context) => math.max(
    68,
    MediaQuery.textScalerOf(context).scale(17) * 1.3 * 2 + 20,
  );

  @override
  State<_Row> createState() => _RowState();
}

class _RowState() extends State<_Row> {
  ValueListenable<LayoutItem>? _item;
  bool _isRtl = false;

  // Where the row is drawn, from where it is laid out, and how much of a row
  // it is by now.
  late final _place = MotionSelection(() {
    final LayoutItem(:rect, :pose) = _item!.value;
    final home = widget.layout.laidOut(widget.key!) ?? rect;
    return (
      rect: rect.shift(-home.topLeft),
      opacity: pose.opacity.clamp(0.0, 1.0),
      grown: Ramp.fraction(rect.width, _Row.disc, home.width * 0.9),
    );
  });
  late final _words = MotionSelection(
    () => _place.value.opacity * const Ramp(start: 0.4).at(_place.value.grown),
  );
  late final _plus = MotionSelection(
    () => 1 - const Ramp(end: 0.3).at(_place.value.grown),
  );
  // The words keep to the edge a line starts at.
  late final _offset = MotionSelection(() {
    final (:rect, opacity: _, grown: _) = _place.value;
    final width = widget.layout.laidOut(widget.key!)?.width ?? rect.width;
    return _isRtl ? rect.topRight - Offset(width, 0) : rect.topLeft;
  });
  late final _middle = MotionSelection(
    () => _place.value.rect.center - const Offset(_Row.disc / 2, _Row.disc / 2),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isRtl = Directionality.of(context) == TextDirection.rtl;
    _item = MotionLayout.maybeItemOf(context);
    MotionLayout.adoptItemOf(context);
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Card(
      _place,
      from: GlassDynamicColor.resolve(GlassColors.systemBlue, context),
      to: GlassDynamicColor.resolve(
        GlassColors.secondarySystemGroupedBackground,
        context,
      ),
    ),
    child: SizedBox(
      height: _Row.extentOf(context),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            width: _Row.disc,
            height: _Row.disc,
            child: IgnorePointer(
              child: MotionTransition(
                offset: _middle,
                opacity: _plus,
                child: const _Plus(),
              ),
            ),
          ),
          Positioned.fill(
            child: MotionTransition(
              offset: _offset,
              opacity: _words,
              child: Row(
                children: [
                  GlassButton.plain(
                    onPressed: widget.onDone,
                    semanticLabel: 'Done: ${widget.name}',
                    child: const Icon(CupertinoIcons.circle, size: 24),
                  ),
                  Expanded(
                    child: Text(
                      widget.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Card(
  final MotionSelection<({Rect rect, double opacity, double grown})> place, {
  required final Color from,
  required final Color to,
}) extends CustomPainter {
  this : super(repaint: place.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final (:rect, :opacity, :grown) = place.value;
    // A disc fills its rect, and a row leaves a gap to its neighbors.
    final box = EdgeInsets.symmetric(vertical: 4 * grown).deflateRect(rect);
    final radius = Radius.circular((box.shortestSide / 2).clamp(0, 30));
    final color = Color.lerp(from, to, grown)!;
    canvas.drawRSuperellipse(
      RSuperellipse.fromRectAndRadius(box, radius),
      Paint()..color = color.withValues(alpha: color.a * opacity),
    );
  }

  @override
  bool shouldRepaint(_Card oldDelegate) =>
      place != oldDelegate.place ||
      from != oldDelegate.from ||
      to != oldDelegate.to;
}
