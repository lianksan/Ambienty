#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Volumetric sound wave, after ShaderSketches/shadertoy/wave-volume.glsl.
// A translucent sheet of waves floating in the dark, seen from above at an angle and
// drawn as stacked glowing strands, like a waveform stretched into depth. The sheet is
// built from 8 log-spaced bands of the mix: bass gives long slow swells, highs short fast
// ripples. Instead of raymarching, each strand is a vertical plane z = const, so a pixel
// needs one ray-plane hit and 8 sincos per strand.

namespace vwave {

constant int BANDS = 8;
constant int STRANDS = 26;
constant float Z0 = -1.0;
constant float Z1 = 1.6;

}

/// - time: seconds, advanced smoothly by the driver
/// - ampsLo, ampsHi: amplitudes of the 8 bands, 0...1, already smoothed
/// - state: loudness, brightness (0 dark ... 1 bright sound), kick envelope, unused
[[ stitchable ]] half4 volumeWave(float2 position, half4 color, float4 bounds, float time,
                                  float4 ampsLo, float4 ampsHi, float4 state) {
    float2 size = bounds.zw;
    float2 uv = (position - bounds.xy - size * 0.5) / size.y;
    uv.y = -uv.y;
    float px = 1.0 / size.y;

    float loud = state.x, bright = state.y, kick = state.z;
    float amp[vwave::BANDS] = { ampsLo.x, ampsLo.y, ampsLo.z, ampsLo.w,
                                ampsHi.x, ampsHi.y, ampsHi.z, ampsHi.w };

    // Camera above the front of the sheet, drifting slowly
    const float focal = 1.25;
    float3 ro = float3(0.25 * sin(time * 0.05), 1.25 + 0.08 * sin(time * 0.037), -2.6);
    float3 ta = float3(0.0, -0.55, 0.9);
    float3 cw = normalize(ta - ro);
    float3 cu = normalize(cross(float3(0.0, 1.0, 0.0), cw));
    float3 cv = cross(cw, cu);
    float3 rd = normalize(uv.x * cu + uv.y * cv + focal * cw);

    float3 deep = mix(float3(0.10, 0.25, 0.75), float3(0.45, 0.20, 0.55), bright);
    float3 front = mix(float3(0.20, 0.85, 0.85), float3(0.95, 0.65, 0.45), bright);
    float3 crest = float3(1.0, 0.92, 0.82);

    // Per band: wave number, phase at this time, weight
    float k[vwave::BANDS], ph[vwave::BANDS], tw[vwave::BANDS], wt[vwave::BANDS];
    for (int i = 0; i < vwave::BANDS; i++) {
        float fi = float(i);
        k[i] = 2.4 * pow(1.42, fi);
        ph[i] = -(0.35 + 0.2 * fi) * time + fi * 1.7;
        tw[i] = (0.9 + 0.6 * sin(fi * 2.3)) * (1.0 + 0.15 * fi);
        wt[i] = amp[i] / (1.0 + 0.45 * fi);
    }

    float3 acc = float3(0.0);
    float haze = 0.0;
    for (int j = 0; j < vwave::STRANDS; j++) {
        float fj = (float(j) + 0.5) / float(vwave::STRANDS);
        float z = mix(vwave::Z0, vwave::Z1, fj);
        float t = (z - ro.z) / rd.z;
        if (t <= 0.0) continue;
        float3 p = ro + rd * t;

        // Height of the sheet along this strand and its slope
        float h = 0.0, dh = 0.0;
        for (int i = 0; i < vwave::BANDS; i++) {
            float c;
            float s = sincos(k[i] * p.x + z * tw[i] + ph[i], c);
            h += wt[i] * s;
            dh += wt[i] * k[i] * c;
        }
        float env = 0.32 * exp(-p.x * p.x * 0.35) * (0.75 + 0.25 * cos(z * 1.4));
        h *= env;
        dh *= env;

        // Distance to the strand in world units against one pixel at this depth
        float d = abs(p.y - h) * rsqrt(1.0 + dh * dh);
        float pw = t * px / focal;
        float w = max(pw * 0.9, 0.0035);
        float core = exp(-(d * d) / (w * w)) * min(1.0, 2.2 * pw / w);
        float halo = exp(-d / 0.035);
        haze += exp(-d * d * 40.0);

        // Fade in at the far end, out at the near end; near strands are brighter
        float ends = smoothstep(0.0, 0.18, fj) * smoothstep(1.0, 0.82, fj);
        float3 c = mix(front, deep, fj);
        c = mix(c, crest, smoothstep(0.08, 0.30, abs(h)) * 0.4);
        acc += c * (1.1 * core + 0.16 * halo) * ends * mix(1.0, 0.55, fj);
    }

    float3 bg = mix(float3(0.006, 0.008, 0.018), float3(0.012, 0.016, 0.035), smoothstep(-0.5, 0.4, uv.y));
    float glow = 0.55 + 0.6 * loud + 0.35 * kick;
    float3 col = bg + acc * glow * 0.85 + deep * haze * 0.012 * glow;

    col *= 1.0 - 0.5 * smoothstep(0.45, 1.05, length(uv * float2(0.75, 1.0)));
    col = col / (1.0 + col * 0.6);
    return half4(half3(col), 1.0);
}
