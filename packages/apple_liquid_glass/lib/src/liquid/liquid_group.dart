part of 'liquid.dart';

class _LiquidGroup extends StatefulWidget {
  const _LiquidGroup({
    required this.child,
    this.blend,
    this.glass,
    this.body,
    this.lens,
  });

  final double? blend;

  /// The glass of a lone surface or lens, or null for a group.
  final Glass? glass;

  /// The frame of a lone surface, whose outline's field the layer shades
  /// and whose blur it draws, or null.
  final ValueListenable<GlassFrame>? body;

  /// The lone lens or knob whose lift sets the layer's optics, or null.
  final GlassSurfaceDetails? lens;

  final Widget child;

  @override
  State<_LiquidGroup> createState() => _LiquidGroupState();
}

class _LiquidGroupState extends State<_LiquidGroup> {
  final _layer = ValueNotifier(
    const LiquidGlassLayerFrame(settings: LiquidGlassSettings.ios27Regular()),
  );
  // The clear layer nested in a regular group's while its members are of
  // both kinds.
  final _nested = ValueNotifier(
    const LiquidGlassLayerFrame(settings: LiquidGlassSettings.ios27Clear()),
  );
  // A member that leaves with its group writes nothing to the layer.
  bool _active = true;
  final _clearMembers = <Object, bool>{};

  // As the group last built them: whether its layer is clear glass, and
  // whether a clear layer nests in it, with the place of the regular
  // layer's glass above it.
  bool _groupClear = false;
  bool _nests = false;
  LiquidGlassPlace? _regularPlace;

  ValueListenable<GlassFrame>? get _lens => widget.lens?.frame;

  // Whether the group draws members, whose glass decides its layers, rather
  // than one lone surface or lens.
  bool get _grouped => widget.glass == null && widget.lens == null;

  @override
  void initState() {
    super.initState();
    useLiquidComposer();
    _lens?.addListener(_writeFrame);
    widget.body?.addListener(_writeFrame);
  }

  @override
  void didUpdateWidget(_LiquidGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lens?.frame != _lens) {
      oldWidget.lens?.frame.removeListener(_writeFrame);
      _lens?.addListener(_writeFrame);
    }
    if (oldWidget.body != widget.body) {
      oldWidget.body?.removeListener(_writeFrame);
      widget.body?.addListener(_writeFrame);
    }
  }

  // The glass of the layer: a lifted lens's at its lift, or else the
  // group's.
  LiquidGlassSettings get _settings {
    final lens = widget.lens;
    if (lens == null) {
      return _clear
          ? const LiquidGlassSettings.ios27Clear()
          : const LiquidGlassSettings.ios27Regular();
    }
    final lift = lens.frame.value.lift;
    return switch (lens.lens) {
      GlassLens(small: false) => LiquidGlassSettings.ios27Lens(lift: lift),
      GlassLens(pulls: true) => LiquidGlassSettings.ios27Knob(lift: lift),
      GlassLens() => LiquidGlassSettings.ios27Thumb(lift: lift),
    };
  }

  void _writeFrame() {
    final body = widget.body?.value;
    _layer.value = LiquidGlassLayerFrame(
      settings: _settings,
      field: body?.outline?.field,
      blur: body?.blur ?? 0,
    );
  }

  bool get _clear => widget.glass?.isClear ?? _groupClear;

  // The layers the members ask for: clear glass when all of them are, and
  // a clear layer nested in the regular one when they are of both kinds.
  bool get _membersClear =>
      _clearMembers.isNotEmpty && !_clearMembers.containsValue(false);
  bool get _membersMixed =>
      _clearMembers.containsValue(true) && _clearMembers.containsValue(false);

  /// [member], a surface of [details] in this group, drawn on the layer of
  /// its glass's kind: UIKit draws the clear and the regular glass of a
  /// container as two groups, each fusing only with its own kind.
  ///
  /// A member placed [_Placement.alone] fuses with none of the others and
  /// reads what they read, in a blend group of its own on its kind's layer.
  /// One that blurs ([_Placement.blurred]), with its blur, and one of a kind
  /// the group has not built a layer for yet, draws on a layer of its own.
  Widget place(
    GlassSurfaceDetails details,
    Widget member, {
    _Placement placement = _Placement.joined,
  }) {
    final glass = details.glass;
    if (!_grouped) return member;
    if (placement == _Placement.blurred) {
      return _LiquidGroup(glass: glass, body: details.frame, child: member);
    }
    final placed = placement == _Placement.alone
        ? LiquidGlassBlendGroup(child: member)
        : member;
    if (_nests) {
      return glass.isClear ? placed : _regularPlace!.wrap(placed);
    }
    if (glass.isClear == _groupClear) return placed;
    return _LiquidGroup(glass: glass, child: placed);
  }

  void reportGlass(Object member, Glass? glass) {
    if (glass == null) {
      _clearMembers.remove(member);
    } else {
      _clearMembers[member] = glass.isClear;
    }
    if (!_active || !_grouped) return;
    final clear = _membersClear;
    final mixed = _membersMixed;
    if (clear == _groupClear && mixed == _nests) return;
    // One layer that turns clear or regular takes it in this frame: its
    // frame is written without a build.
    if (!mixed && !_nests) {
      _groupClear = clear;
      _writeFrame();
    }
    _runAfterBuild(this, () => setState(() {}));
  }

  @override
  void activate() {
    super.activate();
    _active = true;
  }

  @override
  void deactivate() {
    _active = false;
    super.deactivate();
  }

  @override
  void dispose() {
    _lens?.removeListener(_writeFrame);
    widget.body?.removeListener(_writeFrame);
    _layer.dispose();
    _nested.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_grouped) {
      _nests = _membersMixed;
      _groupClear = !_nests && _membersClear;
    }
    _writeFrame();
    final blend = widget.blend;
    final solid = widget.lens == null
        ? GlassSolidBackdrop.colorOf(context)
        : null;
    final backdrop = solid == null
        ? const LiquidGlassBackdrop.read()
        : LiquidGlassBackdrop.solid(solid);
    Widget blended(Widget child) => blend == null
        ? child
        : LiquidGlassBlendGroup(blend: blend, child: child);
    Widget members() => _LiquidGroupScope(
      group: this,
      clear: _groupClear,
      nests: _nests,
      regularPlace: _regularPlace,
      child: widget.child,
    );
    if (!_nests) _regularPlace = null;
    return LiquidGlassLayer.live(
      frame: _layer,
      backdrop: backdrop,
      child: blended(
        _nests
            ? Builder(
                builder: (context) {
                  _regularPlace = LiquidGlassPlace.maybeOf(context);
                  return LiquidGlassLayer.live(
                    frame: _nested,
                    backdrop: backdrop,
                    child: blended(members()),
                  );
                },
              )
            : members(),
      ),
    );
  }
}

class _LiquidGroupScope extends InheritedWidget {
  const _LiquidGroupScope({
    required this.group,
    required this.clear,
    required this.nests,
    required this.regularPlace,
    required super.child,
  });

  const _LiquidGroupScope.outside({required super.child})
    : group = null,
      clear = false,
      nests = false,
      regularPlace = null;

  final _LiquidGroupState? group;

  // The group's layers as it built them, which its members draw on by
  // their kind.
  final bool clear;
  final bool nests;
  final LiquidGlassPlace? regularPlace;

  static _LiquidGroupState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_LiquidGroupScope>()?.group;

  @override
  bool updateShouldNotify(_LiquidGroupScope oldWidget) =>
      group != oldWidget.group ||
      clear != oldWidget.clear ||
      nests != oldWidget.nests ||
      regularPlace != oldWidget.regularPlace;
}

class _LiquidLens extends StatefulWidget {
  const _LiquidLens({required this.details});

  final GlassSurfaceDetails details;

  @override
  State<_LiquidLens> createState() => _LiquidLensState();
}

class _LiquidLensState extends State<_LiquidLens> {
  late _Lifted _lifted = _Lifted(widget.details.frame);

  @override
  void didUpdateWidget(_LiquidLens oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.details.frame != widget.details.frame) {
      _lifted = _Lifted(widget.details.frame);
    }
  }

  final _content = LensContentBend();
  ValueNotifier<GlassLensContent?>? _report;
  LiquidGlassFallback _fallback = LiquidGlassFallback.whereUnavailable;

  @override
  void initState() {
    super.initState();
    liquidGlassSupport.addListener(_rebuild);
  }

  void _rebuild() => setState(() {});

  void _writeContent() => _report?.value =
      !_fallback.drawsFullGlass(liquidGlassSupport.value) ||
          widget.details.lens.small
      ? null
      : _content;

  void _withdraw() {
    final report = _report;
    if (report != null && identical(report.value, _content)) {
      report.value = null;
    }
  }

  @override
  void dispose() {
    liquidGlassSupport.removeListener(_rebuild);
    _withdraw();
    _content.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final details = widget.details;
    if (!identical(_report, details.lensContent)) {
      _withdraw();
      _report = details.lensContent;
    }
    final traits = GlassTraits.of(context);
    _fallback = LiquidGlassTheme.of(context).fallback;
    _content
      ..devicePixelRatio = traits.viewPixelRatio
      ..reduceTransparency = traits.reduceTransparency;
    _writeContent();
    return Stack(
      fit: StackFit.passthrough,
      children: [
        FlatGlassRendererInternal.flatSurface(
          context,
          details,
          underGlass: true,
        ),
        // The lifted layer stays built and is painted only while the lens
        // is lifted, so it shows in the frame the lift crosses its rest.
        Positioned.fill(
          child: MotionVisibility(
            visible: _lifted,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _LiquidGroup(
                  glass: details.glass,
                  lens: details,
                  child: _LiquidSurface(
                    details: GlassSurfaceDetails(
                      role: details.role,
                      lens: details.lens,
                      glass: details.glass,
                      frame: details.frame,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
                LensShadows(
                  frame: details.frame,
                  small: details.lens.small,
                  brightness: GlassTraits.of(context).brightness,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Whether a lens's frame lifts it above its rest.
final class _Lifted implements ValueListenable<bool> {
  _Lifted(this.frame);

  final ValueListenable<GlassFrame> frame;

  @override
  bool get value => frame.value.lift > GlassFrame.restingLift;

  @override
  void addListener(VoidCallback listener) => frame.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => frame.removeListener(listener);
}

/// Runs [callback] now, or after the frame while the framework builds or
/// finalizes the tree, if [state] is still mounted then: a callback may
/// rebuild ancestors, and a cancel from a widget's own update or dispose
/// arrives in those phases.
void _runAfterBuild(State<StatefulWidget> state, VoidCallback callback) {
  if (SchedulerBinding.instance.schedulerPhase ==
      SchedulerPhase.persistentCallbacks) {
    // After the frame: a callback may rebuild ancestors, which the build
    // and finalize phases it arrives in do not allow.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (state.mounted) callback();
    });
    return;
  }
  callback();
}
