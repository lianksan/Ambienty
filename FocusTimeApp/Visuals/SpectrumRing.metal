#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Spectrum sun: the spectrum of the mix radiates from a glassy sphere as soft blurred rays.
// Bass starts at the top and the spectrum runs clockwise; colour follows the angle (cyan,
// blue, violet, magenta, red). Behind it a slow nebula shimmers and dust drifts outwards.

namespace sring {

constant float sphereR = 0.085;     // sphere radius, in view widths
constant float maxLen = 0.40;       // longest ray beyond the sphere

float hash12(float2 p) {
    float3 p3 = fract(float3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float2 hash22(float2 p) {
    float3 p3 = fract(float3(p.xyx) * float3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

float noise(float2 p) {
    float2 i = floor(p), f = fract(p);
    float2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash12(i), hash12(i + float2(1, 0)), u.x),
               mix(hash12(i + float2(0, 1)), hash12(i + float2(1, 1)), u.x), u.y);
}

float fbm(float2 p) {
    float v = 0.0, a = 0.5;
    for (int i = 0; i < 4; i++) {
        v += a * noise(p);
        p = float2x2(1.6, 1.2, -1.2, 1.6) * p;
        a *= 0.5;
    }
    return v;
}

/// Cyclic palette over the angle, t in 0...1 starting at the top, clockwise
float3 palette(float t) {
    const float3 c[5] = {
        float3(0.30, 0.90, 0.90),   // cyan
        float3(0.25, 0.45, 0.95),   // blue
        float3(0.45, 0.25, 0.90),   // violet
        float3(0.85, 0.25, 0.80),   // magenta
        float3(0.90, 0.25, 0.30)    // red
    };
    float x = fract(t) * 5.0;
    int i = int(x);
    float f = smoothstep(0.0, 1.0, x - float(i));
    return mix(c[i], c[(i + 1) % 5], f);
}

/// Spectrum at a fractional band index, blurred wide across neighbours and wrapped round
float spectrumAt(device const float *spec, int count, float x) {
    float s = 0.0, wsum = 0.0;
    int i0 = int(floor(x));
    for (int k = -5; k <= 6; k++) {
        int i = i0 + k;
        float d = float(i) - x;
        float w = exp(-d * d / 7.0);
        s += spec[((i % count) + count) % count] * w;
        wsum += w;
    }
    return s / wsum;
}

/// Drifting dust: one speck per cell, slowly floating outwards from the centre
float3 dust(float2 p, float time, float scale, float speed, float energy) {
    float3 acc = 0.0;
    float2 q = p * scale;
    float2 drift = normalize(p + 1e-4) * time * speed;   // outwards
    q -= drift * scale;
    float2 cell = floor(q);
    for (int y = -1; y <= 1; y++)
    for (int x = -1; x <= 1; x++) {
        float2 c = cell + float2(x, y);
        float2 h = hash22(c);
        if (h.x > 0.55) continue;                         // keep it sparse
        float2 pos = c + 0.5 + 0.4 * sin(time * (0.2 + h) + h * 6.28);
        float d = length(q - pos) / scale;
        float tw = 0.5 + 0.5 * sin(time * (1.0 + 2.0 * h.y) + h.x * 20.0);
        float size = 0.0025 + 0.002 * h.y;
        float a = fract(atan2(pos.x, -pos.y) / (2.0 * M_PI_F) + 1.0);
        acc += palette(a + 0.1) * exp(-pow(d / size, 2.0)) * tw * (0.35 + 0.65 * energy);
    }
    return acc;
}

}

/// - time: seconds
/// - centerY: centre of the sun as a fraction of the view height
/// - state: loudness, kick, overall spectrum energy, unused (0...1)
/// - spec: band levels 0...1, already smoothed
[[ stitchable ]] half4 spectrumRing(float2 position, half4 color, float4 bounds, float time,
                                    float centerY, float4 state, device const float *spec, int count) {
    using namespace sring;
    float2 size = bounds.zw;
    float2 local = position - bounds.xy;
    float loud = state.x, kick = state.y, energy = state.z;

    // Units of the view width, so it fits on any phone
    float2 p = (local - float2(0.5 * size.x, centerY * size.y)) / size.x;
    float r = length(p);
    float t = fract(atan2(p.x, -p.y) / (2.0 * M_PI_F) + 1.0);   // 0 at the top, clockwise
    float3 tint = palette(t);

    // ---- Background: a slow shimmering nebula ------------------------------------------
    float2 np = p * 2.2;
    float2 warp = float2(fbm(np + time * 0.03), fbm(np - time * 0.025 + 5.2));
    float neb = fbm(np + 1.8 * warp + float2(time * 0.02, -time * 0.015));
    float neb2 = fbm(np * 1.7 - 1.3 * warp + 9.1 + time * 0.01);
    float3 nebCol = mix(float3(0.20, 0.10, 0.45), float3(0.05, 0.30, 0.45), neb2);
    nebCol = mix(nebCol, float3(0.45, 0.10, 0.40), smoothstep(0.55, 0.85, neb));
    float nebAmt = smoothstep(0.35, 0.85, neb) * (0.10 + 0.08 * energy) * exp(-r * 1.2);
    float3 col = float3(0.025, 0.022, 0.035) + nebCol * nebAmt;

    // Dust in two depths
    col += dust(p, time, 9.0, 0.010, energy) * 0.55;
    col += dust(p + 3.7, time, 16.0, 0.006, energy) * 0.35;

    // ---- Rays: soft gradients radiating from the sphere -------------------------------
    float v = count > 0 ? spectrumAt(spec, count, t * float(count) - 0.5) : 0.0;
    float len = 0.02 + maxLen * v;
    float out = max(r - sphereR * 0.8, 0.0);
    float ray = exp(-pow(out / len, 1.6) * 2.0);
    // Wide, faint corona so neighbouring rays melt into one glow
    float corona = exp(-out / (0.08 + 0.5 * len)) * 0.35;
    col += tint * (ray * (0.25 + 0.95 * v) + corona * (0.3 + v)) * (0.8 + 0.4 * kick);

    // ---- Sphere: glassy, lit from the top left, mirroring the rays' colours ----------
    float pulse = 1.0 + 0.06 * loud + 0.05 * kick;
    float R = sphereR * pulse;
    if (r < R * 1.02) {
        float2 d = p / R;
        float z = sqrt(max(1.0 - dot(d, d), 0.0));
        float3 n = normalize(float3(d.x, -d.y, z));
        float3 l = normalize(float3(-0.5, 0.6, 0.65));
        float diff = max(dot(n, l), 0.0);
        float spec2 = pow(max(dot(reflect(-l, n), float3(0, 0, 1)), 0.0), 40.0);
        float fres = pow(1.0 - z, 2.5);

        // Swirling inner light
        float2 sw = d * 1.8 + float2(time * 0.07, -time * 0.05);
        float swirl = fbm(sw + fbm(sw * 1.5 + time * 0.1));
        float3 inner = mix(float3(0.55, 0.12, 0.60), float3(0.30, 0.90, 1.00), smoothstep(0.35, 0.75, swirl));
        inner *= 0.35 + 0.65 * z;

        float3 rim = palette(t) * fres * (1.2 + 0.8 * v);
        float3 sphere = inner * (0.45 + 0.55 * diff) * (0.8 + 0.5 * loud)
                      + rim + float3(1.0, 0.97, 0.95) * spec2 * 0.9;
        float edge = smoothstep(R * 1.02, R * 0.97, r);
        col = mix(col, sphere, edge);
    }
    // Soft glow hugging the sphere
    col += float3(0.45, 0.35, 0.85) * exp(-pow(max(r - R, 0.0) / 0.035, 1.2)) * 0.25 * step(R, r)
         * (0.7 + 0.6 * loud);

    col = col / (1.0 + col * 0.45);
    return half4(half3(col), 1.0);
}
