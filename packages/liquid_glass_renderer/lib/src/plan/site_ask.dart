import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:liquid_glass_renderer/src/painting/geometry_kind.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_backdrop_cause.dart';
import 'package:liquid_glass_renderer/src/painting/rects.dart';
import 'package:liquid_glass_renderer/src/plan/band_look.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';
import 'package:liquid_glass_renderer/src/plan/read_layout.dart';

/// What a filter of glass holds that no other site's does.
@immutable
final class GlassLook {
  /// The look of glass.
  const GlassLook({
    this.drawsBand = false,
    this.tint,
    this.census = ShapeCensus.one,
  });

  /// Whether this glass's shader can draw a scroll edge beside it: glass
  /// that blurs nothing it shows, so the levels of the copy they share blur
  /// for the band alone. Glass that fills of its own draws the band under
  /// itself and fills from its fill level beside the band's.
  final bool drawsBand;

  /// The tint, which one filter can draw per shape, but not beside a band.
  final Object? tint;

  /// What the glass is.
  final ShapeCensus census;

  @override
  bool operator ==(Object other) =>
      other is GlassLook &&
      other.drawsBand == drawsBand &&
      other.tint == tint &&
      other.census == census;

  @override
  int get hashCode => Object.hash(drawsBand, tint, census);
}

/// What one filter's uniforms must share.
@immutable
final class FilterLook {
  /// Creates a look.
  const FilterLook({
    required this.key,
    required this.need,
    this.imageRead,
    this.glass,
  });

  /// No look of its own: a site that draws nothing through a filter, or
  /// draws its own filter over a copy read as it is, at the screen's pixels
  /// (`PlainNeed`'s share), as an app's shader does.
  static const FilterLook none = FilterLook(key: null, need: PlainNeed());

  /// Equal for glass one shader's uniforms can draw, its tint aside.
  final Object? key;

  /// What its read's copy has to be.
  final CopyNeed need;

  /// What a read of this site that can only come from an image does to it,
  /// or null where a read of it may come from the scene: glass that blurs a
  /// copy by itself.
  final ImageReadFilter? imageRead;

  /// Whether a read of it can only come from an image ([imageRead]).
  bool get imageOnly => imageRead != null;

  /// What it holds as glass, or null for a site that is not glass.
  final GlassLook? glass;

  /// How many shapes it adds to a shared atlas: none for a site that is not
  /// glass.
  int get shapes => glass?.census.shapes ?? 0;

  /// The least sigma, in logical pixels, it blurs what it shows by,
  /// whichever way: its shader's frost or blur, or its image read's blur, the
  /// lesser axis of one.
  double get blurSigma => switch (imageRead) {
    BlurredImage(:final x, :final y) => math.max(
      need.leastBlur,
      math.min(x, y),
    ),
    _ => need.leastBlur,
  };

  @override
  bool operator ==(Object other) =>
      other is FilterLook &&
      other.key == key &&
      other.need == need &&
      other.imageRead == imageRead &&
      other.glass == glass;

  @override
  int get hashCode => Object.hash(key, need, imageRead, glass);
}

/// What a site does with what lies under it.
enum SiteAskKind {
  /// It draws over a read of it.
  reads,

  /// It paints over it as a picture does, with no read: a copy for glass over
  /// it holds what it paints, and glass under it shares no read with glass over
  /// it.
  paintsOver,

  /// It draws nothing this frame.
  nothing,
}

/// What a site asks of a frame, in the screen's logical pixels.
///
/// A site makes one each frame and the form keeps the last while they are
/// equal. The plan's inputs from a site changed exactly when the ask stops
/// planning as the last ([plansAs]); what it [paints] only tells the reads
/// over it what they hold changed.
@immutable
final class SiteAsk {
  /// Creates the ask of a site that draws what it reads.
  const SiteAsk({
    required this.drawn,
    required this.reads,
    this.casts,
    this.seenPast,
    this.look = FilterLook.none,
    this.role,
    this.noJoin,
    this.groupsBackdrop = true,
    this.paints,
    this.clip,
    this.backdropOnly,
    this.pointwise = false,
    this.keepsOpaque = false,
    this.displaces = false,
    this.glows = 0,
    this.parts = const [],
  }) : kind = SiteAskKind.reads;

  /// Creates the ask of a site that paints over what lies under it and reads
  /// none of it.
  const SiteAsk.paintsOver({required Rect drawn, required Object? paints})
    : this._readsNothing(SiteAskKind.paintsOver, drawn, paints);

  const SiteAsk._readsNothing(this.kind, this.drawn, this.paints)
    : reads = drawn,
      casts = null,
      seenPast = null,
      look = FilterLook.none,
      role = null,
      noJoin = null,
      groupsBackdrop = false,
      backdropOnly = null,
      pointwise = false,
      keepsOpaque = false,
      displaces = false,
      clip = null,
      glows = 0,
      parts = const [];

  /// A site that draws nothing this frame.
  static const SiteAsk none = SiteAsk._readsNothing(
    SiteAskKind.nothing,
    Rect.zero,
    null,
  );

  /// What it does with what lies under it.
  final SiteAskKind kind;

  /// Whether it takes no read.
  bool get readsNothing => kind != SiteAskKind.reads;

  /// What it paints.
  final Rect drawn;

  /// Where the shadows it casts reach, [drawn] included, or null where it
  /// casts none.
  final Rect? casts;

  /// What it paints of [drawn], shape by shape, where its shapes lie apart,
  /// so that what lies between two of them, as a bar's title between its
  /// buttons, lies beside its glass. Empty where it paints all of [drawn].
  final List<Rect> parts;

  /// What it paints, part by part: its [parts], or all of [drawn].
  List<Rect> get painted => parts.isEmpty ? [drawn] : parts;

  /// Whether it paints in [rect].
  bool paintsIn(Rect rect) =>
      meets(drawn, rect) &&
      (parts.isEmpty || parts.any((part) => meets(part, rect)));

  /// Whether what lies in [ink], painted under it, shows in it.
  bool shows(Rect ink) {
    final past = seenPast;
    if (past == null) return meets(reads, ink);
    return meets(drawn.inflate(past), ink) &&
        (parts.isEmpty || parts.any((part) => meets(part.inflate(past), ink)));
  }

  /// Whether it paints where [other] does, inside [clip] if given.
  bool paintsWhere(SiteAsk other, {Rect? clip}) =>
      other.paintsIn(drawn) && _painted(clip).any(other.paintsIn);

  /// Whether it paints in what [other] reads, inside [clip] if given.
  bool paintsInReadsOf(SiteAsk other, {Rect? clip}) =>
      meets(drawn, other.reads) && _painted(clip).any(other.readsIn);

  Iterable<Rect> _painted(Rect? clip) =>
      clip == null ? painted : painted.map((part) => part.intersect(clip));

  /// What it reads.
  final Rect reads;

  /// What it [reads], part by part: as far round each of its [parts] as it
  /// reads round all it paints.
  Iterable<Rect> get partReads => parts.isEmpty
      ? [reads]
      : parts.map(
          (part) => Rect.fromLTRB(
            part.left - (drawn.left - reads.left),
            part.top - (drawn.top - reads.top),
            part.right + (reads.right - drawn.right),
            part.bottom + (reads.bottom - drawn.bottom),
          ),
        );

  /// Whether one of its [partReads] meets [rect].
  bool readsIn(Rect rect) =>
      meets(reads, rect) &&
      (parts.isEmpty || partReads.any((part) => meets(part, rect)));

  /// How far past what it draws, in logical pixels, what lies under it still
  /// shows in it, or null for as far as it [reads].
  final double? seenPast;

  /// What its filter must share.
  final FilterLook look;

  /// What the other sites of its read use of it, if they can use any.
  final SiteRole? role;

  /// What keeps it out of every group, if anything does.
  final NoJoin? noJoin;

  /// Whether its read of the backdrop, where it reads one, may share one
  /// backdrop with the reads beside it: glass with no shape to draw shares
  /// none.
  final bool groupsBackdrop;

  /// Why its read can only be the backdrop, or null where a copy may serve
  /// it: it lies turned on the screen, where no copy lines up with it, or no
  /// copy can replay it.
  final LiquidGlassBackdropCause? backdropOnly;

  /// Whether it reads only the pixel it draws, as a color filter does: the
  /// backdrop gives it what a copy would, under a scale resampled as
  /// Impeller draws a backdrop through it.
  final bool pointwise;

  /// Whether it draws what is opaque opaque: nothing under it shows through
  /// where it draws a copy that is opaque there.
  final bool keepsOpaque;

  /// Whether it may draw anywhere what lies anywhere in what it [reads], as a
  /// filter that magnifies does: glass beside it shows in it as glass under it
  /// does. A frost only blurs what lies beside it into its edge.
  final bool displaces;

  /// Whether it draws through a filter of its own that counts the screen's
  /// pixels, as an app's shader does its `uRect`.
  bool get countsScreen => look == FilterLook.none && !pointwise;

  /// Equal while what it paints is the same in place: what a read over it
  /// holds of it.
  final Object? paints;

  /// The clips between the site's layer and where it draws its read, which
  /// the walk does not pass on its way to the site, or null for none.
  final Rect? clip;

  /// How many glowing shapes its shader lights: a read that several glass
  /// share lights at most `glowSlotCount` of all of theirs.
  final int glows;

  /// Whether [other] asks the plan for what this ask does: equal in all but
  /// what they [paints].
  bool plansAs(SiteAsk other) =>
      other.kind == kind &&
      other.drawn == drawn &&
      other.reads == reads &&
      other.casts == casts &&
      other.seenPast == seenPast &&
      other.look == look &&
      other.role == role &&
      other.noJoin == noJoin &&
      other.groupsBackdrop == groupsBackdrop &&
      other.backdropOnly == backdropOnly &&
      other.pointwise == pointwise &&
      other.keepsOpaque == keepsOpaque &&
      other.displaces == displaces &&
      other.clip == clip &&
      other.glows == glows &&
      listEquals(other.parts, parts);

  /// How far on the screen this ask lies from [other], in logical pixels,
  /// where it asks and [paints] the same but for that move, or null.
  Offset? movedFrom(SiteAsk other) {
    if (kind == SiteAskKind.nothing || other.kind != kind) return null;
    final by = drawn.topLeft - other.drawn.topLeft;
    final same =
        isMoveOf(drawn, other.drawn, by) &&
        isMoveOf(reads, other.reads, by) &&
        other.seenPast == seenPast &&
        other.look == look &&
        other.noJoin == noJoin &&
        other.groupsBackdrop == groupsBackdrop &&
        other.backdropOnly == backdropOnly &&
        other.pointwise == pointwise &&
        other.keepsOpaque == keepsOpaque &&
        other.displaces == displaces &&
        other.glows == glows &&
        other.paints == paints &&
        switch ((role, other.role)) {
          (null, null) => true,
          (final now?, final was?) => now.isMoveOf(was, by),
          _ => false,
        } &&
        _moved(clip, other.clip, by) &&
        _moved(casts, other.casts, by) &&
        parts.length == other.parts.length &&
        parts.indexed.every(
          (part) => isMoveOf(part.$2, other.parts[part.$1], by),
        );
    return same ? by : null;
  }

  static bool _moved(Rect? now, Rect? was, Offset by) => switch ((now, was)) {
    (null, null) => true,
    (final now?, final was?) => isMoveOf(now, was, by),
    _ => false,
  };

  @override
  bool operator ==(Object other) =>
      other is SiteAsk && other.paints == paints && plansAs(other);

  @override
  int get hashCode => Object.hash(
    kind,
    drawn,
    reads,
    casts,
    seenPast,
    look,
    role,
    noJoin,
    groupsBackdrop,
    backdropOnly,
    pointwise,
    keepsOpaque,
    displaces,
    paints,
    clip,
    glows,
    Object.hashAll(parts),
  );
}

/// What the other sites of a read use of one of them.
@immutable
sealed class SiteRole {
  const SiteRole();

  /// Whether this is [other] moved on the screen by [by], in logical pixels.
  bool isMoveOf(SiteRole other, Offset by) => this == other;
}

/// Glass, which draws the read it is the first glass of, with every site the
/// read holds.
///
/// What draws the read is the renderer's, which extends this role: the plan
/// tells one glass from another and nothing more.
abstract base class GlassSiteRole extends SiteRole {
  /// Creates the role.
  const GlassSiteRole();
}

/// A scroll edge that the glass over it can draw in its own filter.
final class BandSiteRole extends SiteRole {
  /// Creates the role of a band that looks like [look].
  const BandSiteRole(this.look);

  /// How it looks where it lies this frame.
  final BandLook look;

  @override
  bool isMoveOf(SiteRole other, Offset by) =>
      other is BandSiteRole && look.isMoveOf(other.look, by);

  @override
  bool operator ==(Object other) => other is BandSiteRole && other.look == look;

  @override
  int get hashCode => look.hashCode;
}

/// A site: one layer of the frame whose drawing the plan decides, the glass
/// of one glass layer or one backdrop filter (a scroll edge's band, a frost,
/// fake glass drawn in a layer). It lives as long as its layer, under one
/// [id]. Each frame it is met once, in paint order, makes one [SiteAsk] and
/// is given one [SiteFate]: hidden, leading a read, or drawn by the read
/// another site leads.
///
/// These are its facts: where the form found it and what it asks. The plan
/// reads them; the form that walks the frame writes them.
abstract base class SiteFacts {
  /// Stable while the site lives; the ledger's key.
  Object get id;

  /// Its place in paint order.
  int get order;

  /// The order of the last thing painted under its body.
  int get floor;

  /// The order of the last thing a copy for it replays: from there to its
  /// own place nothing reaches the pixels it reads. One under its own order
  /// where its read reaches past the pixel it draws.
  int get copyFloor;

  /// Whether [copyFloor] stops at another layer than it did the last frame,
  /// so that a copy held for it may lack what it reads now.
  bool get copyFloorMoved;

  /// Inherited alpha, filters and clips.
  StateChain get state;

  /// Whether its read may come only from an image or the backdrop: its look
  /// reads only an image, or it fades, and Impeller drops an opacity handed
  /// down to the filter a scene read draws through, or a clip inside a filter
  /// cuts the layers of a scene read ([StateChain.clipsFiltered]).
  bool get readsNoScene =>
      ask.look.imageOnly || state.fades || state.clipsFiltered;

  /// Whether it fades with other content, so that a read of its backdrop has
  /// what lies under the whole fade read first (`FadeSeedLayer`).
  bool get seedsFade;

  /// Whether it takes its backdrop before an image, which it would buy again
  /// every frame what lies under it changes: a read of only the pixel it draws
  /// finds the same in the backdrop. Not where that is read twice for it
  /// ([seedsFade]): the screen's pass starts anew for each of the two.
  bool get prefersBackdrop => ask.pointwise && !seedsFade;

  /// The clip around what it draws on the screen, if any: the clips the walk
  /// found around it and those its [ask] names below it.
  Rect? get clip;

  /// What it paints, inside its [clip]: a read holds glass painted under it
  /// where the two meet.
  Rect get drawnInClip => switch (clip) {
    final clip? => ask.drawn.intersect(clip),
    null => ask.drawn,
  };

  /// Where the shadows it casts reach, inside its [clip], or null where it
  /// casts none.
  Rect? get castsInClip => switch ((ask.casts, clip)) {
    (final casts?, final clip?) => casts.intersect(clip),
    (final casts, _) => casts,
  };

  /// Its index in the frame's sites and in [GlassPlan.fates].
  int get index;

  /// What its site asks this frame.
  SiteAsk get ask;

  /// The frame its site last asked for something else, what it paints and
  /// where it lies included.
  int get askedAt;

  /// The frame it or what lies under it last changed: what it paints, where
  /// it lies, or what it reads.
  int get changedAt;

  /// The frame it began to change as it last did, standing for less than
  /// [PlanPolicy.stepFrames] at a time since.
  int get changingSince;

  /// Whether it changed in the frame before [changedAt] too, as what moves
  /// does and what a clock or a subtitle changed does not.
  bool get keepsChanging;

  /// Whether one of [a] and [b] changed for [PlanPolicy.stepFrames] while the
  /// other stood, and the other did not change since.
  ///
  /// Glass that a scroll or a page moves changes together, and stays in step
  /// at rest; so does glass beside one that changed once.
  static bool outOfStep(SiteFacts a, SiteFacts b) {
    final (stood, changed) = a.changedAt < b.changedAt ? (a, b) : (b, a);
    return changed.changedAt -
            math.max(stood.changedAt, changed.changingSince) >=
        PlanPolicy.stepFrames;
  }

  /// How far on the screen its site moved since the last frame, in logical
  /// pixels, where it asks for the same but for that move
  /// ([SiteAsk.movedFrom]), or null.
  Offset? get movedBy;

  /// Whether it is a scroll edge glass over it can draw.
  bool get isBand => ask.role is BandSiteRole;
}

/// What a kind of layer lets a read over it be.
enum ReadLimit {
  /// Anything: pictures and known containers.
  none,

  /// Added to the scene again but not recorded: a texture.
  sceneOnly,

  /// Cannot be drawn twice: a platform view, a foreign backdrop filter or a
  /// layer type the composer does not know.
  backdropOnly;

  /// Whether a read under this limit keeps to the backdrop: one that may not
  /// read the scene has only an image to fall back on, and may prefer the
  /// backdrop to that ([SiteFacts.prefersBackdrop]).
  bool keepsToBackdrop({required bool noScene, bool prefersBackdrop = false}) =>
      this == backdropOnly ||
      (noScene && (prefersBackdrop || this == sceneOnly));
}

/// Inherited alpha, filters and clips, one link per layer that adds any.
///
/// Links are shared while a layer's value holds, so siblings compare by
/// identity first.
final class StateChain {
  /// Adds [token] under [parent], an opacity short of whole where [fades],
  /// an image filter where [filters], a clip where [clips], a clip or nothing
  /// at all where it [keepsOpaque] what is, and where it does but for the rects
  /// it fades, [keepsOpaqueApart].
  StateChain(
    this.parent,
    this.token, {
    bool fades = false,
    bool filters = false,
    bool clips = false,
    bool keepsOpaque = false,
    bool keepsOpaqueApart = false,
  }) : fades = fades || (parent?.fades ?? false),
       filters = filters || (parent?.filters ?? false),
       clipsFiltered =
           (clips && (parent?.filters ?? false)) ||
           (parent?.clipsFiltered ?? false),
       keepsOpaque = keepsOpaque && (parent?.keepsOpaque ?? true),
       keepsOpaqueApart =
           (keepsOpaque || keepsOpaqueApart) &&
           (parent?.keepsOpaqueApart ?? true);

  /// The state outside every layer.
  static final StateChain root = StateChain(null, null, keepsOpaque: true);

  /// The link above.
  final StateChain? parent;

  /// The value this link adds.
  final Object? token;

  /// Whether an opacity short of whole lies among these links.
  final bool fades;

  /// Whether an image filter lies among these links.
  final bool filters;

  /// Whether a clip lies among these links under an image filter.
  ///
  /// What it keeps may land anywhere, so a read is not laid out in it, and it
  /// cuts the read's layers all the same: they start at the clip's corner in
  /// place of their own. Glass in a clip of its own size under a blur drew as
  /// far aside as it lies from the screen's corner, and in a smaller one
  /// nowhere (clip_under_filter_test).
  final bool clipsFiltered;

  /// Whether what is opaque stays opaque under these links, inside their
  /// clips: they add nothing else.
  final bool keepsOpaque;

  /// Whether what is opaque stays opaque under these links inside their clips
  /// and apart from the rects their masks fade.
  final bool keepsOpaqueApart;

  /// Whether both chains hold equal values in the same order.
  bool same(StateChain other) {
    StateChain? a = this;
    StateChain? b = other;
    while (true) {
      if (identical(a, b)) return true;
      if (a == null || b == null) return false;
      if (a.token != b.token) return false;
      a = a.parent;
      b = b.parent;
    }
  }
}

/// Why a site can never share a filter.
enum NoJoin {
  /// Part of a fused field, a path among its shapes, or its shapes have
  /// appearances of their own.
  field,

  /// Its backdrop shrinks, pulls or parts around its own center.
  ownCenter,

  /// Its shadows fade with their shape, cut outside a filter drawn later.
  fadingShadows,

  /// It has no geometry yet, or draws through no filter it could share.
  noGeometry,

  /// Scaled, so its shapes lie in no atlas the others share: it joins only
  /// a band, as the one glass that draws it.
  scaled,
}

/// What an image read draws alike under: the filter image reads share and
/// how its output composites ([ImageReadFilter.look]).
typedef ImageReadLook = ({Object? key, BlendMode blendMode});

/// What a read that can only come from an image does to it, past the plain
/// copy glass blurs by itself.
@immutable
sealed class ImageReadFilter {
  const ImageReadFilter();

  /// What image reads under one filter share, or null for a plain image.
  Object? get key;

  /// Where the filter applies on the screen, the whole image when null.
  Rect? get clip => null;

  /// How the filter's output composites over the image.
  BlendMode get blendMode => BlendMode.src;

  /// What an image of it draws alike under.
  ImageReadLook get look => (key: key, blendMode: blendMode);
}

/// A plain copy, which what reads it composites as it needs to.
final class PlainImage extends ImageReadFilter {
  /// A plain copy.
  const PlainImage();

  @override
  Object? get key => null;

  @override
  bool operator ==(Object other) => other is PlainImage;

  @override
  int get hashCode => (PlainImage).hashCode;
}

/// An image blurred by a mirrored Gaussian of [x] and [y] logical pixels.
final class BlurredImage extends ImageReadFilter {
  /// An image blurred by [x] and [y].
  const BlurredImage(this.x, this.y);

  /// The sigma along x, in logical pixels.
  final double x;

  /// The sigma along y, in logical pixels.
  final double y;

  @override
  Object? get key => (x, y);

  @override
  bool operator ==(Object other) =>
      other is BlurredImage && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

/// An image under [filter], applied as a backdrop filter over it.
final class FilteredImage extends ImageReadFilter {
  /// An image under [filter] in [clip], composited by [blendMode].
  const FilteredImage({
    required this.filter,
    this.clip,
    this.blendMode = BlendMode.src,
  });

  /// The filter.
  final ImageFilter filter;

  @override
  final Rect? clip;

  @override
  final BlendMode blendMode;

  @override
  Object? get key => filter;

  @override
  bool operator ==(Object other) =>
      other is FilteredImage &&
      other.filter == filter &&
      other.clip == clip &&
      other.blendMode == blendMode;

  @override
  int get hashCode => Object.hash(filter, clip, blendMode);
}
