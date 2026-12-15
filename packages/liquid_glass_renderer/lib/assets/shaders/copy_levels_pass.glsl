#ifndef COPY_LEVELS_PASS_GLSL
#define COPY_LEVELS_PASS_GLSL

// A pass of the levels a copy carries beside it (LevelStrip in
// read_layout.dart, read by copy_levels.glsl): the image filter of a layer
// that holds the copy and the row of cells under it. A cell of blur level k
// averages 2^k x 2^k of the copy's pixels by a tent twice that wide, a cell
// of a fill level a cell of its own stride by a tent kFillLevelReach times
// as wide as that, so reads between its cells move smoothly with what it
// averages; all on a grid anchored at the screen. The first pass averages
// the copy into the levels up to kCoarseSourceLevel, the second that level
// into the coarser levels and the fill levels; every other pixel passes
// through.
//
// Each cell is the tent read in bilinear pairs: two neighbours weighed w0
// and w1 are one read between them, w1 / (w0 + w1) of the way.
//
// The levels of a copy that holds a scroll edge's band average nothing past
// the band, which the copy holds more than where glass over the band shares
// it (LevelStrip.band): the first pass reads inside the band, the second
// weighs by it.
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

precision mediump float;

#include <flutter/runtime_effect.glsl>
#include "shader_constants.glsl"

// The layer's texture size in pixels; an image filter's engine sets it.
uniform highp vec2 uSize;
// The strip's top left in the layer, the columns of the fill level with its
// ring (0 for none) and its stride.
uniform highp vec4 uStrip;
// The columns of a scroll edge's fill level with its ring (0 for none), right
// after the fill level's, and its stride.
uniform highp vec2 uBandFill;
// The cells of the fill level, then of the scroll edge's, the pass draws:
// the first and the last column and row, counted from the first cell, its
// ring at -1. The others pass the copy on: nothing reads them.
uniform highp vec4 uFillCells;
uniform highp vec4 uBandFillCells;
// The copy's width and height rounded up to whole cells of the coarsest
// level, and the finest and the coarsest level the strip holds.
uniform highp vec4 uLevels;
// The copy's top left on the screen's grid of its pixels.
uniform highp vec2 uGrid;
// The levels this pass writes, from x to y, and z: 1 where it writes the
// fill levels.
uniform highp vec3 uPass;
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

uniform sampler2D uCopy;

out vec4 fragColor;

// The weight of source pixel [t] in a tent reaching [h] around [c].
highp float tent(highp float t, highp float c, highp float h) {
    return max(1.0 - abs(t + 0.5 - c) / h, 0.0);
}

// Where the pair of source pixels [t] and [t] + 1 along one axis is read
// for a tent reaching [h] around [c], and what the pair weighs; with
// LEVEL_COVER each pixel weighs as much of it as lies inside [from] to [to].
highp vec2 pairOf(
    highp float t,
    highp float c,
    highp float h,
    highp float from,
    highp float to
) {
    highp float w0 = tent(t, c, h);
    highp float w1 = tent(t + 1.0, c, h);
#if LEVEL_COVER
    w0 *= clamp(min(t + 1.0, to) - max(t, from), 0.0, 1.0);
    w1 *= clamp(min(t + 2.0, to) - max(t + 1.0, from), 0.0, 1.0);
#endif
    highp float weight = w0 + w1;
    return vec2(t + 0.5 + w1 / max(weight, 1e-6), weight);
}

void main() {
    highp vec2 invSize = 1.0 / uSize;
    highp vec2 at = FlutterFragCoord().xy;
    highp vec2 local = floor(at - uStrip.xy);
    highp float k = 0.0;
    highp float start = 0.0;
    highp float columns = uStrip.z;
    highp float stride = uStrip.w;
    highp float fills = uStrip.z + uBandFill.x;
    bool fill = local.x < fills;
    highp vec4 drawn = uFillCells;
    if (fill && local.x >= uStrip.z) {
        start = uStrip.z;
        columns = uBandFill.x;
        stride = uBandFill.y;
        drawn = uBandFillCells;
    }
    if (!fill) {
        k = uLevels.z;
        start = fills;
        for (int i = 0; i < LEVEL_MOST_DEEP; i++) {
            stride = exp2(k);
            columns = uLevels.x / stride + 1.0 + 2.0 * kLevelRing;
            if (local.x < start + columns || k >= uLevels.w) break;
            start += columns;
            k += 1.0;
        }
    }
    // Cells along each side, their ring aside.
    highp vec2 cells = fill
        ? vec2(columns - 2.0 * kLevelRing, ceil(uLevels.y / stride) + 1.0)
        : uLevels.xy / stride + 1.0;
    highp vec2 index = vec2(local.x - start, local.y) - kLevelRing;
    bool writes = local.y >= 0.0 && local.x >= 0.0 &&
        local.x < start + columns && local.y < cells.y + 2.0 * kLevelRing &&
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
    highp float spread = (fill ? kFillLevelReach : 1.0) * stride / uSource.z;
    highp vec2 first = floor(middle - spread - 0.5) + 1.0;
#if LEVEL_COVER
    // What the levels average among the source's pixels.
    highp vec2 copyFrom = (uGrid + uWithin.xy - uSource.xy) / uSource.z;
    highp vec2 copyTo = copyFrom + (uWithin.zw - uWithin.xy) / uSource.z;
#else
    highp vec2 copyFrom = vec2(0.0);
    highp vec2 copyTo = vec2(0.0);
#endif
    highp vec2 pairs = ceil((ceil(middle + spread - 0.5) - first) / 2.0);
    highp vec4 sum = vec4(0.0);
    highp float total = 0.0;
    float column = 0.0;
    float row = 0.0;
    // A row's pair along y, worked out once for the row.
    highp vec2 down = pairOf(first.y, middle.y, spread, copyFrom.y, copyTo.y);
    // One loop over the pairs, row after row: a loop inside a loop takes
    // twice the work registers on a Mali-G78, which the fragments that only
    // pass the copy on would pay for too.
    for (int n = 0; n < LEVEL_MOST_PAIRS * LEVEL_MOST_PAIRS; n++) {
        highp vec2 across = pairOf(
            first.x + 2.0 * column,
            middle.x,
            spread,
            copyFrom.x,
            copyTo.x
        );
        highp vec2 read = vec2(across.x, down.x);
        highp float w = across.y * down.y;
        sum += texture(uCopy, clamp(read, uBounds.xy, uBounds.zw) * invSize) * w;
        total += w;
        column += 1.0;
        if (column >= pairs.x) {
            row += 1.0;
            if (row >= pairs.y) break;
            column = 0.0;
            down = pairOf(
                first.y + 2.0 * row,
                middle.y,
                spread,
                copyFrom.y,
                copyTo.y
            );
        }
    }
#if LEVEL_COVER
    fragColor = total > 1e-6
        ? sum / total
        : texture(uCopy, clamp(middle, uBounds.xy, uBounds.zw) * invSize);
#else
    fragColor = sum / max(total, 1e-6);
#endif
}

#endif
