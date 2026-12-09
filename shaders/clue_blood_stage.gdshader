shader_type canvas_item;

uniform int blood_stage : hint_range(0, 2) = 0;
uniform float blood_intensity : hint_range(0.0, 1.0) = 1.0;
uniform float paper_opacity : hint_range(0.0, 1.0) = 1.0;
uniform float blood_flow_speed : hint_range(0.0, 2.0) = 0.35;
uniform vec4 stain_color : source_color = vec4(0.45, 0.03, 0.04, 1.0); // 暗褐干血
uniform vec4 fresh_blood_color : source_color = vec4(0.72, 0.02, 0.05, 1.0); // 鲜红渗血

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 3; i++) {
        v += a * noise(p);
        p *= 2.03;
        a *= 0.5;
    }
    return v;
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.01 || blood_stage == 0) {
        COLOR = tex;
    } else {
        vec3 col = tex.rgb;
        // 顶部图钉孔位置 (0.5, 0.08) 与四角距离
        float pin_dist = distance(UV, vec2(0.5, 0.08));
        float edge_dist = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
        float n = noise(UV * 8.0);

        if (blood_stage == 1) {
            // 阶段 1：纸角与钉孔周围出现暗褐血晕
            float pin_stain = smoothstep(0.26, 0.04, pin_dist + n * 0.08);
            float corner_stain = smoothstep(0.18, 0.0, edge_dist + n * 0.06) * 0.65;
            float mask = clamp(pin_stain + corner_stain, 0.0, 0.85) * blood_intensity;
            col = mix(col, col * stain_color.rgb * 1.4, mask);
        } else if (blood_stage >= 2) {
            // 阶段 2：整纸暗红血浸 + 随时间向下流淌的液态渗血条纹
            float full_soak = (0.55 + n * 0.25) * blood_intensity;
            col = mix(col, col * stain_color.rgb * 1.2, full_soak);

            float drip_x = noise(vec2(UV.x * 18.0, 1.0));
            float fiber = 0.7 * fbm(vec2(UV.x * 22.0, UV.y * 3.0))
                + 0.3 * fbm(vec2(UV.x * 47.0, UV.y * 11.0));
            float front = 0.18 + 0.50 * (0.5 + 0.5 * sin(TIME * blood_flow_speed * 0.6 + drip_x * 6.2832));
            float streak = step(0.45, drip_x)
                * smoothstep(front + 0.04, front - 0.10, UV.y + (fiber - 0.5) * 0.08)
                * smoothstep(0.06, 0.12, UV.y)
                * (0.55 + 0.45 * fiber);
            float top_ooze = smoothstep(0.35, 0.02, pin_dist + n * 0.1);
            float fresh_mask = clamp(streak * 0.8 + top_ooze * 0.9, 0.0, 1.0) * blood_intensity;
            col = mix(col, fresh_blood_color.rgb, fresh_mask * 0.82);
        }
        COLOR = vec4(col, tex.a);
    }
    COLOR.a *= paper_opacity;
}
