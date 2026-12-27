part of 'bar.dart';

/// iPhone Duo's column of bars where a container of columns draws it: over
/// all of them, for the bars of the one that has it.
///
/// Right to left a split view's primary column stands under the window's
/// column, which has the secondary's items: a bar that drew its own there would
/// lie under the primary column and out of the reach of a finger.
///
/// Measured on the iOS 27.2 simulator (fold passport, "RTL").
@internal
final class GlassBarColumnOwner() {
  final Set<GlassBarHost> _hosts = {};
  Element? _view;
  _RenderColumnBands? _box;

  // [host]'s pages give their items to this column from now on.
  void _take(GlassBarHost host) {
    if (_hosts.add(host)) _changed();
  }

  // They no longer do.
  void _letGo(GlassBarHost host) {
    if (_hosts.remove(host)) _changed();
  }

  // The bands are built again in this frame, as a bar's view is
  // ([_Bar.rebuild]), or in the next where this one has laid out.
  void _changed() {
    final box = _box;
    if (box != null &&
        box.attached &&
        SchedulerBinding.instance.schedulerPhase ==
            SchedulerPhase.persistentCallbacks) {
      box.scheduleResolve();
      return;
    }
    _build();
  }

  void _build() {
    if (_view case final view? when view.mounted) view.markNeedsBuild();
  }
}

/// Gives the bars of [child] the column [owner] draws, in [box]; a box of null
/// is that of the window around them, whose column each bar draws itself.
@internal
class const GlassBarColumnScope({
  /// Who draws the column.
  required final GlassBarColumnOwner? owner,

  /// The box the column runs down.
  required final BarColumnBox? box,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Gives [child] the column of [owner].
  this;

  /// The scope around [context] in its presentation, or null outside any and
  /// in one that gives no column.
  static GlassBarColumnScope? maybeOf(BuildContext context) =>
      switch (ofSamePresentation<GlassBarColumnScope>(context)) {
        final scope? when scope.box != null => scope,
        _ => null,
      };

  /// The box of the column that the bars at [context] give their items to, or
  /// null where they keep them in their rows, as beside tabs that stand
  /// elsewhere.
  static BarColumnBox? boxOf(BuildContext context) {
    final box = maybeOf(context)?.box ?? BarRoom.columnBoxOf(context);
    return box == null || GlassChrome.columnTabsOf(context) == null
        ? null
        : box;
  }

  @override
  bool updateShouldNotify(GlassBarColumnScope oldWidget) {
    if (!identical(owner, oldWidget.owner)) return true;
    final (box, old) = (this.box, oldWidget.box);
    if (box == null || old == null) return box != old;
    return box.column != old.column ||
        box.size != old.size ||
        !listEquals(box.occlusions, old.occlusions);
  }
}

/// The column of [owner]: the band of each bar that gives it items, down the
/// box it is given.
@internal
class const GlassColumnBands({
  /// Who takes the bars' items.
  required final GlassBarColumnOwner owner,
  super.key,
}) extends StatelessWidget {
  /// Draws the column of [owner].
  this;

  @override
  Widget build(BuildContext context) => _ColumnBandsBox(
    owner: owner,
    child: _MarkedBuilder(
      build: (context) {
        owner._view = context as Element;
        return Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            for (final host in owner._hosts)
              _BarBuild(
                key: ObjectKey(host),
                bar: host._bars[GlassBarKind.column]!,
                child: _Band(bar: host._bars[GlassBarKind.column]!),
              ),
          ],
        );
      },
    ),
  );
}

class const _ColumnBandsBox({
  required final GlassBarColumnOwner owner,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderColumnBands createRenderObject(BuildContext context) =>
      _RenderColumnBands(owner);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderColumnBands renderObject,
  ) => renderObject.columns = owner;
}

class _RenderColumnBands(var GlassBarColumnOwner _columns)
    extends RenderProxyBox
    with MotionResolveHost {
  GlassBarColumnOwner get columns => _columns;
  set columns(GlassBarColumnOwner value) {
    if (identical(value, _columns)) return;
    if (attached) _leave();
    _columns = value;
    if (attached) value._box = this;
  }

  void _leave() {
    if (identical(_columns._box, this)) _columns._box = null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _columns._box = this;
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }

  @override
  void resolve() => _columns._build();
}

/// Gives the bars of [child] one set of bars between them, which stand over
/// [child] and give the column in [box] their items: for a part of a page, such
/// as a column of a split view, whose bars know nothing of the page around it,
/// and for a page of no glass page route, as a presentation has.
@internal
class const GlassSharedBars({
  /// The box the column runs down, or null where there is none: each bar of
  /// [child] stands on its own then, as in no glass page route.
  required final BarColumnBox? box,

  /// The content whose bars these are.
  required final Widget child,

  /// Who draws the column, or null for these bars themselves, in the part's own
  /// box.
  final GlassBarColumnOwner? owner,
  super.key,
}) extends StatefulWidget {
  /// Shares bars between those of [child].
  this;

  @override
  State<GlassSharedBars> createState() => _GlassSharedBarsState();
}

class _GlassSharedBarsState() extends State<GlassSharedBars> {
  late final _host = GlassBarHost.standalone(
    clock: MotionClockScope.of(context),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _host._outerNavigator = Navigator.maybeOf(context);
  }

  @override
  void dispose() {
    _host.detach(_host.standaloneLink);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shared = widget.box != null;
    return GlassBarColumnScope(
      owner: widget.owner,
      box: widget.box,
      child: TabbedParts(
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            ReadingPart(
              order: 1,
              child: _LinkScope(
                link: shared ? _host.standaloneLink : null,
                child: widget.child,
              ),
            ),
            if (shared) ...[
              ReadingPart(
                order: 0,
                child: GlassBarView(host: _host, kind: GlassBarKind.navigation),
              ),
              ReadingPart(
                order: 2,
                child: GlassBarView(host: _host, kind: GlassBarKind.toolbar),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
