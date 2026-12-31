import 'package:flutter/foundation.dart';
import 'package:liquid_glass_renderer/src/composer/copy_read.dart';
import 'package:liquid_glass_renderer/src/composer/rig_fill.dart';
import 'package:liquid_glass_renderer/src/composer/scene_out.dart';
import 'package:liquid_glass_renderer/src/composer/site.dart';
import 'package:liquid_glass_renderer/src/composer/tracked_plan_site.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_pass_work.dart';
import 'package:liquid_glass_renderer/src/painting/view_pixels.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';
import 'package:liquid_glass_renderer/src/plan/site_ask.dart';
import 'package:liquid_glass_renderer/src/rendering/consolidated_fake_glass_layer.dart';

/// A [RenderConsolidatedFakeGlassLayer] as the frame's composer draws it:
/// the site the plan asks for the filter its shapes share.
@internal
final class FakeGlassPlanSite extends TrackedPlanSite {
  FakeGlassPlanSite._(this.glass) : super(glass);

  /// The plan site of [glass], made the first time the composer meets it.
  factory FakeGlassPlanSite.of(RenderConsolidatedFakeGlassLayer glass) {
    if (glass.attachment case final FakeGlassPlanSite site) return site;
    final site = FakeGlassPlanSite._(glass);
    glass.attachment = site;
    return site;
  }

  /// The fake glass.
  final RenderConsolidatedFakeGlassLayer glass;

  late final FakeRigFill _rig = FakeRigFill(glass.sharedRig);

  @override
  SiteAsk askAttached(ViewPixels view) => _rig.ask(
    view,
    within: glass.clipInSlot,
    shadows: glass.glassShadowPicture,
  );

  // Whether the plan put its shadows back into its layers, after the frame's
  // walk of them: a copy that holds the glass finds them there from the next
  // frame on.
  bool _shadowsBack = false;

  @override
  bool beginAttached(SiteFate fate) {
    // The glass its read is led by draws it, over the shadows it casts.
    _shadowsBack = glass.lendShadows(lent: fate is FollowFate);
    if (fate is! LeadFate && glass.sharedRig.hasSlot) _rig.hide();
    return false;
  }

  @override
  void showAttached(GlassRead read, ReadPixels pixels) {
    switch (pixels) {
      case final ImagePixels pixels:
        _rig.showImage(read, pixels);
      case BackdropPixels(:final group):
        if (glass.sharedRig.hasSlot) {
          _rig.showBackdrop(group, work: _rig.backdropWork);
        }
      case ScenePixels(:final corner):
        _rig.showScene(read, corner);
    }
  }

  @override
  void addAttachedOutput(SceneOut out, CornerRead outer) {
    if (_shadowsBack) out.picture(glass.glassShadowPicture!.picture!);
    if (fate case LeadFate(:final read)) _rig.addOutput(out, outer, read);
  }

  @override
  Map<LiquidGlassPassKind, LiquidGlassPassWork> get standingWork =>
      _rig.standingWork;

  @override
  void leftScene() {
    super.leftScene();
    glass.lendShadows(lent: false);
    if (glass.sharedRig.hasSlot) _rig.leaveScene();
  }

  @override
  void dispose() => _rig.dispose();
}
