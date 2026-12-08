#include <metal_stdlib>
using namespace metal;

// Subtle water-caustics glass refraction texture for the Calendar Liquid Glass board
[[ stitchable ]] half4 waterCaustics(float2 position, half4 color, float2 size, float time, float isDark) {
    float2 uv = position / max(size, float2(1.0));
    float2 p = uv * 5.2;

    float t = time * 0.28;
    float2 q = p;
    float accum = 0.0;

    for (int i = 0; i < 3; i++) {
        float fi = float(i) + 1.0;
        q += float2(
            sin(q.y * 1.35 + t * (0.8 + fi * 0.15) + fi * 1.7),
            cos(q.x * 1.25 - t * (0.7 + fi * 0.12) + fi * 2.1)
        ) * 0.55;
        float wave = abs(sin(q.x + q.y));
        accum += pow(1.0 - wave, 5.5) / fi;
    }

    float caustic = clamp(accum * 0.42, 0.0, 1.0);

    // Edge inner-refraction rim glow
    float2 edgeDist = min(uv, 1.0 - uv);
    float rim = smoothstep(0.08, 0.0, min(edgeDist.x, edgeDist.y)) * 0.35;

    half3 baseLight = half3(0.90h, 0.925h, 0.955h);
    half3 baseDark  = half3(0.11h, 0.125h, 0.16h);
    half3 base = mix(baseLight, baseDark, half(isDark));

    half3 highlightLight = half3(1.0h, 1.0h, 1.0h);
    half3 highlightDark  = half3(0.55h, 0.72h, 0.98h);
    half3 hi = mix(highlightLight, highlightDark, half(isDark));

    half3 finalRGB = mix(base, hi, half(clamp(caustic * (isDark > 0.5 ? 0.38 : 0.72) + rim, 0.0, 1.0)));
    return half4(finalRGB, color.a);
}
