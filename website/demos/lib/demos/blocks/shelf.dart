import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/rendering.dart' show SliverConstraints;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Print(final int number, final Photo photo) {
  int get price => 20 + number * 37 % 80;
}

final prints = [
  for (var i = 0; i < 3000; i++) Print(i + 1, Photo.values[i * 5 % 6]),
];

class const ShelfPage({super.key}) extends StatefulWidget {
  @override
  State<ShelfPage> createState() => _ShelfPageState();
}

class _ShelfPageState() extends State<ShelfPage> {
  var _cheap = false;
  var _columns = 2;

  late final _under50 = [
    for (final print in prints)
      if (print.price < 50) print,
  ];

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: const Text('Prints'),
      trailing: [
        GlassBarItem(
          key: const ValueKey('columns'),
          icon: Icon(
            _columns == 2
                ? CupertinoIcons.square_grid_3x2
                : CupertinoIcons.square_grid_2x2,
          ),
          semanticLabel: _columns == 2 ? 'Three columns' : 'Two columns',
          onPressed: () => withSpring(
            Spring.smooth,
            () => setState(() => _columns = 5 - _columns),
          ),
        ),
        GlassBarItem(
          icon: const Icon(CupertinoIcons.tag),
          semanticLabel: r'Under $50',
          isSelected: _cheap,
          onPressed: () =>
              withSpring(Spring.smooth, () => setState(() => _cheap = !_cheap)),
        ),
      ],
    ),
    child: PinchGrid<Print>(
      items: _cheap ? _under50 : prints,
      columns: _columns,
      onColumnsChanged: (columns) => setState(() => _columns = columns),
      itemBuilder: (context, print) => PrintCell(print),
    ),
  );
}

class const PrintCell(final Print print, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(4),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image(image: print.photo.image, fit: BoxFit.cover),
        Align(
          alignment: AlignmentDirectional.bottomStart,
          child: ColoredBox(
            color: const Color(0xCC000000),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              child: Text(
                '\$${print.price}',
                style: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 12),
                maxLines: 1,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

// #docregion grid
/// Square cells in two columns or three, which follow two fingers from the one
/// to the other. Only the cells in view are built.
class const PinchGrid<T extends Object>({
  required final List<T> items,
  required final int columns,
  required final ValueChanged<int> onColumnsChanged,
  required final Widget Function(BuildContext context, T item) itemBuilder,
  super.key,
}) extends StatefulWidget {
  @override
  State<PinchGrid<T>> createState() => _PinchGridState<T>();
}

class _PinchGridState<T extends Object>() extends State<PinchGrid<T>> {
  final _layout = LayoutMotion(
    planner: const LayoutPlanner.flip(
      insert: MotionPose(scale: 0.8, opacity: 0),
      remove: MotionPose(scale: 0.8, opacity: 0),
    ),
  );
  final _scroll = ScrollController();
  bool _rtl = false;
  double _width = 1;
  double _start = 0;
  // How far the fingers have come toward the other count of columns, null while
  // none pinch, and the cell between them, which stays there.
  double? _toward;
  int _anchor = 0;

  int get _other => 5 - widget.columns;

  Rect _cell(int i, int columns) {
    final side = _width / columns;
    final x = _rtl ? columns - 1 - i % columns : i % columns;
    return Rect.fromLTWH(x * side, i ~/ columns * side, side, side);
  }

  /// Where a cell is, [t] of the way to the other columns.
  Rect _between(int i, double t) {
    final (from, to) = (_cell(_anchor, widget.columns), _cell(_anchor, _other));
    final stays = Offset(0, from.center.dy - to.center.dy);
    return Rect.lerp(
      _cell(i, widget.columns),
      _cell(i, _other).shift(stays),
      t,
    )!;
  }

  // #docregion pinch
  late final _pinch = PinchInteraction(
    onStart: (pinch) {
      final at = Offset(
        pinch.focalPoint.dx,
        _scroll.offset + pinch.focalPoint.dy - _start,
      );
      _anchor = _first;
      for (var i = _first; i < _last; i++) {
        if (_cell(i, widget.columns).contains(at)) _anchor = i;
      }
    },
    onUpdate: (pinch) {
      final whole = widget.columns / _other;
      final t = ((pinch.scale - 1) / (whole - 1)).clamp(0.0, 1.0);
      setState(() => _toward = t);
      final now = _layout.clock.now;
      _eachShown((id, i) => _layout.holdItem(now, id, _between(i, t)));
    },
    onEnd: (_) => _letGo(),
    onCancel: (_) => _letGo(),
  );

  void _letGo() {
    // Also told as the page goes under the fingers.
    if (!mounted) return;
    final turns = (_toward ?? 0) > 0.4;
    final at = _scroll.hasClients ? _scroll.offset : 0.0;
    var moved = 0.0;
    if (turns) {
      // The rows are others: the scroll goes along with the cell that stays.
      final from = _cell(_anchor, widget.columns).center.dy;
      moved = math.max(-at, _cell(_anchor, _other).center.dy - from);
      final now = _layout.clock.now;
      _eachShown((id, _) {
        final drawn = _layout.item(id).rect;
        _layout.holdItem(now, id, drawn.translate(0, moved));
      });
    }
    final columns = turns ? _other : widget.columns;
    setState(() => _toward = null);
    if (turns) {
      _scroll.jumpTo(at + moved);
      widget.onColumnsChanged(columns);
    }
    // Let go once they are laid out where they go.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final now = _layout.clock.now;
      for (final id in _layout.ids.toList()) {
        if (!_layout.isHeld(id)) continue;
        _layout.releaseItem(now, id, animation: Spring.snappy);
      }
    });
  }
  // #enddocregion pinch

  void _eachShown(void Function(Object id, int i) tell) {
    final shown = {for (final id in _layout.ids) id};
    for (var i = _first; i < _last; i++) {
      final id = ValueKey(widget.items[i]);
      if (shown.contains(id)) tell(id, i);
    }
  }

  int _first = 0;
  int _last = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InputRegion(
    interactions: [_pinch],
    child: CustomScrollView(
      controller: _scroll,
      slivers: [
        SliverSafeArea(
          sliver: SliverLayoutBuilder(
            builder: (context, view) {
              _rtl = Directionality.of(context) == TextDirection.rtl;
              _width = view.crossAxisExtent;
              _start = view.precedingScrollExtent;
              return SliverToBoxAdapter(child: _cells(view));
            },
          ),
        ),
      ],
    ),
  );

  Widget _cells(SliverConstraints view) {
    final (items, columns) = (widget.items, widget.columns);
    final side = _width / columns;
    final rows = (items.length / columns).ceil();
    // While fingers pinch, also the rows that come to show between them.
    final more =
        250 + (_toward == null ? 0 : 0.5 * view.viewportMainAxisExtent);
    final top = math.max(0, view.scrollOffset - more);
    final bottom = view.scrollOffset + view.remainingPaintExtent + more;
    _first = math.min(top ~/ side, rows) * columns;
    _last = math.min((bottom / side).ceil() * columns, items.length);
    return MotionLayout(
      motion: _layout,
      layoutBuilder: (context, cells) => SizedBox(
        height: rows * side,
        child: Stack(clipBehavior: Clip.none, children: cells),
      ),
      children: [
        for (var i = _first; i < _last; i++)
          Positioned.fromRect(
            key: ValueKey(items[i]),
            rect: _cell(i, columns),
            child: MotionItemSize(child: widget.itemBuilder(context, items[i])),
          ),
      ],
    );
  }
}
// #enddocregion grid
// #enddocregion

const demo = Demo(frame: DemoFrame.phone, child: ShelfPage());
