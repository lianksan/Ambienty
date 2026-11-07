#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// Blur whose radius grows from 0 at `start` (fraction of the height) to `maxRadius` at the bottom.
/// Samples a golden-angle spiral, so cost stays fixed whatever the radius.
[[ stitchable ]] half4 progressiveBlur(float2 position, SwiftUI::Layer layer, float4 bounds,
                                       float start, float maxRadius) {
    float top = bounds.y + bounds.w * start;
    float t = saturate((position.y - top) / max(bounds.y + bounds.w - top, 1.0));
    float radius = maxRadius * t * t;
    if (radius < 0.5) {
        return layer.sample(position);
    }

    const int samples = 24;
    half4 sum = 0;
    for (int i = 0; i < samples; i++) {
        float angle = float(i) * 2.39996;
        float r = radius * sqrt((float(i) + 0.5) / float(samples));
        sum += layer.sample(position + float2(cos(angle), sin(angle)) * r);
    }
    return sum / half(samples);
}


