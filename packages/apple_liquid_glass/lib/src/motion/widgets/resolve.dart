import 'package:apple_liquid_glass/src/motion/animation/clock.dart';
import 'package:apple_liquid_glass/src/motion/animation/transaction.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// A render object that places its presentation from this frame's layout,
/// in the frame's resolve phase: after the whole view is laid out, before
/// paint.
///
/// [resolve] may retarget values and mark paint, composited layers and
/// layout. Values it changes, on any clock, publish at once, so what draws
/// them shows this frame's
/// presentation, never the previous one. What it and the values' render
/// listeners mark for layout is laid out again in the same frame, and the
/// hosts that this layout schedules resolve again, a few rounds at most: a
/// value that one subtree's layout computes reaches another subtree's
/// layout in the frame that computed it.
///
/// A host's [resolve] runs in a frame for one of three reasons: its layout
/// in this frame called [scheduleResolve]; it answers [resolvesEveryFrame]
/// at its turn in a round, as a layout a round lays out again, or the
/// resolve of a shallower host, may move what it follows; or a resolve
/// round marked it for layout and that layout called [scheduleResolve]
/// again, which runs it in the next round of the same frame. A round
/// resolves its hosts from the shallowest down; after a bounded number of
/// rounds the rest waits for the next frame.
///
/// ```text
/// build -> layout (hosts call scheduleResolve)
///   -> resolve phase, one round after another:
///        from the shallowest host down: resolve it if it was scheduled
///        or answers resolvesEveryFrame; values publish
///        lay out again what the round marked
///        (scheduleResolve here schedules the next round)
///      once a frame that resolved any host is through its rounds: didResolve
///   -> compositing bits -> paint
/// ```
///
/// A render object that animates its own layout reads the app's
/// `withAnimation`, `withSpring`, `withoutAnimation` and `withTransaction`
/// around a change through `MotionTransaction.layoutAnimation`,
/// `MotionTransaction.layoutWait` and `MotionTransaction.layoutValue`.
///
/// See also:
///
///  * `MotionClock`, whose frame has the resolve phase.
///  * `RenderMotionFollowMixin`, for a render object that only hears values.
mixin MotionResolveHost on RenderObject {
  /// Places the presentation from this frame's layout.
  void resolve();

  /// Whether [resolve] runs in this round of the frame's resolve phase, not
  /// only after [scheduleResolve]: for what follows something that moves
  /// without laying the host out, such as a source under a scroll, under a
  /// layout a later round lays out again, or under a shallower host's
  /// resolve.
  ///
  /// It is asked in each round at the host's turn, once the view is laid
  /// out and the round's shallower hosts have resolved, so a host may answer
  /// from where what it follows stands then. It asks for no frames.
  bool get resolvesEveryFrame => false;

  /// Whether each frame of the view lays it out, whatever else the frame
  /// changed: for a layout that reads what moves without marking it, or that
  /// has to know when the frame's layout reaches it.
  ///
  /// It is asked at the end of a frame, for the next one, and asks for no
  /// frames. As after any layout, what it paints into is painted again. A frame
  /// held back from the engine ([RendererBinding.deferFirstFrame]) whose
  /// semantics are still to be gathered asks nothing: the one after it lays out
  /// what was marked.
  bool get laysOutEveryFrame => false;

  /// Called on every host of the view once the rounds of a frame are over, if
  /// any host resolved in it, whether this one did or not.
  ///
  /// Everything stands where the frame draws it now, also what a round after
  /// this host's last [resolve], or a deeper host in the same one, moved. A
  /// host that keeps where something stood for the next frame reads it here. It
  /// moves nothing and marks nothing.
  void didResolve() {}

  /// Asks for [resolve] in this frame's resolve phase; call it from layout.
  void scheduleResolve() {
    final owner = this.owner;
    if (owner != null) _ResolveOwner.of(owner)._schedule(this);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _ResolveOwner.of(owner)._add(this);
  }

  @override
  void detach() {
    final owner = this.owner;
    if (owner != null) _ResolveOwner._release(owner, this);
    super.detach();
  }
}

/// A render object that reads the frame's transaction
/// (`MotionTransaction.layoutAnimation`) where its content changes, without
/// resolving anything: while one is attached, what a transaction gives the
/// frame is kept until the frame has drawn, as it is for a
/// [MotionResolveHost].
@internal
mixin MotionTransactionReader on RenderObject {
  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _keepTransactions();
  }

  @override
  void detach() {
    _releaseTransactions();
    super.detach();
  }
}

/// Keeps the frame's transaction while it is in the tree, as a
/// [MotionTransactionReader] does, for a widget whose state reads it and that
/// has no render object of its own.
@internal
class const TransactionReader({super.child, super.key})
    extends SingleChildRenderObjectWidget {
  /// Keeps the frame's transaction around [child].
  this;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTransactionReader();
}

class _RenderTransactionReader()
    extends RenderProxyBox
    with MotionTransactionReader {}

int _transactionKeepers = 0;

void _keepTransactions() {
  if (_transactionKeepers++ == 0) {
    onLayoutTransaction = _ResolveOwner._clearAfterFrame;
  }
}

void _releaseTransactions() {
  if (--_transactionKeepers == 0) onLayoutTransaction = null;
}

/// Runs [action] in this frame after the layout of [view], before its hosts
/// resolve and it paints, and lays out what [action] changed: for what learns
/// in a build or a layout of a change it may only make outside one, and which
/// cannot wait for the next frame.
@internal
void runAfterLayout(PipelineOwner view, VoidCallback action) {
  _ResolveOwner.of(view)._afterLayout.add(action);
}

/// Has [mark] tell the semantics where [box] is once it rests, after a move by
/// paint alone: at the end of the first frame of its view that did not move it
/// again, or after which none is asked for, and at least every
/// [semanticsHeldFor] of a move that goes on.
///
/// A screen reader's focus does not chase what moves, and a frame that marks
/// one node has Flutter gather and send the semantics around it. This asks for
/// no frame of its own, and does nothing where nothing reads the view.
///
/// [box] calls [releaseSemanticsAtRest] as it detaches.
@internal
void markSemanticsAtRest(RenderObject box, VoidCallback mark) {
  final view = box.owner;
  if (view?.semanticsOwner == null) return;
  _ResolveOwner.of(view!)._hold(box, mark);
}

/// Lets go of a move of [box] the semantics have not heard of
/// ([markSemanticsAtRest]): one that comes back is read anew. Call it in
/// `detach`, before `super.detach`.
@internal
void releaseSemanticsAtRest(RenderObject box) {
  final owner = switch (box.owner) {
    final view? => _ResolveOwner._owners[view],
    null => null,
  };
  if (owner?._held.remove(box) != null && owner!._idle) owner._leave();
}

/// The longest a move by paint alone goes on, in seconds, before the semantics
/// hear where it is ([markSemanticsAtRest]).
@internal
const double semanticsHeldFor = 0.5;

// A move by paint alone the semantics have not heard of.
final class _HeldMove(final VoidCallback mark, final double since) {
  // Whether it went on since the view last painted.
  bool goesOn = true;
}

/// How many rounds a frame's resolve phase runs before what is still
/// scheduled waits for the next frame: layouts that keep scheduling each
/// other's resolve finish there.
@internal
const int resolveRounds = 8;

/// The resolve phase of one view: a child of the view's pipeline owner,
/// which Flutter flushes after the view's own phases. It resolves with the
/// view's compositing bits, when the view's layout, its child owners'
/// included, has finished and marking layout is allowed again, and lays
/// out again what the resolve marked.
///
/// It stays adopted while hosts are attached to the view and drops and
/// disposes itself with the last one, so the view's owner has no children
/// when it is disposed, and the semantics owner Flutter made for it once
/// semantics turned on goes with it.
final class _ResolveOwner._(final PipelineOwner _view) extends PipelineOwner {
  factory _ResolveOwner.of(PipelineOwner view) {
    final existing = _owners[view];
    if (existing != null) return existing;
    final owner = _ResolveOwner._(view);
    _owners[view] = owner;
    _keepTransactions();
    view.adoptChild(owner);
    return owner;
  }

  // It owns no render objects, so it never has semantics to send; Flutter
  // still asks for the callback once semantics turn on.
  this : super(onSemanticsUpdate: (_) {});

  static final Expando<_ResolveOwner> _owners = Expando<_ResolveOwner>();

  final Set<MotionResolveHost> _hosts = {};
  final Set<MotionResolveHost> _scheduled = {};

  // The hosts from the shallowest down, or null once one came or went: a
  // frame in which none resolves only walks them.
  List<MotionResolveHost>? _inOrder;

  final List<VoidCallback> _afterLayout = [];

  static void _release(PipelineOwner view, MotionResolveHost host) {
    final owner = _owners[view];
    if (owner == null) return;
    owner._hosts.remove(host);
    owner._inOrder = null;
    owner._scheduled.remove(host);
    if (owner._idle) owner._leave();
  }

  bool get _idle => _hosts.isEmpty && _afterLayout.isEmpty && _held.isEmpty;

  final Map<RenderObject, _HeldMove> _held = {};

  void _hold(RenderObject box, VoidCallback mark) {
    (_held[box] ??= _HeldMove(mark, _frameTime)).goesOn = true;
  }

  // The engine's stamp of the frame, in seconds.
  static double get _frameTime =>
      SchedulerBinding.instance.currentSystemFrameTimeStamp.inMicroseconds /
      1e6;

  // Once the view painted and before its semantics are gathered, marks what
  // rests.
  @override
  void flushPaint() {
    super.flushPaint();
    if (_view.semanticsOwner == null) _markForNextFrame();
    if (_held.isEmpty) return;
    final now = _frameTime;
    final more = SchedulerBinding.instance.hasScheduledFrame;
    _held.removeWhere((box, move) {
      if (more &&
          move.goesOn &&
          box.attached &&
          now - move.since < semanticsHeldFor) {
        move.goesOn = false;
        return false;
      }
      if (box.attached) move.mark();
      return true;
    });
    if (_idle) _leave(flushing: true);
  }

  // The semantics are gathered from what is laid out, so what the next frame
  // lays out in any case is marked after them.
  @override
  void flushSemantics() {
    super.flushSemantics();
    _markForNextFrame();
  }

  // Marked while a frame draws, a layout asks for no frame of its own.
  void _markForNextFrame() {
    for (final host in _hosts) {
      if (host.laysOutEveryFrame && _inView(host)) host.markNeedsLayout();
    }
  }

  // Goes from the view with its last host. A host may be the last to go in a
  // layout of the resolve phase.
  void _leave({bool flushing = false}) {
    if (_resolving || flushing) {
      // After the frame: none leaves the view's children while Flutter flushes
      // them one by one.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (_idle && identical(_owners[_view], this)) _leave();
      });
      return;
    }
    _owners[_view] = null;
    // What joined this for a frame it could not join the view in.
    final guests = <PipelineOwner>[];
    visitChildren(guests.add);
    guests.forEach(dropChild);
    _view.dropChild(this);
    guests.forEach(_view.adoptChild);
    dispose();
    _releaseTransactions();
  }

  static bool _clearing = false;

  // The transaction belongs to the layout of every view in the frame, and
  // each view resolves on its own after its layout.
  static void _clearAfterFrame() {
    if (_clearing) return;
    _clearing = true;
    final scheduler = SchedulerBinding.instance;
    // After the frame: only its end comes after the last view's layout.
    scheduler.addPostFrameCallback((_) {
      _clearing = false;
      clearLayoutTransaction();
    }, debugLabel: 'clearLayoutTransaction');
    scheduler.scheduleFrame();
  }

  void _add(MotionResolveHost host) {
    _hosts.add(host);
    _inOrder = null;
  }

  void _schedule(MotionResolveHost host) => _scheduled.add(host);

  List<MotionResolveHost> _hostsInOrder() {
    final last = _inOrder;
    if (last != null) {
      // A host moved in the tree changes its depth and tells nobody.
      var deepest = 0;
      for (final MotionResolveHost(:depth) in last) {
        if (depth < deepest) return _sortHosts();
        deepest = depth;
      }
      return last;
    }
    return _sortHosts();
  }

  List<MotionResolveHost> _sortHosts() =>
      _inOrder = _hosts.toList()..sort((a, b) => a.depth - b.depth);

  bool _inView(MotionResolveHost host) =>
      host.attached && identical(host.owner, _view);

  bool _resolving = false;

  @override
  void flushCompositingBits() {
    // The view's flush below calls back into this owner.
    if (_resolving) return;
    _resolving = true;
    try {
      if (_afterLayout.isNotEmpty) _runAfterLayout();
      _resolveRounds();
      if (_idle) _leave();
    } finally {
      _resolving = false;
    }
    super.flushCompositingBits();
  }

  void _runAfterLayout() {
    final due = List<VoidCallback>.of(_afterLayout);
    _afterLayout.clear();
    runResolvePhase(due, 'while changing the tree after its layout');
    _view.flushLayout();
    _view.flushCompositingBits();
  }

  void _resolveRounds() {
    for (var round = 0; round == 0 || _scheduled.isNotEmpty; round++) {
      if (round == resolveRounds) {
        SchedulerBinding.instance.scheduleFrame();
        break;
      }
      final scheduled = Set<MotionResolveHost>.of(_scheduled);
      _scheduled.clear();
      bool asks(MotionResolveHost host) =>
          _inView(host) &&
          (scheduled.contains(host) || host.resolvesEveryFrame);
      final hosts = _hostsInOrder();
      final first = hosts.indexWhere(asks);
      if (first < 0) {
        if (round == 0) return;
        break;
      }
      runResolvePhase([
        hosts[first].resolve,
        for (final host in hosts.skip(first + 1))
          () {
            if (asks(host)) host.resolve();
          },
      ], 'while resolving a layout motion');
      _view.flushLayout();
    }
    notifyGuarded([
      for (final host in _hosts) host.didResolve,
    ], 'while ending the resolve phase');
    _view.flushCompositingBits();
  }
}
