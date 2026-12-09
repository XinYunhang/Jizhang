#include <metal_stdlib>
using namespace metal;

static float2 hash22(float2 p) {
    float3 p3 = fract(float3(p.xyx) * float3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

// Voronoi cell edge distance -> genuine swimming-pool optical caustic web filaments
static float voronoiCaustic(float2 uv, float t) {
    float2 g = floor(uv);
    float2 f = fract(uv);
    float d1 = 8.0;
    float d2 = 8.0;

    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            float2 lattice = float2(float(x), float(y));
            float2 rnd = hash22(g + lattice);
            float2 offset = 0.5 + 0.42 * sin(t + 6.2831 * rnd);
            float2 diff = lattice + offset - f;
            float dist = length(diff);
            if (dist < d1) {
                d2 = d1;
                d1 = dist;
            } else if (dist < d2) {
                d2 = dist;
            }
        }
    }
    float edge = clamp(d2 - d1, 0.0, 1.0);
    return pow(1.0 - smoothstep(0.0, 0.24, edge), 2.2);
}

/// Rich multi-layer water-caustics & ripple refraction shader for the Calendar Liquid Glass board
[[ stitchable ]] half4 waterCaustics(float2 position, half4 color, float2 size, float time, float isDark) {
    float2 safeSize = max(size, float2(1.0));
    float2 uv = position / safeSize;
    float aspect = safeSize.x / safeSize.y;
    float2 p = float2(uv.x * aspect, uv.y);

    float t = time * 0.55;

    // Gentle water wave distortion
    float2 warp = float2(
        sin(p.y * 5.2 + t * 0.9) * 0.055 + cos(p.x * 3.8 - t * 0.7) * 0.035,
        cos(p.x * 4.8 + t * 0.8) * 0.055 + sin(p.y * 4.2 + t * 0.6) * 0.035
    );

    // Layer 1 (primary bright caustic web) + Layer 2 (secondary chromatic dispersion web)
    float c1 = voronoiCaustic((p + warp) * 3.6, t);
    float c2 = voronoiCaustic((p - warp * 0.7 + float2(0.18, 0.27)) * 5.4, -t * 0.75 + 1.4);

    // Concentric ripple rings radiating gently across the glass
    float ripple = sin(length(p - float2(0.5 * aspect, 0.42)) * 22.0 - t * 2.2) * 0.5 + 0.5;
    float rippleGlow = pow(ripple, 5.0) * 0.16;

    float web = clamp(c1 * 0.62 + c2 * 0.34 + rippleGlow * 0.65, 0.0, 1.0);

    // Subtle specular glass rim around edges
    float2 edgeDist = min(uv, 1.0 - uv);
    float rim = smoothstep(0.06, 0.0, min(edgeDist.x, edgeDist.y)) * 0.32;

    // Softened high-readability depth gradient (crisp light frosted water glass vs calm oceanic dark)
    half3 lightTop = half3(0.865h, 0.905h, 0.955h);
    half3 lightBot = half3(0.935h, 0.958h, 0.988h);
    half3 baseLight = mix(lightTop, lightBot, half(uv.y));

    half3 darkTop = half3(0.085h, 0.120h, 0.175h);
    half3 darkBot = half3(0.115h, 0.155h, 0.215h);
    half3 baseDark = mix(darkTop, darkBot, half(uv.y));

    half3 base = mix(baseLight, baseDark, half(isDark));

    // Gentle chromatic water caustic highlight (keeps foreground text & icons razor-sharp)
    half3 causticLight = mix(half3(0.78h, 0.93h, 1.0h), half3(1.0h, 1.0h, 1.0h), half(c1));
    half3 causticDark  = mix(half3(0.24h, 0.56h, 0.84h), half3(0.68h, 0.88h, 0.98h), half(c1));
    half3 hi = mix(causticLight, causticDark, half(isDark));

    half intensity = mix(0.56h, 0.34h, half(isDark));
    half3 finalRGB = mix(base, hi, half(clamp(web * float(intensity) + rim * 0.55, 0.0, 1.0)));

    return half4(finalRGB, color.a);
}

/// Realistic Matte-Frosted PET Protective Film surface (micro-grain + iridescent thin-film sheen)
[[ stitchable ]] half4 matteFilmSurface(float2 position, half4 color, float2 size, float peelProgress, float isLightCard) {
    float2 safeSize = max(size, float2(1.0));
    float2 uv = position / safeSize;

    // Fine frosted PET micro-grain noise
    float2 grainCell = floor(position * 0.85);
    float grain = fract(sin(dot(grainCell, float2(12.9898, 78.233))) * 43758.5453);
    float microFrosted = (grain - 0.5) * 0.055;

    // Diagonal anisotropic specular sheen that shifts smoothly as you peel!
    float diag = uv.x * 0.78 + uv.y * 0.52 - peelProgress * 0.35;
    float band1 = exp(-pow((diag - 0.38) * 7.5, 2.0)) * 0.26;
    float band2 = exp(-pow((diag - 0.72) * 11.0, 2.0)) * 0.16;

    // Subtle iridescent PET thin-film prism hint along specular bands
    half3 prism = half3(
        half(0.95 + 0.05 * sin(diag * 18.0)),
        half(0.96 + 0.04 * sin(diag * 18.0 + 2.1)),
        half(0.98 + 0.04 * sin(diag * 18.0 + 4.2))
    );

    // Subtle frosted base tint
    half3 base = isLightCard > 0.5
        ? half3(0.92h, 0.94h, 0.98h)
        : half3(0.96h, 0.96h, 0.98h);

    half3 rgb = base * prism + half3(half(band1 + band2 + microFrosted));

    // Edge bevel highlight for realistic plastic sheet thickness
    float2 edge = min(uv, 1.0 - uv);
    float bevel = smoothstep(0.045, 0.0, min(edge.x, edge.y)) * 0.24;
    rgb = clamp(rgb + half3(half(bevel)), 0.0h, 1.0h);

    return half4(rgb, color.a);
}
