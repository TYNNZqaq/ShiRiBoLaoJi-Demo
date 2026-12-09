shader_type canvas_item;

uniform vec4 glow_color : source_color = vec4(0.42, 0.84, 1.0, 1.0); // 冰蓝色
uniform float outline_width : hint_range(0.0, 12.0) = 5.0;
uniform float glow_intensity : hint_range(0.0, 3.0) = 0.0;
uniform float pulse_speed : hint_range(0.0, 6.0) = 0.0;

void fragment() {
    vec4 base = texture(TEXTURE, UV);
    if (glow_intensity <= 0.001) {
        COLOR = base;
    } else {
        vec2 px = TEXTURE_PIXEL_SIZE * outline_width;
        float a_inner = 0.0;
        float a_outer = 0.0;
        // 8 方向采样扩散外发光轮廓
        for (int x = -1; x <= 1; x++) {
            for (int y = -1; y <= 1; y++) {
                if (x == 0 && y == 0) continue;
                vec2 offset = vec2(float(x), float(y)) * px;
                a_inner = max(a_inner, texture(TEXTURE, UV + offset * 0.5).a);
                a_outer = max(a_outer, texture(TEXTURE, UV + offset).a);
            }
        }
        float edge = clamp(max(a_inner, a_outer * 0.6) - base.a, 0.0, 1.0);
        float pulse = pulse_speed > 0.0 ? 0.98 + 0.10 * sin(TIME * pulse_speed) : 1.0;
        vec4 outline = vec4(glow_color.rgb, edge * glow_color.a * glow_intensity * pulse);
        COLOR = mix(outline, base, base.a);
        // 内边缘轻微冰蓝提亮
        COLOR.rgb += glow_color.rgb * (1.0 - base.a) * edge * 0.25 * glow_intensity * pulse;
    }
}
