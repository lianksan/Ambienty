// Wind ripples on night dunes
// -----------------------------------------------------------------------------
// What it shows: sand seen from above under low moonlight. Large soft dunes,
// wind ripples running across them, a thin haze of blowing sand and a few
// grains catching the light.
//
// How it reacts to sound (iChannel0 = Microphone / music):
//   - low band  -> ripple depth (contrast of the light on the ripples)
//   - mid band  -> how much the ripples bend and how much sand blows over them
//   - high band -> how many grains sparkle
//   - waveform spikes (crackle, drops) -> brief extra gust of blowing sand
// Audio only changes amplitudes, never speeds, so nothing jumps when the sound
// changes (no frame history). With no audio it rests on calm defaults.
// -----------------------------------------------------------------------------

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash12(i), hash12(i + vec2(1, 0)), u.x),
               mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), u.x), u.y);
}

float fbm(vec2 p) {
    float v = 0.0, a = 0.5;
    for (int i = 0; i < 4; i++) {
        v += a * noise(p);
        p = p * 2.03 + 17.1;
        a *= 0.5;
    }
    return v;
}

// ---- audio ------------------------------------------------------------------
float fftAt(float x) { return texture(iChannel0, vec2(x, 0.25)).x; }
float waveAt(float x) { return texture(iChannel0, vec2(x, 0.75)).x; }

float band(float a, float b) {
    float s = 0.0;
    for (int i = 0; i < 12; i++) s += fftAt(mix(a, b, (float(i) + 0.5) / 12.0));
    return s / 12.0;
}

// xyz: low / mid / high 0..1, w: kick 0..1. Falls back to a slow idle drift without audio.
vec4 audioBands() {
    vec3 b = vec3(band(0.0, 0.04), band(0.04, 0.15), band(0.15, 0.45));
    float on = smoothstep(0.02, 0.10, (b.x + b.y + b.z) / 3.0);
    vec3 idle = 0.4 + 0.12 * sin(iTime * vec3(0.11, 0.07, 0.05) + vec3(0.0, 2.0, 4.0));

    float mean = 0.0, ms = 0.0, peak = 0.0;
    for (int i = 0; i < 48; i++) mean += waveAt((float(i) + 0.5) / 48.0);
    mean /= 48.0;
    for (int i = 0; i < 48; i++) {
        float d = waveAt((float(i) + 0.5) / 48.0) - mean;
        ms += d * d;
        peak = max(peak, abs(d));
    }
    float rms = sqrt(ms / 48.0);
    float kick = smoothstep(2.8, 4.5, peak / max(rms, 1e-3)) * step(0.01, rms) * on;
    return vec4(mix(idle, clamp(b * 1.4, 0.0, 1.0), on), kick);
}

// ---- sand -------------------------------------------------------------------
const vec2 WIND = vec2(0.94, 0.34);   // wind direction (normalized enough)

float height(vec2 p, float bend, float depth) {
    float big = fbm(p * 0.28);
    vec2 w = vec2(fbm(p * 0.7 + 3.1), fbm(p * 0.7 + 8.7)) - 0.5;
    vec2 q = p + w * bend;
    float ph = dot(q, WIND) * 13.0 + big * 5.0 - iTime * 0.15;
    // Asymmetric ripple: gentle windward slope, steeper lee side
    float rip = sin(ph) + 0.3 * sin(2.0 * ph + 0.8);
    // Ripples fade out on dune crests
    rip *= 0.6 + 0.4 * smoothstep(0.3, 0.6, big);
    return big * 3.0 + rip * 0.035 * depth;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * iResolution.xy) / iResolution.y;
    vec4 a = audioBands();
    float lo = a.x, mi = a.y, hi = a.z, kick = a.w;

    vec2 p = uv * 3.2 + vec2(0.0, 0.3);
    float bend = 0.6 + 1.2 * mi;
    float depth = 0.5 + 1.1 * lo;

    // Normal from finite differences
    float e = 1.5 / iResolution.y * 3.2;
    float h0 = height(p, bend, depth);
    float hx = height(p + vec2(e, 0.0), bend, depth);
    float hy = height(p + vec2(0.0, e), bend, depth);
    vec3 nrm = normalize(vec3(-(hx - h0) / e, -(hy - h0) / e, 1.6));

    vec3 L = normalize(vec3(-0.75, 0.45, 0.38));   // low moon from the upper left
    float diff = clamp(dot(nrm, L), 0.0, 1.0);
    float rim = pow(diff, 6.0);

    vec3 shadow = vec3(0.020, 0.024, 0.040);
    vec3 lit = vec3(0.42, 0.34, 0.26);
    vec3 col = mix(shadow, lit, smoothstep(0.15, 1.0, diff));
    col += vec3(0.25, 0.22, 0.18) * rim * 0.25;

    // Fine grain texture
    float gs = max(1.0, iResolution.y / 600.0);
    vec2 cell = floor(fragCoord / gs);
    float g = hash12(cell);
    col *= 0.88 + 0.24 * g;

    // Sparkling grains: a few catch the light, twinkling smoothly
    float sp = hash12(cell + 41.7);
    float count = 0.004 + 0.02 * hi;
    float on = smoothstep(1.0 - count, 1.0 - count * 0.5, sp);
    float tw = 0.5 + 0.5 * sin(iTime * (0.6 + 2.0 * g) + g * 40.0);
    col += vec3(0.9, 0.85, 0.75) * on * tw * (0.2 + 0.8 * diff) * 0.6;

    // Blowing sand: thin streaks moving with the wind at constant speed
    vec2 perp = vec2(-WIND.y, WIND.x);
    float along = dot(p, WIND), across = dot(p, perp);
    float streak = fbm(vec2(along * 1.5 - iTime * 0.9, across * 14.0));
    streak = smoothstep(0.55, 0.8, streak) * fbm(p * 0.5 + iTime * 0.05);
    col += vec3(0.35, 0.30, 0.24) * streak * (0.03 + 0.12 * mi + 0.12 * kick);

    // Vignette
    col *= 1.0 - 0.5 * smoothstep(0.4, 1.0, length(uv * vec2(0.8, 1.0)));
    fragColor = vec4(col, 1.0);
}
