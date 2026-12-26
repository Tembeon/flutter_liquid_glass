import 'package:apple_liquid_glass/src/foundation/misuse.dart';
import 'package:apple_liquid_glass/src/surfaces/flat.dart';
import 'package:apple_liquid_glass/src/surfaces/renderer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Sets the [GlassRenderer] that draws every glass surface, group and
/// scroll edge below it.
///
/// An app usually gets one from its root widget, `GlassScope` in the `liquid`
/// library; this scope sets a renderer of its own, or another one for a
/// subtree. Without a scope above, controls draw flat: the flat renderer
/// fills each surface by its role and reads no backdrop.
///
/// A surface depends on the renderer only: changing it rebuilds the
/// surfaces, which keep their content and its state. A presentation carries
/// the renderer of where it was shown: the renderer says how glass draws,
/// not where.
///
/// See also:
///
///  * [GlassRenderer], what it sets.
///  * `GlassScope`, an app's root, which sets one with the theme.
class const GlassRendererScope({
  /// The renderer of the glass below.
  required final GlassRenderer renderer,
  required super.child,
  super.key,
}) extends InheritedTheme {
  /// Draws the glass in [child] with [renderer].
  this;

  @override
  Widget wrap(BuildContext context, Widget child) =>
      GlassRendererScope(renderer: renderer, child: child);

  /// The renderer at [context], or the flat renderer without a scope above.
  ///
  /// It is the one the scope was given: [pickOf] says which one an
  /// `AdaptiveGlassRenderer` draws with.
  static GlassRenderer of(BuildContext context) {
    final renderer = maybeOf(context);
    if (renderer == null) debugTellNoScope(context);
    return renderer ?? const FlatGlassRenderer();
  }

  /// The renderer at [context], or null without a scope above.
  static GlassRenderer? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<GlassRendererScope>()
      ?.renderer;

  /// The renderer that draws at [context] now: the scope's own, or the one it
  /// picked, as an `AdaptiveGlassRenderer` does for the device; the flat
  /// renderer without a scope above.
  ///
  /// A widget that asks in its build builds again when the answer may have
  /// changed: as full glass finishes loading, as the fallback policy changes
  /// (`LiquidGlassFallback`) and as the system starts or stops to prefer
  /// reduced resource usage.
  ///
  /// ```dart
  /// final flat = GlassRendererScope.pickOf(context) is FlatGlassRenderer;
  /// ```
  ///
  /// It names the renderer, not what each glass turns out to be: a
  /// `LiquidGlassRenderer` draws fake glass until full glass has loaded, and
  /// where it cannot draw.
  static GlassRenderer pickOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<GlassRendererScope>(
          aspect: _pickAspect,
        );
    if (scope == null) debugTellNoScope(context);
    var drawing = scope?.renderer ?? const FlatGlassRenderer();
    for (
      var pick = drawing.pickAt(context);
      pick != null;
      pick = pick.pickAt(context)
    ) {
      drawing = pick;
    }
    return drawing;
  }

  static const _pickAspect = #pick;

  @override
  InheritedElement createElement() => _RendererScopeElement(this);

  @override
  bool updateShouldNotify(GlassRendererScope oldWidget) =>
      renderer != oldWidget.renderer;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<GlassRenderer>('renderer', renderer));
  }
}

// Has what asked for the pick build again as the renderer's picks notify. What
// asked for the renderer alone hears of another renderer only.
class _RendererScopeElement(GlassRendererScope super.widget)
    extends InheritedElement {
  Listenable? _heard;
  bool _pickChanged = false;
  bool _tellsPick = false;

  void _listen(Listenable? picks) {
    if (picks == _heard) return;
    _heard?.removeListener(_onPick);
    _heard = picks?..addListener(_onPick);
  }

  void _onPick() {
    _pickChanged = true;
    markNeedsBuild();
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    _listen((widget as GlassRendererScope).renderer.picks);
    super.mount(parent, newSlot);
  }

  @override
  void update(GlassRendererScope newWidget) {
    _listen(newWidget.renderer.picks);
    super.update(newWidget);
  }

  @override
  void unmount() {
    _listen(null);
    super.unmount();
  }

  @override
  Widget build() {
    if (_pickChanged) {
      _pickChanged = false;
      _tellsPick = true;
      notifyClients(widget as GlassRendererScope);
      _tellsPick = false;
    }
    return super.build();
  }

  @override
  void updateDependencies(Element dependent, Object? aspect) =>
      setDependencies(dependent, aspect ?? getDependencies(dependent));

  @override
  void notifyDependent(GlassRendererScope oldWidget, Element dependent) {
    if (_tellsPick && getDependencies(dependent) == null) return;
    super.notifyDependent(oldWidget, dependent);
  }
}
