import 'package:apple_liquid_glass/src/liquid/liquid.dart';
import 'package:apple_liquid_glass/src/liquid/underlay_layers.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/widgets.dart';

export 'package:apple_liquid_glass/surfaces.dart' show GlassRenderer;
export 'package:liquid_glass_renderer/painting.dart'
    show
        LiquidGlassAvailableSupport,
        LiquidGlassDeviceClass,
        LiquidGlassPendingSupport,
        LiquidGlassSupport,
        LiquidGlassUnavailableSupport;

/// Readies the glass before its first frame, so that an
/// [AdaptiveGlassRenderer] draws its pick from that frame on, and gives
/// what this device supports; it may be awaited before `runApp`. It is
/// [precacheLiquidGlass], whose docs say what [warmUp] costs and how
/// failures are reported, with the renderer's composer installed first, so
/// a warm-up draws the pipelines of glass over copies too.
Future<LiquidGlassSupport> precacheGlass({bool warmUp = false}) {
  useLiquidComposer();
  return precacheLiquidGlass(warmUp: warmUp);
}

/// Draws with [capable] where the renderer's fallback policy draws full
/// glass on this device and with [fallback] elsewhere: the policy is the
/// one `LiquidGlassTheme` gives its glass (`LiquidGlassFallback`, by
/// default full glass where it runs well), as `liquidGlassSupport` says.
/// [capable] draws until full glass has loaded, which the first adaptive
/// surface starts if [precacheGlass] has not. Where the engine draws no
/// shader filters, as on the web, [fallback] draws from the first frame.
///
/// [fallback] is flat glass, which costs the least of the three. Fake glass
/// costs more than full glass on most devices, so no renderer takes it by
/// itself: an app that wants its look where full glass does not draw names a
/// [FakeGlassRenderer] here.
///
/// While the system prefers that the app reduce its resource usage
/// (`GlassTraits.prefersReducedResourceUsage`), the policy draws full glass
/// nowhere: [fallback] draws, and full glass does not start loading.
///
/// `GlassRendererScope.pickOf` says which of the two draws at a place.
final class const AdaptiveGlassRenderer({
  /// The renderer for a GPU that draws full glass well.
  final GlassRenderer capable = const LiquidGlassRenderer(),

  /// The renderer for any other device.
  final GlassRenderer fallback = const FlatGlassRenderer(),
}) extends GlassRenderer {
  /// Creates an adaptive renderer, by default liquid glass where it runs
  /// well and flat glass elsewhere.
  this;

  @override
  GlassRenderer pickAt(BuildContext context) {
    final policy = _policyAt(context);
    return switch (liquidGlassSupport.value) {
      _ when policy == LiquidGlassFallback.always => fallback,
      LiquidGlassPendingSupport() => capable,
      final support when policy.drawsFullGlass(support) => capable,
      _ => fallback,
    };
  }

  @override
  Listenable get picks =>
      Listenable.merge([liquidGlassSupport, capable.picks, fallback.picks]);

  static LiquidGlassFallback _policyAt(BuildContext context) =>
      LiquidGlassTheme.of(context).effectiveFallback;

  @override
  Widget buildSurface(BuildContext context, GlassSurfaceDetails details) =>
      _Resolve(
        this,
        builder: (context, renderer) => renderer.buildSurface(context, details),
      );

  /// Whether the one that draws at [context] darkens it.
  @override
  bool darkensClearGlass(BuildContext context) =>
      pickAt(context).darkensClearGlass(context);

  @override
  Widget buildGroup(BuildContext context, GlassGroupDetails details) =>
      _Resolve(
        this,
        builder: (context, renderer) => renderer.buildGroup(context, details),
      );

  @override
  Widget buildScrollEdge(
    BuildContext context,
    GlassScrollEdgeDetails details,
  ) => _Resolve(
    this,
    builder: (context, renderer) => renderer.buildScrollEdge(context, details),
  );

  @override
  Widget buildMagnifier(BuildContext context, GlassMagnifierDetails details) =>
      _Resolve(
        this,
        builder: (context, renderer) =>
            renderer.buildMagnifier(context, details),
      );

  @override
  Widget buildBackdropFill(
    BuildContext context,
    GlassBackdropFillDetails details,
  ) => _Resolve(
    this,
    builder: (context, renderer) =>
        renderer.buildBackdropFill(context, details),
  );

  @override
  bool operator ==(Object other) =>
      other is AdaptiveGlassRenderer &&
      other.capable == capable &&
      other.fallback == fallback;

  @override
  int get hashCode => Object.hash(capable, fallback);

  @override
  String toString() => 'AdaptiveGlassRenderer($capable, $fallback)';
}

class const _Resolve(
  final AdaptiveGlassRenderer adaptive, {
  required final Widget Function(BuildContext context, GlassRenderer renderer)
  builder,
}) extends StatefulWidget {
  @override
  State<_Resolve> createState() => _ResolveState();
}

class _ResolveState() extends State<_Resolve> {
  @override
  void initState() {
    super.initState();
    liquidGlassSupport.addListener(_rebuild);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final policy = AdaptiveGlassRenderer._policyAt(context);
    if (policy != LiquidGlassFallback.always &&
        liquidGlassSupport.value is LiquidGlassPendingSupport) {
      precacheLiquidGlass().ignore();
    }
  }

  void _rebuild() => setState(() {});

  @override
  void dispose() {
    liquidGlassSupport.removeListener(_rebuild);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, widget.adaptive.pickAt(context));
}
