#version 450 core

layout(std140, binding = 0) uniform Uniforms {
    vec2  resolution;
    float time;
    uint  frame;
};

layout(location = 0) out vec4 fragColor;

const float PI = 3.14159265;

vec3 hsv_to_rgb(float h, float s, float v) {
    vec3 rgb = clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
    return v * mix(vec3(1.0), rgb, s);
}

void main()
{
    vec2 fragCoord = gl_FragCoord.xy;

    float dim = min(resolution.x, resolution.y);

    // Center the coordinate system
    vec2 centered = fragCoord - resolution * 0.5;

    // Scale so that radius 1.0 = 42% of the smaller dimension
    vec2 sc = centered / (dim * 0.42);

    float radius = length(sc);
    float angle  = atan(sc.y, sc.x);
    float hue    = (angle + PI) / (2.0 * PI);

    // Background color
    vec3 color = vec3(0.04, 0.04, 0.05);

    // ---- Main hue wheel (sat=radius, val=1) ----
    // Smooth outer edge at r=1.02
    {
        float wheel = hsv_to_rgb(hue, clamp(radius, 0.0, 1.0), 1.0).r;  // placeholder
        vec3  wheel_col = hsv_to_rgb(hue, clamp(radius, 0.0, 1.0), 1.0);
        float alpha = 1.0 - smoothstep(1.0, 1.02, radius);
        color = mix(color, wheel_col, alpha);
    }

    // ---- Inner ring r=[0.50,0.55]: V=0.5 overlay ring ----
    {
        float ring_inner = 0.50;
        float ring_outer = 0.55;
        if (radius > ring_inner && radius < ring_outer) {
            vec3 ring_col = hsv_to_rgb(hue, 1.0, 0.5);
            float blend = smoothstep(ring_inner, ring_inner + 0.01, radius)
                        * (1.0 - smoothstep(ring_outer - 0.01, ring_outer, radius));
            color = mix(color, ring_col, blend);
        }
    }

    // ---- Outer ring r=[0.88,0.92]: V=1.0 fully saturated ring ----
    {
        float ring_inner = 0.88;
        float ring_outer = 0.92;
        if (radius > ring_inner && radius < ring_outer) {
            vec3 ring_col = hsv_to_rgb(hue, 1.0, 1.0);
            float blend = smoothstep(ring_inner, ring_inner + 0.01, radius)
                        * (1.0 - smoothstep(ring_outer - 0.01, ring_outer, radius));
            color = mix(color, ring_col, blend);
        }
    }

    // ---- 6 hue markers at 0, 60, 120, 180, 240, 300 degrees ----
    for (int i = 0; i < 6; i++) {
        float marker_angle = float(i) * (PI / 3.0);   // 60 deg steps
        vec2  marker_dir   = vec2(cos(marker_angle), sin(marker_angle));

        // Radial spoke: thin line from r=0.58 to r=0.96
        float spoke_inner = 0.58;
        float spoke_outer = 0.96;
        float dot_along   = dot(sc, marker_dir);
        float dist_perp   = abs(sc.x * marker_dir.y - sc.y * marker_dir.x);
        float line_width  = 0.012 / max(radius, 0.01);

        if (dot_along > spoke_inner && dot_along < spoke_outer
            && radius > spoke_inner && radius < spoke_outer
            && dist_perp < 0.012) {
            float marker_hue = float(i) / 6.0;
            vec3 mc = hsv_to_rgb(marker_hue, 1.0, 1.0);
            float fade = 1.0 - smoothstep(0.0, 0.012, dist_perp);
            color = mix(color, mc, fade * 0.85);
        }

        // Outer dot at r=1.08
        vec2 dot_pos = marker_dir * 1.08;
        float dot_dist = length(sc - dot_pos);
        if (dot_dist < 0.045) {
            float marker_hue = float(i) / 6.0;
            vec3 mc = hsv_to_rgb(marker_hue, 1.0, 1.0);
            float fade = 1.0 - smoothstep(0.030, 0.045, dot_dist);
            color = mix(color, mc, fade);
        }
    }

    // ---- Center white dot at r < 0.03 ----
    if (radius < 0.04) {
        float fade = 1.0 - smoothstep(0.025, 0.04, radius);
        color = mix(color, vec3(1.0), fade);
    }

    fragColor = vec4(color, 1.0);
}
