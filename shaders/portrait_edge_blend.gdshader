shader_type canvas_item;
uniform float fade_start : hint_range(0.5, 1.0) = 0.86;
uniform vec4 env_tint : source_color = vec4(1.0);
uniform float tint_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.78, 0.48, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.0;
uniform float rim_side = 1.0;

void fragment() {
    vec4 base = texture(TEXTURE, UV);
    float fade = 1.0 - smoothstep(fade_start, 1.0, UV.y);
    vec3 col = mix(base.rgb, base.rgb * env_tint.rgb, tint_strength);
    float outside = texture(TEXTURE, UV + vec2(rim_side * TEXTURE_PIXEL_SIZE.x * 6.0, 0.0)).a;
    col += rim_color.rgb * clamp(base.a - outside, 0.0, 1.0) * rim_strength;
    COLOR = vec4(col, base.a * fade);
}
