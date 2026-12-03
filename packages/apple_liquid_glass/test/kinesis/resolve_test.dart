import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/kinesis/testing.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/resolve.dart'
    show resolveRounds;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final List<String> _log = [];

class _Probe extends SingleChildRenderObjectWidget {
  const _Probe(this.name, {this.onResolve, super.child});

  final String name;
  final void Function(_RenderProbe probe)? onResolve;

  @override
  _RenderProbe createRenderObject(BuildContext context) =>
      _RenderProbe(name, onResolve);

  @override
  void updateRenderObject(BuildContext context, _RenderProbe renderObject) {
    renderObject.onResolve = onResolve;
    renderObject.markNeedsLayout();
  }
}

class _RenderProbe extends RenderProxyBox with MotionResolveHost {
  _RenderProbe(this.name, this.onResolve);

  final String name;
  void Function(_RenderProbe probe)? onResolve;

  @override
  void performLayout() {
    super.performLayout();
    _log.add('layout $name');
    scheduleResolve();
  }

  @override
  void resolve() {
    _log.add('resolve $name');
    onResolve?.call(this);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _log.add('paint $name');
    super.paint(context, offset);
  }
}

class _Follower extends LeafRenderObjectWidget {
  const _Follower(this.value);

  final MotionValue<double> value;

  @override
  _RenderFollower createRenderObject(BuildContext context) =>
      _RenderFollower(value);
}

class _RenderFollower extends RenderBox {
  _RenderFollower(this.value);

  final MotionValue<double> value;
  final List<double> painted = [];

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    value.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    value.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void performLayout() => size = constraints.smallest;

  @override
  void paint(PaintingContext context, Offset offset) {
    painted.add(value.value);
  }
}

int _children(PipelineOwner owner) {
  var count = 0;
  owner.visitChildren((_) => count++);
  return count;
}

void main() {
  setUp(() {
    MotionClock.debugReset();
    _log.clear();
  });

  testWidgets('resolve runs after the whole view is laid out and before '
      'any paint', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            _Probe('a', child: SizedBox(height: 10)),
            _Probe('b', child: SizedBox(height: 20)),
          ],
        ),
      ),
    );
    final resolved = _log.indexOf('resolve a');
    expect(resolved, greaterThan(_log.lastIndexOf('layout b')));
    expect(resolved, lessThan(_log.indexOf('paint a')));
    expect(_log.indexOf('resolve b'), lessThan(_log.indexOf('paint a')));
  });

  testWidgets('a value changed in resolve paints in the same frame', (
    tester,
  ) async {
    final value = MotionValue<double>(0);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            _Probe('a', onResolve: (_) => value.snap(value.clock.now, 7)),
            _Follower(value),
          ],
        ),
      ),
    );
    final follower = tester.renderObject<_RenderFollower>(
      find.byType(_Follower),
    );
    expect(follower.painted.last, 7);
  });

  testWidgets('a change in resolve reaches render listeners at once and '
      'widget listeners in the next frame', (tester) async {
    final value = MotionValue<double>(0);
    final heard = <String>[];
    value.addRenderListener(() => heard.add('render ${value.value}'));
    value.addListener(() => heard.add('widget ${value.value}'));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: _Probe(
          'a',
          onResolve: (_) => value.snap(value.clock.now, 3),
        ),
      ),
    );
    expect(heard, ['render 3.0']);
    await tester.pump(const Duration(milliseconds: 16));
    expect(heard, ['render 3.0', 'render 3.0', 'widget 3.0']);
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a value a render listener commands in resolve is heard in '
      'that resolve', (tester) async {
    final value = MotionValue<double>(0);
    final follower = MotionValue<double>(0);
    final heard = <double>[];
    void follow() => follower.snap(follower.clock.now, value.value * 2);
    void listener() => heard.add(follower.value);
    value.addRenderListener(follow);
    follower.addRenderListener(listener);
    addTearDown(() {
      value.removeRenderListener(follow);
      follower.removeRenderListener(listener);
    });
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: _Probe(
          'a',
          onResolve: (_) => value.snap(value.clock.now, 3),
        ),
      ),
    );
    expect(heard, [6]);
  });

  testWidgets('a value on a clock of its own changed in resolve reaches '
      'render listeners at once, and widget listeners when its clock next '
      'steps', (tester) async {
    final clock = ManualMotionClock(start: 5);
    final value = MotionValue<double>(0, clock: clock);
    final heard = <String>[];
    value.addRenderListener(() => heard.add('render ${value.value}'));
    value.addListener(() => heard.add('widget ${value.value}'));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: _Probe('a', onResolve: (_) => value.snap(clock.now, 3)),
      ),
    );
    expect(heard, ['render 3.0']);
    clock.advanceTo(5.1);
    expect(heard.last, 'widget 3.0');
  });

  testWidgets('layout marked in resolve is laid out again in the same '
      'frame, and its hosts resolve again', (tester) async {
    var marks = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            _Probe(
              'a',
              onResolve: (probe) {
                if (marks++ < 2) probe.markNeedsLayout();
              },
            ),
          ],
        ),
      ),
    );
    expect(_log.where((e) => e == 'layout a'), hasLength(3));
    expect(_log.where((e) => e == 'resolve a'), hasLength(3));
    expect(_log.indexOf('paint a'), greaterThan(_log.lastIndexOf('resolve a')));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a box placed by where it sits on screen is placed in its '
      'first frame and follows a move in the same frame', (tester) async {
    Widget at(double left) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Positioned(
            left: left,
            top: 0,
            width: 200,
            height: 100,
            child: const _ScreenPlaced(),
          ),
        ],
      ),
    );
    await tester.pumpWidget(at(30));
    final placed = tester.renderObject<_RenderScreenPlaced>(
      find.byType(_ScreenPlaced),
    );
    // It keeps its child at screen x 100 wherever its own box is.
    expect(placed.painted, [70]);
    await tester.pumpWidget(at(60));
    expect(placed.painted, [70, 40]);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('hosts that keep marking each other finish in the next '
      'frame', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: _Probe('a', onResolve: (probe) => probe.markNeedsLayout()),
      ),
    );
    final rounds = _log.where((e) => e == 'resolve a').length;
    expect(rounds, resolveRounds);
    expect(_log.last, 'paint a');
    expect(tester.binding.hasScheduledFrame, isTrue);
  });

  testWidgets('the resolve phase leaves the view with its last host', (
    tester,
  ) async {
    await tester.pumpWidget(const _Probe('a'));
    final owner = tester.renderObject(find.byType(_Probe)).owner!;
    expect(_children(owner), 1);
    await tester.pumpWidget(const SizedBox());
    expect(_children(owner), 0);
  });

  testWidgets('a transaction belongs to the frame it closes before', (
    tester,
  ) async {
    await tester.pumpWidget(const _Probe('a'));
    withSpring(Spring.snappy, () {});
    expect(MotionTransaction.layoutSpring, Spring.snappy);
    withSpring(Spring.bouncy, () {}, tracking: true);
    expect(MotionTransaction.layoutSpring, Spring.snappy);
    await tester.pump();
    expect(MotionTransaction.layoutSpring, isNull);
  });

  testWidgets('layout follows springs, and a curve only when it jumps', (
    tester,
  ) async {
    await tester.pumpWidget(const _Probe('a'));
    withAnimation(const TimingCurve.easeInOut(), () {});
    expect(MotionTransaction.layoutSpring, isNull);
    withSpring(Spring.bouncy, () {});
    withAnimation(const TimingCurve.easeInOut(), () {});
    expect(MotionTransaction.layoutSpring, Spring.bouncy);
    withAnimation(const TimingCurve(0), () {});
    expect(MotionTransaction.layoutSpring, Spring.immediate);
    withoutAnimation(() {});
    expect(MotionTransaction.layoutSpring, Spring.immediate);
  });

  testWidgets('a value withTransaction gives the changes is read for the '
      'frame they close before and forgotten after it', (tester) async {
    await tester.pumpWidget(const _Probe('a'));
    final key = MotionTransactionKey<String>('none');
    expect(MotionTransaction.layoutValue(key), 'none');
    withTransaction(key, 'push', () {});
    expect(MotionTransaction.layoutValue(key), 'push');
    expect(MotionTransaction.layoutSpring, isNull);
    await tester.pump();
    expect(MotionTransaction.layoutValue(key), 'none');
  });

  testWidgets('the innermost withTransaction of a key wins, a value set '
      'around withSpring rides with its spring, and withoutAnimation keeps '
      'the values around and inside it', (tester) async {
    await tester.pumpWidget(const _Probe('a'));
    final key = MotionTransactionKey<int>(0);
    final other = MotionTransactionKey<int>(0);
    withTransaction(key, 1, () => withTransaction(key, 2, () {}));
    expect(MotionTransaction.layoutValue(key), 2);
    withTransaction(key, 1, () => withSpring(Spring.snappy, () {}));
    expect(MotionTransaction.layoutValue(key), 1);
    expect(MotionTransaction.layoutSpring, Spring.snappy);
    withTransaction(
      key,
      3,
      () => withoutAnimation(() => withTransaction(other, 4, () {})),
    );
    expect(MotionTransaction.layoutSpring, Spring.immediate);
    expect(MotionTransaction.layoutValue(key), 3);
    expect(MotionTransaction.layoutValue(other), 4);
  });

  testWidgets('a later outermost transaction replaces what an earlier one '
      'gave the frame; a curve or a tracking one leaves it', (tester) async {
    await tester.pumpWidget(const _Probe('a'));
    final key = MotionTransactionKey<int>(0);
    withSpring(Spring.snappy, () => withTransaction(key, 1, () {}));
    withSpring(Spring.bouncy, () {});
    expect(MotionTransaction.layoutSpring, Spring.bouncy);
    expect(MotionTransaction.layoutValue(key), 0);
    withSpring(Spring.snappy, () => withTransaction(key, 1, () {}));
    withAnimation(const TimingCurve.easeInOut(), () {});
    withSpring(Spring.bouncy, () {}, tracking: true);
    expect(MotionTransaction.layoutSpring, Spring.snappy);
    expect(MotionTransaction.layoutValue(key), 1);
  });

  testWidgets("a delayed transaction starts the frame's layout its delay "
      'after the time it ran at, which a host on another clock does not '
      'wait for', (tester) async {
    await tester.pumpWidget(const _Probe('a'));
    final clock = MotionClock.instance;
    expect(MotionTransaction.layoutStart, isNull);
    expect(MotionTransaction.layoutWait(clock), 0);
    final ran = clock.now;
    withSpring(Spring.snappy, () {}, delay: 0.05);
    expect(MotionTransaction.layoutStart, moreOrLessEquals(ran + 0.05));
    expect(MotionTransaction.layoutWait(clock), moreOrLessEquals(0.05));
    expect(MotionTransaction.layoutWait(ManualMotionClock()), 0);
    withSpring(Spring.snappy, () {});
    expect(MotionTransaction.layoutStart, moreOrLessEquals(ran));
    await tester.pump();
    expect(MotionTransaction.layoutStart, isNull);
  });
}

class _ScreenPlaced extends LeafRenderObjectWidget {
  const _ScreenPlaced();

  @override
  _RenderScreenPlaced createRenderObject(BuildContext context) =>
      _RenderScreenPlaced();
}

// Lays out an inner offset that puts a mark at screen x 100, from where the
// resolve phase saw its box: a popover's placement in small.
class _RenderScreenPlaced extends RenderBox with MotionResolveHost {
  double _seen = 0;
  double _inner = 0;
  final List<double> painted = [];

  @override
  bool get resolvesEveryFrame => true;

  @override
  void performLayout() {
    size = constraints.biggest;
    _inner = 100 - _seen;
  }

  @override
  void resolve() {
    final seen = localToGlobal(Offset.zero).dx;
    if (seen == _seen) return;
    _seen = seen;
    markNeedsLayout();
  }

  @override
  void paint(PaintingContext context, Offset offset) => painted.add(_inner);
}
