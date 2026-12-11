shader_type canvas_item;
render_mode blend_add;
uniform vec4 glow_color : source_color = vec4(1.0, 0.78, 0.48, 1.0);
uniform float base_intensity = 0.5;
uniform float flicker_amount = 0.06;
uniform float flicker_hz = 9.0;
uniform float dropout = 0.0;
uniform float blink_hz = 0.0;           // >0 时为道口信号灯交替闪烁
uniform float blink_floor : hint_range(0.0, 1.0) = 0.22;
uniform float downward_bias : hint_range(0.0, 1.0) = 0.0;
uniform vec4 clip_uv_bounds = vec4(0.0, 0.0, 1.0, 1.0);
uniform float seed = 0.0;
float h(float n) { return fract(sin(n) * 43758.5453); }
void fragment() {
	float a = texture(TEXTURE, UV).a;
	float slow = 0.5 + 0.5 * sin(TIME * 1.3 + seed);
	float fast = h(floor(TIME * flicker_hz) + seed);
	float drop = step(1.0 - dropout, h(floor(TIME * 3.0) + seed * 7.0));
	float phase = fract(TIME * blink_hz + seed);
	float pulse = smoothstep(0.04, 0.20, phase) * (1.0 - smoothstep(0.52, 0.72, phase));
	float blink = blink_hz > 0.0 ? mix(blink_floor, 1.18, pulse) : 1.0;
	float dir_mask = mix(1.0, smoothstep(0.18, 0.56, UV.y), downward_bias);
	float feather = 0.04;
	float clip_mask = smoothstep(clip_uv_bounds.x - feather, clip_uv_bounds.x, UV.x)
		* (1.0 - smoothstep(clip_uv_bounds.z, clip_uv_bounds.z + feather, UV.x))
		* smoothstep(clip_uv_bounds.y - feather, clip_uv_bounds.y, UV.y)
		* (1.0 - smoothstep(clip_uv_bounds.w, clip_uv_bounds.w + feather, UV.y));
	float k = base_intensity * (1.0 - flicker_amount * (slow * 0.5 + fast * 0.5)) * (1.0 - drop * 0.6) * blink * dir_mask * clip_mask;
	COLOR = vec4(glow_color.rgb, a * k);
}
