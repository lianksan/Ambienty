#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Alternative backgrounds. Same arguments as sandField, so one driver feeds them all:
// - bounds: view rect, time, modes (n1, m1, n2, m2), bands (low, mid, high, loudness)
// - extra: (transient, blend), tint0...tint3 + weights: colours of the mix and their loudness
// - richness: 0 with one sound, 1 from four sounds on; more sounds bring more elements

namespace alt {

float hash(float2 p) {
    float3 p3 = fract(float3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float noise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + float2(1, 0)), u.x),
               mix(hash(i + float2(0, 1)), hash(i + float2(1, 1)), u.x), u.y);
}

float fbm(float2 p) {
    float v = 0.0, a = 0.5;
    for (int i = 0; i < 4; i++) {
        v += a * noise(p);
        p = p * 2.03 + 17.1;
        a *= 0.5;
    }
    return v;
}

/// Colour of the mix: tints weighted by how loud each sound is
float3 blendTints(float3 t0, float3 t1, float3 t2, float3 t3, float4 w) {
    float total = max(dot(w, float4(1.0)), 1e-4);
    return (t0 * w.x + t1 * w.y + t2 * w.z + t3 * w.w) / total;
}

/// Tint of the sound that owns slot `i`
float3 tintAt(int i, float3 t0, float3 t1, float3 t2, float3 t3) {
    return i == 0 ? t0 : (i == 1 ? t1 : (i == 2 ? t2 : t3));
}

}

/// A sound wave rings at the top; its echoes below lose high harmonics and fade, like a sound dying away.
[[ stitchable ]] half4 wavesField(float2 position, half4 color, float4 bounds, float time,
                                  float4 modes, float4 bands, float2 extra,
                                  float3 tint0, float3 tint1, float3 tint2, float3 tint3, float4 weights,
                                  float richness) {
    float2 size = bounds.zw;
    float scale = min(size.x, size.y) * 0.5;
    float2 uv = (position - bounds.xy - size * 0.5) / scale;
    float top = -size.y / scale * 0.5;
    float loudness = bands.w;
    float transient = extra.x;

    float3 col = float3(0.004, 0.008, 0.018);
    // From three echo lines with one sound up to eight with four; new lines fade in
    float lineCount = 3.0 + richness * 5.0;
    float base = top + 0.35;
    float gap = 0.3;
    for (int k = 0; k < 8; k++) {
        float fk = float(k);
        // Echoes travel down over time, and each keeps fewer harmonics
        float x = uv.x + fk * 0.15;
        float phase = time * (1.2 - fk * 0.1);
        float w = sin(x * modes.x * 1.4 + phase)
                + 0.6 * sin(x * modes.y * 1.9 - phase * 1.3) * step(fk, 5.5)
                + 0.35 * sin(x * modes.z * 3.1 + phase * 1.7) * step(fk, 3.5)
                + 0.2 * sin(x * modes.w * 5.0 - phase * 2.1) * step(fk, 1.5);
        w /= 2.15;
        float envelope = 0.4 + 0.6 * alt::fbm(float2(x * 1.1 + fk, time * 0.1));
        float amp = (0.08 + 0.25 * loudness + 0.15 * transient) * pow(0.8, fk) * envelope;
        float curve = base + amp * w;
        float d = abs(uv.y - curve);
        float width = 0.004 + 0.0015 * fk;
        float line = exp(-d / width) + (0.35 + 0.1 * fk) * exp(-d / (width * 9.0));
        float3 tint = alt::tintAt(k % 4, tint0, tint1, tint2, tint3);
        // Quiet slots fall back to the overall mix colour
        float slotWeight = weights[k % 4];
        tint = mix(alt::blendTints(tint0, tint1, tint2, tint3, weights), tint, saturate(slotWeight * 1.5));
        col += tint * line * pow(0.78, fk) * saturate(lineCount - fk);
        base += gap;
        gap *= 1.12;
    }
    // Soft haze under the main wave
    float haze = exp(-max(uv.y - (top + 0.35), 0.0) / (0.6 + loudness)) * (0.05 + 0.15 * loudness);
    col += alt::blendTints(tint0, tint1, tint2, tint3, weights) * haze;
    return half4(half3(col), 1.0);
}

/// Soft colour clouds, one per sound, slowly breathing with the sound; film grain on top.
[[ stitchable ]] half4 mistField(float2 position, half4 color, float4 bounds, float time,
                                 float4 modes, float4 bands, float2 extra,
                                 float3 tint0, float3 tint1, float3 tint2, float3 tint3, float4 weights,
                                  float richness) {
    float2 size = bounds.zw;
    float2 uv = (position - bounds.xy - size * 0.5) / (min(size.x, size.y) * 0.5);
    float loudness = bands.w;
    float transient = extra.x;

    float2 warp = float2(alt::fbm(uv * 0.6 + time * 0.05), alt::fbm(uv * 0.6 + 7.0 - time * 0.04)) - 0.5;
    float2 p = uv + warp * (0.7 + bands.y);

    float3 col = float3(0.02, 0.02, 0.03);
    // From two clouds with one sound up to eight with four; later ones are smaller and fade in
    float cloudCount = 2.0 + richness * 6.0;
    for (int i = 0; i < 8; i++) {
        float fi = float(i);
        int slot = i % 4;
        float2 centre = float2(sin(time * 0.07 + fi * 1.7) * 0.6, cos(time * 0.05 + fi * 2.3) * 1.3);
        float size = i < 4 ? 1.0 : 0.6;
        float radius = (0.6 + 0.5 * weights[slot] + 0.25 * transient) * size;
        float d2 = dot(p - centre, p - centre) / (radius * radius);
        float3 tint = alt::tintAt(slot, tint0, tint1, tint2, tint3);
        tint = mix(alt::blendTints(tint0, tint1, tint2, tint3, weights), tint, saturate(weights[slot] * 1.5));
        col += tint * exp(-d2 * 1.6) * (0.2 + 0.5 * weights[slot]) * (0.6 + 0.6 * loudness)
             * saturate(cloudCount - fi);
    }
    col = 1.0 - exp(-col * 1.3);
    float grain = (alt::hash(floor(position) + floor(time * 30.0)) - 0.5) * 0.05;
    return half4(half3(col + grain), 1.0);
}
