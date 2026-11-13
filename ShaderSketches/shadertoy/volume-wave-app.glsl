// VolumeWave — Shadertoy port of FocusTimeApp/Visuals/VolumeWave.metal (the current app background).
//
// Two passes, like the app (Swift driver + Metal shader):
//   Buffer A — the driver. iChannel0 = Music / SoundCloud / Microphone, iChannel1 = Buffer A (itself).
//   Image    — the shader. iChannel0 = Buffer A.
//
// The sheet bends only while the spectral SHAPE changes: steady sound, silence, a paused
// track (frozen FFT) or a pure volume change all leave it flat, exactly as in the app.


// ======================================= Buffer A =======================================
// State texels, row 0:
//   x = 0..7 : (fast shape, slow shape, amp, unused) per band
//   x = 8    : (loudness, brightness, kick, slow loudness)

const int BANDS = 8;

float bandLevel(int i) {
    // 8 log-spaced bands, ~90 Hz ... ~11 kHz; the FFT row covers 0 ... ~11 kHz
    float f0 = 90.0 * pow(11000.0 / 90.0, float(i) / 8.0);
    float f1 = 90.0 * pow(11000.0 / 90.0, float(i + 1) / 8.0);
    float s = 0.0;
    for (int k = 0; k < 4; k++) {
        float f = mix(f0, f1, (float(k) + 0.5) / 4.0);
        s += texture(iChannel0, vec2(f / 11025.0, 0.25)).x;
    }
    return s / 4.0;
}

float approach(float v, float target, float rate, float dt) {
    return v + (target - v) * (1.0 - exp(-rate * dt));
}

void mainImage(out vec4 o, in vec2 fragCoord) {
    ivec2 px = ivec2(fragCoord);
    o = vec4(0.0);
    if (px.y != 0 || px.x > BANDS) return;

    float dt = clamp(iTimeDelta, 0.0, 1.0 / 15.0);
    vec4 prev = texelFetch(iChannel1, px, 0);

    float lv[BANDS];
    float mean = 0.0, center = 0.0;
    for (int i = 0; i < BANDS; i++) { lv[i] = bandLevel(i); mean += lv[i]; center += lv[i] * float(i); }
    center /= max(mean, 1e-3);
    mean /= float(BANDS);

    if (px.x < BANDS) {
        int i = px.x;
        // Spectrum shape without its overall level: a volume change alone stays flat
        float shape = lv[i] - mean;
        if (iFrame == 0) { o = vec4(shape, shape, 0.0, 0.0); return; }
        float f  = approach(prev.x, shape, 7.0, dt);   // ~0.15 s
        float sl = approach(prev.y, f, 0.7, dt);       // ~1.5 s
        // Low bands jitter more on steady noise: wider dead zone
        float dz = 0.035 + 0.035 * (1.0 - float(i) / 7.0);
        float target = smoothstep(dz, dz + 0.12, abs(f - sl));
        float a = approach(prev.z, target, target > prev.z ? 4.0 : 0.8, dt);
        o = vec4(f, sl, a, 0.0);
    } else {
        float loud = clamp(mean * 1.4, 0.0, 1.0);
        float bright = clamp((center / 7.0 - 0.2) / 0.5, 0.0, 1.0);
        if (iFrame == 0) { o = vec4(loud, bright, 0.0, loud); return; }
        float slowLoud = approach(prev.w, loud, 3.0, dt);
        float transient = clamp((loud - slowLoud - 0.04) / 0.12, 0.0, 1.0);
        o = vec4(approach(prev.x, loud, 2.5, dt),
                 approach(prev.y, bright, 0.6, dt),
                 approach(prev.z, transient, transient > prev.z ? 15.0 : 3.0, dt),
                 slowLoud);
    }
}


// ========================================= Image ========================================
// (paste this part into the Image tab; it repeats BANDS)

const int   BANDS   = 8;
const int   STRANDS = 26;
const float Z0 = -1.0;
const float Z1 = 1.6;

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 size = iResolution.xy;
    vec2 uv = (fragCoord - size * 0.5) / size.y;   // y already points up in Shadertoy
    float px = 1.0 / size.y;
    float time = iTime;

    float amp[BANDS];
    for (int i = 0; i < BANDS; i++) amp[i] = texelFetch(iChannel0, ivec2(i, 0), 0).z;
    vec4 state = texelFetch(iChannel0, ivec2(BANDS, 0), 0);
    float loud = state.x, bright = state.y, kick = state.z;

    // Camera above the front of the sheet, drifting slowly
    const float focal = 1.25;
    vec3 ro = vec3(0.25 * sin(time * 0.05), 1.25 + 0.08 * sin(time * 0.037), -2.6);
    vec3 ta = vec3(0.0, -0.55, 0.9);
    vec3 cw = normalize(ta - ro);
    vec3 cu = normalize(cross(vec3(0.0, 1.0, 0.0), cw));
    vec3 cv = cross(cw, cu);
    vec3 rd = normalize(uv.x * cu + uv.y * cv + focal * cw);

    vec3 deep  = mix(vec3(0.10, 0.25, 0.75), vec3(0.45, 0.20, 0.55), bright);
    vec3 front = mix(vec3(0.20, 0.85, 0.85), vec3(0.95, 0.65, 0.45), bright);
    vec3 crest = vec3(1.0, 0.92, 0.82);

    // Per band: wave number, phase at this time, twist along depth, weight
    float k[BANDS], ph[BANDS], tw[BANDS], wt[BANDS];
    for (int i = 0; i < BANDS; i++) {
        float fi = float(i);
        k[i]  = 2.4 * pow(1.42, fi);
        ph[i] = -(0.35 + 0.2 * fi) * time + fi * 1.7;
        tw[i] = (0.9 + 0.6 * sin(fi * 2.3)) * (1.0 + 0.15 * fi);
        wt[i] = amp[i] / (1.0 + 0.45 * fi);
    }

    vec3 acc = vec3(0.0);
    float haze = 0.0;
    for (int j = 0; j < STRANDS; j++) {
        float fj = (float(j) + 0.5) / float(STRANDS);
        float z = mix(Z0, Z1, fj);
        float t = (z - ro.z) / rd.z;
        if (t <= 0.0) continue;
        vec3 p = ro + rd * t;

        // Height of the sheet along this strand and its slope
        float h = 0.0, dh = 0.0;
        for (int i = 0; i < BANDS; i++) {
            float a = k[i] * p.x + z * tw[i] + ph[i];
            h  += wt[i] * sin(a);
            dh += wt[i] * k[i] * cos(a);
        }
        float env = 0.32 * exp(-p.x * p.x * 0.35) * (0.75 + 0.25 * cos(z * 1.4));
        h *= env;
        dh *= env;

        // Distance to the strand in world units against one pixel at this depth
        float d = abs(p.y - h) * inversesqrt(1.0 + dh * dh);
        float pw = t * px / focal;
        float w = max(pw * 0.9, 0.0035);
        float core = exp(-(d * d) / (w * w)) * min(1.0, 2.2 * pw / w);
        float halo = exp(-d / 0.035);
        haze += exp(-d * d * 40.0);

        // Fade in at the far end, out at the near end; near strands are brighter
        float ends = smoothstep(0.0, 0.18, fj) * smoothstep(1.0, 0.82, fj);
        vec3 c = mix(front, deep, fj);
        c = mix(c, crest, smoothstep(0.08, 0.30, abs(h)) * 0.4);
        acc += c * (1.1 * core + 0.16 * halo) * ends * mix(1.0, 0.55, fj);
    }

    vec3 bg = mix(vec3(0.006, 0.008, 0.018), vec3(0.012, 0.016, 0.035), smoothstep(-0.5, 0.4, uv.y));
    float glow = 0.55 + 0.6 * loud + 0.35 * kick;
    vec3 col = bg + acc * glow * 0.85 + deep * haze * 0.012 * glow;

    col *= 1.0 - 0.5 * smoothstep(0.45, 1.05, length(uv * vec2(0.75, 1.0)));
    col = col / (1.0 + col * 0.6);
    fragColor = vec4(col, 1.0);
}
