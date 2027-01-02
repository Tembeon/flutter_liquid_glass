import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui';

import 'package:apple_liquid_glass/src/motion_laws/menu_fusion.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_outline_math.dart';
import 'package:meta/meta.dart';

/// Background isolates that fuse menu silhouettes ahead of the frames
/// that show them.
///
/// The UI isolate posts, each frame, the inputs it expects the next
/// `MenuFusion.prefetchFrames` frames to fuse ([request]: the menu shape,
/// the button shape, the fusion radius and whether the field is wanted,
/// `MenuFusion.encode`);
/// a worker computes `menuSilhouetteParts` and sends the parts back,
/// the field samples without a copy, or the edge alone when the request
/// asks for no field. Up to [poolSize] workers run, one request each;
/// requests made while every worker runs wait, the [waitingLimit] newest
/// of them, for the first worker that returns. [take] hands out an arrived
/// fusion whose inputs are within a tolerance of the
/// inputs the frame fuses; [reset] drops what no frame will read.
///
/// The workers spawn on demand, or before it ([start]), and live for the
/// isolate's lifetime; they fail closed - any error stops them, and every
/// fusion is then computed where it is needed.
@internal
abstract final class FusionWorker() {
  /// Whether this device runs the worker: only with at least six CPU
  /// cores, since on fewer the workers compete with the UI and raster
  /// threads and cost more frames than they save.
  static final bool supported = Platform.numberOfProcessors >= 6;

  /// The most workers that run at once.
  static const int poolSize = 4;

  /// The most requests that wait for a worker.
  static const int waitingLimit = 3;

  /// The most arrived fusions kept for [take].
  static const int keep = 9;

  static final List<_Worker> _workers = [];
  static ReceivePort? _port;
  static bool _failed = false;
  static final List<_Request> _waiting = [];
  static final List<(_Request, OutlineParts)> _ready = [];

  /// Starts the workers the requests of one frame take, unless some run.
  ///
  /// The first request starts the first worker otherwise, in the frame that
  /// builds what it is for, and a worker that comes up beside the frame slows
  /// it down.
  static void start() {
    if (_failed || _workers.isNotEmpty) return;
    final port = _port ??= _listen();
    for (var frame = 0; frame < MenuFusion.prefetchFrames; frame++) {
      _spawn(port);
    }
  }

  /// Asks a worker for the fusion of [inputs], which the frame at time [at] is
  /// expected to draw, on behalf of [owner], the requester a later [reset] can
  /// drop alone.
  ///
  /// A request whose inputs are within [_sameRequest] of one waiting,
  /// being computed or arrived is dropped: a motion predicts each frame
  /// from several frames before it, and the predictions agree.
  static void request(
    Float64List inputs, {
    required double at,
    Object? owner,
  }) {
    if (_failed) return;
    if (_known(inputs)) return;
    final request = (inputs: inputs, at: at, owner: owner);
    final port = _port ??= _listen();
    for (final worker in _workers) {
      if (!worker.busy && worker.send != null) {
        worker.dispatch(request);
        return;
      }
    }
    _waiting.add(request);
    if (_waiting.length > waitingLimit) _waiting.removeAt(0);
    if (_workers.length < poolSize &&
        _workers.every((_Worker worker) => worker.send != null)) {
      _spawn(port);
    }
  }

  /// An arrived fusion whose every geometric input is within [tolerance] of
  /// [inputs], whose fusion radius samples the same grid with the same kernel
  /// (`MenuFusion.sameGrid`) and that carries the field when [inputs] ask for
  /// it, the newest such; it is handed out once, and the fusions of the frames
  /// before its own are dropped.
  ///
  /// The workers run side by side, so the fusion of a later frame may arrive
  /// first: it stays for its frame.
  ///
  /// A fusion with its field serves a request for the edge alone too.
  static OutlineParts? take(Float64List inputs, double tolerance) {
    for (var k = _ready.length - 1; k >= 0; k--) {
      final (request, parts) = _ready[k];
      if (_matches(request.inputs, inputs, tolerance)) {
        _ready
          ..removeAt(k)
          ..removeWhere((earlier) => earlier.$1.at < request.at);
        return parts;
      }
    }
    return null;
  }

  /// How close, in logical pixels, two requests' inputs are for the later
  /// to add nothing.
  static const double _sameRequest = MenuFusion.prefetchTolerance / 50;

  static bool _known(Float64List inputs) {
    bool same(Float64List other) {
      if (other[MenuFusion.fieldInput] != inputs[MenuFusion.fieldInput]) {
        return false;
      }
      for (var i = 0; i < MenuFusion.inputCount; i++) {
        if (!((other[i] - inputs[i]).abs() <= _sameRequest)) return false;
      }
      return true;
    }

    for (final waiting in _waiting) {
      if (same(waiting.inputs)) return true;
    }
    for (final worker in _workers) {
      if (worker.busy && !worker.stale && same(worker.request!.inputs)) {
        return true;
      }
    }
    for (final (ready, _) in _ready) {
      if (same(ready.inputs)) return true;
    }
    return false;
  }

  static bool _matches(Float64List a, Float64List b, double tolerance) {
    for (var i = 0; i < MenuFusion.inputCount; i++) {
      if (i == MenuFusion.fieldInput) continue;
      if (!((a[i] - b[i]).abs() <= tolerance)) return false;
    }
    return (a[MenuFusion.fieldInput] != 0 || b[MenuFusion.fieldInput] == 0) &&
        MenuFusion.sameGrid(
          a[MenuFusion.radiusInput],
          b[MenuFusion.radiusInput],
        );
  }

  /// Whether fusions have arrived that [take] has not handed out.
  @visibleForTesting
  static bool get debugHasReady => _ready.isNotEmpty;

  /// Whether every fusion asked for has arrived.
  @visibleForTesting
  static bool get debugIsIdle =>
      _waiting.isEmpty && _workers.every((worker) => !worker.busy);

  /// How many workers have been started.
  @visibleForTesting
  static int get debugStarted => _workers.length;

  /// Stops the workers, as before the first one started.
  @visibleForTesting
  static void debugStop() {
    _fail();
    _workers.clear();
    _port = null;
    _failed = false;
  }

  /// Drops the fusions and the requests not yet handed out, those of
  /// [owner] alone when it is given; the fusions the workers are computing
  /// for them now are dropped when they arrive.
  static void reset({Object? owner}) {
    bool mine(_Request request) =>
        owner == null || identical(request.owner, owner);
    _ready.removeWhere((ready) => mine(ready.$1));
    _waiting.removeWhere(mine);
    for (final worker in _workers) {
      if (worker.busy && mine(worker.request!)) worker.stale = true;
    }
  }

  static ReceivePort _listen() {
    final port = ReceivePort('menu fusion');
    port.listen(_receive);
    return port;
  }

  static void _spawn(ReceivePort port) {
    final worker = _Worker(_workers.length);
    _workers.add(worker);
    unawaited(
      Isolate.spawn(
        _main,
        (port.sendPort, worker.index),
        debugName: 'menu fusion ${worker.index}',
      ).then<void>((Isolate isolate) {
        if (_failed) {
          isolate.kill(priority: Isolate.immediate);
          return;
        }
        worker.isolate = isolate;
        isolate.addOnExitListener(port.sendPort, response: false);
      }, onError: (Object _) => _fail()),
    );
  }

  static void _fail() {
    _failed = true;
    for (final worker in _workers) {
      worker.send = null;
      worker.isolate?.kill(priority: Isolate.immediate);
      worker.isolate = null;
    }
    reset();
    _port?.close();
  }

  static void _receive(Object? message) {
    switch (message) {
      case (final int index, final SendPort send):
        final worker = _workers[index];
        worker.send = send;
        _next(worker);
      case [
        final int index,
        final Float64List points,
        final Int32List loops,
        final _SentGrid? grid,
      ]:
        final worker = _workers[index];
        if (!worker.stale) {
          _ready.add((
            worker.request!,
            OutlineParts(
              points: points,
              loops: loops,
              grid: switch (grid) {
                final grid? => (
                  samples: grid.samples.materialize().asFloat32List(),
                  cols: grid.cols,
                  rows: grid.rows,
                  origin: Offset(grid.x, grid.y),
                  step: grid.step,
                ),
                null => null,
              },
            ),
          ));
          if (_ready.length > keep) _ready.removeAt(0);
        }
        worker.busy = false;
        worker.stale = false;
        _next(worker);
      default:
        _fail();
    }
  }

  static void _next(_Worker worker) {
    if (_waiting.isEmpty) return;
    worker.dispatch(_waiting.removeAt(0));
  }

  static void _main((SendPort, int) start) {
    final (reply, index) = start;
    final port = ReceivePort();
    reply.send((index, port.sendPort));
    port.listen((Object? message) {
      final v = message! as Float64List;
      final parts = menuSilhouetteParts(
        MenuFusion.menuOf(v),
        MenuFusion.sourceOf(v),
        v[MenuFusion.radiusInput],
        withField: v[MenuFusion.fieldInput] != 0,
      );
      final grid = parts.grid;
      reply.send([
        index,
        Float64List.fromList(parts.points),
        parts.loops,
        if (grid == null)
          null
        else
          (
            samples: TransferableTypedData.fromList([grid.samples]),
            cols: grid.cols,
            rows: grid.rows,
            x: grid.origin.dx,
            y: grid.origin.dy,
            step: grid.step,
          ),
      ]);
    });
  }
}

/// One fusion isolate as the UI isolate sees it.
class _Worker(final int index) {
  SendPort? send;
  Isolate? isolate;
  bool busy = false;
  bool stale = false;
  _Request? request;

  void dispatch(_Request request) {
    busy = true;
    stale = false;
    this.request = request;
    send!.send(request.inputs);
  }
}

/// What a fusion is made of, when the frame that draws it is due and who asked
/// for it.
typedef _Request = ({Float64List inputs, double at, Object? owner});

typedef _SentGrid = ({
  TransferableTypedData samples,
  int cols,
  int rows,
  double x,
  double y,
  double step,
});
