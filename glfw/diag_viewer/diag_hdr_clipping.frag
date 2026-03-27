#version 450 core
// Scene-linear output (scRGB). Values > 1.0 are super-white HDR.

layout(std140, binding = 0) uniform Uniforms {
    vec2  resolution;
    float time;
    uint  frame;
};

layout(location = 0) out vec4 fragColor;

float rect_mask(vec2 uv, float x0, float y0, float x1, float y1, float feather) {
    float l = smoothstep(x0 - feather, x0 + feather, uv.x);
    float r = 1.0 - smoothstep(x1 - feather, x1 + feather, uv.x);
    float b = smoothstep(y0 - feather, y0 + feather, uv.y);
    float t = 1.0 - smoothstep(y1 - feather, y1 + feather, uv.y);
    return l * r * b * t;
}

// Smooth cubic HDR ramp from 0 to 12.5
float hdr_ramp(float t) {
    // Cubic ease-in-out mapped to [0, 12.5]
    float s = clamp(t, 0.0, 1.0);
    float smooth_t = s * s * (3.0 - 2.0 * s);
    return smooth_t * 12.5;
}

void main()
{
    vec2 fragCoord = gl_FragCoord.xy;
    vec2 uv = fragCoord / resolution;

    // Near-black background
    vec3 bg = vec3(0.012, 0.013, 0.016);

    // 12 luminance patch levels
    const float levels[12] = float[12](
        0.05, 0.18, 0.50, 1.00, 1.50, 2.00,
        2.54, 4.00, 6.00, 8.00, 10.00, 12.50
    );

    float margin  = 0.04;
    float col_gap = 0.008;
    float feather = 0.003;

    // Column layout: 12 patches evenly spaced within [margin, 1-margin]
    float usable_w = 1.0 - 2.0 * margin;
    float patch_w  = (usable_w - 11.0 * col_gap) / 12.0;

    // Row vertical extents (in UV, bottom = 0)
    // Row 0 (top gradient):    y = [0.86, 0.95]
    // Row 1 (neutral patches): y = [0.56, 0.82]
    // Row 2 (warm patches):    y = [0.33, 0.52]
    // Row 3 (SDR-clamped ref): y = [0.16, 0.29]
    // Row 4 (bot gradient):    y = [0.04, 0.13]

    vec3 color = bg;

    // ---- Gradient rows (row 0 top and row 4 bottom) ----
    float grad_t = (uv.x - margin) / usable_w;   // horizontal position in patch area
    float grad_lum = hdr_ramp(clamp(grad_t, 0.0, 1.0));
    vec3  grad_col = vec3(grad_lum);

    float mask_top = rect_mask(uv, margin, 0.86, 1.0 - margin, 0.95, feather);
    float mask_bot = rect_mask(uv, margin, 0.04, 1.0 - margin, 0.13, feather);
    color = mix(color, grad_col, mask_top);
    color = mix(color, grad_col, mask_bot);

    // ---- Patch rows 1, 2, 3 ----
    for (int i = 0; i < 12; i++) {
        float x0 = margin + float(i) * (patch_w + col_gap);
        float x1 = x0 + patch_w;
        float lum = levels[i];

        // Row 1: neutral gray
        {
            float y0 = 0.56, y1 = 0.82;
            float m = rect_mask(uv, x0, y0, x1, y1, feather);
            // Subtle sheen: slight brightness ramp top-to-bottom within patch
            float local_v = clamp((uv.y - y0) / (y1 - y0), 0.0, 1.0);
            float sheen = lum * (1.0 + 0.07 * (1.0 - local_v));
            color = mix(color, vec3(sheen), m);
        }

        // Row 2: warm tint
        {
            float y0 = 0.33, y1 = 0.52;
            float m = rect_mask(uv, x0, y0, x1, y1, feather);
            vec3 warm = vec3(lum * 1.05, lum * 0.88, lum * 0.62);
            color = mix(color, warm, m);
        }

        // Row 3: SDR-clamped reference
        {
            float y0 = 0.16, y1 = 0.29;
            float m = rect_mask(uv, x0, y0, x1, y1, feather);
            float clamped = clamp(lum, 0.0, 1.0);
            color = mix(color, vec3(clamped), m);
        }
    }

    // ---- Divider lines between rows ----
    float div_lum = 0.08;
    float div_h   = 1.5 / resolution.y;   // ~1.5 px thick
    float dividers[4] = float[4](0.83, 0.53, 0.30, 0.14);
    for (int d = 0; d < 4; d++) {
        float dy = dividers[d];
        if (abs(uv.y - dy) < div_h) {
            color = mix(color, vec3(div_lum), 0.7);
        }
    }

    fragColor = vec4(color, 1.0);
}
