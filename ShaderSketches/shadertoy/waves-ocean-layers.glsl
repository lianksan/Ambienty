// Layered night ocean
// -----------------------------------------------------------------------------
// What it shows: seven layers of waves stacked from the horizon (top) to the
// front (bottom), each a soft silhouette with a thin moonlit crest line, under
// a dark sky with a faint glow on the horizon.
//
// How it reacts to sound (iChannel0 = Microphone / music):
//   - low band  -> height of the big slow swells, mostly in the front layers
//   - mid band  -> medium chop on every layer
//   - high band -> fine ripples, mostly on the far layers, and crest glints
//   - loudness  -> how brightly the crest lines glow
// Audio only scales amplitudes; phases move at fixed speeds, so the waves keep
// rolling smoothly however the sound changes. With no audio: calm defaults.
// -----------------------------------------------------------------------------

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

// ---- audio ------------------------------------------------------------------
float fftAt(float x) { return texture(iChannel0, vec2(x, 0.25)).x; }

float band(float a, float b) {
    float s = 0.0;
    for (int i = 0; i < 12; i++) s += fftAt(mix(a, b, (float(i) + 0.5) / 12.0));
    return s / 12.0;
}

// xyz: low / mid / high 0..1, w: loudness. Falls back to a slow idle drift without audio.
vec4 audioBands() {
    vec3 b = vec3(band(0.0, 0.04), band(0.04, 0.15), band(0.15, 0.45));
    float loud = (b.x + b.y + b.z) / 3.0;
    float on = smoothstep(0.02, 0.10, loud);
    vec3 idle = 0.4 + 0.15 * sin(iTime * vec3(0.09, 0.06, 0.05) + vec3(0.0, 2.0, 4.0));
    return vec4(mix(idle, clamp(b * 1.4, 0.0, 1.0), on), mix(0.35, clamp(loud * 1.6, 0.0, 1.0), on));
}

// ---- waves ------------------------------------------------------------------
// Height of layer k (depth 0 = horizon, 1 = front) at x
float waveLine(float x, float depth, float k, vec3 b) {
    float t = iTime;
    float xs = x * mix(2.2, 1.0, depth);   // far layers look compressed
    float swell = 0.6 * sin(xs * 1.3 + t * 0.30 + k * 4.1) + 0.4 * sin(xs * 2.1 - t * 0.21 + k * 1.7);
    float chop = 0.5 * sin(xs * 5.3 + t * 0.70 + k * 9.0) + 0.5 * sin(xs * 7.9 - t * 0.55 + k * 3.3);
    float fine = 0.5 * sin(xs * 17.0 + t * 1.30 + k * 5.0) + 0.5 * sin(xs * 23.0 - t * 1.10 + k * 2.0);

    float aLow = mix(0.006, 0.060, depth * depth) * (0.3 + 1.3 * b.x);
    float aMid = mix(0.004, 0.018, depth) * (0.3 + 1.3 * b.y);
    float aHi = mix(0.006, 0.003, depth) * (0.2 + 1.6 * b.z);
    return aLow * swell + aMid * chop + aHi * fine;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * iResolution.xy) / iResolution.y;   // y: -0.5..0.5
    vec4 a = audioBands();
    vec3 b = a.xyz;
    float loud = a.w;
    float px = 1.5 / iResolution.y;

    // Sky with a faint horizon glow
    float horizon = 0.17;
    vec3 col = mix(vec3(0.012, 0.016, 0.032), vec3(0.004, 0.006, 0.014), smoothstep(horizon, 0.5, uv.y));
    col += vec3(0.06, 0.07, 0.10) * exp(-abs(uv.y - horizon) * 9.0) * exp(-uv.x * uv.x * 2.0);

    const int LAYERS = 7;
    for (int i = 0; i < LAYERS; i++) {
        float k = float(i);
        float depth = k / float(LAYERS - 1);
        // Layers bunch up near the horizon like real perspective
        float baseY = mix(horizon, -0.58, pow(depth, 1.35));
        float y = baseY + waveLine(uv.x, depth, k, b);
        float below = 1.0 - smoothstep(-px, px, uv.y - y);

        // Body: lighter and hazier near the horizon, darker in front
        vec3 body = mix(vec3(0.030, 0.050, 0.075), vec3(0.006, 0.012, 0.022), depth);
        // Slight shading under the crest
        body *= 1.0 + 0.6 * exp(-max(y - uv.y, 0.0) * 30.0);
        col = mix(col, body, below);

        // Thin crest line and a soft glow just under it
        float d = abs(uv.y - y);
        float line = exp(-d / (px * mix(0.6, 1.2, depth)));
        float glow = exp(-max(y - uv.y, 0.0) * 60.0) * below;
        // Moonlight falls off away from the centre; brighter where the crest is high
        float lightX = exp(-pow(uv.x - 0.15, 2.0) * 1.5);
        float crestLift = clamp((y - baseY) * 25.0 + 0.5, 0.0, 1.0);
        vec3 crestCol = mix(vec3(0.25, 0.38, 0.50), vec3(0.55, 0.62, 0.70), crestLift);
        col += crestCol * line * lightX * (0.25 + 0.45 * loud) * mix(0.5, 1.0, depth);
        col += vec3(0.04, 0.07, 0.10) * glow * lightX * (0.5 + loud);

        // Glints: a few sparkles on the far crests, density from highs, smooth twinkle
        vec2 gc = floor(vec2(uv.x * 220.0, k));
        float g = hash12(gc);
        float tw = 0.5 + 0.5 * sin(iTime * (0.8 + 1.5 * g) + g * 30.0);
        float glint = step(1.0 - (0.03 + 0.12 * b.z) * (1.0 - depth), g) * tw;
        col += vec3(0.7, 0.75, 0.8) * glint * line * lightX * 0.5;
    }

    col *= 1.0 - 0.45 * smoothstep(0.45, 1.0, length(uv * vec2(0.7, 1.0)));
    fragColor = vec4(col, 1.0);
}
