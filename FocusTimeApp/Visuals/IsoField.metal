#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Isometric background, same arguments as the other fields so one driver feeds them all.

namespace iso {

constant float maxHeight = 3.0;

float hash(float2 p) {
    float3 p3 = fract(float3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

/// The measured wave at `s`, played forwards and back so it never shows a seam
float sampleWave(device const float *wave, int count, float s) {
    float f = abs(fract(s * 0.5) * 2.0 - 1.0) * float(count - 1);
    int i = int(f);
    int j = min(i + 1, count - 1);
    return mix(wave[i], wave[j], f - float(i));
}

float3 tintAt(int i, float3 t0, float3 t1, float3 t2, float3 t3) {
    return i == 0 ? t0 : (i == 1 ? t1 : (i == 2 ? t2 : t3));
}

/// Where sound `i` sends its rings from, drifting slowly over the floor
float2 sourceAt(int i, float time) {
    const float2 anchors[4] = { float2(-6, -3), float2(5, -6), float2(-3, 6), float2(6, 4) };
    float fi = float(i);
    return anchors[i] + float2(sin(time * 0.05 + fi * 1.9), cos(time * 0.04 + fi * 2.7)) * 3.0;
}

}

/// A floor of isometric columns seen from above at an angle. Each sound in the mix sends rings out
/// from its own spot; the rings carry the shape of the measured sound wave and lift the columns
/// as they pass, so the floor rolls with the sound. Louder sound lifts higher, sharp sounds flash
/// the tops, and the whole floor slowly drifts.
/// - wave: the measured sound wave, -1...1
[[ stitchable ]] half4 isoField(float2 position, half4 color, float4 bounds, float time,
                                float4 modes, float4 bands, float2 extra,
                                float3 tint0, float3 tint1, float3 tint2, float3 tint3, float4 weights,
                                float richness, device const float *wave, int waveCount) {
    float2 size = bounds.zw;
    float loudness = bands.w;
    float transient = extra.x;
    // About 16 columns across the screen
    float scale = size.x / 16.0;
    float2 s = (position - bounds.xy - size * 0.5) / scale;

    // Isometric projection: screen.x = (x - z)·cos30, screen.y = (x + z)·sin30 - y.
    // Every pixel looks along (-1, -1, -1); start where that ray passes the tallest possible column.
    const float cos30 = 0.8660254;
    float a = s.x / cos30;
    float drift = time * 0.6;
    float topSum = 2.0 * (s.y + iso::maxHeight);
    float3 p0 = float3((a + topSum) * 0.5 + drift, iso::maxHeight, (topSum - a) * 0.5 + drift);

    float totalWeight = max(dot(weights, float4(1.0)), 1e-3);
    float lift = 1.1 + 1.4 * loudness + 0.9 * transient;
    float presence = saturate(totalWeight * 3.0);

    int2 cell = int2(floor(p0.x), floor(p0.z));
    float tNextX = p0.x - floor(p0.x);
    float tNextZ = p0.z - floor(p0.z);
    float tEnter = 0.0;
    int lastStep = -1;   // 0 entered through an x face, 1 through a z face

    float3 col = float3(0.0);
    for (int step = 0; step < 12; step++) {
        float2 centre = float2(cell) + 0.5;

        // Height of this column: rings of every sound in the mix, shaped by the real wave
        float h = 0.0;
        float3 tint = float3(0.0);
        float tintWeight = 1e-4;
        for (int i = 0; i < 4; i++) {
            float weight = weights[i];
            if (weight < 0.002) continue;
            float r = length(centre - iso::sourceAt(i, time));
            float phase = r * (0.6 + modes[i] * 0.08) - time * 7.0 - float(i) * 1.7;
            float shape = 0.55 * sin(phase) + 0.45 * iso::sampleWave(wave, waveCount, phase / (2.0 * M_PI_F * 4.0));
            float share = weight / totalWeight / sqrt(1.0 + r * 0.15);
            h += shape * share;
            float pull = share * share * share;
            tint += iso::tintAt(i, tint0, tint1, tint2, tint3) * pull;
            tintWeight += pull;
        }
        tint /= tintWeight;
        // Shares are relative, so fading sounds would keep full waves; scale them by how much
        // sound there is at all, and an empty mix settles into a flat floor
        h *= presence;
        // Squared, so crests rise as towers over a calmer floor
        float crest = saturate(h * 0.5 + 0.5);
        float height = clamp(0.1 + crest * crest * lift * 2.0 * (1.0 + 0.4 * richness), 0.1, iso::maxHeight);

        float tExit = min(tNextX, tNextZ);
        float yEnter = iso::maxHeight - tEnter;
        float yExit = iso::maxHeight - tExit;
        if (yExit <= height || step == 11) {
            float level = height / iso::maxHeight;
            float3 base = mix(float3(0.035, 0.04, 0.06), tint, 0.25 + 0.75 * level);
            if (yEnter <= height && lastStep >= 0) {
                // Side face, lit from the left
                float t = tEnter;
                float3 p = p0 - t;
                float along = lastStep == 0 ? fract(p.z) : fract(p.x);
                float edge = smoothstep(0.0, 0.04, min(along, 1.0 - along)) * smoothstep(0.0, 0.04, height - p.y);
                col = base * (lastStep == 0 ? 0.55 : 0.32) * (0.6 + 0.4 * edge);
            } else {
                // Top face; sharp sounds flash the tall ones
                float t = iso::maxHeight - height;
                float3 p = p0 - t;
                float2 f = fract(p.xz);
                float edge = smoothstep(0.0, 0.05, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
                float flash = transient * level * level * 1.5;
                col = base * (0.85 + flash) * (0.55 + 0.45 * edge) + tint * level * level * 0.25;
            }
            break;
        }

        // On to the next column along the ray
        if (tNextX < tNextZ) {
            cell.x -= 1;
            tEnter = tNextX;
            tNextX += 1.0;
            lastStep = 0;
        } else {
            cell.y -= 1;
            tEnter = tNextZ;
            tNextZ += 1.0;
            lastStep = 1;
        }
    }

    // Darker towards the top and bottom edges, where the controls sit
    float2 uv = (position - bounds.xy) / size;
    col *= 0.55 + 0.45 * smoothstep(0.0, 0.25, uv.y) * smoothstep(1.0, 0.7, uv.y);
    return half4(half3(col), 1.0);
}
