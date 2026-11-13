#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Slow flight through a nebula. No raymarching: a few flat layers of soft glow are
// zoomed towards the camera one after another. A layer is born small and faint in the
// distance, grows, and dissolves as it passes, so the zoom never ends and never jumps.
// Sparse stars fly the same way a bit faster. About 35 sines per pixel.
// Through the glow fly bright curved lines, two per sound in the mix, in that sound's
// colour. A line is bent by its sound's loudness over the last second, newest at one end,
// so it scrolls along like a slow oscilloscope trace (about 5 more sines per line).

namespace neb {

constant int CLOUDS = 4;
constant int STARS = 2;
constant int MAX_VOICES = 6;
constant int LINES_PER_VOICE = 2;
/// Floats per voice in the array from NebulaDriver; the order matches struct Voice
constant int STRIDE = 11;
/// Slices of loudness per voice in the history array, newest first
constant int HISTORY = 96;

/// One sound's lines: how visible, how they move, what colour
struct Voice {
    /// 0...1 visibility, and 0...1 how much of the loudness shows (0 leaves smooth curves)
    float alpha, level, seed;
    /// Slow sway of the whole line
    float swell, swellSpeed;
    float breath, breathRate;
    /// How far 10 dB of loudness pushes the line sideways
    float gain;
    float3 tint;
};

static float2 rot(float2 p, float a) {
    float c;
    float s = sincos(a, c);
    return float2(c * p.x - s * p.y, s * p.x + c * p.y);
}

static float hash(float2 p) {
    float3 p3 = fract(float3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

/// Bends space the way the clouds are bent, so lines and clouds curl alike
static float2 warp(float2 p, float t, float seed) {
    float2 q = p;
    q += 0.55 * sin(q.yx * 1.3 + float2(seed, seed * 1.7) + t * 0.11);
    q += 0.32 * sin(q.yx * 2.6 + float2(seed * 2.3, seed * 0.7) - t * 0.07);
    q += 0.18 * sin(q.yx * 5.1 + seed * 3.1 + t * 0.05);
    return q;
}

/// Soft cloud density 0...1
static float cloud(float2 p, float t, float seed) {
    float2 q = warp(p, t, seed);
    float blobs = 0.5 + 0.5 * sin(q.x * 1.1 + seed) * sin(q.y * 1.3 - seed * 0.5);
    return blobs * blobs;
}

/// Brightness of one of a voice's lines at this pixel.
/// A line lives like a cloud layer: it appears far away, flies at the camera and dissolves;
/// each time round it comes from a new place at a new angle. The voice's lines are spread
/// evenly over that cycle, so with two of them one or two are in view at any moment.
/// - thin: 0 at the top of the screen ... 1 at the bottom, where lines are kept faint
/// - history: this voice's HISTORY slices of loudness, 0 usual, +1 is 10 dB louder
static float line(Voice k, const device float *history, float2 at, float t, int index, float thin) {
    float fi = float(index);
    float cycle = t * 0.035 + k.seed * 0.37 + fi / float(LINES_PER_VOICE);
    float f = fract(cycle);
    float pass = floor(cycle);
    float fade = smoothstep(0.0, 0.25, f) * (1.0 - smoothstep(0.65, 1.0, f));
    if (fade < 0.003) return 0.0;

    // Four numbers 0...1 that are new on every pass of every line
    float2 key = float2(pass * 7.13 + fi * 31.7, k.seed * 0.731 + 5.0);
    float4 r = float4(hash(key), hash(key + 17.3), hash(key + 41.9), hash(key + 73.1));
    // Where this pass goes through: anywhere across the upper half of the screen, mostly its top
    float2 centre = float2((r.x - 0.5) * 0.4, -0.40 + 0.38 * r.y * r.y);
    // Mostly close to level, now and then steep enough to dip into the lower half;
    // half the lines run the other way, so their newest end isn't always on one side
    float tilt = r.z * 2.0 - 1.0;
    float angle = tilt * abs(tilt) * 1.0 + 3.14159 * step(0.5, r.w);
    // The zoom stops well short of the camera: closer than this a line's curve
    // carries most of it off the screen. Some passes are wider, some tighter
    float scale = 2.6 * exp2(mix(1.0, -0.5, f)) * mix(0.8, 1.3, hash(key + 97.7));
    float s = k.seed + pass * 1.31 + fi * 5.0;
    float2 q = rot(at - centre, angle) * scale;

    // The line is the graph of a slow curve over q.x, so it can never loop or cross itself.
    // `across` is the distance to it (zero on the line); shifting `across` by something
    // that changes along the line bends the line sideways
    float c1, c2, c3;
    float s1 = sincos(q.x * 1.3 + s + t * 0.11, c1);
    float s2 = sincos(q.x * 2.6 + s * 2.3 - t * 0.07, c2);
    float s3 = sincos(q.x * 5.1 + s * 3.1 + t * 0.05, c3);
    float slope = 0.30 * 1.3 * c1 + 0.18 * 2.6 * c2 + 0.08 * 5.1 * c3;
    // Dividing by the steepness keeps the line the same width where it climbs
    float across = (q.y + 0.30 * s1 + 0.18 * s2 + 0.08 * s3) * 2.86 * rsqrt(1.0 + slope * slope);
    float along = q.x * 2.86 + s;
    float lift = 1.0;
    if (k.level > 0.004) {
        // Loudness at this point of the line: the newest slice sits at one end of the
        // window and older ones further along, so the shape travels down the line
        float u = clamp(0.5 + q.x * 0.3, 0.0, 1.0) * float(HISTORY - 1);
        int i0 = min(int(u), HISTORY - 2);
        float fr = u - float(i0);
        float loud = mix(history[i0], history[i0 + 1], fr * fr * (3.0 - 2.0 * fr));
        float w = k.swell * sin(along * 0.8 + t * k.swellSpeed + k.seed) + k.gain * loud;
        across += k.level * w;
        lift = 1.0 + k.level * (0.3 + k.breath * sin(t * k.breathRate + k.seed) + 0.35 * max(loud, 0.0));
    }

    // Wide soft glow that thickens towards the middle, with no hard core;
    // brighter and dimmer stretches along the line
    float near = max(0.0, 1.0 - abs(across));
    float near2 = near * near, near4 = near2 * near2;
    float glow = near2 * 0.28 + near4 * near2 * 0.75;
    float stretch = 0.4 + 0.6 * (0.5 + 0.5 * sin(q.x * 1.1 + s));
    return glow * stretch * fade * lift * mix(1.15, 0.45, thin) * k.alpha;
}

static float3 palette(float x) {
    const float3 teal = float3(0.08, 0.50, 0.78);
    const float3 violet = float3(0.46, 0.20, 0.85);
    const float3 amber = float3(0.98, 0.52, 0.26);
    float3 c = mix(teal, violet, 0.5 + 0.5 * sin(6.2832 * x));
    float warm = 0.5 + 0.5 * sin(6.2832 * x * 0.37 + 2.0);
    warm *= warm;
    return mix(c, amber, warm * warm * 0.7);
}

}

/// - time: seconds, advanced smoothly by the driver (it stops while paused)
/// - glow: overall brightness, about 0.8...1.2, follows loudness gently
/// - voices: STRIDE floats per sound, see neb::Voice
/// - history: HISTORY slices of loudness per sound, in the same order
[[ stitchable ]] half4 nebula(float2 position, half4 color, float4 bounds, float time, float glow,
                              const device float *voices, int voiceFloats,
                              const device float *history, int historyFloats) {
    float2 size = bounds.zw;
    float2 uv = (position - bounds.xy - size * 0.5) / size.y;
    float px = 1.0 / size.y;

    // The whole sky drifts and turns very slowly
    float2 sky = neb::rot(uv, time * 0.012) + 0.03 * float2(sin(time * 0.05), cos(time * 0.041));

    float3 acc = float3(0.0);
    for (int i = 0; i < neb::CLOUDS; i++) {
        float fi = float(i);
        float f = fract(time * 0.03 + fi / float(neb::CLOUDS));
        // How many times this layer has been reborn: gives each pass its own shape and tint
        float pass = floor(time * 0.03 + fi / float(neb::CLOUDS));
        float seed = fi * 2.7 + pass * 1.31;
        float scale = 3.0 * exp2(mix(1.6, -1.7, f));
        float2 p = neb::rot(sky, seed * 1.9) * scale + float2(seed * 3.3, -seed * 2.1);
        float d = neb::cloud(p, time, seed);
        float w = smoothstep(0.0, 0.3, f) * (1.0 - smoothstep(0.6, 1.0, f));
        float3 c = neb::palette(seed * 0.21 + d * 0.22 + time * 0.003);
        acc += w * c * d * 0.34;
    }

    // Lines gather in the upper part of the screen; lower down they are fainter.
    // They are placed on the screen itself, not on the sky: the sky turns, and "up" would turn with it
    float2 still = uv + 0.03 * float2(sin(time * 0.05), cos(time * 0.041));
    float thin = smoothstep(-0.2, 0.3, uv.y);
    float3 lines = float3(0.0);
    int count = min(min(voiceFloats / neb::STRIDE, historyFloats / neb::HISTORY), neb::MAX_VOICES);
    for (int i = 0; i < count; i++) {
        const device float *v = voices + i * neb::STRIDE;
        if (v[0] < 0.004) continue;
        neb::Voice k = { v[0], v[1], v[2], v[3], v[4], v[5], v[6], v[7], float3(v[8], v[9], v[10]) };
        float b = 0.0;
        for (int j = 0; j < neb::LINES_PER_VOICE; j++) {
            b += neb::line(k, history + i * neb::HISTORY, still, time, j, thin);
        }
        // The core burns towards white, the glow keeps the sound's colour
        lines += k.tint * b + float3(1.0) * max(b - 0.5, 0.0) * 0.6;
    }

    float stars = 0.0;
    for (int j = 0; j < neb::STARS; j++) {
        float fj = float(j);
        float f = fract(time * 0.045 + fj / float(neb::STARS));
        float pass = floor(time * 0.045 + fj / float(neb::STARS));
        float scale = exp2(mix(4.7, 2.5, f));
        float2 p = neb::rot(sky, fj * 2.4 + pass) * scale + float2(pass * 7.3, fj * 17.0);
        float2 cell = floor(p);
        float r = neb::hash(cell);
        if (r > 0.82) {
            float2 at = 0.2 + 0.6 * float2(neb::hash(cell + 3.1), neb::hash(cell + 7.7));
            float dist = length(fract(p) - at);
            // Radius never drops below about a pixel, so far stars don't shimmer
            float rad = max(0.0245 + 0.035 * (r - 0.82) / 0.18, 1.05 * px * scale);
            float tw = 0.7 + 0.3 * sin(time * (0.8 + r * 3.0) + r * 40.0);
            float w = smoothstep(0.0, 0.2, f) * (1.0 - smoothstep(0.75, 1.0, f));
            float s = 1.0 - smoothstep(0.0, rad, dist);
            stars += s * s * tw * w * min(1.0, 0.049 / rad);
        }
    }

    float r2 = dot(uv, uv);
    float3 bg = float3(0.006, 0.008, 0.020) + float3(0.05, 0.04, 0.10) * exp(-r2 * 5.0);
    float3 col = bg + (acc + float3(0.85, 0.92, 1.0) * stars * 0.9 + lines) * glow;

    col *= 1.0 - 0.55 * smoothstep(0.35, 1.0, length(uv * float2(0.8, 1.0)));
    col = col / (1.0 + col * 0.7);
    // A little noise hides banding in the dark gradients
    col += (neb::hash(position) - 0.5) / 255.0;
    return half4(half3(col), 1.0);
}
