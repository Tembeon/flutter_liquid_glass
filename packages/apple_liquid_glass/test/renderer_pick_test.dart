import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/surfaces.dart' show GlassSurfaceDetails;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart'
    show
        LiquidGlass,
        LiquidGlassAvailableSupport,
        LiquidGlassDeviceClass,
        LiquidGlassFallback,
        LiquidGlassTheme,
        debugOverrideLiquidGlassSupport,
        liquidGlassSupport;

// `GlassRendererScope.pickOf` names the renderer that draws at a place, and
// what asked in its build builds again as the answer changes.

const _adaptive = AdaptiveGlassRenderer(fallback: FlatGlassRenderer());

/// Keeps the answer each of its builds got.
class const _Asker._(
  final GlassRenderer Function(BuildContext context) ask,
  final List<GlassRenderer> answers,
) extends StatelessWidget {
  factory _Asker(GlassRenderer Function(BuildContext context) ask) =>
      _Asker._(ask, List.empty(growable: true));

  @override
  Widget build(BuildContext context) {
    answers.add(ask(context));
    return const SizedBox();
  }
}

/// A renderer of an app's own that hands its glass to one of two.
final class const _Daylight(final ValueNotifier<bool> night)
    extends GlassRenderer {
  @override
  GlassRenderer pickAt(BuildContext context) =>
      night.value ? const FakeGlassRenderer() : const FlatGlassRenderer();

  @override
  Listenable get picks => night;

  @override
  Widget buildSurface(BuildContext context, GlassSurfaceDetails details) =>
      ListenableBuilder(
        listenable: night,
        builder: (context, _) => pickAt(context).buildSurface(context, details),
      );
}

/// A renderer of an app's own that names itself as what draws its glass.
final class const _Itself() extends GlassRenderer {
  @override
  GlassRenderer pickAt(BuildContext context) => this;

  @override
  Widget buildSurface(BuildContext context, GlassSurfaceDetails details) =>
      const FlatGlassRenderer().buildSurface(context, details);
}

class _Night(super.value) extends ValueNotifier<bool> {
  bool get heard => hasListeners;
}

Widget _app(Widget child, {bool reduced = false}) => Directionality(
  textDirection: TextDirection.ltr,
  child: GlassScope(
    renderer: _adaptive,
    traits: GlassTraitsOverrideData(prefersReducedResourceUsage: reduced),
    child: child,
  ),
);

void main() {
  const none = LiquidGlassSupport.unavailable('For the test.');

  tearDown(() => debugOverrideLiquidGlassSupport(null));

  testWidgets('a renderer that draws itself is the pick, one that names itself '
      'too', (tester) async {
    for (final renderer in const [
      LiquidGlassRenderer(),
      FakeGlassRenderer(),
      FlatGlassRenderer(),
      _Itself(),
    ]) {
      final asker = _Asker(GlassRendererScope.pickOf);
      await tester.pumpWidget(
        GlassRendererScope(renderer: renderer, child: asker),
      );
      expect(asker.answers, [renderer]);
    }
    final bare = _Asker(GlassRendererScope.pickOf);
    await tester.pumpWidget(bare);
    expect(bare.answers, [const FlatGlassRenderer()]);
  });

  testWidgets('the pick of the adaptive renderer follows what the device '
      'draws, and what asked for the scope alone stays', (tester) async {
    debugOverrideLiquidGlassSupport(const LiquidGlassSupport.pending());
    final asker = _Asker(GlassRendererScope.pickOf);
    final both = _Asker((context) {
      GlassRendererScope.of(context);
      final pick = GlassRendererScope.pickOf(context);
      GlassRendererScope.of(context);
      return pick;
    });
    final scope = _Asker(GlassRendererScope.of);
    await tester.pumpWidget(_app(Column(children: [asker, both, scope])));
    const liquid = LiquidGlassRenderer();
    const flat = FlatGlassRenderer();
    expect(asker.answers, [liquid]);

    debugOverrideLiquidGlassSupport(none);
    await tester.pump();
    expect(asker.answers, [liquid, flat]);
    debugOverrideLiquidGlassSupport(null);
    await tester.pump();
    expect(asker.answers, [
      liquid,
      flat,
      switch (liquidGlassSupport.value) {
        LiquidGlassAvailableSupport(
          deviceClass: LiquidGlassDeviceClass.capable,
        ) =>
          liquid,
        _ => flat,
      },
    ]);
    expect(both.answers, asker.answers);
    expect(scope.answers, [_adaptive]);
  });

  testWidgets('the pick follows the policy and the wish for less work', (
    tester,
  ) async {
    debugOverrideLiquidGlassSupport(const LiquidGlassSupport.pending());
    final asker = _Asker(GlassRendererScope.pickOf);
    Widget page({
      LiquidGlassFallback policy = LiquidGlassFallback.whereWeak,
      bool reduced = false,
    }) => LiquidGlassTheme.merge(
      fallback: policy,
      child: _app(asker, reduced: reduced),
    );
    await tester.pumpWidget(page());
    expect(asker.answers, const [LiquidGlassRenderer()]);
    await tester.pumpWidget(page(policy: LiquidGlassFallback.always));
    expect(asker.answers.last, const FlatGlassRenderer());
    await tester.pumpWidget(page());
    expect(asker.answers.last, const LiquidGlassRenderer());
    await tester.pumpWidget(page(reduced: true));
    expect(asker.answers.last, const FlatGlassRenderer());
  });

  testWidgets('the pick is what a surface beside it is drawn with', (
    tester,
  ) async {
    for (final support in [const LiquidGlassSupport.pending(), none, null]) {
      debugOverrideLiquidGlassSupport(support);
      final asker = _Asker(GlassRendererScope.pickOf);
      await tester.pumpWidget(
        _app(
          Column(
            children: [
              asker,
              const GlassSurface(child: SizedBox(width: 100, height: 44)),
            ],
          ),
        ),
      );
      expect(
        find.byType(LiquidGlass).evaluate().isNotEmpty,
        asker.answers.last is LiquidGlassRenderer,
        reason: '$support',
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a pick among adaptive renderers goes all the way down', (
    tester,
  ) async {
    debugOverrideLiquidGlassSupport(none);
    final asker = _Asker(GlassRendererScope.pickOf);
    await tester.pumpWidget(
      GlassRendererScope(
        renderer: const AdaptiveGlassRenderer(fallback: _adaptive),
        child: asker,
      ),
    );
    expect(asker.answers, [const FlatGlassRenderer()]);
  });

  testWidgets("a renderer of an app's own names its pick, and is heard while "
      'its scope stands', (tester) async {
    final night = _Night(false);
    addTearDown(night.dispose);
    final asker = _Asker(GlassRendererScope.pickOf);
    await tester.pumpWidget(
      GlassRendererScope(renderer: _Daylight(night), child: asker),
    );
    night.value = true;
    await tester.pump();
    expect(asker.answers, const [FlatGlassRenderer(), FakeGlassRenderer()]);

    await tester.pumpWidget(
      GlassRendererScope(renderer: const LiquidGlassRenderer(), child: asker),
    );
    expect(asker.answers.last, const LiquidGlassRenderer());
    expect(night.heard, isFalse);

    await tester.pumpWidget(
      GlassRendererScope(
        renderer: AdaptiveGlassRenderer(capable: _Daylight(night)),
        child: asker,
      ),
    );
    expect(night.heard, isTrue);
    await tester.pumpWidget(const SizedBox());
    expect(night.heard, isFalse);
  });
}
