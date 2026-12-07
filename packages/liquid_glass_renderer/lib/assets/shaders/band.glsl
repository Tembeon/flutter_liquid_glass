#ifndef BAND_GLSL
#define BAND_GLSL

// After copy_levels.glsl: how much of a scroll edge's frost covers what lies
// under it where its mask is at [mask] and its blur at [sigma] copy pixels.
// All of it, but for a band that fades out: that one gives way to what lies
// under it below kBandFadeMask, and where the copy alone blurs more than
// [sigma], by the share of the copy's variance the blur asks.
float bandCover(float mask, highp float sigma, float fadesOut) {
    if (fadesOut < 0.5) return 1.0;
    highp float held = levelVariance(0.0);
    return min(
        clamp(mask / kBandFadeMask, 0.0, 1.0),
        clamp(sigma * sigma / held, 0.0, 1.0)
    );
}

#endif
