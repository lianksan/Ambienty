// Rain rings on dark water
// -----------------------------------------------------------------------------
// What it shows: a still, dark pond seen from above at night. Drops land and
// send out rings that spread, overlap and fade; the surface reflects a faint
// sky and a soft moon glint.
//
// How it reacts to sound (iChannel0 = Microphone / music):
//   - high band -> density of small fast drops (rain hiss = more drops)
//   - low band  -> density of big slow rings and the slow swell of the surface
//   - waveform spikes (crackle, drop transients) -> a few extra drops and
//     brighter ring highlights
// There is no frame history, so a drop's existence is a soft threshold on the
// current level: rings fade in/out instead of popping. In the app the levels
// should come in already smoothed (and the transient as a decaying envelope).
// -----------------------------------------------------------------------------

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash12(i), hash12(i + vec2(1, 0)), u.x),
               mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), u.x), u.y);
}

// ---- audio ------------------------------------------------------------------
float fftAt(float x) { return texture(iChannel0, vec2(x, 0.25)).x; }
float waveAt(float x) { return texture(iChannel0, vec2(x, 0.75)).x; }

float band(float a, float b) {
    float s = 0.0;
    for (int i = 0; i < 12; i++) s += fftAt(mix(a, b, (float(i) + 0.5) / 12.0));
    return s / 12.0;
}

vec4 audioBands() {
    vec3 b = vec3(band(0.0, 0.04), band(0.04, 0.15), band(0.15, 0.45));
    float on = smoothstep(0.02, 0.10, (b.x + b.y + b.z) / 3.0);
    vec3 idle = 0.4 + 0.1 * sin(iTime * vec3(0.11, 0.07, 0.05) + vec3(0.0, 2.0, 4.0));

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

// ---- ripples ----------------------------------------------------------------
// One layer of drops on a grid: each cell drops at its own rhythm at a random spot.
// density 0..1 decides how many cells are active; speed and freq set ring size.
float rings(vec2 p, float density, float period, float speed, float freq, float seed) {
    float h = 0.0;
    vec2 base = floor(p);
    for (int j = -1; j <= 1; j++)
    for (int i = -1; i <= 1; i++) {
        vec2 c = base + vec2(i, j);
        float rnd = hash12(c + seed);
        float per = period * (0.7 + 0.6 * rnd);
        float tt = iTime / per + hash12(c + seed + 7.1);
        float idx = floor(tt);
        float age = fract(tt) * per;                    // seconds since this drop
        vec2 pos = c + 0.15 + 0.7 * hash22(c + idx * 13.7 + seed);
        float gate = hash12(c + idx * 3.17 + seed + 0.5);
        float amp = smoothstep(gate, gate + 0.25, density);
        if (amp <= 0.0) continue;

        float d = length(p - pos);
        float x = d - age * speed;                      // distance from the ring front
        float packet = exp(-x * x * freq * 1.2);
        float fade = exp(-age * 1.6) * smoothstep(0.0, 0.08, age);
        float edge = 1.0 - smoothstep(0.9, 1.4, d);     // stay inside the 3x3 neighbourhood
        h += amp * fade * edge * packet * sin(x * freq) / (1.0 + d * 3.0);
    }
    return h;
}

float surface(vec2 p, vec3 b, float kick) {
    float small = rings(p * 3.0, 0.05 + 0.55 * b.z + 0.15 * kick, 1.6, 0.55, 45.0, 0.0);
    float big = rings(p * 1.2, 0.02 + 0.45 * b.x, 3.5, 0.35, 28.0, 19.3);
    float swell = noise(p * 0.8 + vec2(iTime * 0.05, -iTime * 0.03)) * (0.02 + 0.03 * b.x);
    return small * 0.6 + big * 1.0 + swell;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * iResolution.xy) / iResolution.y;
    vec4 a = audioBands();
    vec3 b = a.xyz;
    float kick = a.w;

    vec2 p = uv * 2.4;
    float e = 1.0 / iResolution.y * 2.4;
    float h0 = surface(p, b, kick);
    float hx = surface(p + vec2(e, 0.0), b, kick);
    float hy = surface(p + vec2(0.0, e), b, kick);
    vec3 nrm = normalize(vec3(-(hx - h0) / e, -(hy - h0) / e, 6.0));

    // Reflect a dark sky with a soft moon off the upper right
    vec3 V = vec3(0.0, 0.0, 1.0);
    vec3 R = reflect(-V, nrm);
    vec3 moon = normalize(vec3(0.35, 0.45, 1.0));
    float spec = pow(max(dot(R, moon), 0.0), 80.0);
    float sky = 0.5 + 0.5 * R.y;

    vec3 deep = vec3(0.008, 0.016, 0.030);
    vec3 col = deep + vec3(0.02, 0.04, 0.07) * sky;
    // Moon glow on the calm water, broken up by the rings
    float glow = exp(-length(uv - vec2(0.25, 0.18)) * 3.0);
    col += vec3(0.05, 0.07, 0.09) * glow;
    col += vec3(0.55, 0.65, 0.75) * spec * (0.35 + 0.4 * kick);
    // Faint highlight along the ring crests everywhere
    col += vec3(0.10, 0.16, 0.22) * smoothstep(0.0, 0.25, length(nrm.xy)) * 0.5;

    col *= 1.0 - 0.5 * smoothstep(0.4, 1.0, length(uv * vec2(0.8, 1.0)));
    fragColor = vec4(col, 1.0);
}
