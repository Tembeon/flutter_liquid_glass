// The touch glows of the lit shapes (see LiquidGlassGlow) over the glass's
// color, under the content painted after the layer, as a glow's picture
// draws them over glass (glass_glow.dart): the wash, faded by the shape's
// visibility, adds to every channel; the spot multiplies them by a color
// dodge of white at `v (1 - 1 / m)`, which is `m / (m - v (m - 1))` for the
// spot's `m = 1 + gain exp(-r^2 / (2 sigma^2))` and visibility v; white
// clamps them. Each slot lights the box of its shape, one after another in
// paint order.
//
// Device pixels stay highp even though the rest of the shader is mediump. On a
// 16-bit mediump, as on a Mali-G615, dot(r, r) overflows 256 px from the finger:
// the spot stops there with a hard edge, and once it has faded and the falloff
// is 0, 0 * infinity makes the whole lit surface past that line white.
vec3 glowOf(vec3 color) {
    int count = int(uGlowCount);
    if (count <= 0) {
        return color;
    }
    // The matte coordinate is derived again, so no register holds it across
    // the shading.
    highp vec2 fragCoord = FlutterFragCoord().xy - uBackdropOrigin;
    highp vec2 p = vec2(
        dot(uFilterToMatteBasis.xy, fragCoord),
        dot(uFilterToMatteBasis.zw, fragCoord)
    ) + uFilterToMatteOffset;
    for (int slot = 0; slot < GLOW_SLOTS; slot++) {
        if (slot >= count) {
            break;
        }
        highp vec4 fence = glowFence(slot);
        highp vec2 q = abs(p - fence.xy) - fence.zw;
        float cover = clamp(0.5 - max(q.x, q.y), 0.0, 1.0);
        highp vec4 spot = glowSpot(slot);
        highp vec2 r = p - spot.xy;
        highp float m = 1.0 + spot.w * exp2(-spot.z * dot(r, r));
        float visibility = glowVisibility(slot);
        float multiplier = m / (m - visibility * (m - 1.0));
        vec3 lit = min((color + vec3(glowWash(slot))) * multiplier, vec3(1.0));
        color = mix(color, lit, cover);
    }
    return color;
}
