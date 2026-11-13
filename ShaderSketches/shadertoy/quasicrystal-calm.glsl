// Calm quasicrystal (reworked from QuasiForge v2)
// -----------------------------------------------------------------------------
// What it shows: the classic quasicrystal, 7 plane waves at 7 angles summed
// together, drawn as thin glowing lines on a dark background with a light
// embossed relief, a faint golden-ratio "octave" layer and slight colour
// fringes. The pattern slowly morphs and turns.
//
// How it reacts to sound (iChannel0 = Microphone / music):
//   - low band  -> the pattern breathes (scale) a little
//   - mid band  -> wave phases shift, so the figure rearranges; octave layer
//   - high band -> colour fringes (dispersion) and thinner, crisper lines
//   - loudness  -> line brightness; spectral brightness -> blue/teal ... warm
//   - waveform spikes -> short soft glow swell
// Fixes vs QuasiForge v2: time is never multiplied by an audio value (phase no
// longer jumps more and more over time), the scale shows the actual crystal,
// bands are averaged over several FFT bins, no iMouse, no iChannel1 needed.
// -----------------------------------------------------------------------------

#define PI 3.14159265
#define N 7

// ---- audio ------------------------------------------------------------------
float fftAt(float x) { return texture(iChannel0, vec2(x, 0.25)).x; }
float waveAt(float x) { return texture(iChannel0, vec2(x, 0.75)).x; }

float band(float a, float b) {
    float s = 0.0;
    for (int i = 0; i < 12; i++) s += fftAt(mix(a, b, (float(i) + 0.5) / 12.0));
    return s / 12.0;
}

// Out: bands = low / mid / high 0..1. Returns (loudness, brightness, kick, audio present)
vec4 audioState(out vec3 bands) {
    vec3 b = vec3(band(0.0, 0.04), band(0.04, 0.15), band(0.15, 0.45));
    float loud = (b.x + b.y + b.z) / 3.0;
    float on = smoothstep(0.02, 0.10, loud);

    float mean = 0.0, ms = 0.0, peak = 0.0;
    for (int i = 0; i < 48; i++) mean += waveAt((float(i) + 0.5) / 48.0);
    mean /= 48.0;
    for (int i = 0; i < 48; i++) {
        float d = waveAt((float(i) + 0.5) / 48.0) - mean;
        ms += d * d;
        peak = max(peak, abs(d));
    }
    float rms = sqrt(ms / 48.0);
    float kick = smoothstep(2.6, 4.2, peak / max(rms, 1e-3)) * step(0.01, rms) * on;

    vec3 idle = 0.4 + 0.15 * sin(iTime * vec3(0.11, 0.07, 0.05) + vec3(0.0, 2.0, 4.0));
    bands = mix(idle, clamp(b * 1.4, 0.0, 1.0), on);
    float bright = clamp((b.z / max(b.x + b.y + b.z, 1e-3) - 0.15) * 3.0, 0.0, 1.0);
    return vec4(mix(0.4, clamp(loud * 1.5, 0.0, 1.0), on),
                mix(0.5 + 0.3 * sin(iTime * 0.06), bright, on),
                kick, on);
}

// ---- quasicrystal -----------------------------------------------------------
// Sum of N plane waves at uv with wave number k; returns (sum, d sum / d uv)
vec3 field(vec2 uv, float k, float mi) {
    float s = 0.0;
    vec2 g = vec2(0.0);
    for (int i = 0; i < N; i++) {
        float fi = float(i);
        float a = fi * PI / float(N) + iTime * 0.01;          // slow overall turn
        vec2 dir = vec2(cos(a), sin(a));
        // Fixed speeds; audio only adds a bounded offset
        float ph = iTime * (0.30 + 0.035 * fi) + fi * 1.12 + mi * 1.2 * sin(fi * 2.35);
        float arg = k * dot(uv, dir) + ph;
        s += cos(arg);
        g -= sin(arg) * k * dir;
    }
    return vec3(s, g);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * iResolution.xy) / iResolution.y;
    vec3 bands;
    vec4 a = audioState(bands);
    float loud = a.x, bright = a.y, kick = a.z;
    float lo = bands.x, mi = bands.y, hi = bands.z;

    float k = 42.0 * (1.0 + 0.06 * (lo - 0.4));
    float disp = 0.003 + 0.012 * hi;
    float cK = 0.95;                                          // how often the sum wraps into lines

    vec3 fr = field(uv, k * (1.0 + disp), mi);
    vec3 fg = field(uv, k, mi);
    vec3 fb = field(uv, k * (1.0 - disp), mi);
    vec3 I = 0.5 + 0.5 * cos(vec3(fr.x, fg.x, fb.x) * cK);

    // Thin lines from the crests of the field; highs make them crisper
    float sharp = mix(5.0, 12.0, hi);
    vec3 lines = pow(I, vec3(sharp));

    // Embossed relief from the analytic gradient of the green channel
    vec2 grad = -0.5 * sin(fg.x * cK) * cK * fg.yz;
    vec3 nrm = normalize(vec3(-grad * 0.010, 1.0));
    float diff = clamp(dot(nrm, normalize(vec3(-0.5, 0.6, 0.8))), 0.0, 1.0);

    // Faint golden-ratio octave on top
    vec3 fo = field(uv * 1.618, k, mi * 0.7 + 0.4);
    float octave = pow(0.5 + 0.5 * cos(fo.x * cK), 10.0) * (0.10 + 0.30 * mi);

    vec3 bg = vec3(0.008, 0.011, 0.024);
    vec3 cool = vec3(0.15, 0.55, 0.80);
    vec3 warm = vec3(0.90, 0.60, 0.38);
    vec3 violet = vec3(0.50, 0.32, 0.85);                     // midpoint keeps the colour saturated
    vec3 pal = bright < 0.5 ? mix(cool, violet, bright * 2.0) : mix(violet, warm, bright * 2.0 - 1.0);

    float level = (0.30 + 0.55 * loud + 0.25 * kick) * (0.45 + 0.75 * diff);
    vec3 col = bg;
    col += pal * I.g * 0.035;                                 // soft fill between lines
    col += pal * lines * level;
    col += mix(pal, vec3(0.6, 0.7, 0.9), 0.5) * octave * level * 0.6;

    // Vignette: the crystal fades into the dark at the edges
    float r = length(uv * vec2(0.8, 1.0));
    col *= 1.0 - 0.65 * smoothstep(0.25, 0.95, r);
    col = col / (1.0 + col * 0.5);
    fragColor = vec4(col, 1.0);
}
