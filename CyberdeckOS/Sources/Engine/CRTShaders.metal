#include <metal_stdlib>
using namespace metal;

struct CRTUniforms {
    float time;
    float scanlineStrength;
    int mode; // 0 = CRT scanlines + phosphor glow, 1 = Casio LCD pixel matrix
    float padding;
};

struct VertexOut {
    float4 position [[position]];
    float2 uv;
};

vertex VertexOut crtVertexShader(uint vertexID [[vertex_id]]) {
    const float2 positions[4] = {
        float2(-1.0, -1.0),
        float2( 1.0, -1.0),
        float2(-1.0,  1.0),
        float2( 1.0,  1.0)
    };
    const float2 uvs[4] = {
        float2(0.0, 1.0),
        float2(1.0, 1.0),
        float2(0.0, 0.0),
        float2(1.0, 0.0)
    };
    VertexOut out;
    out.position = float4(positions[vertexID], 0.0, 1.0);
    out.uv = uvs[vertexID];
    return out;
}

fragment float4 crtFragmentShader(
    VertexOut in [[stage_in]],
    texture2d<float> fbTexture [[texture(0)]],
    constant CRTUniforms &uniforms [[buffer(0)]]
) {
    constexpr sampler nearestSampler(mag_filter::nearest, min_filter::nearest, address::clamp_to_edge);
    float2 uv = in.uv;

    if (uniforms.mode == 1) {
        // Casio Pocket LCD pixel grid mode
        float4 col = fbTexture.sample(nearestSampler, uv);
        float2 cell = fract(uv * 160.0);
        float grid = (cell.x < 0.09 || cell.y < 0.09) ? 0.93 : 1.0;
        return float4(col.rgb * grid, 1.0);
    }

    // Subtle CRT barrel curvature
    float2 centered = uv * 2.0 - 1.0;
    float r2 = dot(centered, centered);
    float2 curved = centered * (1.0 + 0.045 * r2);
    float2 sampleUV = curved * 0.5 + 0.5;

    if (sampleUV.x < 0.0 || sampleUV.x > 1.0 || sampleUV.y < 0.0 || sampleUV.y > 1.0) {
        return float4(0.02, 0.02, 0.02, 1.0);
    }

    float3 col = fbTexture.sample(nearestSampler, sampleUV).rgb;

    // Gentle phosphor bloom from immediate neighbors
    float2 texel = float2(1.0 / 160.0, 1.0 / 160.0);
    float3 glow = (
        fbTexture.sample(nearestSampler, sampleUV + float2(texel.x, 0.0)).rgb +
        fbTexture.sample(nearestSampler, sampleUV - float2(texel.x, 0.0)).rgb +
        fbTexture.sample(nearestSampler, sampleUV + float2(0.0, texel.y)).rgb +
        fbTexture.sample(nearestSampler, sampleUV - float2(0.0, texel.y)).rgb
    ) * 0.25;
    col = col + glow * 0.14;

    // Crisp horizontal scanlines aligned to 160 virtual rows
    float scan = sin(sampleUV.y * 160.0 * 3.14159265 * 2.0);
    float scanFactor = 1.0 - uniforms.scanlineStrength * (0.5 - 0.5 * scan);
    col *= scanFactor;

    // Subtle edge vignette
    float vig = clamp(1.0 - 0.22 * r2, 0.55, 1.0);
    col *= vig;

    return float4(col, 1.0);
}
