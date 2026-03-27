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

    float u = fragCoord.x / iw;
    float v = fragCoord.y / ih;

    // 6 columns with strobe periods: 1, 2, 3, 4, 6, 8
    int periods[6] = int[6](1, 2, 3, 4, 6, 8);

    int col = clamp(int(u * 6.0), 0, 5);
    float col_frac = u * 6.0 - float(col);

    // Column separator (red): 1px at left edge of each column (except col 0)
    if (col_frac * (iw / 6.0) < 1.5 && col > 0) {
        fragColor = vec4(0.8, 0.0, 0.0, 1.0);
        return;
    }

    int period = periods[col];
    // phase cycles 0..(period*2-1); strobe is ON for first half
    int phase  = int(frame) % (period * 2);
    int strobe = (phase < period) ? 1 : 0;

    // Vertical regions:
    //   v > 0.55: normal strobe (strobe=1 -> white, strobe=0 -> black)
    //   v < 0.45: inverted strobe (strobe=1 -> black, strobe=0 -> white)
    //   0.45 <= v <= 0.55: center strip - toggles every frame regardless of period

    // Center strip boundary (green) at v=0.45 and v=0.55
    if (abs(v - 0.45) * ih < 1.5 || abs(v - 0.55) * ih < 1.5) {
        fragColor = vec4(0.0, 0.8, 0.0, 1.0);
        return;
    }

    float lum;

    if (v > 0.55) {
        // Normal region
        lum = (strobe == 1) ? 1.0 : 0.0;
    } else if (v < 0.45) {
        // Inverted region
        lum = (strobe == 0) ? 1.0 : 0.0;
    } else {
        // Center strip: always toggles at 1-frame rate
        int frame_toggle = int(frame) & 1;
        lum = (frame_toggle == 1) ? 1.0 : 0.0;
    }

    fragColor = vec4(lum, lum, lum, 1.0);
}
