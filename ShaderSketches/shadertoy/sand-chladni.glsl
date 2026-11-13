// Sand on a vibrating plate (Chladni figures)
// -----------------------------------------------------------------------------
// What it shows: the screen is a metal plate dusted with sand. Grains gather on
// the nodal lines of a standing wave, forming a Chladni figure on a dark plate.
//
// How it reacts to sound (iChannel0 = Microphone / music, FFT row y=0.25):
//   - spectral brightness (centroid) picks the mode numbers n, m: darker sound
//     (river, train) -> few wide figures, brighter sound (rain, fire) -> finer
//     figures with more lines. The figure morphs, it never jumps.
//   - loudness and waveform spikes (crackle, drops) shake the plate: grains
//     loosen and dance around the lines, and the lines glow a little.
//   - with no audio the modes drift slowly by themselves.
// Single Image pass, no buffers: everything is computed from the current frame.
// -----------------------------------------------------------------------------

#define PI 3.14159265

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

// x: loudness 0..1, y: brightness 0..1 (spectral centroid), z: kick 0..1, w: audio present
vec4 audioState() {
    float sum = 0.0, moment = 0.0;
    for (int i = 0; i < 24; i++) {
        float x = (float(i) + 0.5) / 24.0 * 0.5;   // lower half of the spectrum
        float v = fftAt(x);
        sum += v;
        moment += v * x;
    }
    float loud = sum / 24.0;
    float on = smoothstep(0.02, 0.10, loud);
    float cen = moment / max(sum, 1e-4);
    float bright = smoothstep(0.06, 0.22, cen);

    // Crest factor of the current waveform: steady noise ~2.5, crackles and drops higher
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

    // No sound: a slow idle drift so the figure still breathes
    float idleBright = 0.5 + 0.35 * sin(iTime * 0.045);
    return vec4(mix(0.3, clamp(loud * 1.6, 0.0, 1.0), on),
                mix(idleBright, bright, on),
                kick, on);
}

// ---- plate ------------------------------------------------------------------
float chladni(vec2 p, float n, float m) {
    return cos(n * PI * p.x) * cos(m * PI * p.y) - cos(m * PI * p.x) * cos(n * PI * p.y);
}

float plate(vec2 p, float n, float m) {
    // A slow organic warp keeps the figure from looking machine-made
    vec2 w = vec2(noise(p * 1.7 + iTime * 0.05), noise(p * 1.7 - iTime * 0.05 + 7.3)) - 0.5;
    p += w * 0.03;
    return chladni(p, n, m);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * iResolution.xy) / iResolution.y;   // y: -0.5..0.5
    vec4 a = audioState();
    float loud = a.x, bright = a.y, kick = a.z;

    // Mode numbers: brightness sets them, a tiny drift keeps them alive. n - m stays >= ~1.5,
    // otherwise the whole plate becomes a node and fills with sand.
    float n = 2.6 + 4.0 * bright + 0.25 * sin(iTime * 0.037);
    float m = 1.0 + 1.6 * bright + 0.25 * sin(iTime * 0.029 + 1.3);
    vec2 p = uv * 2.2;

    float agitation = clamp(0.15 + 0.45 * loud + 0.5 * kick, 0.0, 1.0);

    // One potential grain per small screen cell; it wobbles around its spot by agitation
    float gs = max(1.0, iResolution.y / 520.0);
    vec2 cell = floor(fragCoord / gs);
    vec2 h = hash22(cell);
    float t = iTime * (1.5 + 4.0 * agitation);
    vec2 jitter = vec2(sin(t * (0.7 + h.x) + h.y * 6.28), cos(t * (0.9 + h.y) + h.x * 6.28));
    vec2 gp = ((cell + 0.5) * gs - 0.5 * iResolution.xy) / iResolution.y * 2.2;
    float fg = plate(gp + jitter * agitation * 0.035, n, m);

    float sharp = mix(30.0, 10.0, agitation);
    float density = exp(-abs(fg) * sharp);
    float grain = step(hash12(cell + 11.3), density * 0.85 + 0.003);
    float shade = 0.5 + 0.5 * hash12(cell + 3.7);

    // Smooth field for the glow under the lines
    float f = plate(p, n, m);
    float halo = exp(-abs(f) * 3.0);

    vec3 bg = vec3(0.010, 0.013, 0.024);
    vec3 glowCol = mix(vec3(0.10, 0.25, 0.32), vec3(0.35, 0.22, 0.12), bright);
    vec3 sand = mix(vec3(0.92, 0.86, 0.74), vec3(0.98, 0.80, 0.62), bright * 0.5);

    vec3 col = bg;
    col += glowCol * halo * (0.04 + 0.06 * loud + 0.05 * kick);
    col += sand * grain * shade * 0.85;

    // Vignette
    float r = length(uv * vec2(0.9, 1.0));
    col *= 1.0 - 0.55 * smoothstep(0.35, 0.95, r);

    fragColor = vec4(pow(col, vec3(0.95)), 1.0);
}
