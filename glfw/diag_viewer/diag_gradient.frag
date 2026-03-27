#version 450 core

layout(std140, binding = 0) uniform Uniforms {
    vec2  resolution;
    float time;
    uint  frame;
};

layout(location = 0) out vec4 fragColor;

const float PI = 3.14159265;

void main()
{
    vec2 fragCoord = gl_FragCoord.xy;
    float w = resolution.x;
    float h = resolution.y;
    float u = fragCoord.x / w;   // horizontal gradient [0..1]
    float v = fragCoord.y / h;   // vertical position   [0..1]

    // 4 rows (bottom to top in fragCoord Y):
    // Row 0: Red ramp
    // Row 1: Green ramp
    // Row 2: Blue ramp
    // Row 3: Combined (chromatic)
    int row = clamp(int(v * 4.0), 0, 3);
    float row_frac = v * 4.0 - float(row);
    float row_h = h / 4.0;

    // 1px dark separator at the bottom of each row boundary
    if (row_frac * row_h < 1.0 && row > 0) {
        fragColor = vec4(0.06, 0.06, 0.06, 1.0);
        return;
    }

    // Tick marks: drawn in top 8% of each row, every 32 out of 256 levels
    bool in_tick_zone = (row_frac > 0.92);
    float level_width = w / 256.0;           // pixels per level
    bool on_tick = false;
    if (in_tick_zone) {
        // Which 256-level bucket is this pixel in?
        int bucket = int(u * 256.0);
        // Tick every 32 levels
        on_tick = ((bucket % 32) == 0);
    }

    vec3 color;

    if (row == 3) {
        // Combined row: subtle chromatic gradient
        float r_val = clamp(u + 0.04 * sin(u * PI * 2.0), 0.0, 1.0);
        float g_val = u;
        float b_val = clamp(u - 0.04 * sin(u * PI * 2.0), 0.0, 1.0);
        color = vec3(r_val, g_val, b_val);
    } else if (row == 0) {
        color = vec3(u, 0.0, 0.0);
    } else if (row == 1) {
        color = vec3(0.0, u, 0.0);
    } else {
        color = vec3(0.0, 0.0, u);
    }

    // Tick marks: invert blend (subtle)
    if (on_tick) {
        color = vec3(1.0) - color;
    }

    fragColor = vec4(color, 1.0);
}
