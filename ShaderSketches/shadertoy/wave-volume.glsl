// Volumetric sound wave
// -----------------------------------------------------------------------------
// What it shows: a translucent glowing sheet of waves floating in the dark,
// seen at an angle, drawn as many stacked strands, like layers of a waveform
// stretched into 3D. The sheet rolls, twists in depth and is wrapped in a
// faint haze.
//
// How it reacts to sound (iChannel0 = Microphone / music):
//   - the sheet is built from the sound itself: 8 log-spaced FFT bands, each
//     a sine wave of its own length. Bass = long slow swells, highs = short
//     fast ripples, so the shape follows the timbre of the sound
//   - loudness -> how brightly the sheet glows
//   - spectral brightness -> colour shifts from deep blue/teal to warm
//   - waveform spikes (crackle, drops, beats) -> a short glow swell
// Phases move at fixed speeds and sound only scales amplitudes, so the
// motion stays smooth without frame history. Without audio it idles.
// -----------------------------------------------------------------------------

#define STEPS 90
#define BANDS 8

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

// ---- audio ------------------------------------------------------------------
float fftAt(float x) { return texture(iChannel0, vec2(x, 0.25)).x; }
float waveAt(float x) { return texture(iChannel0, vec2(x, 0.75)).x; }

float gAmp[BANDS];          // band amplitudes for wave(), filled once per pixel

// returns (loudness, brightness, kick, audio present) and fills gAmp
vec4 audioState() {
    float sum = 0.0, moment = 0.0, on = 0.0;
    float raw[BANDS];
    for (int i = 0; i < BANDS; i++) {
        float c = 0.004 * pow(1.72, float(i));          // ~90 Hz ... ~11 kHz, log spaced
        float v = 0.0;
        for (int j = 0; j < 4; j++) v += fftAt(c * (0.8 + 0.13 * float(j)));
        v *= 0.25;
        raw[i] = v;
        sum += v;
        moment += v * float(i);
    }
    float loud = sum / float(BANDS);
    on = smoothstep(0.02, 0.10, loud);
    float bright = smoothstep(2.0, 4.5, moment / max(sum, 1e-4));

    for (int i = 0; i < BANDS; i++) {
        float fi = float(i);
        float idle = 0.35 + 0.2 * sin(iTime * (0.13 + 0.05 * fi) + fi * 1.9);
        gAmp[i] = mix(idle, smoothstep(0.1, 0.75, raw[i]), on);
    }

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

    return vec4(mix(0.4, clamp(loud * 1.5, 0.0, 1.0), on),
                mix(0.5 + 0.3 * sin(iTime * 0.07), bright, on),
                kick, on);
}

// ---- the wave ---------------------------------------------------------------
// Height of the sheet at (x, z): one sine per band, longer and slower for bass
float wave(float x, float z) {
    float h = 0.0;
    for (int i = 0; i < BANDS; i++) {
        float fi = float(i);
        float k = 1.1 * pow(1.42, fi);                 // spatial frequency
        float w = 0.5 + 0.3 * fi;                      // speed
        float twist = (0.9 + 0.6 * sin(fi * 2.3)) * (1.0 + 0.15 * fi);
        h += gAmp[i] * sin(k * x - w * iTime + z * twist + fi * 1.7) / (1.0 + 0.45 * fi);
    }
    // Calm at the ends, a little fuller in the middle of the depth
    return h * 0.28 * exp(-x * x * 0.09) * (0.75 + 0.25 * cos(z * 1.4));
}

vec2 boxHit(vec3 ro, vec3 rd, vec3 b) {
    vec3 inv = 1.0 / rd;
    vec3 t0 = (-b - ro) * inv, t1 = (b - ro) * inv;
    vec3 tmin = min(t0, t1), tmax = max(t0, t1);
    return vec2(max(max(tmin.x, tmin.y), tmin.z), min(min(tmax.x, tmax.y), tmax.z));
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * iResolution.xy) / iResolution.y;
    vec4 a = audioState();
    float loud = a.x, bright = a.y, kick = a.z;

    // Camera slowly drifting around the front of the sheet
    vec3 ro = vec3(0.7 * sin(iTime * 0.05), 0.85 + 0.1 * sin(iTime * 0.037), -2.9);
    vec3 ta = vec3(0.0, -0.3, 0.2);
    vec3 cw = normalize(ta - ro);
    vec3 cu = normalize(cross(vec3(0.0, 1.0, 0.0), cw));
    vec3 cv = cross(cw, cu);
    vec3 rd = normalize(uv.x * cu + uv.y * cv + 1.5 * cw);

    vec3 bg = mix(vec3(0.006, 0.008, 0.018), vec3(0.012, 0.016, 0.035), smoothstep(-0.5, 0.4, uv.y));
    vec3 col = bg;

    vec3 box = vec3(3.6, 1.0, 1.0);
    vec2 tb = boxHit(ro, rd, box);
    if (tb.x < tb.y && tb.y > 0.0) {
        float t0 = max(tb.x, 0.0);
        float dt = (tb.y - t0) / float(STEPS);
        float t = t0 + dt * hash12(fragCoord);        // dither the start to hide banding
        float trans = 1.0;
        vec3 acc = vec3(0.0);
        float haze = 0.0;

        vec3 deep = mix(vec3(0.10, 0.25, 0.75), vec3(0.45, 0.20, 0.55), bright);
        vec3 front = mix(vec3(0.20, 0.85, 0.85), vec3(0.95, 0.65, 0.45), bright);
        vec3 crest = vec3(1.0, 0.92, 0.82);

        vec3 p = ro + rd * t;
        float prev = p.y - wave(p.x, p.z);
        for (int i = 0; i < STEPS; i++) {
            t += dt;
            p = ro + rd * t;
            float h = wave(p.x, p.z);
            float d = p.y - h;
            haze += exp(-d * d * 30.0) * dt;

            if (d * prev < 0.0) {
                // Crossed the sheet: find the crossing and light it
                vec3 q = p - rd * dt * (d / (d - prev));
                float hq = wave(q.x, q.z);
                float depthFade = 1.0 - smoothstep(0.7, 1.0, abs(q.z));
                float sideFade = 1.0 - smoothstep(2.6, 3.6, abs(q.x));

                // Stacked strands along depth, plus a faint sheen between them
                float s = abs(fract(q.z * 7.0) - 0.5);
                float strand = smoothstep(0.09, 0.0, s);
                float body = 0.12 + 1.1 * strand;

                vec3 c = mix(deep, front, smoothstep(0.8, -0.8, q.z));
                c = mix(c, crest, smoothstep(0.15, 0.45, abs(hq)) * 0.35);
                acc += c * body * depthFade * sideFade * trans;
                trans *= 0.72;                         // translucent: back layers show through
            }
            prev = d;
        }
        float glow = 0.55 + 0.6 * loud + 0.35 * kick;
        col += acc * glow * 0.85;
        col += deep * haze * 0.05 * glow;
    }

    col *= 1.0 - 0.5 * smoothstep(0.45, 1.05, length(uv * vec2(0.75, 1.0)));
    col = col / (1.0 + col * 0.6);                     // soft tone map, no harsh clipping
    fragColor = vec4(col, 1.0);
}
