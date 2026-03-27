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

    // 4 horizontal lanes
    float lane_h = ih / 4.0;
    int lane = clamp(int(fragCoord.y / lane_h), 0, 3);

    float lane_y_bot = float(lane) * lane_h;
    float lane_y_top = lane_y_bot + lane_h;

    // Lane speeds and colors
    // Lane 0: 1 px/frame, white
    // Lane 1: 2 px/frame, red
    // Lane 2: 4 px/frame, green
    // Lane 3: 8 px/frame, blue
    int   speeds[4] = int[4](1, 2, 4, 8);
    vec3  lane_cols[4] = vec3[4](
        vec3(1.0, 1.0, 1.0),
        vec3(1.0, 0.1, 0.1),
        vec3(0.1, 1.0, 0.1),
        vec3(0.1, 0.1, 1.0)
    );

    int   block_w = 80;
    float block_h_frac = 0.60;
    float block_y_start = lane_y_bot + lane_h * 0.20;
    float block_y_end   = block_y_start + lane_h * block_h_frac;

    // Background: dark gray
    vec3 color = vec3(0.06, 0.06, 0.06);

    // Lane separator: 1px line at bottom of each lane
    if (float(py) < lane_y_bot + 1.0 && lane > 0) {
        fragColor = vec4(0.2, 0.2, 0.2, 1.0);
        return;
    }

    // Vertical grid lines every 120 px
    if ((px % 120) < 2) {
        fragColor = vec4(0.15, 0.15, 0.15, 1.0);
        return;
    }

    int speed  = speeds[lane];
    vec3 lcol  = lane_cols[lane];
    int  iw_i  = int(iw);

    // Moving block position (wraps around screen width)
    int block_x = int(mod(float(frame) * float(speed), float(iw_i)));

    // Check if this pixel is in the block's vertical band
    bool in_block_v = (float(py) >= block_y_start && float(py) < block_y_end);

    if (in_block_v) {
        // Compute horizontal distance from block leading edge, with wrap
        int dx = px - block_x;
        if (dx < 0) dx += iw_i;   // wrap around

        if (dx < block_w) {
            color = lcol;
        }

        // Static reference block: x=[10, 50]
        if (px >= 10 && px < 50) {
            color = lcol * 0.5;   // half-brightness reference
        }
    }

    fragColor = vec4(color, 1.0);
}
