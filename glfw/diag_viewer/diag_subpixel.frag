#version 450 core

layout(std140, binding = 0) uniform Uniforms {
    vec2  resolution;
    float time;
    uint  frame;
};

layout(location = 0) out vec4 fragColor;

void main()
{
    vec2 fragCoord = gl_FragCoord.xy;
    float iw = resolution.x;
    float ih = resolution.y;

    int px = int(fragCoord.x);
    int py = int(fragCoord.y);

    float u = fragCoord.x / iw;
    float v = fragCoord.y / ih;

    // 4 rows (bottom to top in fragCoord):
    // Row 0: White
    // Row 1: Red
    // Row 2: Green
    // Row 3: Blue
    int row = clamp(int(v * 4.0), 0, 3);
    float row_frac = v * 4.0 - float(row);
    float row_h = ih / 4.0;

    // 3 columns: spacing 1, 2, 4
    int col = clamp(int(u * 3.0), 0, 2);
    float col_frac = u * 3.0 - float(col);
    float col_w = iw / 3.0;

    // Row separator: 2px gray line at each row boundary
    if (row_frac * row_h < 2.0 && row > 0) {
        fragColor = vec4(0.3, 0.3, 0.3, 1.0);
        return;
    }

    // Column separator: 2px gray line at each col boundary
    if (col_frac * col_w < 2.0 && col > 0) {
        fragColor = vec4(0.3, 0.3, 0.3, 1.0);
        return;
    }

    // Spacing per column: 1, 2, 4 pixels
    int spacings[3] = int[3](1, 2, 4);
    int spacing = spacings[col];

    // Checkerboard: (px/spacing XOR py/spacing) & 1
    int checker = ((px / spacing) ^ (py / spacing)) & 1;

    // Row base colors
    vec3 row_colors[4] = vec3[4](
        vec3(1.0, 1.0, 1.0),   // White
        vec3(1.0, 0.0, 0.0),   // Red
        vec3(0.0, 1.0, 0.0),   // Green
        vec3(0.0, 0.0, 1.0)    // Blue
    );

    vec3 color = (checker == 1) ? row_colors[row] : vec3(0.0);

    fragColor = vec4(color, 1.0);
}
