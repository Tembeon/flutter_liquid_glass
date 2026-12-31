// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass over a
// copy is drawn by a runtime effect, which only Impeller draws. Without them
// the drawing tests are skipped.
//
// Scenes drawn from seeds and moved from frame to frame: pages, text, grounds,
// lists, glass over and inside glass, frosts and fake glass that move, grow,
// repaint, come and go. One view keeps its images, finished glass and layers
// from frame to frame as an app does; beside it the same frame is built anew,
// all of its glass over copies in the frame, so it holds nothing of the frames
// before. The two show the same.
//
// Seeds from [_wide] on hold more: textures, followers, color filters over
// glass, a second view beside the first, a device pixel ratio that changes and
// an app that pauses and is back. Seeds from [_filled] on hold fills that add
// their color in place too, from [_covered] on fills that hide the glass under
// them, and from [_darkened] on fills that take a color, which read what lies
// under them.
//
// A frame that differs is told by its seed: SEEDS=104 runs that one alone, and
// SEEDS=10000-10200 all of those.
@Tags(['composer'])
library;

import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/glass_composer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_filter.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

// Each showed something a copy held otherwise than an image did, or not at
// all: a frost lying elsewhere, short of the screen's last pixels or of the
// page past its clip, glass without its fill, an anchor that moved, glass off
// its place in a color filter. Two views asked for too many frames to rest in.
const _seeds = [
  ...[34, 77, 79, 86, 122, 134, 480],
  ...[10030, 10069, 10250, 10430, 10537, 10623, 10651, 11498],
  ...[20041, 20064, 20103, 40028],
];
const _only = String.fromEnvironment('SEEDS');

const _size = Size(160, 200);
const _frames = 24;

// Every how many frames the two views are compared.
const _compared = 4;

// How far the two may lie apart, and how many channels of pixels further.
//
// NEAR: a frost drawn into a copy reads sparse taps where an image holds it
// blurred whole, 16 levels off at the steps of a hard edge. A frost's or a
// clip's edge between pixels takes its row from one or the other (seeds 52, 67,
// 83, 20015 and 40016), and a hard clip in a copy in the frame ends a pixel
// further right and down than on the page, as the copy lies a hair off its
// pixels ([ImpellerLayers.nestedOriginBias], seed 526).
//
// Seeds past the listed ones also find what is declared elsewhere: a frost held
// in a copy that a clip cuts, mirrored at the cut ([ReadLayout.nestedIn], 10686
// and 11104), as is that of fake glass at a clip around it, where an image
// holds one more pixel (613), and a fill that averages more of the page where
// glass on its way holds a wider image (10124). A whole view that is see-through
// for a frame (700258) is the engine's: a texture, a backdrop filter and a
// fading group with another in it do so without glass. So is a crash of
// flutter_tester (40015 and 40024): Impeller on Vulkan lets go of a target that
// a pass still in its queue draws into, where small images follow nested passes
// of one size.
const _tolerance = 16;
const _strays = 60;

// The frames glass may ask for once nothing moves.
const _settling = 9;

enum _Kind {
  stripes(leaf: true),
  text(leaf: true),
  glass,
  glasses(leaf: true),
  clear(leaf: true),
  blend(leaf: true),
  frost(leaf: true),
  fake(leaf: true),
  ground,
  boundary,
  opacity,
  clip,
  roundClip,
  shift,
  list,
  texture(leaf: true, from: _wide),
  follower(from: _wide),
  tint(from: _wide),
  fill(leaf: true, from: _filled);

  const _Kind({this.leaf = false, this.from = 0});

  final bool leaf;

  // The seed whose scene is the first to hold it.
  final int from;
}

const _wide = 10000;
const _filled = 20000;
const _covered = 30000;
const _darkened = 40000;

// Where a thing stands in a frame, what it paints and how much of it shows.
typedef _State = ({Rect at, int paint, double amount, bool shown});

final class _Thing {
  _Thing(this.kind, this.variant, this.states, this.children);

  final _Kind kind;
  final int variant;
  final List<_State> states;
  final List<_Thing> children;

  bool holds(_Kind other) =>
      kind == other || children.any((child) => child.holds(other));
}

// One scene [seed] picks, in every frame.
final class _Scene {
  _Scene(this.seed) : _random = Random(seed) {
    for (var i = 3 + _random.nextInt(4); i > 0; i--) {
      things.add(_make(_size, 0));
    }
    eager = _random.nextBool();
    _moves = _isWide && _random.nextInt(4) == 0;
    _turn = _isWide ? _random.nextInt(_frames) : 0;
    resumesAt = _isWide && _random.nextInt(4) == 0
        ? _random.nextInt(_frames)
        : null;
    beside = _isWide && _random.nextInt(4) == 0;
    _then = _isWide ? _pick([1, 1.5, 2, 2.625, 3]) : devicePixelRatio;
  }

  final int seed;
  final Random _random;

  late final double devicePixelRatio = _pick([1, 1.5, 2, 2.625, 3]);

  bool get _isWide => seed >= _wide;

  // The device pixel ratio [frame] is drawn at: a window carried to another
  // screen takes on that one's.
  double devicePixelRatioAt(int frame) =>
      _moves && frame >= _turn ? _then : devicePixelRatio;
  late final bool _moves;
  late final double _then;
  late final int _turn;

  // Whether the same scene shows in a second view, some frames ahead.
  late final bool beside;

  // The frame before which the app was paused and is back, if any.
  late final int? resumesAt;

  // Images and finished glass from the first frame that holds still: what a
  // longer scene comes to.
  late final bool eager;

  final things = <_Thing>[];

  bool get holdsTexture => things.any((thing) => thing.holds(_Kind.texture));

  T _pick<T>(List<T> of) => of[_random.nextInt(of.length)];

  _Thing _make(Size room, int depth) {
    final kind = _pick([
      for (final kind in _Kind.values)
        if ((kind.leaf || depth < 2) && seed >= kind.from) kind,
    ]);
    final states = _statesIn(room, whole: kind == _Kind.ground);
    return _Thing(kind, _random.nextInt(1 << 16), states, [
      if (!kind.leaf)
        for (var i = 1 + _random.nextInt(2); i > 0; i--)
          _make(states.first.at.size, depth + 1),
    ]);
  }

  // A thing rests, moves by whole or parts of pixels, grows, repaints, fades
  // or comes and goes, for a while each.
  List<_State> _statesIn(Size room, {required bool whole}) {
    double between(double low, double high) =>
        low + _random.nextDouble() * (high - low);
    double onPixel(double value) =>
        (value * devicePixelRatio).roundToDouble() / devicePixelRatio;
    var at = whole
        ? Offset.zero & room
        : Rect.fromLTWH(
            onPixel(between(-10, room.width * 0.7)),
            onPixel(between(-10, room.height * 0.7)),
            onPixel(between(24, max(40, room.width * 0.9))),
            onPixel(between(20, 80)),
          );
    var paint = _random.nextInt(1000);
    var amount = _random.nextDouble();
    var shown = true;
    final states = <_State>[];
    while (states.length < _frames) {
      final change = _random.nextInt(10);
      var by = Offset(between(-3, 3), between(-3, 3));
      if (_random.nextBool()) by = Offset(onPixel(by.dx), onPixel(by.dy));
      final every = _pick([1, 1, 3]);
      for (var i = 4 + _random.nextInt(9); i > 0; i--) {
        if (i % every == 0) {
          switch (change) {
            case 0 || 1:
              at = at.shift(by);
            case 2:
              at = at.topLeft & (at.size + Offset(by.dx.abs(), by.dy.abs()));
            case 3:
              paint++;
            case 4:
              amount = (amount + 0.07) % 1;
            case 5 when i <= every:
              shown = !shown;
          }
        }
        states.add((at: at, paint: paint, amount: amount, shown: shown));
      }
    }
    return states;
  }

  Widget at(int frame) => MediaQuery(
    data: MediaQueryData(
      size: _size,
      devicePixelRatio: devicePixelRatioAt(frame),
    ),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const RepaintBoundary(child: CustomPaint(painter: _Stripes(0))),
            _stack(things, frame),
          ],
        ),
      ),
    ),
  );

  Widget _stack(List<_Thing> things, int frame) => Stack(
    fit: StackFit.expand,
    clipBehavior: Clip.none,
    children: [
      for (final (index, thing) in things.indexed)
        if (thing.states[frame] case (
          :final at,
          shown: true,
          paint: _,
          amount: _,
        ))
          Positioned.fromRect(
            key: ValueKey(index),
            rect: at,
            child: _build(thing, frame),
          ),
    ],
  );

  Widget _build(_Thing thing, int frame) {
    final _Thing(:kind, :variant, :children) = thing;
    final (:at, :paint, :amount, shown: _) = thing.states[frame];
    final held = _stack(children, frame);
    final optics = GlassOptics.ios27Regular(
      sliderPosition: variant.isEven ? 0 : 0.5,
    );
    const shape = RawGlass(
      shape: LiquidRoundedSuperellipse(radius: 14),
      child: SizedBox.expand(),
    );
    final pair = Row(
      spacing: amount * 20,
      children: const [
        Expanded(child: shape),
        Expanded(child: shape),
      ],
    );
    return switch (kind) {
      _Kind.stripes => RepaintBoundary(
        child: CustomPaint(painter: _Stripes(paint + 1)),
      ),
      _Kind.text => Text(
        'Ab $paint cW',
        style: const TextStyle(fontSize: 13, color: Color(0xFF7010C0)),
      ),
      _Kind.glass => RawGlassLayer(
        settings: optics,
        child: RawGlass(
          shape: const LiquidRoundedSuperellipse(radius: 14),
          child: held,
        ),
      ),
      _Kind.glasses => RawGlassLayer(settings: optics, child: pair),
      _Kind.blend => RawGlassLayer(
        settings: optics,
        child: LiquidGlassBlendGroup(child: pair),
      ),
      _Kind.clear => const RawGlassLayer(
        settings: GlassOptics.ios27Clear(),
        child: shape,
      ),
      _Kind.frost => LiquidGlassBackdropFilter(
        effect: LiquidGlassFilterEffect.frost(sigma: 2.0 + variant % 9),
        child: const SizedBox.expand(),
      ),
      _Kind.fake => RawGlassLayer(settings: optics, fake: true, child: shape),
      _Kind.ground => OpaqueGround(
        color: Color(0xFFC0C0C0 | variant * 4099),
        child: held,
      ),
      _Kind.boundary => RepaintBoundary(child: held),
      _Kind.opacity => Opacity(opacity: amount > 0.7 ? 1 : amount, child: held),
      _Kind.clip => ClipRect(child: held),
      _Kind.roundClip => ClipRRect(
        borderRadius: BorderRadius.circular(4 + amount * 20),
        child: held,
      ),
      _Kind.shift => Transform.translate(
        offset: Offset((amount * 20).roundToDouble(), 0),
        child: held,
      ),
      _Kind.list => ClipRect(
        child: OverflowBox(
          alignment: Alignment(0, amount * 2 - 1),
          maxHeight: at.height + 80,
          child: RepaintBoundary(child: held),
        ),
      ),
      _Kind.texture => Texture(textureId: variant),
      _Kind.follower => _Followed(
        leads: Offset(amount * 30, 10),
        child: held,
      ),
      _Kind.tint => ColorFiltered(
        colorFilter: variant.isEven
            ? ColorFilter.mode(
                Color(0x60000000 | paint * 4099 & 0xFFFFFF),
                BlendMode.srcATop,
              )
            : ColorFilter.matrix(
                [
                  ...[0.5, 0.4, 0.1, 0, amount * 20],
                  ...[0.2, 0.7, 0.1, 0, 0],
                  ...[0.2, 0.1, 0.7, 0, 10],
                  ...[0, 0, 0, 1, 0],
                ].map((value) => value.toDouble()).toList(),
              ),
        child: held,
      ),
      _Kind.fill => LiquidGlassBackdropFilter(
        effect: LiquidGlassFilterEffect.colorMatrix(
          seed >= _covered && variant.isOdd
              ? [
                  ...[0.8, 0, 0, 0, amount * -20],
                  ...[0, 0.8, 0, 0, amount * -20],
                  ...[0, 0, 0.8, 0, amount * -20],
                  ...[0, 0, 0, 1, 0],
                ]
              : [
                  ...[1, 0, 0, 0, amount * _shiftAt(variant)],
                  ...[0, 1, 0, 0, amount * _shiftAt(variant)],
                  ...[0, 0, 1, 0, amount * _shiftAt(variant)],
                  ...[0, 0, 0, 1, 0],
                ],
        ),
        child: const SizedBox.expand(),
      ),
    };
  }

  // How far a fill moves the colors at its whole amount.
  double _shiftAt(int variant) =>
      seed >= _darkened && variant % 4 == 0 ? -60 : 60;

  @override
  String toString() =>
      'seed $seed at $devicePixelRatio${eager ? ', images at once' : ''}';
}

/// Holds [child] in a follower of a leader at [leads].
class _Followed extends StatefulWidget {
  const _Followed({required this.leads, required this.child});

  final Offset leads;
  final Widget child;

  @override
  State<_Followed> createState() => _FollowedState();
}

class _FollowedState extends State<_Followed> {
  final _link = LayerLink();

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    clipBehavior: Clip.none,
    children: [
      Positioned(
        left: widget.leads.dx,
        top: widget.leads.dy,
        width: 10,
        height: 10,
        child: CompositedTransformTarget(
          link: _link,
          child: const ColoredBox(color: Color(0xFF20A040)),
        ),
      ),
      CompositedTransformFollower(
        link: _link,
        offset: const Offset(-10, -5),
        child: widget.child,
      ),
    ],
  );
}

class _Stripes extends CustomPainter {
  const _Stripes(this.seed);

  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(seed);
    Paint next() =>
        Paint()..color = Color(0xFF000000 | random.nextInt(0xFFFFFF));
    canvas.drawRect(Offset.zero & size, next());
    for (var y = 3.0; y < size.height; y += 11) {
      canvas.drawRect(Rect.fromLTWH(2, y, size.width - 4, 5), next());
    }
  }

  @override
  bool shouldRepaint(_Stripes old) => old.seed != seed;
}

// One of the two views, by its [viewId].
final class _View extends TestFlutterView {
  _View(WidgetTester tester, this.viewId, double devicePixelRatio)
    : super(
        view: tester.view,
        platformDispatcher: tester.platformDispatcher,
        display: tester.view.display,
      ) {
    drawAt(devicePixelRatio);
    // The ratio is the display's, so the tester's view has it too.
    addTearDown(reset);
  }

  void drawAt(double devicePixelRatio) {
    this.devicePixelRatio = devicePixelRatio;
    physicalSize = Size(
      (_size.width * devicePixelRatio).roundToDouble(),
      (_size.height * devicePixelRatio).roundToDouble(),
    );
  }

  @override
  final int viewId;

  ui.Scene? _last;

  @override
  void render(ui.Scene scene, {Size? size}) {
    drop();
    final root = RendererBinding.instance.renderViews
        .firstWhere((renderView) => identical(renderView.flutterView, this))
        .debugLayer!;
    _last = sceneAgain(root.engineLayer!);
  }

  void drop() {
    _last?.dispose();
    _last = null;
  }

  Future<Uint8List> bytes(WidgetTester tester) async {
    final image = (await tester.runAsync(
      () => afterTasks(
        () => _last!.toImage(
          physicalSize.width.toInt(),
          physicalSize.height.toInt(),
        ),
      ),
    ))!;
    final pixels = await rgbaImageOf(tester, image);
    image.dispose();
    return pixels.bytes;
  }
}

// The seeds SEEDS names, by themselves or as ranges.
Iterable<int> get _seedsNow => _only.isEmpty
    ? _seeds
    : [
        for (final part in _only.split(','))
          if (part.split('-').map(int.parse).toList() case [
            final first,
            ...final rest,
          ])
            for (var i = first; i <= (rest.firstOrNull ?? first); i++) i,
      ];

void main() {
  setUp(() => debugLiquidGlassReadsCopies = true);
  tearDown(() => debugGlassPolicy = const PlanPolicy());

  for (final seed in _seedsNow) {
    final scene = _Scene(seed);
    testWidgets('$scene shows each frame as one built anew, lets go of its '
        'images and rests', (tester) async {
      final kept = _View(tester, 71, scene.devicePixelRatio);
      final anew = _View(tester, 72, scene.devicePixelRatio);
      final beside = _View(tester, 73, 2);
      ReadForce? force(GlassRead read, int frame) =>
          switch ((read.lead.id as Layer).owner) {
            RenderView(flutterView: _View(viewId: 72)) => ReadForce.scene,
            _ => null,
          };
      debugGlassPolicy = scene.eager
          ? PlanPolicy(
              imagePasses: 0.5,
              finishAfter: Duration.zero,
              forceSource: force,
            )
          : PlanPolicy(forceSource: force);

      // Kept as long as the program runs, once something draws it.
      expect(transparentPixel.debugDisposed, isFalse);
      var images = 0;
      void count(ObjectEvent event) {
        if (event.object is! ui.Image) return;
        if (event is ObjectCreated) images++;
        if (event is ObjectDisposed) images--;
      }

      FlutterMemoryAllocations.instance.addListener(count);
      addTearDown(
        () => FlutterMemoryAllocations.instance.removeListener(count),
      );

      Future<void> show(int frame, {required bool compares}) async {
        kept.drawAt(scene.devicePixelRatioAt(frame));
        anew.drawAt(scene.devicePixelRatioAt(frame));
        if (frame == scene.resumesAt) {
          for (final state in const [
            AppLifecycleState.inactive,
            AppLifecycleState.hidden,
            AppLifecycleState.paused,
            AppLifecycleState.hidden,
            AppLifecycleState.inactive,
            AppLifecycleState.resumed,
          ]) {
            tester.binding.handleAppLifecycleStateChanged(state);
          }
          tester.binding.handleMemoryPressure();
        }
        await tester.pumpWidget(
          ViewCollection(
            views: [
              View(view: kept, child: scene.at(frame)),
              if (scene.beside)
                View(
                  view: beside,
                  child: scene.at(min(frame + 5, _frames - 1)),
                ),
              if (compares)
                View(
                  key: ValueKey(frame),
                  view: anew,
                  child: scene.at(frame),
                ),
            ],
          ),
          // The engine draws a texture's frames in a rest of the app's.
          duration: scene.holdsTexture && frame % 9 == 4
              ? const Duration(seconds: 1)
              : const Duration(milliseconds: 16),
          wrapWithView: false,
        );
        await tester.runAsync(() => afterTasks(() {}));
        if (compares && frameLacksGlass) await tester.pump();
      }

      for (var frame = 0; frame < _frames; frame++) {
        final compares = frame % _compared == _compared - 1;
        await show(frame, compares: compares);
        if (!compares) continue;
        final a = await kept.bytes(tester);
        final b = await anew.bytes(tester);
        var strays = 0;
        for (var i = 0; i < a.length; i++) {
          if ((a[i] - b[i]).abs() > _tolerance) strays++;
        }
        expect(
          strays,
          lessThanOrEqualTo(_strays),
          reason:
              'frame $frame stands up to ${largestDifference(a, b)} levels '
              'from one built anew',
        );
      }

      // Glass finished or read from an image asks for a frame of its own or
      // two once nothing moves, and for no more; beside a texture, for those
      // it settles in, however long it waits for them.
      await show(_frames - 1, compares: false);
      var asked = 0;
      for (
        var rest = Duration.zero;
        rest < const Duration(seconds: 20) && asked <= _settling;
        rest += PlanPolicy.textureFrame
      ) {
        if (tester.binding.hasScheduledFrame) {
          await tester.pump(PlanPolicy.textureFrame);
          asked++;
        } else {
          await tester.binding.delayed(PlanPolicy.textureFrame);
        }
      }
      expect(asked, lessThanOrEqualTo(_settling));
      expect(tester.binding.hasScheduledFrame, isFalse);

      await tester.pumpWidget(const SizedBox());
      kept.drop();
      anew.drop();
      beside.drop();
      expect(images, 0, reason: 'images of the scene are still held');
    }, skip: skipProperGlassTests);
  }
}
