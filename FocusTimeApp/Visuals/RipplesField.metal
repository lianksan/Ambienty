#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Background of the main screen, driven by SandFieldDriver:
// - bounds: view rect, time, modes (n1, m1, n2, m2), bands (low, mid, high, loudness)
// - extra: (transient, blend), tint0...tint3 + weights: colours of the mix and their loudness
// - richness: 0 with one sound, 1 from four sounds on

namespace ripples {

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

/// The measured wave at `s`, played forwards and back so the ripples never show a seam
float sampleWave(device const float *wave, int count, float s) {
    float f = abs(fract(s * 0.5) * 2.0 - 1.0) * float(count - 1);
    int i = int(f);
    int j = min(i + 1, count - 1);
    return mix(wave[i], wave[j], f - float(i));
}

float3 tintAt(int i, float3 t0, float3 t1, float3 t2, float3 t3) {
    return i == 0 ? t0 : (i == 1 ? t1 : (i == 2 ? t2 : t3));
}

}

/// Sand seen from above. Each sound in the mix is a source drifting somewhere on the screen and
/// sends rings out across it; the rings carry the shape of the actual sound wave, so a pure tone
/// makes even rings and noise makes broken, uneven ones. Where rings of different sounds meet they
/// add up or cancel out, and sand gathers on the crests. Mist drifts over it all.
/// - wave: the measured sound wave, -1...1
[[ stitchable ]] half4 ripplesField(float2 position, half4 color, float4 bounds, float time,
                                    float4 modes, float4 bands, float2 extra,
                                    float3 tint0, float3 tint1, float3 tint2, float3 tint3, float4 weights,
                                    float richness, device const float *wave, int waveCount) {
    float2 size = bounds.zw;
    float2 uv = (position - bounds.xy - size * 0.5) / (size.x * 0.5);
    float halfHeight = size.y / size.x;
    float loudness = bands.w;
    float transient = extra.x;

    // Sources spread over the screen and wander slowly, never quite leaving it
    const float2 anchors[4] = { float2(-0.5, -0.45), float2(0.55, 0.1), float2(-0.3, 0.6), float2(0.45, -0.8) };

    // Each sound gets its share of the rings, so a quiet mix still draws them clearly
    float totalWeight = max(dot(weights, float4(1.0)), 1e-3);
    float h = 0.0;
    float3 tint = float3(0.0);
    float tintWeight = 1e-4;
    for (int i = 0; i < 4; i++) {
        float fi = float(i);
        float weight = weights[i];
        if (weight < 0.002) continue;
        float2 anchor = anchors[i] * float2(1.0, halfHeight);
        float2 source = anchor + float2(sin(time * 0.05 + fi * 1.9), cos(time * 0.04 + fi * 2.7)) * float2(0.25, 0.35);
        float r = length(uv - source);
        // Darker sounds and smaller mixes give wide rings, brighter ones tighter rings
        float k = modes[i] * 6.0;
        // Rings travel outwards: the further out, the older the part of the wave
        float phase = r * k - time * 9.0 - fi * 1.7;
        // An even ring roughened by the real wave, so noisy mixes still form rings
        float shape = 0.55 * sin(phase) + 0.45 * ripples::sampleWave(wave, waveCount, phase / (2.0 * M_PI_F * 4.0));
        float spread = 1.0 / sqrt(0.25 + r);
        float a = weight / totalWeight * spread;
        h += shape * a;
        // Colour follows whichever source is strongest here
        float pull = a * a * a;
        tint += ripples::tintAt(i, tint0, tint1, tint2, tint3) * pull;
        tintWeight += pull;
    }
    tint /= tintWeight;
    // Rings of different sounds partly cancel out; more sounds keep the crests about as bright
    h *= (0.9 + 0.4 * loudness + 0.4 * transient) * (1.0 + 0.6 * richness);

    // Sand gathers on the crests; louder sound shakes more grains loose between them
    float crest = pow(saturate(h), 2.5);
    float agitation = saturate(loudness * 0.7 + transient * 0.8);
    float2 cell = floor(position * 1.3);
    float shade = 0.55 + 0.45 * ripples::hash(cell + 3.7);
    float settled = step(ripples::hash(cell), 0.015 + crest * 0.5);
    float frame = floor(time * 40.0);
    float airborne = step(ripples::hash(cell + frame * 17.13), crest * agitation * (0.05 + 0.15 * bands.z));
    float grains = max(settled, airborne * 0.6) * shade;

    float3 col = float3(0.006, 0.010, 0.022);

    // Mist drifting over the sand, tinted by the mix
    float2 m = uv * 0.8 + float2(time * 0.04, -time * 0.025);
    float2 warp = float2(ripples::fbm(m), ripples::fbm(m + 5.3)) - 0.5;
    float fog = ripples::fbm(uv * 1.2 + warp * (1.2 + bands.y));
    col += tint * fog * fog * (0.06 + 0.12 * loudness);

    float3 sandColor = mix(float3(0.96, 0.92, 0.84), tint, 0.6);
    col += tint * crest * 0.05 + sandColor * grains;
    return half4(half3(col), 1.0);
}
