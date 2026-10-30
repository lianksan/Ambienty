#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Sand on a vibrating plate (Chladni figures). Grains gather on the nodal lines
// of a standing wave; louder sound agitates the plate, blurs the lines and makes
// grains jump, transients send a ripple through the field.

namespace sand {

float hash(float2 p) {
    float3 p3 = fract(float3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float valueNoise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + float2(1, 0)), u.x),
               mix(hash(i + float2(0, 1)), hash(i + float2(1, 1)), u.x), u.y);
}

// Standing wave on a square plate; non-integer modes morph smoothly between figures
float chladni(float2 p, float n, float m) {
    const float k = M_PI_F;
    return cos(n * k * p.x) * cos(m * k * p.y) - cos(m * k * p.x) * cos(n * k * p.y);
}

}

/// - bounds: view rect (SwiftUI boundingRect)
/// - modes: (n1, m1, n2, m2) of the two blended standing waves
/// - bands: (low, mid, high, loudness)
/// - extra: (transient, blend between the two waves)
/// - tint0...tint3, weights: colours of the sounds in the mix and how loud each one is
/// - richness: 0 with one sound, 1 from four sounds on
[[ stitchable ]] half4 sandField(float2 position, half4 color, float4 bounds, float time,
                                 float4 modes, float4 bands, float2 extra,
                                 float3 tint0, float3 tint1, float3 tint2, float3 tint3, float4 weights,
                                 float richness) {
    float2 size = bounds.zw;
    float2 uv = (position - bounds.xy - size * 0.5) / min(size.x, size.y) * 2.0;
    float r = length(uv);
    float loudness = bands.w;
    float transient = extra.x;

    // Pulse radiating from the centre, pushed by bass and transients
    float pulse = sin(r * 16.0 - time * 6.0) * (0.004 + 0.02 * bands.x + 0.035 * transient);
    float2 p = uv * (1.0 + pulse);

    // Slow rotation and an organic warp driven by mids
    float a = time * 0.05;
    p = float2(cos(a) * p.x - sin(a) * p.y, sin(a) * p.x + cos(a) * p.y);
    float2 warp = float2(sand::valueNoise(p * 1.7 + time * 0.2),
                         sand::valueNoise(p * 1.7 - time * 0.2 + 7.3)) - 0.5;
    p += warp * (0.03 + 0.09 * bands.y);

    float f = mix(sand::chladni(p, modes.x, modes.y), sand::chladni(p, modes.z, modes.w), extra.y);
    // Bigger mixes add the nodal lines of a second, finer standing wave to the plate
    float extraLines = abs(sand::chladni(p, modes.y + 1.0, modes.w + 1.5)) / max(richness, 0.001);
    f = min(abs(f), extraLines);

    float agitation = clamp(loudness * 0.7 + transient * 0.8, 0.0, 1.0);
    float density = exp(-abs(f) * mix(32.0, 11.0, agitation));
    float halo = exp(-abs(f) * 3.5);

    // Grains: settled ones sit on the nodal lines, airborne ones flicker around them
    float2 cell = floor(position * 1.3);
    float shade = 0.55 + 0.45 * sand::hash(cell + 3.7);
    // More sounds pour more sand onto the plate
    float settled = step(sand::hash(cell), density * (0.75 + 0.25 * richness) + 0.005 + 0.02 * richness);
    float frame = floor(time * 40.0);
    float airborne = step(sand::hash(cell + frame * 17.13), halo * agitation * (0.12 + 0.3 * bands.z) * (0.6 + 0.8 * richness));
    float grains = max(settled, airborne * 0.6) * shade;

    // Each sound owns drifting regions of the plate; inside them its colour dominates,
    // at the borders grains of different colours mingle like mixed sand
    float2 q = uv * 0.8;
    float4 field = float4(sand::valueNoise(q + float2(time * 0.07, 0.0)),
                          sand::valueNoise(q + float2(5.2, -time * 0.06)),
                          sand::valueNoise(q + float2(-time * 0.05, 9.7)),
                          sand::valueNoise(q + float2(13.1, time * 0.08)));
    float4 local = weights * (0.15 + field * field * 2.0);
    local /= max(dot(local, float4(1.0)), 1e-4);

    float pick = sand::hash(cell + 9.1);
    float3 tint = tint3;
    if (pick < local.x) {
        tint = tint0;
    } else if (pick < local.x + local.y) {
        tint = tint1;
    } else if (pick < local.x + local.y + local.z) {
        tint = tint2;
    }
    float3 blended = local.x * tint0 + local.y * tint1 + local.z * tint2 + local.w * tint3;

    float vignette = smoothstep(2.2, 0.25, r);
    float3 sandColor = mix(float3(0.96, 0.92, 0.84), tint, 0.6);
    float3 plate = mix(float3(0.015), blended * 0.07, vignette);
    float3 glow = blended * halo * (0.03 + 0.2 * loudness + 0.3 * transient);
    float3 result = plate + glow * vignette + sandColor * grains * (0.3 + 0.7 * vignette);
    return half4(half3(result), 1.0);
}
