shader_type canvas_item;
render_mode blend_add;
uniform vec4 beam_color : source_color = vec4(1.0, 0.86, 0.6, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.32;
uniform float sway_amp = 0.012;
uniform float sway_speed = 0.35;
uniform float breath_hz = 0.22;
void fragment() {
	vec2 uv = UV;
	uv.x += sin(TIME * sway_speed + uv.y * 6.2831) * sway_amp;
	float a = texture(TEXTURE, uv).a;
	float breath = 0.82 + 0.18 * sin(TIME * breath_hz * 6.2831);
	COLOR = vec4(beam_color.rgb, a * intensity * breath);
}
