#ifndef COPY_LEVELS_PASS_GLSL
#define COPY_LEVELS_PASS_GLSL

// A pass of the levels a copy carries beside it (LevelStrip in
// read_layout.dart, read by copy_levels.glsl): the image filter of a layer
// that holds the copy and the row of cells beside it. A cell of blur level k
// averages 2^k x 2^k of the copy's pixels, a cell of a fill level a cell of
// its own stride, each by a tent reaching kLevelReach of its strides either
// side, so reads between its cells move smoothly with what it averages (a
// blur level no glass reads, one stride: uPass.w); all on a grid anchored at
// the screen. The first pass averages the copy into
// the levels up to kCoarseSourceLevel, the second that level into the
// coarser levels and the fill levels; every other pixel passes through.
//
// Each cell is the tent read in bilinear pairs: two neighbours weighed w0
// and w1 are one read between them, w1 / (w0 + w1) of the way. A level holds
// few cells, a tile or two of the screen's, and each loops over 16 to 400
// pairs, so a pass takes about as long as its longest loop: 2.4 us a pair on
// the Pixel 6a where each step read one (PlanPolicy.fillRowPairs). A step
// reads four, and works out as little beside them as it can: a Mali-G78
// filters a texel in a quarter of a cycle, and works the tent out in 0.16 of
// one a read, where a pair worked out from its two pixels took 0.88. The
// reads and their sums of four are mediump: kept highp, they take 45 work
// registers on a Mali-G78 in place of 32.
//
// The levels of a copy that holds a scroll edge's band average nothing past
// the band, which the copy holds more than where glass over the band shares
// it (LevelStrip.band): the first pass reads inside the band, the second
// weighs by it.
//
// A fill level whose tent reads many pairs a cell is read as rows
// (LevelStrip.fillRows): the tent's weight is a product of its weights along
// each side, so a pass between the two (copy_levels_rows.frag, LEVEL_ROWS)
// writes, per cell column and row of level 2, that row's average under the
// tent across, and the second pass averages those down the column. Only the
// second pass of a strip that reads rows tells the two kinds of fill level
// apart (copy_levels_fill_rows*.frag, LEVEL_FILL_ROWS): in every pass of the
// levels, that cost each pass of a tab bar drag, which reads no rows, about
// 45 us more on the Pixel 6a, measured where each step read one pair. Reading
// four, it takes 0.22 of a cycle a pixel more on a Mali-G78 and no register;
// the phone has not been asked again.
//
// With LEVEL_COVER (copy_levels_cover.frag: the second pass of a copy that
// holds less than its blur reaches, LevelStrip.covers) a source pixel
// weighs as much as it lies inside the copy, so a cell the copy's edge cuts
// averages what the copy holds and changes smoothly as the copy moves, and
// the ring around each level holds the cells beside it, not a repeat of the
// edge, so the strip moving a cell along the screen's grid changes nothing
// a read sees. The first pass (copy_levels.frag) goes without: glass reads
// its levels only far inside the copy, the second pass weighs the cells it
// averages by their coverage, and in the first pass, which draws nearly all
// the levels' pixels, the coverage cost a tab bar drag 4 % more GPU time on
// the Pixel 6a; in the second pass of every copy, 2.7 %.

// The fragment's place is highp, which its header declares at the precision
// that stands there (liquid_glass_final_render_core.glsl).
precision highp float;
#include <flutter/runtime_effect.glsl>

precision mediump float;

#ifndef LEVEL_ROWS
#define LEVEL_ROWS 0
#endif
#ifndef LEVEL_FILL_ROWS
#define LEVEL_FILL_ROWS 0
#endif

#include "shader_constants.glsl"

// The layer's texture size in pixels; an image filter's engine sets it.
uniform highp vec2 uSize;
#if LEVEL_ROWS
// The rows' top left in the layer, the columns of the fill level's rows with
// their ring (0 for none) and its stride.
uniform highp vec4 uRows;
// The columns of a scroll edge's fill level's rows with their ring (0 for
// none), right after the fill level's, and its stride.
uniform highp vec2 uBandRows;
#else
// The strip's top left in the layer, the columns of the fill level with its
// ring (0 for none) and its stride.
uniform highp vec4 uStrip;
// The columns and the rows the strip takes.
uniform highp vec2 uStripSize;
// The columns of a scroll edge's fill level with its ring (0 for none), right
// after the fill level's, and its stride.
uniform highp vec2 uBandFill;
#endif
// The cells of the fill level, then of the scroll edge's, the pass draws:
// the first and the last column and row, counted from the first cell, its
// ring at -1. The others pass the copy on: nothing reads them.
uniform highp vec4 uFillCells;
uniform highp vec4 uBandFillCells;
#if !LEVEL_ROWS
// The copy's width and height rounded up to whole cells of the coarsest
// level, and the finest and the coarsest level the strip holds.
uniform highp vec4 uLevels;
#endif
// The copy's top left on the screen's grid of its pixels.
uniform highp vec2 uGrid;
#if !LEVEL_ROWS
// The levels this pass writes, from x to y, z: 1 where it writes the fill
// levels, and w: how many of their strides the blur levels' tents reach.
uniform highp vec4 uPass;
#endif
#if LEVEL_FILL_ROWS
// The layer's column of the rows of the fill level, then of the scroll
// edge's, their ring included: 0 for a fill level read whole.
uniform highp vec2 uFillRows;
#endif
// Where the pixels this pass reads lie: the screen's grid point, in copy
// pixels, of their pixel zero, and how many copy pixels one of them spans.
uniform highp vec3 uSource;
// The rect the pass reads inside, in the layer's pixels.
uniform highp vec4 uBounds;
#if LEVEL_COVER
// What of the copy the levels average, in its pixels from its top left:
// left, top, right and bottom.
uniform highp vec4 uWithin;
#endif

uniform mediump sampler2D uCopy;

out vec4 fragColor;

#if LEVEL_COVER
// Where two pairs of source pixels are read, the first pair's middles [at] and
// [at] + 1 and the second pair's right past them, by a tent reaching [h] around
// [middle], and in [weights] what each weighs, of 2 at most: each pixel by as
// much of it as lies inside what the levels average, whose middle lies at
// within.x and which reaches within.y - 0.5 either side.
highp vec2 pairsOf(
    highp float at,
    highp float middle,
    highp float h,
    highp vec2 within,
    out vec2 weights
) {
    highp vec2 first = at + vec2(0.0, 2.0);
    vec2 w0 = clamp(1.0 - abs(first - middle) / h, 0.0, 1.0) *
        clamp(within.y - abs(first - within.x), 0.0, 1.0);
    vec2 w1 = clamp(1.0 - abs(first + 1.0 - middle) / h, 0.0, 1.0) *
        clamp(within.y - abs(first + 1.0 - within.x), 0.0, 1.0);
    weights = w0 + w1;
    return first + w1 / max(weights, 1e-4);
}
#endif

#if LEVEL_ROWS
void main() {
    highp vec2 invSize = 1.0 / uSize;
    highp vec2 at = FlutterFragCoord().xy;
    highp vec2 local = floor(at - uRows.xy);
    // The row's middle, as the source's rows and the bounds count them: a
    // fragment's own coordinate may land a hair short of it.
    highp float row = floor(at.y) + 0.5;
    if (local.x < 0.0 || local.x >= uRows.z + uBandRows.x ||
        row < uBounds.y || row > uBounds.w) {
        fragColor = texture(uCopy, at * invSize);
        return;
    }
    highp float start = 0.0;
    highp float stride = uRows.w;
    highp vec4 drawn = uFillCells;
    if (local.x >= uRows.z) {
        start = uRows.z;
        stride = uBandRows.y;
        drawn = uBandFillCells;
    }
    // The cell's column, and the rows of level 2 the cells drawn read down
    // their column, a row more along each side for a read between rows.
    highp float cell = local.x - start - kLevelRing;
    highp float spread = kLevelReach * stride / uSource.z;
    highp vec2 reach =
        ((floor(uGrid.y / stride) + drawn.yw + 0.5) * stride - uSource.y) /
            uSource.z +
        vec2(-spread - 1.0, spread + 1.0);
    if (cell < drawn.x || cell > drawn.z ||
        row < reach.x || row > reach.y) {
        fragColor = texture(uCopy, at * invSize);
        return;
    }
    highp float middle =
        ((floor(uGrid.x / stride) + cell + 0.5) * stride - uSource.x) /
        uSource.z;
    highp float copyFrom = (uGrid.x + uWithin.x - uSource.x) / uSource.z;
    highp float copyTo = copyFrom + (uWithin.z - uWithin.x) / uSource.z;
    highp vec2 within = vec2(copyFrom + copyTo, copyTo - copyFrom + 1.0) * 0.5;
    highp float at0 =
        max(floor(middle - spread - 0.5) + 1.0, floor(copyFrom)) + 0.5;
    highp float end = min(middle + spread, copyTo + 0.5);
    highp float y = at.y * invSize.y;
    highp vec4 sum = vec4(0.0);
    highp float total = 0.0;
    for (int n = 0; n < LEVEL_MOST_PAIRS / 4; n++) {
        vec2 near;
        highp vec2 x = pairsOf(at0, middle, spread, within, near);
        x = clamp(x, uBounds.x, uBounds.z) * invSize.x;
        vec2 far;
        highp vec2 z = pairsOf(at0 + 4.0, middle, spread, within, far);
        z = clamp(z, uBounds.x, uBounds.z) * invSize.x;
        vec4 four = texture(uCopy, vec2(x.x, y)) * near.x +
            texture(uCopy, vec2(x.y, y)) * near.y;
        four += texture(uCopy, vec2(z.x, y)) * far.x +
            texture(uCopy, vec2(z.y, y)) * far.y;
        sum += four;
        total += near.x + near.y + far.x + far.y;
        at0 += 8.0;
        if (at0 >= end) break;
    }
    fragColor = total > 1e-6
        ? sum / total
        : texture(uCopy, vec2(clamp(middle, uBounds.x, uBounds.z), at.y) * invSize);
}
#else
void main() {
    highp vec2 invSize = 1.0 / uSize;
    highp vec2 at = FlutterFragCoord().xy;
    highp vec2 local = floor(at - uStrip.xy);
    // Most of a layer is the copy.
    if (any(lessThan(local, vec2(0.0))) ||
        any(greaterThanEqual(local, uStripSize))) {
        fragColor = texture(uCopy, at * invSize);
        return;
    }
    highp float k = 0.0;
    highp float start = 0.0;
    highp float columns = uStrip.z;
    highp float stride = uStrip.w;
    highp float fills = uStrip.z + uBandFill.x;
    bool fill = local.x < fills;
    highp vec4 drawn = uFillCells;
#if LEVEL_FILL_ROWS
    highp float rows = uFillRows.x;
#endif
    if (fill && local.x >= uStrip.z) {
        start = uStrip.z;
        columns = uBandFill.x;
        stride = uBandFill.y;
        drawn = uBandFillCells;
#if LEVEL_FILL_ROWS
        rows = uFillRows.y;
#endif
    }
    if (!fill) {
#if LEVEL_FILL_ROWS
        rows = 0.0;
#endif
        k = uLevels.z;
        start = fills;
        // 2^k to the last bit, as copy_levels.glsl reads it.
        stride = floor(exp2(k) + 0.5);
        for (int i = 0; i < LEVEL_MOST_DEEP; i++) {
            columns = uLevels.x / stride + 1.0 + 2.0 * kLevelRing;
            if (local.x < start + columns || k >= uLevels.w) break;
            start += columns;
            k += 1.0;
            stride *= 2.0;
        }
    }
    // Cells along each side, their ring aside.
    highp vec2 cells = fill
        ? vec2(columns - 2.0 * kLevelRing, ceil(uLevels.y / stride) + 1.0)
        : uLevels.xy / stride + 1.0;
    highp vec2 index = vec2(local.x - start, local.y) - kLevelRing;
    bool writes = local.x < start + columns &&
        local.y < cells.y + 2.0 * kLevelRing &&
        (fill
            ? uPass.z > 0.5 && all(greaterThanEqual(index, drawn.xy)) &&
                all(lessThanEqual(index, drawn.zw))
            : k >= uPass.x && k <= uPass.y);
    if (!writes) {
        fragColor = texture(uCopy, at * invSize);
        return;
    }
#if LEVEL_COVER
    highp vec2 cell = index;
#else
    highp vec2 cell = clamp(index, vec2(0.0), cells - 1.0);
#endif
    // The cell's middle among the source's pixels, and how far the tent
    // reaches in them.
    highp vec2 middle =
        ((floor(uGrid / stride) + cell + 0.5) * stride - uSource.xy) /
        uSource.z;
    highp float spread = (fill ? kLevelReach : uPass.w) * stride / uSource.z;
#if LEVEL_FILL_ROWS
    // Where a fill level read as rows holds its cell's column, 0 for one read
    // whole: one read a pair down the column, each row weighed already.
    highp float rowAt = rows > 0.0 ? rows + kLevelRing + cell.x + 0.5 : 0.0;
#endif
    highp vec4 sum = vec4(0.0);
#if LEVEL_COVER
    // What the levels average among the source's pixels, and the first and the
    // last of its pixels the tent reaches.
    highp vec2 copyFrom = (uGrid + uWithin.xy - uSource.xy) / uSource.z;
    highp vec2 copyTo = copyFrom + (uWithin.zw - uWithin.xy) / uSource.z;
    highp vec4 within = vec4(copyFrom + copyTo, copyTo - copyFrom + 1.0) * 0.5;
    highp vec2 first =
        max(floor(middle - spread - 0.5) + 1.0, floor(copyFrom)) + 0.5;
    highp vec2 end = min(middle + spread, copyTo + 0.5);
    highp float total = 0.0;
    highp vec2 at0 = first;
    vec2 across;
    highp vec2 x = pairsOf(at0.x, middle.x, spread, within.xz, across);
    x = clamp(x, uBounds.x, uBounds.z) * invSize.x;
#if LEVEL_FILL_ROWS
    if (rowAt > 0.0) {
        x = vec2(rowAt * invSize.x);
        across = vec2(0.5);
        end.x = first.x;
    }
#endif
    // One loop over the pairs, column after column: a loop inside a loop takes
    // twice the work registers on a Mali-G78, which the fragments that only
    // pass the copy on would pay for too.
    for (int n = 0; n < LEVEL_MOST_PAIRS * LEVEL_MOST_PAIRS / 4; n++) {
        vec2 down;
        highp vec2 y = pairsOf(at0.y, middle.y, spread, within.yw, down);
        y = clamp(y, uBounds.y, uBounds.w) * invSize.y;
        // Row by row: the four weights at once take 42 work registers.
        vec4 four = (texture(uCopy, vec2(x.x, y.x)) * across.x +
            texture(uCopy, vec2(x.y, y.x)) * across.y) * down.x;
        four += (texture(uCopy, vec2(x.x, y.y)) * across.x +
            texture(uCopy, vec2(x.y, y.y)) * across.y) * down.y;
        sum += four;
        total += (across.x + across.y) * (down.x + down.y);
        at0.y += 4.0;
        if (at0.y >= end.y) {
            at0.y = first.y;
            at0.x += 4.0;
            if (at0.x >= end.x) break;
            x = pairsOf(at0.x, middle.x, spread, within.xz, across);
            x = clamp(x, uBounds.x, uBounds.z) * invSize.x;
        }
    }
    fragColor = total > 1e-6
        ? sum / total
        : texture(uCopy, clamp(middle, uBounds.xy, uBounds.zw) * invSize);
#else
    // The middle lies on a pixel's edge or in a pixel's middle and the tent
    // reaches whole pixels, so its weights along an axis are whole steps from
    // the middle, the same on either side. A pair whose own middle lies d
    // from the cell's weighs spread - |d|, half what its two pixels do, and is
    // read a quarter over that nearer the cell's middle: every side's pairs
    // together weigh a quarter of spread^2.
    //
    // The pairs on either side of the middle along both axes are read four at
    // a time, from the middle out. Where the middle is a pixel's, which it is
    // along both axes or neither, both sides share that pixel, half its weight
    // each, and pair it with the next.
    bool onPixel = fract(middle.y) > 0.25;
    highp float nearest = onPixel ? 0.5 : 1.0;
    highp float nearestWeight =
        onPixel ? 0.75 * spread - 0.5 : spread - 1.0;
    highp vec2 nearestAt = vec2(-1.0, 1.0) * (onPixel
        ? 0.5 * (spread - 1.0) / nearestWeight
        : 1.0 - 0.25 / nearestWeight);
    highp vec4 bounds = uBounds * vec4(invSize, invSize);
    middle *= invSize;
    highp vec2 x =
        clamp(middle.x + nearestAt * invSize.x, bounds.x, bounds.z);
    highp float across = nearest;
    highp float acrossWeight = nearestWeight;
    highp float total = 0.25 * spread * spread * spread * spread;
#if LEVEL_FILL_ROWS
    if (rowAt > 0.0) {
        x = vec2(rowAt * invSize.x);
        across = spread;
        acrossWeight = 1.0;
        total = spread * spread;
    }
#endif
    highp float down = nearest;
    highp float weight = nearestWeight;
    highp vec2 off = nearestAt;
    // One loop over the pairs, column after column: a loop inside a loop takes
    // twice the work registers on a Mali-G78, which the fragments that only
    // pass the copy on would pay for too.
    for (int n = 0; n < LEVEL_MOST_PAIRS * LEVEL_MOST_PAIRS / 4; n++) {
        highp vec2 y =
            clamp(middle.y + off * invSize.y, bounds.y, bounds.w);
        vec4 four = texture(uCopy, vec2(x.x, y.x));
        four += texture(uCopy, vec2(x.y, y.x));
        four += texture(uCopy, vec2(x.x, y.y));
        four += texture(uCopy, vec2(x.y, y.y));
        sum += four * (weight * acrossWeight);
        down += 2.0;
        weight = spread - down;
        off = vec2(-1.0, 1.0) * (down - 0.25 / weight);
        if (weight <= 0.0) {
            down = nearest;
            weight = nearestWeight;
            off = nearestAt;
            across += 2.0;
            acrossWeight = spread - across;
            if (acrossWeight <= 0.0) break;
            x = clamp(
                middle.x + vec2(-1.0, 1.0) *
                    (across - 0.25 / acrossWeight) * invSize.x,
                bounds.x,
                bounds.z
            );
        }
    }
    fragColor = sum / total;
#endif
}
#endif

#endif
