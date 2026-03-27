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

void main()
{
    vec2 fragCoord = gl_FragCoord.xy;
    vec2 uv = fragCoord / resolution;

    // ---- Primary colors per color space (scRGB) ----
    // BT.709 (identity, SDR): R G B C M Y
    const vec3 bt709[6] = vec3[6](
        vec3(1.0,    0.0,    0.0   ),   // R
        vec3(0.0,    1.0,    0.0   ),   // G
        vec3(0.0,    0.0,    1.0   ),   // B
        vec3(0.0,    1.0,    1.0   ),   // C
        vec3(1.0,    0.0,    1.0   ),   // M
        vec3(1.0,    1.0,    0.0   )    // Y
    );

    // DCI-P3 in scRGB
    const vec3 p3[6] = vec3[6](
        vec3( 1.2249, -0.0420, -0.0197),  // R
        vec3(-0.0420,  1.0419, -0.0197),  // G
        vec3(-0.0197, -0.0197,  1.0484),  // B
        vec3(-0.0617,  1.0222,  1.0287),  // C
        vec3( 1.2052, -0.0617,  1.0287),  // M
        vec3( 1.1829,  0.9999, -0.0394)   // Y
    );

    // BT.2020 in scRGB
    const vec3 bt2020[6] = vec3[6](
        vec3( 1.7167, -0.3557, -0.2534),  // R
        vec3(-0.6667,  1.6165,  0.0158),  // G
        vec3( 0.0176, -0.0428,  1.2369),  // B
        vec3(-0.6491,  1.5737,  1.2527),  // C
        vec3( 1.7343, -0.3985,  0.9835),  // M
        vec3( 1.0500,  1.2608, -0.2376)   // Y
    );

    // White reference patch (scRGB D65 = 1,1,1)
    vec3 white_ref = vec3(1.0, 1.0, 1.0);

    // Layout constants
    float row_margin = 0.05;
    float row_gap    = 0.02;
    float col_margin = 0.04;
    float col_gap    = 0.01;
    float feather    = 0.002;

    // 3 rows: bt709 (top), p3 (mid), bt2020 (bot)
    float usable_h = 1.0 - 2.0 * row_margin;
    float row_h    = (usable_h - 2.0 * row_gap) / 3.0;

    // 7 columns: 6 primaries + 1 white ref
    float usable_w = 1.0 - 2.0 * col_margin;
    float patch_w  = (usable_w - 6.0 * col_gap) / 7.0;

    // Label strip on left edge (within col_margin): narrow band
    float label_w  = col_margin * 0.7;

    // Background: near black
    vec3 color = vec3(0.01, 0.01, 0.012);

    for (int ri = 0; ri < 3; ri++) {
        // Row bottom/top in UV (row 0 = top row in visual output -> highest Y in fragCoord)
        float ry_bot = row_margin + float(2 - ri) * (row_h + row_gap);
        float ry_top = ry_bot + row_h;

        // Label strip tint per row
        vec3 label_tint;
        if      (ri == 0) label_tint = vec3(0.18, 0.18, 0.18);   // neutral gray (BT.709)
        else if (ri == 1) label_tint = vec3(0.22, 0.18, 0.14);   // warm (P3)
        else              label_tint = vec3(0.12, 0.14, 0.22);   // cool blue (BT.2020)

        // Draw label strip on left
        float lm = rect_mask(uv, 0.005, ry_bot, label_w, ry_top, feather);
        color = mix(color, label_tint, lm);

        for (int ci = 0; ci < 7; ci++) {
            float cx0 = col_margin + float(ci) * (patch_w + col_gap);
            float cx1 = cx0 + patch_w;

            float m = rect_mask(uv, cx0, ry_bot, cx1, ry_top, feather);
            if (m < 0.0001) continue;

            vec3 patch_col;
            if (ci == 6) {
                // White reference
                patch_col = white_ref;
            } else {
                if      (ri == 0) patch_col = bt709[ci];
                else if (ri == 1) patch_col = p3[ci];
                else              patch_col = bt2020[ci];
            }

            color = mix(color, patch_col, m);
        }
    }

    fragColor = vec4(color, 1.0);
}
