#version 450 core

layout(std140, binding = 0) uniform Uniforms {
    vec2  resolution;
    float time;
    uint  frame;
};

layout(location = 0) out vec4 fragColor;

float quantize(float v, float steps) { return floor(v * steps + 0.5) / steps; }

void main()
{
    vec2 fragCoord = gl_FragCoord.xy;
    float w = resolution.x;
    float h = resolution.y;
    float u = fragCoord.x / w;
    float v = fragCoord.y / h;

    // 6 rows, each with a different quantization step count
    float steps[6] = float[6](8.0, 16.0, 32.0, 64.0, 128.0, 256.0);

    int row = clamp(int(v * 6.0), 0, 5);
    int col = clamp(int(u * 4.0), 0, 3);

    // Local U within this column [0..1]
    float local_u = (u - float(col) * 0.25) / 0.25;

    float q = quantize(local_u, steps[row]);

    vec3 color;
    if      (col == 0) color = vec3(q, q, q);
    else if (col == 1) color = vec3(q, 0.0, 0.0);
    else if (col == 2) color = vec3(0.0, q, 0.0);
    else               color = vec3(0.0, 0.0, q);

    // 1px row separator (drawn at the bottom edge of each row, i.e. when entering a new row)
    float row_frac = v * 6.0 - float(row);
    if (row_frac * (h / 6.0) < 1.0 && row > 0)
        color = vec3(0.08);

    // 1px column separator
    float col_frac = u * 4.0 - float(col);
    if (col_frac * (w / 4.0) < 1.0 && col > 0)
        color = vec3(0.08);

    fragColor = vec4(color, 1.0);
}
