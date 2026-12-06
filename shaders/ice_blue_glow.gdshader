shader_type canvas_item;

uniform vec4 glow_color : source_color = vec4(0.42, 0.84, 1.0, 1.0); // 冰蓝色
uniform float outline_width : hint_range(0.0, 12.0) = 5.0;
uniform float glow_intensity : hint_range(0.0, 3.0) = 0.0;

void fragment() {
    vec4 base = texture(TEXTURE, UV);
    if (glow_intensity <= 0.001) {
        COLOR = base;
    } else {
        vec2 px = TEXTURE_PIXEL_SIZE * outline_width;
        float max_alpha = 0.0;
        // 8 方向采样扩散外发光轮廓
        for (int x = -1; x <= 1; x++) {
            for (int y = -1; y <= 1; y++) {
                if (x == 0 && y == 0) continue;
                float a = texture(TEXTURE, UV + vec2(float(x), float(y)) * px).a;
                max_alpha = max(max_alpha, a);
            }
        }
        float edge = clamp(max_alpha - base.a, 0.0, 1.0);
        vec4 outline = vec4(glow_color.rgb, edge * glow_color.a * glow_intensity);
        COLOR = mix(outline, base, base.a);
        // 内边缘轻微冰蓝提亮
        COLOR.rgb += glow_color.rgb * (1.0 - base.a) * edge * 0.25 * glow_intensity;
    }
}
