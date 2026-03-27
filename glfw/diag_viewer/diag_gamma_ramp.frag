#version 450 core

layout(std140, binding = 0) uniform Uniforms {
    vec2  resolution;
    float time;
    uint  frame;
};

layout(location = 0) out vec4 fragColor;

float srgb_eotf(float x) {
    return (x <= 0.0031308) ? x * 12.92 : 1.055 * pow(x, 1.0 / 2.4) - 0.055;
}

void main()
{
    vec2 fragCoord = gl_FragCoord.xy;
    float w = resolution.x;
    float h = resolution.y;
    float u = fragCoord.x / w;   // horizontal ramp value [0..1]
    float v = fragCoord.y / h;   // vertical position [0..1]

    // 5 rows (bottom to top in fragCoord, so row 0 = bottom strip)
    // Row 0: linear ramp          gamma = 1.0
    // Row 1: sRGB (IEC 61966-2-1) gamma ~ 2.2 perceptual
    // Row 2: gamma 1.8
    // Row 3: gamma 2.2
    // Row 4: gamma 2.6
    int row = clamp(int(v * 5.0), 0, 4);
    float row_frac = v * 5.0 - float(row);

    // Row height in pixels
    float row_h = h / 5.0;

    // Blue separator line: bottom 1px of each row boundary (except row 0 bottom)
    if (row_frac * row_h < 1.0 && row > 0) {
        fragColor = vec4(0.0, 0.0, 0.8, 1.0);
        return;
    }

    // Compute the "encoded" display value from the linear ramp
    float val;
    if      (row == 0) val = u;                              // linear
    else if (row == 1) val = srgb_eotf(u);                   // sRGB EOTF -> scene-linear display
    else if (row == 2) val = pow(max(u, 0.0), 1.8);          // gamma 1.8
    else if (row == 3) val = pow(max(u, 0.0), 2.2);          // gamma 2.2
    else               val = pow(max(u, 0.0), 2.6);          // gamma 2.6

    // Bottom 20% of each row: checkerboard halftone reference
    //   Checker alternates val and 0, matching perceived mid-gray via spatial dither.
    //   Smooth/checker boundary: thin gray line at 20% mark.
    float boundary = 0.20;

    // Gray line at boundary (1px thick)
    if (abs(row_frac - boundary) * row_h < 1.0) {
        fragColor = vec4(0.5, 0.5, 0.5, 1.0);
        return;
    }

    if (row_frac < boundary) {
        // Checkerboard halftone region
        int px = int(fragCoord.x);
        int py = int(fragCoord.y);
        int checker = (px + py) & 1;
        float c = (checker == 1) ? val : 0.0;
        fragColor = vec4(c, c, c, 1.0);
    } else {
        // Smooth ramp region
        fragColor = vec4(val, val, val, 1.0);
    }
}
