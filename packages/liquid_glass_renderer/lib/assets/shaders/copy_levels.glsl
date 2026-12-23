#ifndef COPY_LEVELS_GLSL
#define COPY_LEVELS_GLSL

// The levels a copy carries beside it (LevelStrip in read_layout.dart,
// written by copy_levels.frag): blur level k averages 2^k x 2^k of the
// copy's pixels, and the fill level a cell of its own stride, each by a tent
// reaching kLevelReach of its strides, on a grid anchored at the screen.
// They lie in one row beside the copy, the fill level first, then the blur
// levels from the finest, each inside a ring of kLevelRing texels that
// repeats its edge, so a read anywhere over the copy needs no clamp.

// The size, in texels, of the texture the copy lies in, as the shader was
// given it.
highp vec2 levelTexture() {
    return uSize * uLevelTexels;
}

// The stride of blur level [k], 2^k to the last bit, which exp2 alone does
// not promise: a stride a hair past it counts a cell less up to a grid that
// lies on a cell's edge.
highp float levelStride(highp float k) {
    return floor(exp2(k) + 0.5);
}

// The uv of blur level [k], of [stride], over the copy's uv [copyUV].
highp vec2 levelUV(highp vec2 copyUV, highp float k, highp float stride) {
    highp float column = uLevelBlurAt +
        uLevelWidth * (exp2(1.0 - uLevelFinest) - 2.0 / stride) +
        (1.0 + 2.0 * kLevelRing) * (k - uLevelFinest);
    return copyUV / stride + (
        vec2(column, uLevelRow) +
        (uLevelGrid - uLevelCopyAt) / stride -
        floor(uLevelGrid / stride)
    ) / levelTexture();
}

// The variance, in copy pixels squared, of the box a copy pixel averages.
highp float levelBox() {
    return uLevelShare > 1.0 ? kCopyPixelBoxVariance : 0.0;
}

// The variance, in copy pixels squared, of a bilinear read of blur level
// [k], of [stride] (levelVariance in read_layout.dart); level 0 is the copy.
highp float levelVariance(highp float k, highp float stride) {
    highp float box = levelBox();
    highp float source = k > kCoarseSourceLevel + 0.5 ? kLevelSourceTent : 0.0;
    return k < 0.5
        ? box + kBilinearTapVariance
        : box + source + stride * stride / kLevelSpanScale;
}

// The finer of the two levels whose blur brackets [sigma] copy pixels, or
// the one before the finest where the finest blurs more: the copy itself
// stands for that one, and from the finest on the blur shows nothing of the
// copy, which then needs no read.
highp float levelBelow(highp float sigma) {
    highp float span = kLevelSpanScale * (sigma * sigma - levelBox());
    highp float k = floor(0.5 * log2(max(
        span >= kLevelSpanKnee
            ? span - kLevelSourceSpan
            : min(span, kLevelSpanKnee - kLevelSourceSpan - 1.0),
        1e-4
    )));
    return clamp(k, uLevelFinest - 1.0, uLevelCoarsest - 1.0);
}

// [sharp], the copy read at [copyUV], blurred by [sigma] copy pixels: the
// level [below] it ([levelBelow]) and the next, mixed by variance, with
// [sharp] for a level below the finest.
vec4 levelBlur(
    sampler2D copy,
    vec4 sharp,
    highp vec2 copyUV,
    highp float sigma,
    highp float below
) {
    highp float stride = levelStride(below);
    bool fromLevel = below >= uLevelFinest;
    vec4 low = sharp;
    if (fromLevel) {
        low = texture(copy, levelUV(copyUV, below, stride));
    }
    vec4 high = texture(copy, levelUV(copyUV, below + 1.0, 2.0 * stride));
    highp float from = levelVariance(fromLevel ? below : 0.0, stride);
    float toHigh = clamp(
        (sigma * sigma - from) /
            (levelVariance(below + 1.0, 2.0 * stride) - from),
        0.0,
        1.0
    );
    return mix(low, high, toHigh);
}

// The fill level [at] says over the copy's uv [copyUV]: the inverse of its
// stride, then the offset to its cells.
vec4 levelFillAt(sampler2D copy, highp vec2 copyUV, highp vec3 at) {
    return texture(copy, copyUV * at.x + at.yz / levelTexture());
}

// The fill level over the copy's uv [copyUV].
vec4 levelFill(sampler2D copy, highp vec2 copyUV) {
    return levelFillAt(copy, copyUV, vec3(uFillInverseStride, uFillOffset));
}

// [c] moved to the fill [f] by one amount where [f] is lighter and by
// another where it is darker, channel by channel, then covered by [f]
// ([uFillMix]). One amount picked by the sign: a max and a min each scaled
// take twice the work registers on a Mali-G78.
vec3 fillMix(vec3 c, vec3 f) {
    vec3 toFill = f - c;
    vec3 moved = c + toFill * mix(
        vec3(uFillMix.y),
        vec3(uFillMix.x),
        step(0.0, toFill)
    );
    return mix(moved, f, uFillMix.z);
}

#endif
