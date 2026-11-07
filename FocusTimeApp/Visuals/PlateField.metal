#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Resonance plate background, same arguments as ripplesField so one driver feeds both.

namespace plate {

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

// Standing wave on the plate; non-integer modes morph smoothly between figures
float chladni(float2 p, float n, float m) {
    const float k = M_PI_F;
    return cos(n * k * p.x) * cos(m * k * p.y) - cos(m * k * p.x) * cos(n * k * p.y);
}

}

/// The whole screen is a vibrating plate covered in sand. Grains gather on the lines that stay
/// still (Chladni figures); the figure follows the sound's pitch and the size of the mix, loud
/// moments blur the lines and make grains jump, and each sound tints the regions it owns.
/// - wave: the measured sound wave, -1...1; its peaks shake the plate
[[ stitchable ]] half4 plateField(float2 position, half4 color, float4 bounds, float time,
                                  float4 modes, float4 bands, float2 extra,
                                  float3 tint0, float3 tint1, float3 tint2, float3 tint3, float4 weights,
                                  float richness, device const float *wave, int waveCount) {
    float2 size = bounds.zw;
    // Edge to edge: the plate spans the width, and the figure repeats down the taller screen
    float2 uv = (position - bounds.xy - size * 0.5) / (size.x * 0.5);
    float loudness = bands.w;
    float transient = extra.x;

    // How hard the plate is shaken right now, from the actual wave
    float shake = 0.0;
    for (int i = 0; i < waveCount; i += 8) { shake = max(shake, abs(wave[i])); }
    shake *= loudness;

    // An organic warp driven by mids keeps the figure from looking machine-made
    float2 p = uv * 0.5;
    float2 warp = float2(plate::noise(p * 2.4 + time * 0.2), plate::noise(p * 2.4 - time * 0.2 + 7.3)) - 0.5;
    p += warp * (0.012 + 0.03 * bands.y);

    float f = mix(plate::chladni(p, modes.x, modes.y), plate::chladni(p, modes.z, modes.w), extra.y);
    // Bigger mixes add the nodal lines of a second, finer standing wave
    float extraLines = abs(plate::chladni(p, modes.y + 1.0, modes.w + 1.5)) / max(richness, 0.001);
    f = min(abs(f), extraLines);

    float agitation = saturate(loudness * 0.6 + transient * 0.8 + shake * 0.3);
    float density = exp(-f * mix(30.0, 12.0, agitation));
    float halo = exp(-f * 3.5);

    // Settled grains sit on the still lines, airborne ones flicker around them
    float2 cell = floor(position * 1.3);
    float shade = 0.55 + 0.45 * plate::hash(cell + 3.7);
    float settled = step(plate::hash(cell), density * (0.75 + 0.25 * richness) + 0.006);
    float frame = floor(time * 40.0);
    float airborne = step(plate::hash(cell + frame * 17.13), halo * agitation * (0.08 + 0.25 * bands.z));
    float grains = max(settled, airborne * 0.6) * shade;

    // Each sound owns drifting regions of the plate; at their borders the colours mingle
    float2 q = uv * 0.7;
    float4 field = float4(plate::noise(q + float2(time * 0.07, 0.0)),
                          plate::noise(q + float2(5.2, -time * 0.06)),
                          plate::noise(q + float2(-time * 0.05, 9.7)),
                          plate::noise(q + float2(13.1, time * 0.08)));
    float4 local = weights * (0.15 + field * field * 2.0);
    local /= max(dot(local, float4(1.0)), 1e-4);

    float pick = plate::hash(cell + 9.1);
    float3 tint = tint3;
    if (pick < local.x) {
        tint = tint0;
    } else if (pick < local.x + local.y) {
        tint = tint1;
    } else if (pick < local.x + local.y + local.z) {
        tint = tint2;
    }
    float3 blended = local.x * tint0 + local.y * tint1 + local.z * tint2 + local.w * tint3;

    float3 col = float3(0.006, 0.010, 0.022);
    // Mist drifting over the plate
    float2 m = uv * 0.8 + float2(time * 0.04, -time * 0.025);
    float fog = plate::fbm(uv * 1.2 + (float2(plate::fbm(m), plate::fbm(m + 5.3)) - 0.5) * 1.4);
    col += blended * fog * fog * (0.05 + 0.1 * loudness);

    float3 sandColor = mix(float3(0.96, 0.92, 0.84), tint, 0.6);
    col += blended * halo * (0.02 + 0.12 * loudness + 0.2 * transient);
    col += sandColor * grains;
    return half4(half3(col), 1.0);
}
